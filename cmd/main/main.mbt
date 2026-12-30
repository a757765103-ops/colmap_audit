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
async fn run_gaps(
  manifest_path : String,
  registered_path : String,
) -> Result[String, String] {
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
    Ok(report) => Ok(report.render_text())
    Err(problem) => Err(describe_error("REGISTERED", problem))
  }
}

///|
async fn emit_error(d : @audit.Diagnostic, json : Bool) -> Unit {
  let message = if json {
    d.render_json()
  } else {
    "colmap-audit: " + d.render_text()
  }
  @stdio.stderr.text.write(message + "\n")
  @env.exit(2)
}

///|
async fn main {
  let args = @env.args()[1:]
  match parse_args(args) {
    Err(message) =>
      emit_error(
        { code: "BAD_ARGS", file: None, line: None, message, },
        wants_json(args),
      )
    Ok(Help) => @stdio.stdout.text.write(HELP + "\n")
    Ok(Gaps(manifest, registered)) =>
      match run_gaps(manifest, registered) {
        Ok(text) => @stdio.stdout.text.write(text + "\n")
        Err(message) => {
          @stdio.stderr.text.write("colmap-audit: \{message}\n")
          @env.exit(2)
        }
      }
    Ok(Analyze(options)) =>
      match run_analysis(options) {
        Err(d) => emit_error(d, options.format == Json)
        Ok((report, manifest)) => {
          let text = match options.format {
            Text => report.render_text()
            Json => report.render_json()
            Html =>
              match (options.images, options.output) {
                (Some(images), Some(output)) =>
                  match
                    render_photos(options, report, manifest, images, output) {
                    Ok(html) => html
                    Err(problem) => {
                      emit_error(problem, false)
                      return
                    }
                  }
                _ => report.render_html()
              }
          }
          match options.output {
            None => @stdio.stdout.text.write(text + "\n")
            Some(path) =>
              // Exclusive creation also protects input files and symlink targets.
              @fs.write_text(path, text + "\n", create_mode=CreateNew) catch {
                _ =>
                  emit_error(
                    {
                      code: "WRITE_FAILED",
                      file: Some(@path.Path(path).basename().to_owned()),
                      line: None,
                      message: "Cannot create report. Use a new file in an existing writable directory.",
                    },
                    options.format == Json,
                  )
              }
          }
          @env.exit(report.status.exit_code())
        }
      }
  }
}
