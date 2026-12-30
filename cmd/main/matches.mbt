///|
/// COLMAP stores pair IDs in the upper triangle with the lower ID first.
/// See https://colmap.github.io/database.html for the binary layout.
const PAIR_STRIDE : Int64 = 2147483647L

///|
priv struct Candidate {
  id : Int64
  count : Int32
  left : Int32
  right : Int32
}

///|
priv struct Features {
  data : Bytes
  stride : Int32
  rows : Int32
  width : Int32
  height : Int32
}

///|
fn Features::get(
  self : Features,
  index : UInt32,
) -> (Double, Double) raise BadDatabase {
  guard index < self.rows.reinterpret_as_uint() else {
    raise DbError("Verified match references a missing keypoint.")
  }
  // read_features checked the full buffer length and the row stride.
  let ptr = index.reinterpret_as_int() * self.stride
  let x = Float::reinterpret_from_uint(self.data.unsafe_read_uint32_le(ptr)).to_double()
  let y = Float::reinterpret_from_uint(self.data.unsafe_read_uint32_le(ptr + 4)).to_double()
  guard x >= 0.0 &&
    x <= self.width.to_double() &&
    y >= 0.0 &&
    y <= self.height.to_double() else {
    raise DbError("Keypoint outside the database camera bounds.")
  }
  (x, y)
}

///|
fn read_features(
  db : Database,
  column : Int32,
  photo : @audit.Photo,
) -> Features raise BadDatabase {
  let rows = db.positive(column)
  let cols = db.positive(column + 1)
  let data = db.bytes(column + 2, 4) // SQLITE_BLOB
  guard cols is (2 | 4 | 6) &&
    rows.to_int64() * cols.to_int64() * 4L == data.length().to_int64() else {
    raise DbError(
      "Invalid keypoint matrix. Expected float32 rows of 2, 4 or 6 columns.",
    )
  }
  guard photo.size is Some((width, height)) else {
    raise DbError("Missing camera dimensions.")
  }
  { data, rows, stride: cols * 4, width, height, }
}

///|
/// Sample evenly through the verified rows, retaining the full count.
/// Only read the BLOBs of the best pair for each available photo.
fn read_pair(
  db : Database,
  pair : Candidate,
  photos : Array[@audit.Photo],
) -> Unit raise BadDatabase {
  db.query(
    "SELECT g.cols,g.data,a.rows,a.cols,a.data,b.rows,b.cols,b.data " +
    "FROM two_view_geometries g JOIN keypoints a ON a.image_id=g.pair_id / 2147483647 " +
    "JOIN keypoints b ON b.image_id=g.pair_id % 2147483647 WHERE g.pair_id=\{pair.id}",
  )
  guard db.next() && db.number(0) == 2L else {
    raise DbError(
      "Verified matches need two keypoint indices and both keypoint tables.",
    )
  }
  let matches = db.bytes(1, 4)
  guard matches.length().to_int64() == pair.count.to_int64() * 8L else {
    raise DbError(
      "Invalid verified match matrix. Expected pairs of uint32 indices.",
    )
  }
  let a = read_features(db, 2, photos[pair.left])
  let b = read_features(db, 5, photos[pair.right])
  let limit = if pair.count > 16 { 16 } else { pair.count }
  let lines = []
  for i in 0..<limit {
    let offset = i * pair.count / limit * 8
    let (x, y) = a.get(matches.unsafe_read_uint32_le(offset))
    let (u, v) = b.get(matches.unsafe_read_uint32_le(offset + 4))
    lines.push((x, y, u, v))
  }
  if photos[pair.left].best is None {
    photos[pair.left] = {
      ..photos[pair.left],
      best: Some({ other: pair.right, count: pair.count, lines, }),
    }
  }
  if photos[pair.right].best is None {
    let reversed = lines.map(p => (p.2, p.3, p.0, p.1))
    photos[pair.right] = {
      ..photos[pair.right],
      best: Some({ other: pair.left, count: pair.count, lines: reversed, }),
    }
  }
}

///|
/// Resolve database IDs by name. Image IDs can differ between reconstructions.
/// A read transaction keeps the index, keypoints and matches in one snapshot.
fn load_matches(
  path : String,
  photos : Array[@audit.Photo],
) -> Unit raise BadDatabase {
  let db = db_open(@utf8.encode(path + "\u{0}"))
  guard db.ready() else {
    raise DbError(
      "Cannot open database read-only. Check the file and system SQLite library.",
    )
  }
  defer db.close()
  for sql in ["PRAGMA trusted_schema=OFF", "BEGIN"] {
    db.query(sql)
    ignore(db.next())
  }
  let index : Map[String, Int32] = Map([])
  for i, photo in photos {
    index[photo.name] = i
  }
  db.query(
    "SELECT i.image_id,i.name,c.width,c.height,coalesce(k.rows,0) " +
    "FROM images i LEFT JOIN cameras c ON c.camera_id=i.camera_id " +
    "LEFT JOIN keypoints k ON i.image_id=k.image_id",
  )
  let ids : Map[Int64, Int32] = Map([])
  while db.next() {
    let raw = @utf8.decode(db.bytes(1, 3)) catch {
      _ => raise DbError("Invalid UTF-8 image name in database.")
    }
    let path = raw.replace_all(old="\\", new="/")
    let name = path.strip_prefix("./").unwrap_or(path).to_owned()
    guard index.get(name) is Some(pos) else { continue }
    let id = db.positive(0).to_int64()
    let count = db.number(4)
    guard photos[pos].size is None &&
      !ids.contains(id) &&
      count >= 0L &&
      count < PAIR_STRIDE else {
      raise DbError("Ambiguous database image or invalid keypoint count.")
    }
    ids[id] = pos
    photos[pos] = {
      ..photos[pos],
      size: Some((db.positive(2), db.positive(3))),
      keypoints: Some(count.to_int()),
    }
  }
  guard !ids.is_empty() else {
    raise DbError("No image names in this database match the photo list.")
  }
  // Retain at most one candidate per photo. Break ties by ascending pair ID.
  db.query("SELECT pair_id,rows FROM two_view_geometries WHERE rows > 0")
  let best : Map[Int32, Candidate] = Map([])
  while db.next() {
    let id = db.number(0)
    guard ids.get(id / PAIR_STRIDE) is Some(left) &&
      ids.get(id % PAIR_STRIDE) is Some(right) &&
      photos[left].available &&
      photos[right].available else {
      continue
    }
    guard id / PAIR_STRIDE < id % PAIR_STRIDE else {
      raise DbError("Invalid COLMAP pair ID.")
    }
    let count = db.positive(1)
    let entry = Candidate::{ id, count, left, right, }
    for pos in [left, right] {
      if best.get(pos) is Some(previous) &&
        (
          previous.count > count ||
          (previous.count == count && previous.id < id)
        ) {
        continue
      }
      best[pos] = entry
    }
  }
  // Process strongest first so both directions can share a single read.
  let selected = best.values().to_array()
  selected.sort_by((a, b) => {
    if a.count == b.count {
      a.id.compare(b.id)
    } else {
      b.count.compare(a.count)
    }
  })
  for pair in selected {
    if photos[pair.left].best is None || photos[pair.right].best is None {
      read_pair(db, pair, photos)
    }
  }
}
