///|
/// Contents of the three COLMAP text files from a single sparse model.
pub(all) struct ModelText {
  cameras : String
  images : String
  points3d : String
}

///|
/// Errors report a one-based physical line, or None for file-level errors.
#derive(Eq, Debug)
pub(all) struct Diagnostic {
  code : String
  file : String?
  line : Int32?
  message : String
}

///|
priv suberror InvalidInput {
  Invalid(Diagnostic)
}

///|
/// Keep views into the input, consuming one physical line at a time. A final
/// newline terminates a record, but does not create another observation row.
priv struct Lines {
  file : String
  mut rest : StringView
  mut number : Int32
}

///|
priv struct Row {
  file : String
  number : Int32
  mut rest : StringView
}

///|
fn lines(file : String, text : String) -> Lines {
  { file, rest: text.strip_prefix("\u{FEFF}").unwrap_or(text[:]), number: 0, }
}

///|
fn Lines::next(self : Lines, allow_blank~ : Bool = false) -> Row? {
  while !self.rest.is_empty() {
    let (line, tail) = self.rest.split_once("\n").unwrap_or((self.rest, ""))
    self.rest = tail
    self.number += 1
    let body = line.trim()
    if body.has_prefix("#") || (!allow_blank && body.is_empty()) {
      continue
    }
    return Some({ file: self.file, number: self.number, rest: body, })
  }
  None
}

///|
fn Row::error(self : Row, code : String, message : String) -> InvalidInput {
  Invalid({ code, file: Some(self.file), line: Some(self.number), message, })
}

///|
fn Row::word(self : Row, field : String) -> StringView raise InvalidInput {
  let data = self.rest
  guard !data.is_empty() else {
    raise self.error("BAD_ROW", "Missing \{field}.")
  }
  let end = data.find_by(c => c.is_ascii_whitespace()).unwrap_or(data.length())
  self.rest = data[end:].trim_start()
  data[:end]
}

///|
fn Row::uint(self : Row, field : String) -> UInt32 raise InvalidInput {
  let token = self.word(field)
  guard token.iter().all(c => c.is_ascii_digit()) else {
    raise self.error(
      "BAD_NUMBER",
      "Expected a non-negative integer for \{field}.",
    )
  }
  @string.parse_uint(token, radix=10) catch {
    _ => raise self.error("BAD_NUMBER", "\{field} exceeds the 32-bit range.")
  }
}

///|
fn Row::id(self : Row, field : String) -> UInt32 raise InvalidInput {
  let n = self.uint(field)
  guard n != 4294967295U else {
    raise self.error("BAD_NUMBER", "Reserved value for \{field}.")
  }
  n
}

///|
/// Parse decimal coordinates and scientific notation only. Reject non-finite
/// values and language-specific literal syntax such as underscores.
fn Row::number(self : Row, field : String) -> Double raise InvalidInput {
  let token = self.word(field)
  guard token
    .iter()
    .all(c => c.is_ascii_digit() || c is ('.' | '-' | '+' | 'e' | 'E')) else {
    raise self.error("BAD_NUMBER", "Expected a decimal value for \{field}.")
  }
  let n = @string.parse_double(token) catch {
    _ => raise self.error("BAD_NUMBER", "Invalid decimal value for \{field}.")
  }
  guard n.is_finite() else {
    raise self.error("BAD_NUMBER", "\{field} must be finite.")
  }
  n
}
