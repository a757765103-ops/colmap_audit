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
