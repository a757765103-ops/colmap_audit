///|
fn unreadable(file : String) -> @audit.Diagnostic {
  {
    code: "READ_FAILED",
    file: Some(file),
    line: None,
    message: "Cannot read a UTF-8 text file.",
  }
}

///|
fn model_path(dir : String, file : String) -> String {
  @path.Path(dir).join(@path.Path(file)).to_string()
}

///|
async fn binary_only(dir : String) -> Bool {
  let mut found_binary = false
  for stem in ["cameras", "images", "points3D"] {
    if @fs.exists(model_path(dir, stem + ".txt")) {
      return false
    }
    if @fs.exists(model_path(dir, stem + ".bin")) {
      found_binary = true
    }
  }
  found_binary
}

///|
async fn run_analysis(
  opts : Options,
) -> Result[(@audit.Report, String?), @audit.Diagnostic] {
  let dir = opts.directory
  let cameras = @fs.read_text(model_path(dir, "cameras.txt")) catch {
    _ => {
      let only_bin = binary_only(dir) catch { _ => false }
      if only_bin {
        return Err({
          code: "BINARY_ONLY",
          file: None,
          line: None,
          message: "Export the COLMAP sparse model as TXT with model_converter before analysis.",
        })
      }
      return Err(unreadable("cameras.txt"))
    }
  }
  let images = @fs.read_text(model_path(dir, "images.txt")) catch {
    _ => return Err(unreadable("images.txt"))
  }
  let points3d = @fs.read_text(model_path(dir, "points3D.txt")) catch {
    _ => return Err(unreadable("points3D.txt"))
  }
  let text : @audit.ModelText = { cameras, images, points3d, }
  match opts.manifest {
    None =>
      @audit.analyze(
        text,
        min_gap=opts.min_gap,
        strict_tracks=opts.strict_tracks,
      ).map(report => (report, None))
    Some(path) => {
      let name = @path.Path(path).basename().to_owned()
      let manifest = @fs.read_text(path) catch {
        _ => return Err(unreadable(name))
      }
      @audit.analyze(
        text,
        manifest~,
        manifest_name=name,
        min_gap=opts.min_gap,
        strict_tracks=opts.strict_tracks,
      ).map(report => (report, Some(manifest)))
    }
  }
}
