"""Apply the local engine layout only inside a disposable Android Lite candidate archive."""
import argparse
import hashlib
from pathlib import Path
import subprocess
import sys

from build_lite_candidate_apk import prepare as prepare_brand, stage_path


SCREEN = "app/lib/ui/engine/engine_screen.dart"
TEST = "test/engine/lite_engine_layout_test.dart"
BEFORE = "923e8ce7c7037899cad1d0b4f93279fc6a4c1982d2877322bc34f0da7392f52f"
AFTER = "dd619187e327b31c41f73fab53f2a6cd50cab78ef3e7d4bb2d89e92fb29612ea"
REGRESSION = "ac22ee70c4cadf5b22b7c4b3718c794fa844970e5b22c67a2fd08c247c24e3f7"
PATCH = "c10d4b3ad7e9ff2989e5517d3ff785962f7b930a4e81a9895625b33c335e29db"


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def prepare(stage, *, test_only=False):
    stage = stage.resolve()
    if any((parent / ".git").exists() for parent in (stage, *stage.parents)):
        raise ValueError("Use an extracted candidate directory outside your checkout")
    screen = stage_path(stage, SCREEN)
    test = stage_path(stage, "app/" + TEST)
    profile = stage_path(stage, "tooling/lite_engine_layout")
    patch = profile / "engine-screen.patch"
    fixture = profile / "lite_engine_layout_test.dart"
    current = digest(screen)
    if current not in (BEFORE, AFTER) or (test_only and current != BEFORE):
        raise ValueError("Unexpected engine screen for this candidate or baseline test")
    if digest(patch) != PATCH or digest(fixture) != REGRESSION or (test.exists() and digest(test) != REGRESSION):
        raise ValueError("Unexpected candidate patch or regression test")
    prepare_brand(stage)
    if not test.exists():
        test.parent.mkdir(parents=True, exist_ok=True)
        test.write_bytes(fixture.read_bytes())
    if not test_only and current == BEFORE:
        cmd = ["git", "-c", "core.autocrlf=false", "apply", "--no-index", "--whitespace=error-all"]
        subprocess.run(cmd + ["--check", str(patch)], cwd=stage, check=True)
        subprocess.run(cmd + [str(patch)], cwd=stage, check=True)
    if digest(screen) != (BEFORE if test_only else AFTER):
        raise ValueError("Engine screen differs from the expected candidate state")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--stage", type=Path, required=True)
    parser.add_argument("action", choices=["test-only", "prepare", "build"])
    args = parser.parse_args()
    stage = args.stage.resolve()
    prepare(stage, test_only=args.action == "test-only")
    if args.action == "build":
        subprocess.run(["flutter", "test", "--no-pub", "--concurrency=1", "--reporter", "expanded", TEST,
                        "test/engine/startup_failure_state_test.dart", "test/engine/engine_screen_actions_test.dart"],
                       cwd=stage / "app", check=True)
        subprocess.run([sys.executable, "-B", str(stage / "tooling/build_lite_candidate_apk.py"), "--stage", str(stage)],
                       cwd=stage, check=True)
