///|
test "camera parameters may vary in count; physical line numbers include comments" {
  let ids = parse_cameras(
    "\u{FEFF}# header\r\n  \r\n7\tPINHOLE 640 480 5e2 500 320 240\n0 SIMPLE_RADIAL 10 15 5 5 7 -0.001",
  )
  assert_eq(ids.length(), 2)
  assert_true(ids.contains(0))
  assert_true(ids.contains(7))
}

///|
test "reject malformed camera records on the correct source line" {
  for
    (line, code) in [
      ("1 PINHOLE 1 1 50", "DUPLICATE_ID"),
      ("2 CAMERA 0 1 5", "BAD_NUMBER"),
      ("2 CAMERA 1 1 NaN", "BAD_NUMBER"),
      ("2 CAMERA 1 1 1e999", "BAD_NUMBER"),
      ("2 CAMERA 1 1", "BAD_ROW"),
      ("4294967295 CAMERA 1 1 5", "BAD_NUMBER"),
      ("4294967296 CAMERA 1 1 5", "BAD_NUMBER"),
    ] {
    let failure = try {
      ignore(parse_cameras("1 MODEL 1 1 1\n\n # comment\n" + line))
      None
    } catch {
      Invalid(d) => Some((d.file, d.line, d.code))
    }
    assert_eq(failure, Some((Some("cameras.txt"), Some(4), code)))
  }
}
