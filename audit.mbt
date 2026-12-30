///|
/// Valid models can still need review or lack an input manifest.
#derive(Eq, Debug)
pub(all) enum AuditStatus {
  NoHit
  Review
  Partial
}

///|
/// A successful audit of one text model. All positions in missing_runs are
/// one-based. Image summaries are in numeric ID order. All findings are kept
/// even if the missing manifest gives the report a Partial status.
#derive(Eq, Debug)
pub struct Report {
  status : AuditStatus
  min_gap : Int32
  strict_tracks : Bool
  counts : Counts
  mean_track_length : Double?
  error_px : ErrorMetrics
  images : ReadOnlyArray[ImageSummary]
  registration : Registration?
  findings : ReadOnlyArray[String]
}

///|
fn check_rules(
  counts : Counts,
  errors : ErrorMetrics,
  registration : Registration?,
  min_gap : Int32,
) -> Array[String] {
  let findings = []
  if registration is None {
    findings.push("NO_MANIFEST")
  }
  if counts.registered == 0 {
    findings.push("NO_IMAGES")
  }
  if counts.points3d == 0 {
    findings.push("NO_POINTS")
  }
  if errors.unset_count > 0 {
    findings.push("UNESTIMATED_ERROR")
  }
  if registration is Some(reg) {
    if !reg.extra.is_empty() {
      findings.push("OUTSIDE_MANIFEST")
    }
    if reg.missing_runs.any(run => run.length >= min_gap) {
      findings.push("LONG_GAP")
    }
  }
  findings
}

///|
fn read_manifest(text : String, name : String) -> Manifest raise InvalidInput {
  let file = match name.rev_split_once("/") {
    Some((_, base)) => base.to_owned()
    None => name
  }
  match parse_manifest(text) {
    Ok(m) => m
    Err(problem) => {
      let (code, line, message) = match problem {
        EmptyManifest =>
          ("EMPTY_MANIFEST", None, "No image names in the input list.")
        BadName(n) => ("BAD_NAME", Some(n), "Expected a relative image path.")
        DuplicateName(n) =>
          ("DUPLICATE_NAME", Some(n), "Repeated image path in the input list.")
      }
      raise Invalid({ code, file: Some(file), line, message, })
    }
  }
}

///|
/// Analyze one COLMAP text model without I/O. An omitted manifest leaves
/// registration unknown; a present but empty manifest is a diagnostic.
/// min_gap changes only the LONG_GAP finding, never the measured runs.
/// strict_tracks optionally rejects distinct features in one image of a point.
pub fn analyze(
  text : ModelText,
  manifest? : String,
  manifest_name~ : String = "manifest.txt",
  min_gap~ : Int32 = 3,
  strict_tracks~ : Bool = false,
) -> Result[Report, Diagnostic] {
  guard min_gap > 0 else {
    return Err({
      code: "BAD_ARGS",
      file: None,
      line: None,
      message: "min_gap must be positive.",
    })
  }
  try {
    let model = read_model(text)
    let captures = match manifest {
      None => None
      Some(data) =>
        Some(read_manifest(data, manifest_name.replace_all(old="\\", new="/")))
    }
    model.validate(strict_tracks~)
    let images = model.image_summaries()
    let registration = captures.map(m => {
      m.compare_names(images.map(img => img.name))
    })
    let error_px = model.point_errors()
    let points3d = model.points.length()
    let mut observations = 0
    for image in images {
      observations += image.observations
    }
    let counts : Counts = {
      cameras: model.cameras.length(),
      registered: images.length(),
      points3d,
      observations,
    }
    let mean_track_length = if points3d == 0 {
      None
    } else {
      Some(observations.to_double() / points3d.to_double())
    }
    let findings = check_rules(counts, error_px, registration, min_gap)
    let status = if registration is None {
      Partial
    } else if findings.is_empty() {
      NoHit
    } else {
      Review
    }
    Ok({
      status,
      min_gap,
      strict_tracks,
      counts,
      mean_track_length,
      error_px,
      images: ReadOnlyArray::from_array(images),
      registration,
      findings: ReadOnlyArray::from_array(findings),
    })
  } catch {
    Invalid(d) => Err(d)
  }
}
