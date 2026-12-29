///|
const HELP =
  #|ColmapAudit
  #|
  #|Usage: colmap-audit gaps MANIFEST REGISTERED
  #|       colmap-audit --help
  #|
  #|Each input is a UTF-8 list of relative image names, one per line.
  #|MANIFEST is in capture order. REGISTERED may be in any order.
  #|Exit 0 for a completed comparison, 2 for invalid arguments or input.

///|
#derive(Eq, Debug)
enum Command {
  Help
  Gaps(String, String)
}

///|
fn parse_args(args : ArrayView[String]) -> Result[Command, String] {
  match args {
    ["--help"] | ["-h"] => Ok(Help)
    ["gaps", manifest, registered] if !manifest.has_prefix("-") &&
      !registered.has_prefix("-") => Ok(Gaps(manifest, registered))
    ["gaps", ..] => Err("Expected: gaps MANIFEST REGISTERED")
    [] => Err("Missing command. See --help.")
    _ => Err("Unknown command or invalid arguments. See --help.")
  }
}

///|
fn describe_error(source : String, error : @audit.ManifestError) -> String {
  match error {
    EmptyManifest => "\{source}: EMPTY_MANIFEST (no image names)"
    DuplicateName(line) => "\{source}:\{line}: DUPLICATE_NAME (repeated path)"
    BadName(line) =>
      "\{source}:\{line}: BAD_NAME (expected a relative image path)"
  }
}

///|
fn render_gaps(report : @audit.Registration) -> String {
  let tenths = (report.rate * 1000.0 + 0.5).to_int()
  let lines = [
    "Matched \{report.matched}/\{report.listed} (\{tenths / 10}.\{tenths % 10}%)",
  ]
  for run in report.missing_runs {
    if run.length == 1 {
      lines.push("Missing \{run.first}: \{run.start_name}")
    } else {
      lines.push(
        "Missing \{run.first}-\{run.last}: \{run.start_name} .. \{run.end_name}",
      )
    }
  }
  for path in report.extra {
    lines.push("Outside manifest: \{path}")
  }
  lines.join("\n")
}

///|
async fn run(command : Command) -> Result[String, String] {
  guard command is Gaps(manifest_path, registered_path) else { return Ok(HELP) }
  let input = @fs.read_text(manifest_path) catch {
    _ => return Err("MANIFEST: READ_FAILED (expected a UTF-8 text file)")
  }
  let manifest = match @audit.parse_manifest(input) {
    Ok(manifest) => manifest
    Err(problem) => return Err(describe_error("MANIFEST", problem))
  }
  let registered = @fs.read_text(registered_path) catch {
    _ => return Err("REGISTERED: READ_FAILED (expected a UTF-8 text file)")
  }
  match manifest.check_registration(registered) {
    Ok(report) => Ok(render_gaps(report))
    Err(problem) => Err(describe_error("REGISTERED", problem))
  }
}

///|
async fn main {
  let result = match parse_args(@env.args()[1:]) {
    Ok(command) => run(command)
    Err(message) => Err(message)
  }
  match result {
    Ok(text) => @stdio.stdout.text.write(text + "\n")
    Err(message) => {
      @stdio.stderr.text.write("colmap-audit: \{message}\n")
      @env.exit(2)
    }
  }
}
