#!/usr/bin/env python3
"""Time repeated native analyses of a single COLMAP TXT export. Python 3.9+."""
import argparse
import json
from pathlib import Path
import statistics
import subprocess
import sys
import time


def peak_rss_mib(proc):
    """Peak resident memory of native children, including warm-up."""
    if sys.platform == "win32":
        import ctypes as ct
        from ctypes import wintypes as wt

        class Counters(ct.Structure):
            # PROCESS_MEMORY_COUNTERS has two DWORDs followed by eight SIZE_Ts.
            _fields_ = [("size", wt.DWORD), ("faults", wt.DWORD),
                        ("peak", ct.c_size_t), ("other", ct.c_size_t * 7)]
        counters = Counters()
        counters.size = ct.sizeof(counters)
        # CPython retains its Windows process handle until Popen is released.
        handle = getattr(proc, "_handle", None)
        if handle is not None and ct.windll.psapi.GetProcessMemoryInfo(
            wt.HANDLE(int(handle)), ct.byref(counters), counters.size
        ):
            return counters.peak / 2**20
        return None
    if sys.platform.startswith("linux") or sys.platform == "darwin":
        import resource
        peak = resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss
        return peak / (2**20 if sys.platform == "darwin" else 1024)
    return None


def measure(command):
    start = time.perf_counter()
    with subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.PIPE) as proc:
        try:
            data, err = proc.communicate(timeout=300)
        except subprocess.TimeoutExpired:
            proc.kill()
            proc.communicate()
            raise
        elapsed = time.perf_counter() - start
        if proc.returncode not in (0, 1, 3) or err or not data:
            raise RuntimeError(f"CLI exited {proc.returncode}: {err[:500].decode('utf-8', 'replace')}")
        return elapsed, proc.returncode, data, peak_rss_mib(proc)


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--binary", required=True, type=Path, help="Already built release binary")
    cli.add_argument("--model-dir", required=True, type=Path, help="Directory of COLMAP TXT files")
    cli.add_argument("--manifest", type=Path)
    cli.add_argument("--format", choices=["html", "json"], default="json")
    cli.add_argument("--repeat", type=int, default=5)
    args = cli.parse_args()
    if args.repeat < 1:
        cli.error("--repeat must be positive")
    files = [args.model_dir / name for name in ("cameras.txt", "images.txt", "points3D.txt")]
    command = [args.binary.resolve(strict=True), "analyze", args.model_dir, "--format", args.format]
    if args.manifest:
        command += ["--manifest", args.manifest]
        files.append(args.manifest)
    size = sum(f.stat().st_size for f in files)

    # Warm the file cache and keep an exact reference for every subsequent run.
    _, code, reference, peak = measure(command)
    if code not in ((0, 1) if args.manifest else (3,)):
        raise RuntimeError(f"Unexpected status {code} for the given inputs")
    if args.format == "json":
        doc = json.loads(reference)
        if doc["status"] != {0: "no_hit", 1: "review", 3: "partial"}[code]:
            raise RuntimeError("Status does not match exit code")
        print("Model:", json.dumps(doc["counts"]))
    elif not reference.startswith(b"<!doctype html>") or not reference.rstrip().endswith(b"</html>"):
        raise RuntimeError("Incomplete HTML document")
    times = []
    for i in range(args.repeat):
        elapsed, result, data, memory = measure(command)
        if code != result or reference != data:
            raise RuntimeError(f"Report or exit status changed on repetition {i + 1}")
        times.append(elapsed)
        if memory is not None:
            peak = max(peak or 0, memory)
    median = statistics.median(times)
    print(f"{args.format}: exit {code}, {size} input bytes, {len(reference)} output bytes")
    print(f"{args.repeat} runs (ms):", " ".join(f"{s * 1000:.2f}" for s in times))
    print(f"Median {median * 1000:.2f} ms, min {min(times) * 1000:.2f} ms, "
          f"max {max(times) * 1000:.2f} ms, {size / 2**20 / median:.2f} MiB/s")
    if peak is not None:
        print(f"Peak RSS including warm-up: {peak:.2f} MiB")


if __name__ == "__main__":
    main()
