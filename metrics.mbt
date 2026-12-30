///|
/// Counts come from the actual records, regardless of comments in the files.
#derive(Eq, Debug, ToJson)
pub struct Counts {
  cameras : Int32
  registered : Int32
  points3d : Int32
  observations : Int32
}

///|
/// Number of 2D features linked to a verified 3D point in an image.
#derive(Eq, Debug)
pub struct ImageSummary {
  id : UInt32
  name : String
  observations : Int32
}

///|
/// Pixel errors are weighted equally per 3D point, excluding unset values.
#derive(Eq, Debug)
pub struct ErrorMetrics {
  count : Int32
  unset_count : Int32
  mean : Double?
  p95 : Double?
}

///|
fn Model::point_errors(self : Model) -> ErrorMetrics {
  let values = []
  for point in self.points.values() {
    if point.error_px is Some(error) {
      values.push(error)
    }
  }
  let count = values.length()
  let unset_count = self.points.length() - count
  if count == 0 {
    return { count, unset_count, mean: None, p95: None, }
  }
  values.sort()
  // Fixed order makes results independent of row order. The running mean
  // avoids an overflowing sum of large finite, non-negative input values.
  let mut mean = 0.0
  for i, x in values {
    mean += (x - mean) / (i + 1).to_double()
  }
  // Nearest-rank ceil(0.95 * count) without a float conversion or 95*n.
  {
    count,
    unset_count,
    mean: Some(mean),
    p95: Some(values[count - count / 20 - 1]),
  }
}

///|
fn Model::image_summaries(self : Model) -> Array[ImageSummary] {
  let summaries = []
  for image in self.images.values() {
    let mut observations = 0
    for id in image.features {
      if id != UNMATCHED {
        observations += 1
      }
    }
    summaries.push(ImageSummary::{
      id: image.id,
      name: image.name,
      observations,
    })
  }
  summaries.sort_by_key(img => img.id)
  summaries
}
