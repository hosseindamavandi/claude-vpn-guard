"""Command-line entry point for claude-vpn-guard."""

from __future__ import annotations

import argparse
from typing import Sequence

from . import __version__
from .installer import install_guard, print_status, set_ip, uninstall_guard


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        prog="claude-vpn-guard",
        description="Install and manage the fail-closed VPN IP guard for Claude Desktop.",
    )
    parser.add_argument("--version", action="version", version=f"%(prog)s {__version__}")

    sub = parser.add_subparsers(dest="command")

    p_install = sub.add_parser("install", help="Install and enable Claude VPN Guard for this OS.")
    p_install.add_argument("--ip", help="Required static VPN IPv4 address (e.g. 203.0.113.10).")

    p_set_ip = sub.add_parser("set-ip", help="Update the required VPN IPv4 address.")
    p_set_ip.add_argument("ip", nargs="?", help="New static VPN IPv4 address.")

    sub.add_parser("status", help="Show configured IP, current outbound IP, and guard service state.")
    sub.add_parser("uninstall", help="Stop and remove Claude VPN Guard.")

    return parser


def main(argv: Sequence[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)

    if args.command == "install":
        install_guard(args.ip)
        return 0
    if args.command == "set-ip":
        set_ip(args.ip)
        return 0
    if args.command == "status":
        print_status()
        return 0
    if args.command == "uninstall":
        uninstall_guard()
        return 0

    parser.print_help()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
