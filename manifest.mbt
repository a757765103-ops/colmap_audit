///|
/// A non-empty capture sequence. Names are unique, relative and case sensitive.
#derive(Eq, Debug)
pub struct Manifest {
  names : ReadOnlyArray[String]
}

///|
/// Line numbers refer to physical lines in the input file, starting at one.
#derive(Eq, Debug)
pub(all) enum ManifestError {
  EmptyManifest
  BadName(Int32)
  DuplicateName(Int32)
}

///|
/// Parse an ordered UTF-8 filename list without opening any image files.
pub fn parse_manifest(text : String) -> Result[Manifest, ManifestError] {
  match read_names(text) {
    Err(problem) => Err(problem)
    Ok([]) => Err(EmptyManifest)
    Ok(names) => Ok({ names: ReadOnlyArray::from_array(names), })
  }
}

///|
/// A registered-image list may be empty even when the capture sequence isn't.
fn read_names(text : String) -> Result[Array[String], ManifestError] {
  let input = text.strip_prefix("\u{FEFF}").unwrap_or(text[:])
  let seen : @set.Set[String] = @set.Set([])
  let names = []
  let mut line = 0
  for raw in input.split("\n") {
    line += 1
    let entry = raw.trim()
    if entry.is_empty() {
      continue
    }
    let path = entry.replace_all(old="\\", new="/")
    let name = path.strip_prefix("./").unwrap_or(path)
    if name.is_empty() ||
      name.contains_char('\u{0}') ||
      (name is [drive, ':', ..] && drive.is_ascii_alphabetic()) {
      return Err(BadName(line))
    }
    // Reject ambiguous paths instead of silently merging different captures.
    for part in name.split("/") {
      if part is ("" | "." | "..") {
        return Err(BadName(line))
      }
    }
    let normalized = name.to_owned()
    if !seen.insert_and_check(normalized) {
      return Err(DuplicateName(line))
    }
    names.push(normalized)
  }
  Ok(names)
}
