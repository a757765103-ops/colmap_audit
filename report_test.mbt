///|
test "JSON schema preserves unavailable measurements; text never prints a false zero" {
  let report = @colmap_audit.analyze({ cameras: "", images: "", points3d: "", }).unwrap()
  assert_eq(report.status.exit_code(), 3)
  let body = report.render_json()
  assert_true(body.contains("\"registration\":null"))
  assert_true(body.contains("\"mean_track_length\":null"))
  assert_true(body.contains("\"p95\":null"))
  assert_true(body.contains("\"schema_version\":\"1.0\""))
  let text = report.render_text()
  assert_true(text.contains("Mean track length: n/a"))
  assert_true(text.contains("NO_MANIFEST"))
  assert_false(text.contains("Matched"))
}

///|
test "report JSON is stable across row reorderings and escapes names" {
  let cam = "3 PINHOLE 1 1 1 1 1 1"
  let a = "11 1 0 0 0 0 0 0 3 左/\"x\".jpg\n\n"
  let b = "2 1 0 0 0 0 0 0 3 right.jpg\n\n"
  let m : @colmap_audit.ModelText = {
    cameras: cam,
    images: a + b,
    points3d: "",
  }
  let one = @colmap_audit.analyze(m).unwrap()
  let two = @colmap_audit.analyze({ ..m, images: b + a, }).unwrap()
  let body = one.render_json()
  assert_eq(body, two.render_json())
  assert_true(body.contains("\"id\":\"11\""))
  assert_true(body.contains("\\\"x\\\""))
  assert_eq(one.images[0].id, 2)
}

///|
test "error renderers keep file and line and do not emit a partial report" {
  guard @colmap_audit.analyze({
      cameras: "# heading\nwrong",
      images: "",
      points3d: "",
    })
    is Err(e) else {
    fail("expected a diagnostic")
  }
  assert_true(e.render_text().has_prefix("cameras.txt:2: BAD_NUMBER"))
  assert_true(e.render_json().contains("\"status\":\"error\""))
  assert_false(e.render_json().contains("\"counts\""))
}

///|
test "non-empty optional measurements are scalar JSON fields" {
  let r = @colmap_audit.analyze(example_model(), manifest="a.jpg\ne.jpg").unwrap()
  let body = r.render_json()
  assert_true(body.contains("\"mean\":0.25"))
  assert_true(body.contains("\"registration\":{"))
  assert_true(body.contains("\"mean_track_length\":2"))
  guard @colmap_audit.analyze(example_model(), manifest="a\na") is Err(d) else {
    fail("expected duplicate")
  }
  assert_true(d.render_json().contains("\"line\":2"))
  assert_true(d.render_json().contains("\"file\":\"manifest.txt\""))
}

///|
test "text rounds typical readings only, leaving JSON at full precision" {
  let m = example_model()
  let report = @colmap_audit.analyze({
    ..m,
    points3d: "101 0 0 5 0 0 0 0.123456 7 0 11 1",
  }).unwrap()
  assert_true(report.render_text().contains("mean 0.123 px"))
  assert_true(report.render_json().contains("\"mean\":0.123456"))
  let tiny = @colmap_audit.analyze({
    ..m,
    points3d: "101 0 0 5 0 0 0 0.0001 7 0 11 1",
  }).unwrap()
  assert_true(tiny.render_text().contains("mean 0.0001 px"))
}

///|
test "mixed findings retain both short and long runs and list outside images" {
  let model = example_model()
  let report = @colmap_audit.analyze(
    { ..model, points3d: "101 0 0 5 0 0 0 -1 7 0 11 1", },
    manifest="before.jpg\na.jpg\nb.jpg\nc.jpg\nd.jpg",
  ).unwrap()
  assert_eq(report.findings, [
    "UNESTIMATED_ERROR", "OUTSIDE_MANIFEST", "LONG_GAP",
  ])
  assert_eq(report.status.exit_code(), 1)
  assert_true(report.render_json().contains("\"status\":\"review\""))
  let text = report.render_text()
  assert_true(text.contains("Matched 1/5 (20.0%)"))
  assert_true(text.contains("Missing 1: before.jpg"))
  assert_true(text.contains("Missing 3-5: b.jpg .. d.jpg"))
  assert_true(text.contains("Outside manifest: e.jpg"))
  assert_true(text.contains("Point error: mean n/a, P95 n/a, unset 1"))
  let ok = @colmap_audit.analyze(model, manifest="e.jpg\na.jpg").unwrap()
  assert_eq(ok.status.exit_code(), 0)
}

///|
test "a file-level error differs from a bad manifest path on a physical line" {
  let model = example_model()
  guard @colmap_audit.analyze(model, manifest="", manifest_name="src/list.txt")
    is Err(empty) else {
    fail("accepted empty list")
  }
  assert_true(empty.render_text().has_prefix("list.txt: EMPTY_MANIFEST"))
  guard @colmap_audit.analyze(model, manifest="a.jpg\n\n../e.jpg") is Err(bad) else {
    fail("accepted parent path")
  }
  assert_true(bad.render_text().has_prefix("manifest.txt:3: BAD_NAME"))
}

///|
test "a swapped association reports exact point IDs even above 2^53" {
  let model : @colmap_audit.ModelText = {
    cameras: "1 PINHOLE 32 32 5 5 16 16",
    images: "7 1 0 0 0 0 0 0 1 a.jpg\n0 0 9007199254740992 1 1 9007199254740993",
    points3d: "9007199254740992 0 0 1 0 0 0 0.5 7 1\n9007199254740993 1 0 1 0 0 0 0.5 7 0",
  }
  guard @colmap_audit.analyze(model) is Err(d) else { fail("swapped points") }
  assert_eq(d.code, "TRACK_MISMATCH")
  assert_true(d.message.contains("9007199254740992"))
  assert_true(d.message.contains("9007199254740993"))
}
