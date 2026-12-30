///|
/// Keep only the IDs required for cross-references. The parameter count varies
/// with the camera model, so validate individual values without assuming a lens.
fn parse_cameras(text : String) -> @set.Set[UInt32] raise InvalidInput {
  let ids = @set.Set([])
  let input = lines("cameras.txt", text)
  while input.next() is Some(row) {
    let id = row.id("CAMERA_ID")
    guard ids.insert_and_check(id) else {
      raise row.error("DUPLICATE_ID", "Repeated camera \{id}.")
    }
    ignore(row.word("MODEL"))
    let width = row.uint("WIDTH")
    let height = row.uint("HEIGHT")
    guard width > 0 && height > 0 else {
      raise row.error("BAD_NUMBER", "Camera dimensions must be positive.")
    }
    ignore(row.number("PARAMS"))
    while !row.rest.is_empty() {
      ignore(row.number("PARAMS"))
    }
  }
  ids
}
