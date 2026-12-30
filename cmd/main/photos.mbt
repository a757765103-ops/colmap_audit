///|
fn photo_error(code : String, message : String) -> @audit.Diagnostic {
  { code, file: None, line: None, message, }
}

///|
fn relative_path(path : String, base : String) -> String? {
  let rel = @path.Path(path).relative(base=@path.Path(base)) catch {
    _ => return None
  }
  if rel.is_absolute() {
    return None
  }
  Some(rel.to_string().replace_all(old="\\", new="/"))
}

///|
/// Never let a model path select an external resource. Check symlinks against
/// the canonical photo root and emit only the original normalized name.
async fn local_image(root : String, name : String) -> Bool {
  if name.contains_char(':') {
    return false
  }
  let ext = @path.Path(name).extname().to_owned().to_lower()
  guard ext is (".jpg" | ".jpeg" | ".png" | ".webp" | ".avif" | ".gif" | ".bmp") else {
    return false
  }
  let path = model_path(root, name)
  let file = @fs.realpath(path) catch { _ => return false }
  guard relative_path(file, root) is Some(rel) &&
    rel != ".." &&
    !rel.has_prefix("../") else {
    return false
  }
  try @fs.kind(file) == Regular && @fs.can_read(file) catch {
    _ => false
  }
}

///|
async fn render_photos(
  options : Options,
  report : @audit.Report,
  manifest : String?,
  images : String,
  output : String,
) -> Result[String, @audit.Diagnostic] {
  let directory_error = photo_error(
    "IMAGE_DIR", "Expected a readable local image directory.",
  )
  let root = @fs.realpath(images) catch { _ => return Err(directory_error) }
  let valid = try @fs.kind(root) == Directory && @fs.can_read(root) catch {
    _ => false
  }
  guard valid else { return Err(directory_error) }
  let parent = @path.Path(output).dirname().to_string()
  let base = @fs.realpath(parent) catch {
    _ =>
      return Err(
        photo_error("WRITE_FAILED", "Output directory does not exist."),
      )
  }
  guard relative_path(root, base) is Some(folder) else {
    return Err(
      photo_error("IMAGE_DIR", "Keep the report and images on the same volume."),
    )
  }
  let names = match manifest {
    Some(text) => {
      guard @audit.parse_manifest(text) is Ok(list) else {
        return Err(photo_error("BAD_NAME", "Invalid capture list."))
      }
      list.names
    }
    None => report.images.map(image => image.name)
  }
  let members : Map[String, Array[Int32]] = Map([])
  for name in names {
    members[name] = []
  }
  for image in report.images {
    if members.get(image.name) is Some(ids) {
      ids.push(0)
    }
  }
  for i, directory in options.others {
    let other = { ..options, directory, manifest: None, }
    match run_analysis(other) {
      Err(problem) =>
        return Err({
          ..problem,
          message: "Additional model \{i+1}: " + problem.message,
        })
      Ok((model, _)) =>
        for image in model.images {
          if members.get(image.name) is Some(ids) {
            ids.push(i + 1)
          }
        }
    }
  }
  let photos : Array[@audit.Photo] = []
  for name in names {
    photos.push({
      name,
      available: local_image(root, name),
      models: members[name],
      size: None,
      keypoints: None,
      best: None,
    })
  }
  if options.database is Some(path) {
    let file = @fs.realpath(path) catch {
      _ =>
        return Err(photo_error("DATABASE", "Cannot find the COLMAP database."))
    }
    load_matches(file, photos) catch {
      DbError(message) => return Err(photo_error("DATABASE", message))
    }
  }
  Ok(
    report.render_photo_html({
      photos,
      folder,
      database: options.database is Some(_),
      model_count: options.others.length() + 1,
    }),
  )
}
