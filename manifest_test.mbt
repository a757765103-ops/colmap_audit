///|
test "manifest preserves capture order, case, spaces and subdirectories" {
  let input = "\u{FEFF} ./右侧\\frame 8.jpg \r\n\n左侧/frame 8.jpg\n左侧/Frame 8.jpg"
  let manifest = @colmap_audit.parse_manifest(input).unwrap()
  assert_eq(manifest.names, [
    "右侧/frame 8.jpg", "左侧/frame 8.jpg", "左侧/Frame 8.jpg",
  ])
}

///|
test "a duplicate after normalization reports the second physical line number" {
  assert_eq(
    @colmap_audit.parse_manifest("camera/path.jpg\n\n ./camera\\path.jpg\n"),
    Err(DuplicateName(3)),
  )
}

///|
test "empty input cannot define a registration rate" {
  for input in ["", " \n\t\r\n", "\u{FEFF}"] {
    assert_eq(@colmap_audit.parse_manifest(input), Err(EmptyManifest))
  }
}

///|
test "reject absolute paths and ambiguous path components" {
  for
    path in [
      "/a", "C:\\photo.jpg", "./D:relative", "\\\\server\\share", "..", "../b", "a/../b",
      "./", "a//b", "a/./b", "a/", "a\u{0}b",
    ] {
    assert_eq(@colmap_audit.parse_manifest("ok\n" + path), Err(BadName(2)))
  }
}
