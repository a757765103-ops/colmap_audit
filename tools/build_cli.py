#!/usr/bin/env python3
"""Build the native executable and copy it to a predictable, local-only path."""
import json
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]


def build_cli():
    output = subprocess.check_output(
        ["moon", "run", "--target", "native", "--release", "--build-only", "cmd/main"],
        cwd=ROOT,
    )
    binary, = json.loads(output)["artifacts_path"]
    dest = ROOT / "dist" / ("colmap-audit" + Path(binary).suffix)
    dest.parent.mkdir(exist_ok=True)
    shutil.copy2(binary, dest)
    return dest


if __name__ == "__main__":
    print(build_cli())
