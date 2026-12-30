///|
/// Inclusive, one-based positions in the capture sequence.
#derive(Eq, Debug, ToJson)
pub struct MissingRun {
  first : Int32
  last : Int32
  length : Int32
  start_name : String
  end_name : String
}

///|
/// Matches use full relative names. Images outside the manifest are not counted.
#derive(Eq, Debug, ToJson)
pub struct Registration {
  listed : Int32
  matched : Int32
  rate : Double
  missing_runs : ReadOnlyArray[MissingRun]
  extra : ReadOnlyArray[String]
}

///|
/// Compare a capture sequence with an unordered list of registered image names,
/// one path per line. An empty registered list means all captures are missing.
pub fn Manifest::check_registration(
  self : Manifest,
  registered : String,
) -> Result[Registration, ManifestError] {
  let names = match read_names(registered) {
    Ok(names) => names
    Err(problem) => return Err(problem)
  }
  Ok(self.compare_names(names))
}

///|
/// Compare already-normalized, distinct names without re-parsing a model.
fn Manifest::compare_names(
  self : Manifest,
  names : Array[String],
) -> Registration {
  let remaining = @set.Set(names)
  let listed = self.names.length()
  let gaps = []
  let mut i = 0
  while i < listed {
    if remaining.remove_and_check(self.names[i]) {
      i += 1
      continue
    }
    // Consume a whole run. The exclusive end index is also the one-based last.
    let start = i
    i += 1
    while i < listed && !remaining.contains(self.names[i]) {
      i += 1
    }
    gaps.push(MissingRun::{
      first: start + 1,
      last: i,
      length: i - start,
      start_name: self.names[start],
      end_name: self.names[i - 1],
    })
  }
  let extra = remaining.to_array()
  extra.sort()
  let matched = names.length() - extra.length()
  {
    listed,
    matched,
    rate: matched.to_double() / listed.to_double(),
    missing_runs: ReadOnlyArray::from_array(gaps),
    extra: ReadOnlyArray::from_array(extra),
  }
}
