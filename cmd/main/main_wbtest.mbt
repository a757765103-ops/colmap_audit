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
