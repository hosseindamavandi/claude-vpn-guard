import Cocoa
import Darwin
import Foundation
import Network
import SystemConfiguration

// MARK: - Constants

private let claudeAppPath = "/Applications/Claude.app"
private let claudeExecPath = "/Applications/Claude.app/Contents/MacOS/Claude"
private let claudeBundleID = "com.anthropic.claudefordesktop"
private let supportDirPath = (NSHomeDirectory() as NSString).appendingPathComponent("Library/Application Support/ClaudeVPNGuard")
private let logFilePath = (supportDirPath as NSString).appendingPathComponent("guard.log")
private let strictModeDefaultsKey = "StrictLockMode"
private let targetIPDefaultsKey = "TargetVPNIP"

private let ipCheckEndpoints = [
    "https://api.ipify.org",
    "https://checkip.amazonaws.com",
    "https://icanhazip.com",
    "https://ifconfig.me/ip"
]

// MARK: - Darwin proc helpers

@_silgen_name("proc_listallpids")
func proc_listallpids(_ buffer: UnsafeMutableRawPointer?, _ buffersize: Int32) -> Int32

@_silgen_name("proc_pidpath")
func proc_pidpath(_ pid: Int32, _ buffer: UnsafeMutableRawPointer?, _ buffersize: UInt32) -> Int32

private let maxProcPathSize = 4096

// MARK: - Verification Result

enum IPCheckResult {
    case matched(String)
    case mismatch(String)
    case unavailable(String)
}

// MARK: - Logger

final class GuardLogger {
    static let shared = GuardLogger()
    private let queue = DispatchQueue(label: "com.claudevpnguard.agent.log")
    private let formatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    func log(_ message: String) {
        queue.async {
            let line = "[\(self.formatter.string(from: Date()))] \(message)\n"
            let fm = FileManager.default
            if !fm.fileExists(atPath: supportDirPath) {
                try? fm.createDirectory(atPath: supportDirPath, withIntermediateDirectories: true)
            }
            if let attrs = try? fm.attributesOfItem(atPath: logFilePath),
               let size = attrs[.size] as? NSNumber,
               size.intValue > 1_000_000 {
                let oldPath = logFilePath + ".old"
                try? fm.removeItem(atPath: oldPath)
                try? fm.moveItem(atPath: logFilePath, toPath: oldPath)
            }
            if let data = line.data(using: .utf8) {
                if fm.fileExists(atPath: logFilePath),
                   let handle = FileHandle(forWritingAtPath: logFilePath) {
                    handle.seekToEndOfFile()
                    handle.write(data)
                    handle.closeFile()
                } else {
                    try? data.write(to: URL(fileURLWithPath: logFilePath))
                }
            }
        }
    }
}

