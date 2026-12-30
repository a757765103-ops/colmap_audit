///|
priv struct Model {
  cameras : @set.Set[UInt32]
  images : Map[UInt32, Image]
  points : Map[UInt64, Point]
}

///|
fn read_model(text : ModelText) -> Model raise InvalidInput {
  let cameras = parse_cameras(text.cameras)
  let images = parse_images(text.images)
  let points = parse_points(text.points3d)
  { cameras, images, points, }
}

///|
fn image_problem(line : Int32, code : String, message : String) -> InvalidInput {
  Invalid({ code, file: Some("images.txt"), line: Some(line), message, })
}

///|
fn Point::problem(
  self : Point,
  code : String,
  message : String,
) -> InvalidInput {
  Invalid({ code, file: Some("points3D.txt"), line: Some(self.line), message, })
}

///|
/// Prove a one-to-one correspondence between track entries and linked image
/// features. Counts alone cannot catch an in-bounds but shifted feature index.
fn Model::validate(
  self : Model,
  strict_tracks~ : Bool = false,
) -> Unit raise InvalidInput {
  for image in self.images.values() {
    guard self.cameras.contains(image.camera) else {
      raise image_problem(
        image.header_line,
        "UNKNOWN_CAMERA",
        "Image \{image.id} refers to missing camera \{image.camera}.",
      )
    }
  }
  let claimed : @set.Set[(UInt32, UInt32)] = @set.Set([])
  // South Building has multiple *distinct* features of the same point in
  // one image. Track identity is the pair unless a stricter policy is wanted.
  let last_point : Map[UInt32, UInt64] = Map([])
  for point in self.points.values() {
    for entry in point.track {
      let id = entry.image
      let k = entry.index
      guard self.images.get(id) is Some(image) else {
        raise point.problem(
          "UNKNOWN_IMAGE",
          "Point \{point.id} refers to missing image \{id}.",
        )
      }
      guard k < image.features.length().reinterpret_as_uint() else {
        raise point.problem(
          "INDEX_RANGE",
          "Point \{point.id} references image \{id} at index \{k}; feature count is \{image.features.length()}.",
        )
      }
      guard claimed.insert_and_check((id, k)) else {
        raise point.problem(
          "DUPLICATE_TRACK",
          "Image \{id} at index \{k} is already claimed (point \{point.id}).",
        )
      }
      let actual = image.features[k.reinterpret_as_int()]
      guard actual == point.id else {
        let found = if actual == UNMATCHED { "-1" } else { actual.to_string() }
        raise point.problem(
          "TRACK_MISMATCH",
          "Point \{point.id} references image \{id} at index \{k}, which contains \{found}.",
        )
      }
      if strict_tracks {
        guard last_point.get(id) != Some(point.id) else {
          raise point.problem(
            "DUPLICATE_TRACK",
            "Strict mode: point \{point.id} has multiple features in image \{id} (index \{k}).",
          )
        }
        last_point[id] = point.id
      }
    }
  }
  // Every forward entry was unique. Consume it exactly once on the reverse walk.
  for image in self.images.values() {
    for index, id in image.features {
      if id == UNMATCHED {
        continue
      }
      guard self.points.contains(id) else {
        raise image_problem(
          image.observation_line,
          "UNKNOWN_POINT",
          "Image \{image.id} at index \{index} refers to missing point \{id}.",
        )
      }
      guard claimed.remove_and_check((image.id, index.reinterpret_as_uint())) else {
        raise image_problem(
          image.observation_line,
          "MISSING_TRACK",
          "Point \{id} has no track entry for image \{image.id} at index \{index}.",
        )
      }
    }
  }
  guard claimed.is_empty() else {
    raise Invalid({
      code: "TRACK_MISMATCH",
      file: None,
      line: None,
      message: "Unmatched track entries.",
    })
  }
}
