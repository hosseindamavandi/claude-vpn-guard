"""Locate packaged assets or fall back to repository layout in editable installs."""

from __future__ import annotations

from contextlib import contextmanager
from importlib import resources
from pathlib import Path
import shutil
import tempfile
from typing import Iterator


REPO_ASSET_MAP = {
    "macos/main.swift": Path("macos/src/main.swift"),
    "macos/Info.plist": Path("macos/Info.plist"),
    "windows/ClaudeVPNGuard-Tray.ps1": Path("windows/ClaudeVPNGuard-Tray.ps1"),
    "linux/install.sh": Path("linux/install.sh"),
    "linux/uninstall.sh": Path("linux/uninstall.sh"),
}


@contextmanager
def resolve_asset(rel_key: str) -> Iterator[Path]:
    """Yield a real filesystem Path for the requested asset key."""
    pkg_root = resources.files("claude_vpn_guard") / "assets"
    candidate = pkg_root.joinpath(*rel_key.split("/"))
    if candidate.is_file():
        with resources.as_file(candidate) as path:
            yield path
            return

    repo_root = Path(__file__).resolve().parents[2]
    repo_rel = REPO_ASSET_MAP.get(rel_key)
    if repo_rel is not None:
        local_path = repo_root / repo_rel
        if local_path.is_file():
            yield local_path
            return

    raise FileNotFoundError(f"Asset not found: {rel_key}")


def copy_asset(rel_key: str, dest: Path) -> Path:
    """Copy a packaged asset to dest, creating parent directories."""
    dest.parent.mkdir(parents=True, exist_ok=True)
    with resolve_asset(rel_key) as src:
        shutil.copy2(src, dest)
    return dest


@contextmanager
def temp_asset_dir() -> Iterator[Path]:
    """Provide a temporary directory for extracted installer helpers."""
    with tempfile.TemporaryDirectory(prefix="claude-vpn-guard-") as tmp:
        yield Path(tmp)
