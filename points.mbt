///|
/// COLMAP reserves the all-ones value. Only a literal -1 in an image
/// observation may use it. Never round-trip a point ID through Double.
const UNMATCHED : UInt64 = 18446744073709551615UL

///|
fn Row::point_id(
  self : Row,
  allow_unmatched~ : Bool = false,
) -> UInt64 raise InvalidInput {
  let token = self.word("POINT3D_ID")
  if allow_unmatched && token == "-1" {
    return UNMATCHED
  }
  guard token.iter().all(c => c.is_ascii_digit()) else {
    raise self.error("BAD_NUMBER", "Expected an unsigned point ID.")
  }
  let id = @string.parse_uint64(token, radix=10) catch {
    _ => raise self.error("BAD_NUMBER", "Point ID exceeds the 64-bit range.")
  }
  guard id != UNMATCHED else {
    raise self.error("BAD_NUMBER", "Reserved point ID.")
  }
  id
}

///|
priv struct TrackEntry {
  image : UInt32
  index : UInt32
}

///|
priv struct Point {
  id : UInt64
  error_px : Double?
  track : Array[TrackEntry]
  line : Int32
}

///|
fn parse_points(text : String) -> Map[UInt64, Point] raise InvalidInput {
  let input = lines("points3D.txt", text)
  let points = Map([])
  while input.next() is Some(row) {
    let id = row.point_id()
    guard !points.contains(id) else {
      raise row.error("DUPLICATE_ID", "Repeated point \{id}.")
    }
    for field in ["X", "Y", "Z"] {
      ignore(row.number(field))
    }
    for field in ["R", "G", "B"] {
      guard row.uint(field) <= 255 else {
        raise row.error("BAD_NUMBER", "Colour \{field} must be in 0..255.")
      }
    }
    let error = row.number("ERROR")
    guard error >= 0.0 || error == -1.0 else {
      raise row.error("BAD_NUMBER", "Point error must be non-negative or -1.")
    }
    let track = []
    while !row.rest.is_empty() {
      let image = row.id("IMAGE_ID")
      let index = row.id("POINT2D_IDX")
      track.push(TrackEntry::{ image, index, })
    }
    points[id] = {
      id,
      error_px: if error == -1.0 {
        None
      } else {
        Some(error)
      },
      track,
      line: row.number,
    }
  }
  points
}
