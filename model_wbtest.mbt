///|
test "image paths, blank observation records and original feature indices" {
  let header = "11 1 0 0 0 -0.1 0 0 4 ./左侧\\sample  11.jpg"
  let images = parse_images(
    header +
    "\r\n# coordinates\r\n0 0 -1\t2 3 101 4 5 305\r\n7 1 0 0 0 0 0 1 4 x\n\n",
  )
  let img = images.get(11).unwrap()
  assert_eq(img.name, "左侧/sample  11.jpg")
  assert_eq(img.features, [UNMATCHED, 101, 305])
  assert_eq(img.observation_line, 3)
  assert_true(images.get(7).unwrap().features.is_empty())
}

///|
test "line endings, columns, paths and duplicate image identities" {
  let h = "11 1 0 0 0 -0.1 0 0 4 photo"
  for
    (s, code, line) in [
      (h, "MISSING_OBSERVATION_LINE", 1),
      (h + "\n", "MISSING_OBSERVATION_LINE", 1),
      (h + "\r\n# comment\n", "MISSING_OBSERVATION_LINE", 1),
      (h + "\n1 2\n", "BAD_ROW", 2),
      (h + "\n1 2 -2\n", "BAD_NUMBER", 2),
      (h + "\n\n" + h + "\n\n", "DUPLICATE_ID", 3),
      (h + "\n\n1 1 0 0 0 0 0 1 4 ./photo\n\n", "DUPLICATE_NAME", 3),
      ("1 1 0 0 0 0 0 1 4 ../x\n\n", "BAD_NAME", 1),
    ] {
    let failure = try {
      ignore(parse_images(s))
      None
    } catch {
      Invalid(d) => Some((d.code, d.line))
    }
    assert_eq(failure, Some((code, Some(line))))
  }
}

///|
test "point IDs remain distinct above 2^53; zero and unset errors differ" {
  let points = parse_points(
    "9007199254740992 0 0 1 0 2 255 0 3 2 11 0\n9007199254740993 0 1 2 0 2 255 -1",
  )
  let p = points.get(9007199254740992UL).unwrap()
  assert_eq(p.error_px, Some(0.0))
  assert_eq(p.track.length(), 2)
  assert_eq(points.get(9007199254740993UL).unwrap().error_px, None)
  assert_eq(parse_points("# no points\n").length(), 0)
}

///|
test "invalid points never turn into empty tracks" {
  let point = "8 0 0 1 1 2 3 0"
  for
    (s, code) in [
      (point + "\n" + point, "DUPLICATE_ID"),
      (point + " 3", "BAD_ROW"),
      (point + " 3 -1", "BAD_NUMBER"),
      ("8 0 0 0 1 2 256 0", "BAD_NUMBER"),
      ("8 0 0 0 1 2 3 -2", "BAD_NUMBER"),
      ("18446744073709551615 0 0 0 1 2 3 0", "BAD_NUMBER"),
      ("18446744073709551616 0 0 0 1 2 3 0", "BAD_NUMBER"),
    ] {
    let failure = try {
      ignore(parse_points(s))
      None
    } catch {
      Invalid(d) => Some(d.code)
    }
    assert_eq(failure, Some(code))
  }
}
