///|
fn example_model() -> @colmap_audit.ModelText {
  {
    cameras: "10 PINHOLE 640 480 500 500 320 240",
    images: "11 1 0 0 0 0 0 0 10 a.jpg\n0 0 -1 10 20 101\n7 1 0 0 0 0 0 0 10 e.jpg\n10 20 101",
    points3d: "101 0 0 5 0 0 0 0.25 7 0 11 1",
  }
}

///|
test "single public entry point validates before computing facts" {
  let text = example_model()
  let result = @colmap_audit.analyze(text, manifest="a.jpg\ne.jpg")
  let report = result.unwrap()
  assert_eq(result, @colmap_audit.analyze(text, manifest="a.jpg\ne.jpg"))
  assert_eq(report.status, NoHit)
  assert_eq(report.counts.observations, 2)
  assert_eq(report.mean_track_length, Some(2.0))
  assert_eq(report.images.map(i => (i.id, i.name, i.observations)), [
    (7U, "e.jpg", 1),
    (11U, "a.jpg", 1),
  ])
  assert_eq(report.error_px.mean, Some(0.25))
  let broken = @colmap_audit.analyze({
    ..text,
    points3d: "101 0 0 1 1 2 3 0 11 0",
  })
  guard broken is Err(d) else { fail("mismatched track was accepted") }
  assert_eq((d.code, d.line), ("TRACK_MISMATCH", Some(1)))
}

///|
test "threshold equality and higher thresholds retain the same evidence" {
  let text = example_model()
  let manifest = "a.jpg\nb\nc\nd\ne.jpg"
  let base = @colmap_audit.analyze(text, manifest~).unwrap()
  let strict = @colmap_audit.analyze(text, manifest~, min_gap=2).unwrap()
  let relaxed = @colmap_audit.analyze(text, manifest~, min_gap=4).unwrap()
  assert_eq(base.findings, ["LONG_GAP"])
  assert_eq(strict.findings, base.findings)
  assert_eq(base.status, Review)
  assert_eq(relaxed.status, NoHit)
  assert_eq(relaxed.registration, base.registration)
  assert_eq(relaxed.registration.unwrap().missing_runs[0].length, 3)
  assert_true(@colmap_audit.analyze(text, min_gap=0) is Err(_))
}

///|
test "absent, empty, duplicate and incomplete manifests stay distinct" {
  let m = example_model()
  let partial = @colmap_audit.analyze(m).unwrap()
  assert_eq(partial.status, Partial)
  assert_eq(partial.registration, None)
  assert_eq(partial.findings, ["NO_MANIFEST"])
  guard @colmap_audit.analyze(m, manifest="") is Err(empty) else {
    fail("empty list")
  }
  assert_eq(empty.code, "EMPTY_MANIFEST")
  guard @colmap_audit.analyze(
      m,
      manifest="a\n./a",
      manifest_name="local\\dupe.txt",
    )
    is Err(dup) else {
    fail("duplicate")
  }
  assert_eq(
    (dup.code, dup.file, dup.line),
    ("DUPLICATE_NAME", Some("dupe.txt"), Some(2)),
  )
  let extra = @colmap_audit.analyze(m, manifest="a.jpg").unwrap()
  assert_eq(extra.registration.unwrap().rate, 1.0)
  assert_eq(extra.findings, ["OUTSIDE_MANIFEST"])
}

///|
test "empty model has neither a mean nor a made-up registration rate" {
  let result = @colmap_audit.analyze({ cameras: "", images: "", points3d: "", }).unwrap()
  assert_eq(result.status, Partial)
  assert_eq(result.findings, ["NO_MANIFEST", "NO_IMAGES", "NO_POINTS"])
  assert_eq(result.mean_track_length, None)
  assert_eq(result.error_px.mean, None)
  assert_eq(result.error_px.p95, None)
}

///|
test "point mean and nearest rank p95 exclude unset errors and include zero" {
  let points = []
  for i in 0..<20 {
    points.push("\{i} 0 0 1 1 2 3 \{i}")
  }
  points.push("20 0 0 1 1 2 3 -1")
  let m : @colmap_audit.ModelText = {
    cameras: "",
    images: "",
    points3d: points.join("\n"),
  }
  let r = @colmap_audit.analyze(m, manifest="a\nb\nc").unwrap()
  assert_eq(r.error_px.count, 20)
  assert_eq(r.error_px.unset_count, 1)
  assert_eq(r.error_px.mean, Some(9.5))
  assert_eq(r.error_px.p95, Some(18.0))
  assert_eq(r.findings, ["NO_IMAGES", "UNESTIMATED_ERROR", "LONG_GAP"])
}

///|
test "distinct features in one image can share a 3D point, but cannot be claimed twice" {
  let m : @colmap_audit.ModelText = {
    cameras: "1 SIMPLE_PINHOLE 20 20 10 10 10",
    images: "9 1 0 0 0 0 0 0 1 first.jpg\n0 0 4 1 1 4\n10 1 0 0 0 0 0 0 1 last.jpg\n0 0 4",
    points3d: "4 0 0 1 0 0 0 0.2 9 0 10 0 9 1",
  }
  let r = @colmap_audit.analyze(m).unwrap()
  assert_eq(r.counts.observations, 3)
  assert_eq(r.mean_track_length, Some(3.0))
  guard @colmap_audit.analyze(m, strict_tracks=true) is Err(strict) else {
    fail("strict policy not applied")
  }
  assert_eq(strict.code, "DUPLICATE_TRACK")
  let duplicate = { ..m, points3d: m.points3d + " 9 0", }
  guard @colmap_audit.analyze(duplicate) is Err(d) else {
    fail("duplicate pair")
  }
  assert_eq(d.code, "DUPLICATE_TRACK")
}

///|
test "unestimated points still contribute to track lengths but not pixel statistics" {
  let m = example_model()
  let report = @colmap_audit.analyze(
    { ..m, points3d: "101 0 0 5 0 0 0 -1 11 1 7 0", },
    manifest="a.jpg\ne.jpg",
  ).unwrap()
  assert_eq(report.status, Review)
  assert_eq(report.findings, ["UNESTIMATED_ERROR"])
  assert_eq(report.mean_track_length, Some(2.0))
  let e = report.error_px
  assert_eq(e.count + e.unset_count, report.counts.points3d)
  assert_eq((e.count, e.unset_count, e.mean, e.p95), (0, 1, None, None))
}
