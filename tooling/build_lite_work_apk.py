"""Build the ARM64 Lite work profile in an exclusively owned source archive.

The generic build-apk.sh and shared Flutter pubspec remain the full asset profile.
Pass a full pubspec from the matching source revision for interruption recovery.
"""
import argparse
import os
from pathlib import Path
import subprocess
from tempfile import NamedTemporaryFile
from zipfile import ZipFile


OPTIONAL = {
    "star": ("star_month1.webp", "star_whale.webp"),
    "tavern": ("jquery-3.7.1.min.js", "lodash-4.17.21.min.js", "sample_innkeeper.json",
               "yaml-2.9.1.min.js", "zod-4.6.7.min.js"),
}
SHARED = (
    "assets/licenses/jquery-3.7.1-LICENSE.txt", "assets/licenses/lodash-4.17.21-LICENSE.txt",
    "assets/licenses/yaml-2.9.1-LICENSE.txt", "assets/licenses/zod-4.6.7-LICENSE.txt",
    "assets/web/dsh_web_open.js", "assets/islands/island.js", "assets/whale/whale.json",
    "assets/skills/dsh-go-plugin/manifest.json",
)
APK_PATH = "app/build/app/outputs/flutter-apk/app-arm64-release.apk"


def select_assets(full, omitted):
    lines = full.splitlines(keepends=True)
    for group in omitted:
        entry = f"    - assets/{group}/".encode()
        matches = [i for i, line in enumerate(lines) if line.rstrip(b"\r\n") == entry]
        if len(matches) != 1:
            raise ValueError(f"Expected one full pubspec entry for assets/{group}/")
        del lines[matches[0]]
    return b"".join(lines)


def replace_contents(path, data):
    with NamedTemporaryFile(dir=path.parent, delete=False) as handle:
        tmp = Path(handle.name)
    try:
        tmp.write_bytes(data)
        tmp.chmod(path.stat().st_mode)
        os.replace(tmp, path)
    finally:
        tmp.unlink(missing_ok=True)


def verify_apk(path, omitted):
    prefix = "assets/flutter_assets/"
    with ZipFile(path) as apk:
        files = {name[len(prefix):] for name in apk.namelist() if name.startswith(prefix)}
        manifest = apk.read(prefix + "AssetManifest.bin")
        required = set(SHARED)
        for group, names in OPTIONAL.items():
            folder = f"assets/{group}/"
            if group in omitted:
                if any(name.startswith(folder) for name in files) or folder.encode() in manifest:
                    raise ValueError(f"Disabled folder present in APK or AssetManifest: {folder}")
            else:
                required.update(folder + name for name in names)
        for name in sorted(required):
            if name not in files or name.encode() not in manifest:
                raise ValueError(f"Missing APK file or asset manifest key: {name}")


def build(stage, full_pubspec, with_star=False, with_tavern=False):
    stage = stage.resolve()
    manifest = stage / "app/pubspec.yaml"
    # The host checkout and authority copy must stay outside the disposable build.
    if (stage / ".git").exists() or full_pubspec.resolve().is_relative_to(stage):
        raise ValueError("Use an extracted stage and a full pubspec outside that stage")
    full = full_pubspec.read_bytes()
    previous = manifest.read_bytes()
    profiles = [set(), {"star"}, {"tavern"}, {"star", "tavern"}]
    if previous not in [select_assets(full, p) for p in profiles]:
        raise ValueError("Staged pubspec differs from the matching full source and known profiles")
    features = (stage / "app/lib/lite_features.dart").read_text(encoding="utf-8")
    omitted = set()
    if not with_star:
        omitted.add("star")
    if not with_tavern and "const liteEntertainmentEnabled = false;" in features.splitlines():
        omitted.add("tavern")
    args = ["bash", "tooling/build-apk.sh", "--release", "--no-companion", "-f", "arm64"]
    if not with_star:
        args.append("--no-star")
    try:
        replace_contents(manifest, select_assets(full, omitted))
        subprocess.run(args + ["--", "--no-pub"], cwd=stage, check=True)
        verify_apk(stage / APK_PATH, omitted)
    finally:
        replace_contents(manifest, full)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--stage", type=Path, default=Path.cwd())
    parser.add_argument("--full-pubspec", type=Path, required=True)
    parser.add_argument("--with-star", action="store_true", help="Build with the upstream release star prompt")
    parser.add_argument("--with-tavern", action="store_true", help="Keep tavern assets for an explicit tavern build")
    args = parser.parse_args()
    build(args.stage, args.full_pubspec, args.with_star, args.with_tavern)
