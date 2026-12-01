import unittest

from claude_vpn_guard import __version__
from claude_vpn_guard.assets import REPO_ASSET_MAP, resolve_asset
from claude_vpn_guard.cli import build_parser
from claude_vpn_guard.installer import validate_ipv4


class PackageTests(unittest.TestCase):
    def test_validate_ipv4(self) -> None:
        self.assertEqual(validate_ipv4("203.0.113.10"), "203.0.113.10")
        self.assertEqual(validate_ipv4(" 1.1.1.1 \n"), "1.1.1.1")
        self.assertIsNone(validate_ipv4(""))
        self.assertIsNone(validate_ipv4("999.1.1.1"))
        self.assertIsNone(validate_ipv4("2001:db8::1"))
        self.assertIsNone(validate_ipv4("not-an-ip"))

    def test_assets_resolve(self) -> None:
        for key in REPO_ASSET_MAP:
            with resolve_asset(key) as path:
                self.assertTrue(path.is_file(), f"Missing asset: {key}")

    def test_cli_parser(self) -> None:
        parser = build_parser()
        args = parser.parse_args(["install", "--ip", "203.0.113.10"])
        self.assertEqual(args.command, "install")
        self.assertEqual(args.ip, "203.0.113.10")
        self.assertTrue(__version__)


if __name__ == "__main__":
    unittest.main()
