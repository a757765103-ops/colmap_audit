#!/usr/bin/env python3
"""Black-box contract tests for the proposed native ColmapAudit CLI. Python 3.9+."""
import argparse
import json
import math
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]


def reject(token):
    raise ValueError(f"Non-JSON number: {token}")


def unique(pairs):
    obj = {}
    for key, val in pairs:
        if key in obj:
            raise ValueError(f"Duplicate key: {key}")
        obj[key] = val
    return obj


def load_json(s):
    return json.loads(s, parse_constant=reject, object_pairs_hook=unique)


def compare(expected, actual, path="$"):
    # Extra object properties are allowed. Arrays are ordered and exact.
    if isinstance(expected, dict) and isinstance(actual, dict):
        for k, v in expected.items():
            if k not in actual:
                raise ValueError(f"{path}.{k} missing")
            compare(v, actual[k], path + "." + k)
    elif isinstance(expected, list) and isinstance(actual, list):
        if len(actual) != len(expected):
            raise ValueError(f"{path}: expected {len(expected)} rows, got {len(actual)}")
        for i, (e, a) in enumerate(zip(expected, actual)):
            compare(e, a, f"{path}[{i}]")
    elif type(expected) is float and type(actual) in (float, int):
        if not math.isclose(expected, actual, rel_tol=1e-9, abs_tol=1e-9):
            raise ValueError(f"{path}: expected {expected}, got {actual}")
    elif type(expected) is not type(actual) or actual != expected:
        raise ValueError(f"{path}: expected {expected!r}, got {actual!r}")


def check(binary, c, expected):
    p = subprocess.run([str(binary)] + c["args"], cwd=ROOT, capture_output=True,
                       encoding="utf-8", timeout=20, check=False)
    if p.returncode != c["exit"]:
        raise ValueError(f"exit {p.returncode}, expected {c['exit']}. {p.stderr[:160]}")
    result, other = (p.stderr, p.stdout) if c["exit"] == 2 else (p.stdout, p.stderr)
    if other.strip():
        raise ValueError(f"unexpected content on second stream: {other[:160]}")
    doc = load_json(result)
    compare(expected, doc)
    if c["exit"] == 2 and (not isinstance(doc.get("message"), str) or not doc["message"].strip()):
        raise ValueError("expected a non-empty message for a diagnostic")


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    run = cli.add_mutually_exclusive_group(required=True)
    run.add_argument("--data-only", action="store_true", help="Only verify fixture packaging, no CLI execution")
    run.add_argument("--binary", type=Path, help="Local native executable to test")
    ns = cli.parse_args()
    exe = ns.binary.resolve(strict=True) if ns.binary else None
    cases = load_json((ROOT / "cases.json").read_text(encoding="utf-8"))
    if len(cases) != 10 or len({c["id"] for c in cases}) != 10:
        raise ValueError("expected ten different case IDs")
    failed = 0
    for c in cases:
        try:
            args = c["args"]
            for f in ["cameras.txt", "images.txt", "points3D.txt"]:
                (ROOT / args[1] / f).read_text(encoding="utf-8")
            if "--manifest" in args:
                (ROOT / args[args.index("--manifest")+1]).read_text(encoding="utf-8")
            expected = load_json((ROOT / c["expected"]).read_text(encoding="utf-8"))
            if expected["status"] != {0:"no_hit",1:"review",2:"error",3:"partial"}[c["exit"]]:
                raise ValueError("status and exit code disagree")
            if exe:
                check(exe, c, expected)
            print("PASS" if exe else "DATA OK", c["id"])
        except (ValueError, KeyError, OSError, subprocess.TimeoutExpired) as e:
            print("FAIL", c["id"], e, file=sys.stderr)
            failed += 1
    print(f"{'CLI' if exe else 'DATA ONLY (no CLI run)'}: {len(cases)-failed}/{len(cases)}")
    return int(failed != 0)


if __name__ == "__main__":
    sys.exit(main())
