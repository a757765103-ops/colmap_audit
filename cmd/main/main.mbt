///|
const HELP =
  #|ColmapAudit
  #|
  #|Usage: colmap-audit --help

///|
#derive(Eq, Debug)
enum Command {
  Help
}

///|
fn parse_args(args : ArrayView[String]) -> Result[Command, String] {
  match args {
    ["--help"] | ["-h"] => Ok(Help)
    [] => Err("Missing command. See --help.")
    _ => Err("Unknown command or invalid arguments. See --help.")
  }
}

///|
async fn main {
  match parse_args(@env.args()[1:]) {
    Ok(Help) => @stdio.stdout.text.write(HELP + "\n")
    Err(message) => {
      @stdio.stderr.text.write("colmap-audit: \{message}\n")
      @env.exit(2)
    }
  }
}