// MARK: - App Delegate

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var statusMenuItem: NSMenuItem!
    private var permissionMenuItem: NSMenuItem!
    private var targetIPMenuItem: NSMenuItem!
    private var strictMenuItem: NSMenuItem!
    private var openClaudeMenuItem: NSMenuItem!

    private let stateQueue = DispatchQueue(label: "com.claudevpnguard.agent.state")
    private let configLock = NSLock()
    private let pathMonitor = NWPathMonitor()
    private var dynamicStore: SCDynamicStore?
    private var dynamicStoreSource: CFRunLoopSource?
    private var pollTimer: DispatchSourceTimer?
    private var appNapActivity: NSObjectProtocol?

    private var endpointIndex = 0
    private var isChecking = false
    private var checkGeneration: UInt64 = 0
    private var lastVerifiedIP: String?
    private var isCurrentlyAllowed = false
    private var isNetworkSatisfied = false
    private var strictUnlockGraceUntil = Date.distantPast
    private var lastKillNotificationTime = Date.distantPast
    private var needsAppManagementPermission = false

    private var strictMode: Bool {
        get { UserDefaults.standard.bool(forKey: strictModeDefaultsKey) }
        set { UserDefaults.standard.set(newValue, forKey: strictModeDefaultsKey) }
    }

    private var targetIP: String? {
        get {
            configLock.lock()
            defer { configLock.unlock() }
            if let saved = UserDefaults.standard.string(forKey: targetIPDefaultsKey)?.trimmingCharacters(in: .whitespacesAndNewlines),
               Self.isValidIPv4(saved) {
                return saved
            }
            return nil
        }
        set {
            guard let value = newValue else { return }
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard Self.isValidIPv4(trimmed) else { return }
            configLock.lock()
            UserDefaults.standard.set(trimmed, forKey: targetIPDefaultsKey)
            configLock.unlock()
        }
    }

    static func isValidIPv4(_ ip: String) -> Bool {
        var addr = in_addr()
        return ip.withCString { inet_pton(AF_INET, $0, &addr) } == 1
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        appNapActivity = ProcessInfo.processInfo.beginActivity(
            options: [.userInteractive, .latencyCritical],
            reason: "Monitor VPN IP for Claude Desktop"
        )

        setupMenuBar()

        if !isClaudeRunning() {
            lockClaudeExecutable(reason: "startup fail-closed")
        }

        setupNetworkMonitors()
        setupWorkspaceObservers()
        startPollingTimer()

        GuardLogger.shared.log("ClaudeVPNGuard started (target IP: \(targetIP ?? "unset"), strictMode: \(strictMode))")
        if targetIP == nil {
            enforceBlock(reason: "no target IP configured")
            updateUI(allowed: false, detail: "No Target IP Set")
            changeTargetIPClicked()
        } else {
            triggerCheck(reason: "startup")
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        if !isClaudeRunning() {
            lockClaudeExecutable(reason: "guard terminating")
        }
    }

    // MARK: - Menu Bar UI

    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let menu = NSMenu()

        statusMenuItem = NSMenuItem(title: "Checking VPN...", action: nil, keyEquivalent: "")
        statusMenuItem.isEnabled = false
        menu.addItem(statusMenuItem)

        permissionMenuItem = NSMenuItem(
            title: "⚠️ Enable App Management Permission...",
            action: #selector(openAppManagementSettings),
            keyEquivalent: ""
        )
        permissionMenuItem.target = self
        permissionMenuItem.isHidden = true
        menu.addItem(permissionMenuItem)

        targetIPMenuItem = NSMenuItem(title: "Required IP: \(targetIP ?? "Not Set")", action: nil, keyEquivalent: "")
        targetIPMenuItem.isEnabled = false
        menu.addItem(targetIPMenuItem)

        let changeIPItem = NSMenuItem(title: "Change Target IP...", action: #selector(changeTargetIPClicked), keyEquivalent: "i")
        changeIPItem.target = self
        menu.addItem(changeIPItem)

        menu.addItem(NSMenuItem.separator())

        openClaudeMenuItem = NSMenuItem(title: "Open Claude Desktop", action: #selector(openClaudeClicked), keyEquivalent: "o")
        openClaudeMenuItem.target = self
        menu.addItem(openClaudeMenuItem)

        let checkItem = NSMenuItem(title: "Check VPN IP Now", action: #selector(checkNowClicked), keyEquivalent: "r")
        checkItem.target = self
        menu.addItem(checkItem)

        menu.addItem(NSMenuItem.separator())

        strictMenuItem = NSMenuItem(
            title: "Strict Mode (Always Lock When Closed)",
            action: #selector(toggleStrictMode),
            keyEquivalent: ""
        )
        strictMenuItem.target = self
        strictMenuItem.state = strictMode ? .on : .off
        menu.addItem(strictMenuItem)

        let logItem = NSMenuItem(title: "View Guard Log", action: #selector(openLogClicked), keyEquivalent: "")
        logItem.target = self
        menu.addItem(logItem)

        statusItem.menu = menu
        updateUI(allowed: false, detail: "Checking VPN...")
    }

    private func updateUI(allowed: Bool, detail: String) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            let claudeRunning = self.isClaudeRunning()
            let locked = self.isClaudeLocked()
            let currentTarget = self.targetIP ?? "Not Set"

            if let button = self.statusItem.button {
                let symbolName = (allowed && !locked) ? "checkmark.shield.fill" : "lock.shield.fill"
                if let img = NSImage(systemSymbolName: symbolName, accessibilityDescription: "Claude VPN Guard") {
                    img.isTemplate = true
                    button.image = img
                    button.title = ""
                } else {
                    button.title = allowed ? "🟢" : "🔒"
                }
                button.toolTip = "Claude VPN Guard (\(currentTarget)): \(detail)"
            }

            let stateText = locked ? "Locked" : (claudeRunning ? "Unlocked & Running" : "Unlocked")
            self.statusMenuItem.title = "\(stateText) — \(detail)"
            self.targetIPMenuItem.title = "Required IP: \(currentTarget)"
            self.permissionMenuItem.isHidden = !self.needsAppManagementPermission
            self.strictMenuItem.state = self.strictMode ? .on : .off
            self.openClaudeMenuItem.isEnabled = allowed
        }
    }

    @objc private func openAppManagementSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AppManagement") {
            NSWorkspace.shared.open(url)
        }
        let appURL = Bundle.main.bundleURL
        NSWorkspace.shared.activateFileViewerSelecting([appURL])
    }

    @objc private func changeTargetIPClicked() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            NSApp.activate(ignoringOtherApps: true)

            let alert = NSAlert()
            alert.alertStyle = .informational
            alert.messageText = "تنظیم آی‌پی مجاز VPN"
            alert.informativeText = "آی‌پی ثابت سرور VPN خود را وارد کنید (IPv4):"
            alert.addButton(withTitle: "ذخیره")
            alert.addButton(withTitle: "انصراف")

            let input = NSTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
            input.stringValue = self.targetIP ?? ""
            input.placeholderString = "مثال: 203.0.113.10"
            alert.accessoryView = input
            alert.window.initialFirstResponder = input

            let response = alert.runModal()
            guard response == .alertFirstButtonReturn else { return }

            let newIP = input.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            guard Self.isValidIPv4(newIP) else {
                self.showAlert(
                    title: "آی‌پی نامعتبر است",
                    message: "لطفاً یک آدرس IPv4 معتبر وارد کنید (مثلاً 203.0.113.10)."
                )
                return
            }

            self.targetIP = newIP
            GuardLogger.shared.log("Target IP updated by user to \(newIP)")
            self.stateQueue.async {
                self.isCurrentlyAllowed = false
                self.enforceBlock(reason: "target IP changed to \(newIP)")
                self.updateUI(allowed: false, detail: "Verifying \(newIP)...")
            }
            self.triggerCheck(reason: "target IP changed", force: true)
        }
    }

    @objc private func checkNowClicked() {
        triggerCheck(reason: "manual menu click", force: true)
    }

    @objc private func toggleStrictMode() {
        strictMode.toggle()
        GuardLogger.shared.log("Strict mode toggled: \(strictMode)")
        if strictMode && !isClaudeRunning() {
            lockClaudeExecutable(reason: "strict mode enabled")
        }
        triggerCheck(reason: "strict mode changed", force: true)
    }

    @objc private func openLogClicked() {
        NSWorkspace.shared.open(URL(fileURLWithPath: logFilePath))
    }

    @objc private func openClaudeClicked() {
        guard let requiredIP = targetIP else {
            changeTargetIPClicked()
            return
        }
        verifyPublicIP(expectedIP: requiredIP) { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .matched(let ip):
                self.stateQueue.async {
                    self.strictUnlockGraceUntil = Date().addingTimeInterval(6.0)
                    self.unlockClaudeExecutable(reason: "user clicked Open Claude")
                    self.isCurrentlyAllowed = true
                    self.lastVerifiedIP = ip
                    self.updateUI(allowed: true, detail: "VPN OK (\(ip))")
                }
                DispatchQueue.main.async {
                    let config = NSWorkspace.OpenConfiguration()
                    config.activates = true
                    NSWorkspace.shared.openApplication(
                        at: URL(fileURLWithPath: claudeAppPath),
                        configuration: config
                    ) { _, error in
                        if let error = error {
                            GuardLogger.shared.log("Failed to open Claude: \(error.localizedDescription)")
                        }
                    }
                }
            case .mismatch(let ip):
                self.enforceBlock(reason: "Open blocked — IP mismatch: \(ip)")
                self.showAlert(
                    title: "Claude Desktop مسدود است",
                    message: "آی‌پی فعلی شما (\(ip)) با آی‌پی مجاز (\(requiredIP)) مطابقت ندارد. ابتدا VPN صحیح را وصل کنید."
                )
            case .unavailable(let err):
                self.enforceBlock(reason: "Open blocked — IP check failed: \(err)")
                self.showAlert(
                    title: "Claude Desktop مسدود است",
                    message: "امکان تایید آی‌پی VPN وجود ندارد (\(err)). تا اتصال VPN با آی‌پی \(requiredIP)، کلاد باز نمی‌شود."
                )
            }
        }
    }

    // MARK: - Network & Workspace Monitors

    private func setupNetworkMonitors() {
        pathMonitor.pathUpdateHandler = { [weak self] path in
            guard let self = self else { return }
            let satisfied = (path.status == .satisfied)
            self.stateQueue.async {
                self.isNetworkSatisfied = satisfied
                if !satisfied {
                    self.isCurrentlyAllowed = false
                    self.lastVerifiedIP = nil
                    self.enforceBlock(reason: "network path unsatisfied")
                    self.updateUI(allowed: false, detail: "No Network")
                } else {
                    self.triggerCheck(reason: "network path changed", force: true)
                    self.stateQueue.asyncAfter(deadline: .now() + 1.5) {
                        self.triggerCheck(reason: "network settle re-check")
                    }
                }
            }
        }
        pathMonitor.start(queue: stateQueue)

        var context = SCDynamicStoreContext(
            version: 0,
            info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil,
            release: nil,
            copyDescription: nil
        )
        let callback: SCDynamicStoreCallBack = { _, _, info in
            guard let info = info else { return }
            let delegate = Unmanaged<AppDelegate>.fromOpaque(info).takeUnretainedValue()
            delegate.triggerCheck(reason: "SCDynamicStore network change", force: true)
        }
        if let store = SCDynamicStoreCreate(nil, "com.claudevpnguard.agent" as CFString, callback, &context) {
            let keys = [
                "State:/Network/Global/IPv4",
                "State:/Network/Global/Proxies",
                "State:/Network/Global/DNS"
            ] as CFArray
            SCDynamicStoreSetNotificationKeys(store, keys, nil)
            if let source = SCDynamicStoreCreateRunLoopSource(nil, store, 0) {
                CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
                self.dynamicStore = store
                self.dynamicStoreSource = source
            }
        }
    }

    private func setupWorkspaceObservers() {
        let nc = NSWorkspace.shared.notificationCenter
        nc.addObserver(
            self,
            selector: #selector(handleWorkspaceLaunch(_:)),
            name: NSWorkspace.willLaunchApplicationNotification,
            object: nil
        )
        nc.addObserver(
            self,
            selector: #selector(handleWorkspaceLaunch(_:)),
            name: NSWorkspace.didLaunchApplicationNotification,
            object: nil
        )
        nc.addObserver(
            self,
            selector: #selector(handleWorkspaceTerminate(_:)),
            name: NSWorkspace.didTerminateApplicationNotification,
            object: nil
        )
    }

    @objc private func handleWorkspaceLaunch(_ note: Notification) {
        guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
        if isClaudeApp(app) {
            stateQueue.async {
                if !self.isCurrentlyAllowed || !self.isNetworkSatisfied {
                    let pid = app.processIdentifier
                    _ = app.forceTerminate()
                    if pid > 0 { kill(pid, SIGKILL) }
                    self.enforceBlock(reason: "blocked launch while VPN not verified (\(note.name.rawValue))", notifyIfKilled: true)
                } else {
                    GuardLogger.shared.log("Detected Claude launch event (\(note.name.rawValue)); re-verifying IP")
                }
            }
            triggerCheck(reason: "Claude launch detected", force: true)
        }
    }

    @objc private func handleWorkspaceTerminate(_ note: Notification) {
        guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
        if isClaudeApp(app) {
            GuardLogger.shared.log("Claude terminated")
            if strictMode || !isCurrentlyAllowed {
                lockClaudeExecutable(reason: "Claude exited")
            }
            triggerCheck(reason: "Claude exited")
        }
    }

    private func startPollingTimer() {
        let timer = DispatchSource.makeTimerSource(queue: stateQueue)
        timer.schedule(deadline: .now() + 3.0, repeating: 3.0, leeway: .milliseconds(250))
        var tick = 0
        timer.setEventHandler { [weak self] in
            guard let self = self else { return }
            tick += 1

            let claudeRunning = self.isClaudeRunning()
            let unlocked = !self.isClaudeLocked()
            let inGrace = Date() < self.strictUnlockGraceUntil

            if (!self.isCurrentlyAllowed || (self.strictMode && !claudeRunning && !inGrace)) && unlocked {
                self.enforceBlock(reason: "permissions drifted while disallowed")
            }

            if claudeRunning || (unlocked && !self.needsAppManagementPermission) {
                self.triggerCheck(reason: "active poll")
            } else if self.isNetworkSatisfied && !self.strictMode && (tick % 3 == 0) {
                self.triggerCheck(reason: "idle unlock poll")
            }
        }
        timer.resume()
        pollTimer = timer
    }

    // MARK: - Core Guard Check

    private func triggerCheck(reason: String, force: Bool = false) {
        stateQueue.async {
            guard let requiredIP = self.targetIP else {
                self.isCurrentlyAllowed = false
                self.enforceBlock(reason: "no target IP configured")
                self.updateUI(allowed: false, detail: "No Target IP Set")
                return
            }

            if self.isChecking && !force { return }
            self.isChecking = true
            self.checkGeneration &+= 1
            let generation = self.checkGeneration

            self.verifyPublicIP(expectedIP: requiredIP) { [weak self] result in
                guard let self = self else { return }
                self.stateQueue.async {
                    if generation != self.checkGeneration {
                        return
                    }
                    self.isChecking = false
                    if requiredIP != self.targetIP {
                        return
                    }

                    let claudeRunning = self.isClaudeRunning()
                    let inGrace = Date() < self.strictUnlockGraceUntil

                    switch result {
                    case .matched(let ip):
                        let wasAllowed = self.isCurrentlyAllowed
                        self.isCurrentlyAllowed = true
                        self.lastVerifiedIP = ip
                        if self.strictMode && !claudeRunning && !inGrace {
                            self.lockClaudeExecutable(reason: "strict mode while closed")
                        } else if !self.strictMode {
                            self.unlockClaudeExecutable(reason: "VPN IP verified (\(reason))")
                        }
                        if !wasAllowed {
                            GuardLogger.shared.log("VPN verified (\(ip)) via \(reason)")
                        }
                        self.updateUI(allowed: true, detail: "VPN OK (\(ip))")

                    case .mismatch(let ip):
                        self.isCurrentlyAllowed = false
                        self.lastVerifiedIP = ip
                        self.enforceBlock(reason: "IP mismatch \(ip) != \(requiredIP) (\(reason))", notifyIfKilled: true)
                        self.updateUI(allowed: false, detail: "Wrong IP: \(ip)")

                    case .unavailable(let err):
                        self.isCurrentlyAllowed = false
                        self.lastVerifiedIP = nil
                        self.enforceBlock(reason: "IP unavailable: \(err) (\(reason))", notifyIfKilled: true)
                        self.updateUI(allowed: false, detail: "VPN Disconnected")
                    }
                }
            }
        }
    }

    // MARK: - Public IP Verification

    private func verifyPublicIP(expectedIP: String, completion: @escaping (IPCheckResult) -> Void) {
        configLock.lock()
        let startIdx = self.endpointIndex
        self.endpointIndex = (self.endpointIndex + 1) % ipCheckEndpoints.count
        configLock.unlock()

        var orderedEndpoints: [String] = []
        for i in 0..<ipCheckEndpoints.count {
            orderedEndpoints.append(ipCheckEndpoints[(startIdx + i) % ipCheckEndpoints.count])
        }
        tryEndpoints(orderedEndpoints, index: 0, expectedIP: expectedIP, lastError: "No endpoints", completion: completion)
    }

    private func tryEndpoints(_ endpoints: [String], index: Int, expectedIP: String, lastError: String, completion: @escaping (IPCheckResult) -> Void) {
        guard index < endpoints.count else {
            completion(.unavailable(lastError))
            return
        }
        guard let url = URL(string: endpoints[index]) else {
            tryEndpoints(endpoints, index: index + 1, expectedIP: expectedIP, lastError: "Bad URL", completion: completion)
            return
        }

        let config = URLSessionConfiguration.ephemeral
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.timeoutIntervalForRequest = 3.5
        config.timeoutIntervalForResource = 4.0
        config.httpAdditionalHeaders = ["Connection": "close", "Cache-Control": "no-cache"]

        let session = URLSession(configuration: config)
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: 3.5)
        request.setValue("close", forHTTPHeaderField: "Connection")

        let task = session.dataTask(with: request) { [weak self] data, response, error in
            session.finishTasksAndInvalidate()
            guard let self = self else { return }

            if let error = error {
                self.tryEndpoints(endpoints, index: index + 1, expectedIP: expectedIP, lastError: error.localizedDescription, completion: completion)
                return
            }
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                self.tryEndpoints(endpoints, index: index + 1, expectedIP: expectedIP, lastError: "HTTP \(http.statusCode)", completion: completion)
                return
            }
            guard let data = data,
                  let raw = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  Self.isValidIPv4(raw) else {
                self.tryEndpoints(endpoints, index: index + 1, expectedIP: expectedIP, lastError: "Invalid IP response", completion: completion)
                return
            }

            if raw == expectedIP {
                completion(.matched(raw))
            } else {
                completion(.mismatch(raw))
            }
        }
        task.resume()
    }

    // MARK: - Lock / Unlock / Kill Enforcement

    private func isClaudeLocked() -> Bool {
        var st = stat()
        guard stat(claudeExecPath, &st) == 0 else { return true }
        return (st.st_mode & (S_IXUSR | S_IXGRP | S_IXOTH)) == 0
    }

    private func lockClaudeExecutable(reason: String) {
        if !FileManager.default.fileExists(atPath: claudeExecPath) { return }
        if !isClaudeLocked() {
            let rc = chmod(claudeExecPath, 0o000)
            let err = errno
            if rc == 0 {
                if needsAppManagementPermission {
                    needsAppManagementPermission = false
                }
                GuardLogger.shared.log("LOCKED Claude (\(reason))")
            } else {
                if err == EPERM {
                    if !needsAppManagementPermission {
                        needsAppManagementPermission = true
                        GuardLogger.shared.log("chmod lock needs App Management permission (EPERM); process-kill guard remains active")
                    }
                } else {
                    GuardLogger.shared.log("FAILED to lock Claude: errno=\(err)")
                }
            }
        }
    }

    private func unlockClaudeExecutable(reason: String) {
        if !FileManager.default.fileExists(atPath: claudeExecPath) { return }
        if isClaudeLocked() {
            let rc = chmod(claudeExecPath, 0o755)
            let err = errno
            if rc == 0 {
                if needsAppManagementPermission {
                    needsAppManagementPermission = false
                }
                GuardLogger.shared.log("UNLOCKED Claude (\(reason))")
            } else {
                if err == EPERM {
                    if !needsAppManagementPermission {
                        needsAppManagementPermission = true
                        GuardLogger.shared.log("chmod unlock needs App Management permission (EPERM)")
                    }
                } else {
                    GuardLogger.shared.log("FAILED to unlock Claude: errno=\(err)")
                }
            }
        }
    }

    private func enforceBlock(reason: String, notifyIfKilled: Bool = false) {
        lockClaudeExecutable(reason: reason)
        let killed = killRunningClaudeProcesses()
        if killed > 0 {
            GuardLogger.shared.log("KILLED \(killed) Claude process(es) — \(reason)")
            if notifyIfKilled && Date().timeIntervalSince(lastKillNotificationTime) > 10 {
                lastKillNotificationTime = Date()
                let required = targetIP ?? "VPN"
                sendNotification(
                    title: "Claude Desktop بسته شد",
                    body: "اتصال VPN با آی‌پی \(required) برقرار نیست (\(reason))."
                )
            }
        }
    }

    private func isClaudeApp(_ app: NSRunningApplication) -> Bool {
        if app.bundleIdentifier == claudeBundleID { return true }
        if let path = app.bundleURL?.path, path == claudeAppPath { return true }
        return false
    }

    private func claudeProcessPIDs() -> [pid_t] {
        var result: [pid_t] = []
        let estimated = proc_listallpids(nil, 0)
        guard estimated > 0 else { return result }

        let capacity = Int(estimated) + 64
        var pids = [pid_t](repeating: 0, count: capacity)
        let bytesWritten = pids.withUnsafeMutableBytes { buf in
            proc_listallpids(buf.baseAddress, Int32(buf.count))
        }
        guard bytesWritten > 0 else { return result }
        let count = Int(bytesWritten) / MemoryLayout<pid_t>.size

        var pathBuffer = [CChar](repeating: 0, count: maxProcPathSize)
        for i in 0..<count {
            let pid = pids[i]
            if pid <= 0 { continue }
            let len = pathBuffer.withUnsafeMutableBytes { buf in
                proc_pidpath(pid, buf.baseAddress, UInt32(maxProcPathSize))
            }
            if len > 0 {
                let procPath = String(cString: pathBuffer)
                if procPath == claudeExecPath ||
                    procPath.hasPrefix("/Applications/Claude.app/Contents/Frameworks/Claude Helper") {
                    result.append(pid)
                }
            }
        }
        return result
    }

    private func isClaudeRunning() -> Bool {
        for app in NSWorkspace.shared.runningApplications where isClaudeApp(app) {
            return true
        }
        return !claudeProcessPIDs().isEmpty
    }

    @discardableResult
    private func killRunningClaudeProcesses() -> Int {
        var killed = 0
        for app in NSWorkspace.shared.runningApplications where isClaudeApp(app) {
            let pid = app.processIdentifier
            if app.forceTerminate() {
                killed += 1
            }
            if pid > 0 {
                kill(pid, SIGKILL)
            }
        }
        for pid in claudeProcessPIDs() {
            if kill(pid, SIGKILL) == 0 {
                killed += 1
            }
        }
        return killed
    }

    // MARK: - User Feedback

    private func sendNotification(title: String, body: String) {
        DispatchQueue.global(qos: .utility).async {
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            let escapedBody = body.replacingOccurrences(of: "\"", with: "\\\"")
            let escapedTitle = title.replacingOccurrences(of: "\"", with: "\\\"")
            proc.arguments = ["-e", "display notification \"\(escapedBody)\" with title \"\(escapedTitle)\""]
            try? proc.run()
        }
    }

    private func showAlert(title: String, message: String) {
        DispatchQueue.main.async {
            NSApp.activate(ignoringOtherApps: true)
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = title
            alert.informativeText = message
            alert.addButton(withTitle: "باشه")
            alert.runModal()
        }
    }
}

// MARK: - Entry Point

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
