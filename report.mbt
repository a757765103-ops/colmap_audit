///|
/// Native process conventions reserve 2 for input errors (see Diagnostic).
pub fn AuditStatus::exit_code(self : AuditStatus) -> Int32 {
  match self {
    NoHit => 0
    Review => 1
    Partial => 3
  }
}

///|
fn AuditStatus::label(self : AuditStatus) -> String {
  match self {
    NoHit => "no_hit"
    Review => "review"
    Partial => "partial"
  }
}

///|
/// Emit identifiers as decimal strings so JSON consumers never re-encode IDs
/// as floating point values.
pub impl ToJson for ImageSummary with fn to_json(self) {
  {
    "id": self.id.to_string(),
    "name": self.name,
    "observations": self.observations,
  }
}

///|
/// The external schema uses a scalar/object or null. The default encoding
/// for MoonBit options wraps a present value in a one-element array.
fn[T : ToJson] nullable(value : T?) -> Json {
  match value {
    Some(item) => ToJson::to_json(item)
    None => null
  }
}

///|
/// Keep mean and p95 explicit even when no point has an estimated error.
pub impl ToJson for ErrorMetrics with fn to_json(self) {
  {
    "count": self.count,
    "unset_count": self.unset_count,
    "mean": nullable(self.mean),
    "p95": nullable(self.p95),
  }
}

///|
pub impl ToJson for Report with fn to_json(self) {
  {
    "schema_version": "1.0",
    "status": self.status.label(),
    "rules": { "min_gap": self.min_gap, "strict_tracks": self.strict_tracks },
    "counts": self.counts,
    "mean_track_length": nullable(self.mean_track_length),
    "error_px": self.error_px,
    "images": self.images,
    "registration": nullable(self.registration),
    "findings": self.findings,
  }
}

///|
pub impl ToJson for Diagnostic with fn to_json(self) {
  {
    "schema_version": "1.0",
    "status": "error",
    "code": self.code,
    "file": nullable(self.file),
    "line": nullable(self.line),
    "message": self.message,
  }
}

///|
/// Return one compact JSON document without a trailing newline.
pub fn Report::render_json(self : Report) -> String {
  ToJson::to_json(self).stringify()
}

///|
pub fn Diagnostic::render_json(self : Diagnostic) -> String {
  ToJson::to_json(self).stringify()
}

///|
/// Render the same registration summary for standalone comparisons and audits.
pub fn Registration::render_text(self : Registration) -> String {
  let tenths = (self.rate * 1000.0 + 0.5).to_int()
  let lines = [
    "Matched \{self.matched}/\{self.listed} (\{tenths / 10}.\{tenths % 10}%)",
  ]
  for run in self.missing_runs {
    if run.length == 1 {
      lines.push("Missing \{run.first}: \{run.start_name}")
    } else {
      lines.push(
        "Missing \{run.first}-\{run.last}: \{run.start_name} .. \{run.end_name}",
      )
    }
  }
  for path in self.extra {
    lines.push("Outside manifest: \{path}")
  }
  lines.join("\n")
}

///|
pub fn Diagnostic::render_text(self : Diagnostic) -> String {
  let prefix = match (self.file, self.line) {
    (Some(file), Some(n)) => "\{file}:\{n}: "
    (Some(file), None) => "\{file}: "
    _ => ""
  }
  "\{prefix}\{self.code}: \{self.message}"
}

///|
fn measure(value : Double?, unit : String) -> String {
  match value {
    None => "n/a"
    // Keep tiny non-zero readings visible and avoid scaling extreme values.
    Some(n) if n >= 0.001 && n < 1.0e12 =>
      ((n * 1000.0).round() / 1000.0).to_string() + unit
    Some(n) => n.to_string() + unit
  }
}

///|
/// Text is a summary for operators. Full per-image counts are available in
/// the report and JSON without listing thousands of lines in the terminal.
pub fn Report::render_text(self : Report) -> String {
  let count = self.counts
  let lines = [
    "ColmapAudit  \{self.status.label().to_upper()}",
    "Cameras: \{count.cameras}  Registered images: \{count.registered}  3D points: \{count.points3d}  Observations: \{count.observations}",
  ]
  let errors = self.error_px
  let mean = measure(errors.mean, " px")
  let p95 = measure(errors.p95, " px")
  lines.push("Mean track length: " + measure(self.mean_track_length, ""))
  lines.push(
    "Point error: mean \{mean}, P95 \{p95}, unset \{errors.unset_count}",
  )
  if self.registration is Some(reg) {
    lines.push(reg.render_text())
  }
  for code in self.findings {
    let advice = match code {
      "NO_MANIFEST" =>
        "Supply --manifest in capture order to measure registration."
      "NO_IMAGES" => "Check the selected model and its registered images."
      "NO_POINTS" => "Check the export and triangulation before training."
      "UNESTIMATED_ERROR" =>
        "Only estimated point errors contribute to the statistics."
      "OUTSIDE_MANIFEST" => "Check the path root and capture batch."
      "LONG_GAP" =>
        "Review runs of \{self.min_gap} or more and check adjacent frames or other models."
      _ => "Review this finding."
    }
    lines.push("\{code}: \{advice}")
  }
  lines.join("\n")
}
