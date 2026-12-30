///|
test "cross-reference errors point at the side of the broken link" {
  let header = "# image\n11 1 0 0 0 0 0 0 4 walk.jpg\n"
  let point = "101 0 0 1 10 0 0 0.1"
  let features = "0 0 -1 1 1 101"
  for
    (obs, points, code, file, line) in [
      (features, point + " 11 0", "TRACK_MISMATCH", "points3D.txt", 2),
      (features, point + " 11 2", "INDEX_RANGE", "points3D.txt", 2),
      (features, point + " 11 4294967294", "INDEX_RANGE", "points3D.txt", 2),
      (features, point + " 9 0", "UNKNOWN_IMAGE", "points3D.txt", 2),
      (features, point + " 11 1 11 1", "DUPLICATE_TRACK", "points3D.txt", 2),
      (
        "1 1 101 2 2 101",
        point + " 11 0 11 1",
        "DUPLICATE_TRACK",
        "points3D.txt",
        2,
      ),
      (features, point, "MISSING_TRACK", "images.txt", 3),
      (features, "", "UNKNOWN_POINT", "images.txt", 3),
    ] {
    let problem = try {
      let model = read_model({
        cameras: "4 PINHOLE 100 100 10 10 50 50",
        images: header + obs,
        points3d: "# point\n" + points,
      })
      model.validate(strict_tracks=true)
      None
    } catch {
      Invalid(d) => Some((d.code, d.file, d.line))
    }
    assert_eq(problem, Some((code, Some(file), Some(line))))
  }
}

///|
test "a missing camera is diagnosed at the image header" {
  let problem = try {
    read_model({
      cameras: "",
      images: "# image\n11 1 0 0 0 0 0 0 4 walk.jpg\n\n",
      points3d: "",
    }).validate()
    None
  } catch {
    Invalid(d) => Some((d.code, d.line))
  }
  assert_eq(problem, Some(("UNKNOWN_CAMERA", Some(2))))
}
