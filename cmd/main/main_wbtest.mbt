///|
test "help works with either spelling" {
  assert_eq(parse_args(["--help"]), Ok(Help))
  assert_eq(parse_args(["-h"]), Ok(Help))
}

///|
test "missing, unsupported and extra arguments cannot report success" {
  assert_true(parse_args([]) is Err(_))
  assert_true(parse_args(["--unknown"]) is Err(_))
  assert_true(parse_args(["--help", "unexpected"]) is Err(_))
}

///|
test "gaps requires a capture list followed by a registered list" {
  assert_eq(
    parse_args(["gaps", "capture list.txt", "seen.txt"]),
    Ok(Gaps("capture list.txt", "seen.txt")),
  )
  assert_true(parse_args(["gaps", "only.txt"]) is Err(_))
  assert_true(parse_args(["gaps", "a", "b", "c"]) is Err(_))
  assert_true(parse_args(["gaps", "a", "--json"]) is Err(_))
}

///|
test "analysis accepts unordered flags, positive thresholds and optional manifest" {
  assert_eq(
    parse_args(["analyze", "model"]),
    Ok(
      Analyze({
        directory: "model",
        manifest: None,
        min_gap: 3,
        format: Text,
        output: None,
        images: None,
        database: None,
        others: [],
        strict_tracks: false,
      }),
    ),
  )
  assert_eq(
    parse_args([
      "analyze", "a b", "--format", "json", "--strict-tracks", "--min-gap", "4",
      "--manifest", "c.txt",
    ]),
    Ok(
      Analyze({
        directory: "a b",
        manifest: Some("c.txt"),
        min_gap: 4,
        strict_tracks: true,
        format: Json,
        output: None,
        images: None,
        database: None,
        others: [],
      }),
    ),
  )
  assert_eq(parse_args(["analyze", "--help"]), Ok(Help))
}

///|
test "analysis rejects invalid and duplicate values, respecting an error format" {
  for
    args in [
      ["analyze"],
      ["analyze", "--format", "json"],
      ["analyze", "model", "--manifest"],
      ["analyze", "m", "--min-gap", "-1"],
      ["analyze", "m", "--min-gap", "0"],
      ["analyze", "m", "--strict-tracks", "--strict-tracks"],
      ["analyze", "m", "--min-gap", "2147483648"],
      ["analyze", "m", "--min-gap", "3.5"],
      ["analyze", "m", "--format", "xml"],
      ["analyze", "m", "--output"],
      ["analyze", "m", "--output", "a", "--output", "b"],
      ["analyze", "m", "--extra", "x"],
      ["analyze", "m", "--manifest", "a", "--manifest", "b"],
      ["analyze", "m", "--min-gap", "1", "--min-gap", "2"],
      ["analyze", "m", "--format", "text", "--format", "json"],
    ] {
    assert_true(parse_args(args) is Err(_))
  }
  assert_true(wants_json(["analyze", "m", "--manifest", "--format", "json"]))
  assert_false(wants_json(["analyze", "m", "--format", "text"]))
}

///|
test "HTML output can be directed to a path containing spaces" {
  guard parse_args([
      "analyze", "model", "--output", "my report.html", "--format", "html",
    ])
    is Ok(Analyze(opts)) else {
    fail("rejected HTML report")
  }
  assert_eq(opts.format, Html)
  assert_eq(opts.output, Some("my report.html"))
  assert_false(wants_json(["analyze", "model", "--format", "html"]))
}

///|
test "photo options require a local HTML file and a clear model scope" {
  let flags = [
    "analyze", "main", "--format", "html", "--output", "out.html", "--images", "my photos",
  ]
  for
    args in [
      ["analyze", "m", "--images", "dir"],
      ["analyze", "m", "--format", "html", "--database", "db"],
      ["analyze", "m", "--format", "json", "--output", "out", "--images", "dir"],
      ["analyze", "m", "--format", "html", "--images", "dir"],
      flags + ["--images", "again"],
      flags + ["--database", "a", "--database", "b"],
      flags + ["--also-model", "other"],
      flags + ["--manifest", "file", "--also-model", "main"],
      flags +
      ["--manifest", "file", "--also-model", "other", "--also-model", "other"],
    ] {
    assert_true(parse_args(args[:]) is Err(_))
  }
  let args = flags +
    [
      "--manifest", "m", "--also-model", "a", "--database", "db", "--also-model",
      "b",
    ]
  guard parse_args(args[:]) is Ok(Analyze(opts)) else {
    fail("valid photo arguments")
  }
  assert_eq(opts.others, ["a", "b"])
  assert_eq(opts.database, Some("db"))
}
