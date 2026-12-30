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
