#!/usr/bin/env python3
"""Build the native executable and copy it to a predictable, local-only path."""
import json
from pathlib import Path
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]


def build_cli():
    output = subprocess.check_output(
        ["moon", "run", "--target", "native", "--release", "--build-only", "cmd/main"],
        cwd=ROOT,
    )
    binary, = json.loads(output)["artifacts_path"]
    # Moon can name the build artifact main.exe even on Linux.
    dest = ROOT / "dist" / ("colmap-audit.exe" if sys.platform == "win32" else "colmap-audit")
    dest.parent.mkdir(exist_ok=True)
    shutil.copy2(binary, dest)
    return dest


if __name__ == "__main__":
    print(build_cli())
