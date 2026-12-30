///|
priv struct Image {
  id : UInt32
  camera : UInt32
  name : String
  header_line : Int32
  observation_line : Int32
  features : Array[UInt64]
}

///|
fn parse_images(text : String) -> Map[UInt32, Image] raise InvalidInput {
  let input = lines("images.txt", text)
  let images = Map([])
  let names = @set.Set([])
  while input.next() is Some(row) {
    let id = row.id("IMAGE_ID")
    guard !images.contains(id) else {
      raise row.error("DUPLICATE_ID", "Repeated image \{id}.")
    }
    for field in ["QW", "QX", "QY", "QZ", "TX", "TY", "TZ"] {
      ignore(row.number(field))
    }
    let camera = row.id("CAMERA_ID")
    // Only the first nine fields are tokens. Spaces in the remaining path
    // belong to the name, including repeated spaces.
    guard normalize_name(row.rest) is Some(name) else {
      raise row.error(
        "BAD_NAME",
        "Expected a relative image path for image \{id}.",
      )
    }
    guard names.insert_and_check(name) else {
      raise row.error("DUPLICATE_NAME", "Repeated image name: \{name}.")
    }
    guard input.next(allow_blank=true) is Some(obs) else {
      raise row.error(
        "MISSING_OBSERVATION_LINE",
        "Missing second line for image \{id}.",
      )
    }
    let features = []
    while !obs.rest.is_empty() {
      ignore(obs.number("X"))
      ignore(obs.number("Y"))
      // -1 has no 3D association but still occupies a zero-based position.
      features.push(obs.point_id(allow_unmatched=true))
    }
    images[id] = {
      id,
      camera,
      name,
      header_line: row.number,
      observation_line: obs.number,
      features,
    }
  }
  images
}
