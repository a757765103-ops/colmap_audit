///|
const HELP =
  #|ColmapAudit
  #|
  #|Usage: colmap-audit analyze MODEL_DIR [--manifest FILE] [--min-gap K] [--strict-tracks] [--format text|json|html] [--output FILE]
  #|       colmap-audit gaps MANIFEST REGISTERED
  #|       colmap-audit --help
  #|
  #|analyze reads cameras.txt, images.txt and points3D.txt from a single model.
  #|--manifest  UTF-8 image paths, one per line in capture order (optional)
  #|--min-gap   Review a missing run of K or more images (positive integer, default 3)
  #|--strict-tracks  Require at most one feature per image for each 3D point
  #|--format    Human-readable text (default), JSON or a standalone HTML report
  #|--output    Create a new report file instead of writing to stdout (no overwrite)
  #|Exit codes: 0 no findings, 1 review, 2 input error, 3 no manifest.
  #|
  #|gaps compares two UTF-8 lists of paths. REGISTERED may be in any order.
  #|Exit codes: 0 completed comparison, 2 invalid arguments or input.

///|
#derive(Eq, Debug)
enum Format {
  Text
  Json
  Html
}

///|
#derive(Eq, Debug)
struct Options {
  directory : String
  manifest : String?
  min_gap : Int32
  strict_tracks : Bool
  format : Format
  output : String?
}

///|
#derive(Eq, Debug)
enum Command {
  Help
  Gaps(String, String)
  Analyze(Options)
}

///|
fn parse_args(args : ArrayView[String]) -> Result[Command, String] {
  match args {
    ["--help"] | ["-h"] | ["analyze" | "gaps", "--help" | "-h"] => Ok(Help)
    ["gaps", manifest, registered] if !manifest.has_prefix("-") &&
      !registered.has_prefix("-") => Ok(Gaps(manifest, registered))
    ["gaps", ..] => Err("Expected: gaps MANIFEST REGISTERED")
    ["analyze", directory, ..] if !directory.has_prefix("-") &&
      !directory.is_empty() => parse_options(directory, args[2:])
    ["analyze", ..] => Err("Missing MODEL_DIR. See --help.")
    [] => Err("Missing command. See --help.")
    _ => Err("Unknown command or invalid arguments. See --help.")
  }
}

///|
fn parse_options(
  directory : String,
  args : ArrayView[String],
) -> Result[Command, String] {
  let mut manifest = None
  let mut min_gap = None
  let mut format = None
  let mut output = None
  let mut strict_tracks = false
  let mut i = 0
  while i < args.length() {
    let flag = args[i]
    if flag == "--strict-tracks" {
      if strict_tracks {
        return Err("Repeated --strict-tracks.")
      }
      strict_tracks = true
      i += 1
      continue
    }
    guard i + 1 < args.length() &&
      !args[i + 1].is_empty() &&
      !args[i + 1].has_prefix("--") else {
      return Err("Expected a value for \{flag}. See --help.")
    }
    let value = args[i + 1]
    i += 2
    match flag {
      "--manifest" => {
        guard manifest is None else { return Err("Repeated --manifest.") }
        manifest = Some(value)
      }
      "--min-gap" => {
        guard min_gap is None else { return Err("Repeated --min-gap.") }
        let message = "--min-gap expects a positive integer."
        guard value.iter().all(ch => ch.is_ascii_digit()) else {
          return Err(message)
        }
        let k = @string.parse_int(value, radix=10) catch {
          _ => return Err(message)
        }
        guard k > 0 else { return Err(message) }
        min_gap = Some(k)
      }
      "--format" => {
        guard format is None else { return Err("Repeated --format.") }
        format = Some(
          match value {
            "text" => Text
            "json" => Json
            "html" => Html
            _ => return Err("--format expects text, json or html.")
          },
        )
      }
      "--output" => {
        guard output is None else { return Err("Repeated --output.") }
        output = Some(value)
      }
      _ => return Err("Unknown option \{flag}. See --help.")
    }
  }
  Ok(
    Analyze({
      directory,
      manifest,
      min_gap: min_gap.unwrap_or(3),
      strict_tracks,
      format: format.unwrap_or(Text),
      output,
    }),
  )
}

///|
/// Even argument errors must respect a requested machine-readable format.
fn wants_json(args : ArrayView[String]) -> Bool {
  for i = 0; i + 1 < args.length(); i = i + 1 {
    if args[i] == "--format" && args[i + 1] == "json" {
      return true
    }
  }
  false
}
