#!/usr/bin/env python3
"""Optional cross-check against PyCOLMAP 4.2.1. Does not run MoonBit."""
import math
from pathlib import Path
import json
import pycolmap

ROOT = Path(__file__).resolve().parents[1]


def require(test, message):
    if not test:
        raise ValueError(message)


def check(name, doc, case):
    rec = pycolmap.Reconstruction()
    rec.read_text(str(ROOT / name))
    require(rec.is_valid(), "PyCOLMAP rejected model")
    ids = sorted(rec.reg_image_ids())
    expected_counts = dict(cameras=rec.num_cameras(), registered=len(ids),
                           points3d=rec.num_points3D(), observations=rec.compute_num_observations())
    require(doc["counts"] == expected_counts, "counts")
    rows = [dict(id=str(i), name=rec.image(i).name, observations=rec.image(i).num_points3D)
            for i in ids]
    require(rows == doc["images"], "observations per image")
    if expected_counts["points3d"]:
        require(math.isclose(rec.compute_mean_track_length(), doc["mean_track_length"]), "track length")
    else:
        require(doc["mean_track_length"] is None, "empty track set")
    errors = sorted(p.error for p in rec.points3D.values() if p.error >= 0)
    er = doc["error_px"]
    require(er["count"] == len(errors) and er["unset_count"] == rec.num_points3D()-len(errors), "errors")
    if errors:
        require(math.isclose(rec.compute_mean_reprojection_error(), er["mean"]), "error mean")
        require(errors[math.ceil(len(errors)*.95)-1] == er["p95"], "p95")
    else:
        require(er["mean"] is None and er["p95"] is None, "empty error set")
    if Path(name).name in ("gap","scattered"):
        rec.update_point_3d_errors()
        require(all(math.isclose(rec.point3D(i).error, e) for i,e in [(101,.25),(305,.5),(987,1.5)]),
                "projection check")
    args = case["args"]
    if "--manifest" in args:
        order = (ROOT/args[args.index("--manifest")+1]).read_text(encoding="utf-8").splitlines()
        seen = {row["name"] for row in rows}
        r = doc["registration"]
        require(r["listed"] == len(order) and r["extra"] == sorted(seen-set(order)), "extra or listed")
        n = len(seen.intersection(order))
        require(r["matched"] == n and r["rate"] == n / len(order), "intersection")
        gaps = [i for i,key in enumerate(order,1) if key not in seen]
        got = [i for g in r["missing_runs"] for i in range(g["first"],g["last"]+1)]
        require(gaps == got, "missing entries")
        prev = -1
        for g in r["missing_runs"]:
            first,last = g["first"],g["last"]
            require(prev+1 < first and g["length"] == last-first+1, "gap boundaries")
            require(order[first-1] == g["start_name"] and order[last-1] == g["end_name"], "gap filenames")
            prev = last
        k = int(args[args.index("--min-gap")+1]) if "--min-gap" in args else 3
        require(doc["rules"]["min_gap"] == k, "threshold")
        require(any(g["length"] >= k for g in r["missing_runs"]) == ("LONG_GAP" in doc["findings"]), "gap rule")
    else:
        require(doc["registration"] is None, "unknown denominator")


def main():
    print("PyCOLMAP", pycolmap.__version__)
    cases = json.loads((ROOT/"cases.json").read_text(encoding="utf-8"))
    for case in cases:
        doc = json.loads((ROOT/case["expected"]).read_text(encoding="utf-8"))
        if case["exit"] != 2:
            check(case["args"][1], doc, case)
            print("REFERENCE OK",case["id"])
        elif case["id"] == "T08_wrong_index":
            rows = (ROOT/case["args"][1]/"images.txt").read_text().splitlines()
            bad = (ROOT/case["args"][1]/"points3D.txt").read_text().splitlines()[1].split()
            require(bad[0]=="101" and bad[10:12]==["11","0"] and rows[4].startswith("11 ") and
                    rows[5].split()[2]=="-1", "intentional mismatch missing")
            print("FAULT INJECTION OK",case["id"])
        elif case["id"] == "T09_duplicate":
            data = (ROOT/case["args"][3]).read_text().splitlines()
            require(data[0] == data[1], "missing duplicate")
            print("FAULT INJECTION OK",case["id"])


if __name__ == "__main__":
    main()
