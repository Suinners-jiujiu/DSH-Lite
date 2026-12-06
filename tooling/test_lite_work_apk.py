"""Offline checks for the Android Lite build profile; no SDK required."""
from pathlib import Path
from subprocess import CalledProcessError
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch
from zipfile import ZipFile

import build_lite_work_apk as lite


class WorkProfileTest(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.stage = self.root / "stage"
        self.manifest = self.stage / "app/pubspec.yaml"
        self.features = self.stage / "app/lib/lite_features.dart"
        self.features.parent.mkdir(parents=True)
        self.features.write_text("const liteEntertainmentEnabled = false;\n", encoding="utf-8")
        self.authority = self.root / "full.yaml"
        self.full = (Path(__file__).resolve().parents[1] / "app/pubspec.yaml").read_bytes()
        self.authority.write_bytes(self.full)
        self.manifest.write_bytes(self.full)

    def exercise(self, omitted, *, with_star=False, with_tavern=False):
        def fake_compile(args, cwd, check):
            self.assertEqual(cwd, self.stage)
            self.assertTrue(check)
            self.assertEqual("--no-star" in args, not with_star)
            self.assertEqual(args[-2:], ["--", "--no-pub"])
            lines = self.full.splitlines(keepends=True)
            expected = b"".join(line for line in lines if line.strip() not in
                                {f"- assets/{group}/".encode() for group in omitted})
            self.assertEqual(self.manifest.read_bytes(), expected)
            files = set(lite.SHARED)
            for group, names in lite.OPTIONAL.items():
                if group not in omitted:
                    files.update(f"assets/{group}/{name}" for name in names)
            apk = self.stage / lite.APK_PATH
            apk.parent.mkdir(parents=True)
            with ZipFile(apk, "w") as out:
                for name in files:
                    out.writestr("assets/flutter_assets/" + name, b"mock file")
                out.writestr("assets/flutter_assets/AssetManifest.bin", "\0".join(files).encode())
        with patch.object(lite.subprocess, "run", side_effect=fake_compile):
            lite.build(self.stage, self.authority, with_star, with_tavern)
        self.assertEqual(self.manifest.read_bytes(), self.full)
        self.assertEqual(self.authority.read_bytes(), self.full)

    def test_android_work_removes_only_two_declarations(self):
        self.exercise({"tavern", "star"})

    def test_enabled_star_keeps_both_stickers(self):
        self.exercise({"tavern"}, with_star=True)

    def test_explicit_tavern_retains_scripts_and_sample(self):
        self.exercise({"star"}, with_tavern=True)

    def test_enabled_tavern_source_preserves_assets_in_full_profile(self):
        self.features.write_text("const liteEntertainmentEnabled = true;\n", encoding="utf-8")
        self.exercise(set(), with_star=True)

    def test_interrupted_known_profile_restores_after_failed_retry(self):
        self.manifest.write_bytes(lite.select_assets(self.full, {"star"}))
        with patch.object(lite.subprocess, "run", side_effect=CalledProcessError(1, "bash")):
            with self.assertRaises(CalledProcessError):
                lite.build(self.stage, self.authority)
        self.assertEqual(self.manifest.read_bytes(), self.full)

    def test_unknown_edits_and_shared_checkout_stay_intact(self):
        self.manifest.write_bytes(self.full + b"# staging edit\n")
        with self.assertRaisesRegex(ValueError, "differs"):
            lite.build(self.stage, self.authority)
        self.assertEqual(self.manifest.read_bytes(), self.full + b"# staging edit\n")
        (self.stage / ".git").mkdir()
        with self.assertRaisesRegex(ValueError, "extracted"):
            lite.build(self.stage, self.authority)
        self.assertEqual(self.authority.read_bytes(), self.full)

    def test_stale_full_apk_rejected_for_trimmed_profile(self):
        self.exercise(set(), with_star=True, with_tavern=True)
        with self.assertRaisesRegex(ValueError, "Disabled folder"):
            lite.verify_apk(self.stage / lite.APK_PATH, {"tavern", "star"})

    def test_missing_runtime_manifest_entry_rejected(self):
        apk = self.stage / "bad.apk"
        with ZipFile(apk, "w") as out:
            for name in lite.SHARED:
                out.writestr("assets/flutter_assets/" + name, b"mock file")
            out.writestr("assets/flutter_assets/AssetManifest.bin", b"")
        with self.assertRaisesRegex(ValueError, "Missing APK file or asset manifest key"):
            lite.verify_apk(apk, {"star", "tavern"})


if __name__ == "__main__":
    unittest.main()
