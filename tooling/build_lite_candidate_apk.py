"""Apply the release-candidate art profile in a dedicated Android staging archive.

Normal Flutter projects and the S4 work profile use the original shared sources.
Run --prepare-only before candidate Flutter regressions, then run again to build.
"""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
from zipfile import ZipFile

from build_lite_work_apk import APK_PATH, SHARED


OMITTED = ("brand", "whale", "pets/deepy-whale", "pets/whale-girl", "pets/pink-fish", "star", "tavern")


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest() if path.is_file() else None


def stage_path(stage, relative):
    path = stage / relative
    if path.resolve() != path or not path.is_relative_to(stage):
        raise ValueError(f"Expected a staging file: {relative}")
    return path


def prepare(stage):
    stage = stage.resolve()
    if any((p / ".git").exists() for p in (stage, *stage.parents)):
        raise ValueError("Use a dedicated source archive outside any Git checkout")
    profile = stage / "tooling/lite_candidate"
    projection = json.loads((profile / "projection.json").read_bytes())
    legacy = json.loads((profile / "legacy-icons.json").read_bytes())
    states = {p: sha(stage_path(stage, p)) for p in projection}
    before = all(states[p] == row["before"] for p, row in projection.items())
    after = all(states[p] == row["after"] for p, row in projection.items())
    if not before and not after:
        raise ValueError("Candidate inputs differ from both pinned source states; use a fresh archive")
    for name, expected in legacy.items():
        path = stage_path(stage, name)
        actual = sha(path)
        if actual != expected and (before or actual is not None):
            raise ValueError(f"Staged Android resource changed: {name}")
    if before:
        cmd = ["git", "-c", "core.autocrlf=false", "apply", "--no-index", "--whitespace=error-all"]
        patch = str(profile / "android-brand.patch")
        subprocess.run(cmd + ["--check", patch], cwd=stage, check=True)
        subprocess.run(cmd + [patch], cwd=stage, check=True)
    for name, row in projection.items():
        if sha(stage / name) != row["after"]:
            raise ValueError(f"Unexpected result after candidate projection: {name}")
    for name in legacy:
        stage_path(stage, name).unlink(missing_ok=True)


def verify(apk_path):
    prefix = "assets/flutter_assets/"
    with ZipFile(apk_path) as apk:
        names = {n[len(prefix):] for n in apk.namelist() if n.startswith(prefix)}
        manifest = apk.read(prefix + "AssetManifest.bin")
        for group in OMITTED:
            folder = f"assets/{group}/"
            if any(n.startswith(folder) for n in names) or folder.encode() in manifest:
                raise ValueError(f"Unexpected candidate asset group: {group}")
        if "assets/companion/whale-girl.zip" in names:
            raise ValueError("Companion character archive included")
        for name in SHARED:
            if name.startswith("assets/whale/"):
                continue
            if name not in names or name.encode() not in manifest:
                raise ValueError(f"Missing shared asset: {name}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--stage", type=Path, required=True)
    parser.add_argument("--prepare-only", action="store_true")
    args = parser.parse_args()
    prepare(args.stage)
    if not args.prepare_only:
        subprocess.run(["bash", "tooling/build-apk.sh", "--release", "--no-star", "--no-companion",
                        "-f", "arm64", "--", "--no-pub"], cwd=args.stage, check=True)
        verify(args.stage / APK_PATH)
