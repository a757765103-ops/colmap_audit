///|
/// A verified image pair. other is a zero-based index into PhotoReview.photos.
/// Lines are (x, y, other_x, other_y) in original COLMAP pixel coordinates.
#derive(ToJson)
pub(all) struct PhotoPair {
  other : Int32
  count : Int32
  lines : Array[(Double, Double, Double, Double)]
}

///|
/// One capture. Model indices start at zero for the primary model. Database
/// metadata is optional and has no bearing on whether a photo is registered.
#derive(ToJson)
pub(all) struct Photo {
  name : String
  available : Bool
  models : Array[Int32]
  size : (Int32, Int32)?
  keypoints : Int32?
  best : PhotoPair?
}

///|
/// Relative folder of local photos, in manifest order (or image ID order
/// without a manifest). No photo bytes or absolute filesystem paths are needed.
#derive(ToJson)
pub(all) struct PhotoReview {
  folder : String
  database : Bool
  model_count : Int32
  photos : Array[Photo]
}
