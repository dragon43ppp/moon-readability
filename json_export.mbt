///|
/// Serializes an `Article` into a zero-dependency RFC 8259 JSON string for AI Agent tools and CLIs.
pub fn Article::to_json(self : Article) -> String {
  let sb = StringBuilder()
  sb.write_char('{')
  write_json_str_field(sb, "title", self.title, true)
  write_json_opt_str_field(sb, "byline", self.byline, false)
  write_json_opt_str_field(sb, "excerpt", self.excerpt, false)
  write_json_opt_str_field(sb, "site_name", self.site_name, false)
  write_json_opt_str_field(sb, "published_time", self.published_time, false)
  write_json_opt_str_field(sb, "lang", self.lang, false)
  write_json_opt_str_field(sb, "dir", self.dir, false)
  write_json_str_field(sb, "content_html", self.content_html, false)
  write_json_str_field(sb, "text_content", self.text_content, false)
  write_json_str_field(sb, "markdown", self.markdown, false)
  write_json_int_field(sb, "length", self.length, false)
  write_json_int_field(sb, "pass_used", self.pass_used, false)
  sb.write_string(",\"stats\":")
  sb.write_string(self.stats.to_json())
  sb.write_char('}')
  sb.to_string()
}

///|
/// Serializes `TokenStats` into an RFC 8259 JSON object string.
pub fn TokenStats::to_json(self : TokenStats) -> String {
  let sb = StringBuilder()
  sb.write_char('{')
  write_json_int_field(sb, "raw_html_chars", self.raw_html_chars, true)
  write_json_int_field(sb, "clean_html_chars", self.clean_html_chars, false)
  write_json_int_field(sb, "markdown_chars", self.markdown_chars, false)
  write_json_int_field(sb, "text_chars", self.text_chars, false)
  write_json_int_field(sb, "word_count", self.word_count, false)
  write_json_int_field(sb, "cjk_char_count", self.cjk_char_count, false)
  write_json_int_field(
    sb,
    "reading_time_minutes",
    self.reading_time_minutes,
    false,
  )
  write_json_int_field(
    sb,
    "estimated_raw_tokens",
    self.estimated_raw_tokens,
    false,
  )
  write_json_int_field(
    sb,
    "estimated_markdown_tokens",
    self.estimated_markdown_tokens,
    false,
  )
  sb.write_string(",\"token_savings_percent\":")
  sb.write_string(self.token_savings_percent.to_string())
  sb.write_char('}')
  sb.to_string()
}

///|
/// Serializes `ArticleMetadata` into an RFC 8259 JSON object string.
pub fn ArticleMetadata::to_json(self : ArticleMetadata) -> String {
  let sb = StringBuilder()
  sb.write_char('{')
  write_json_str_field(sb, "title", self.title, true)
  write_json_opt_str_field(sb, "byline", self.byline, false)
  write_json_opt_str_field(sb, "excerpt", self.excerpt, false)
  write_json_opt_str_field(sb, "site_name", self.site_name, false)
  write_json_opt_str_field(sb, "published_time", self.published_time, false)
  write_json_opt_str_field(sb, "lang", self.lang, false)
  write_json_opt_str_field(sb, "dir", self.dir, false)
  sb.write_char('}')
  sb.to_string()
}

///|
/// Escapes a string as a double-quoted RFC 8259 JSON string literal.
pub fn json_escape_string(input : String) -> String {
  let sb = StringBuilder()
  sb.write_char('"')
  for ch in input {
    match ch {
      '"' => sb.write_string("\\\"")
      '\\' => sb.write_string("\\\\")
      '\n' => sb.write_string("\\n")
      '\r' => sb.write_string("\\r")
      '\t' => sb.write_string("\\t")
      '\u{0008}' => sb.write_string("\\b")
      '\u{000C}' => sb.write_string("\\f")
      _ => {
        let code = ch.to_int()
        if code >= 0 && code < 0x20 {
          sb.write_string("\\u00")
          sb.write_char(hex_digit(code / 16))
          sb.write_char(hex_digit(code % 16))
        } else {
          sb.write_char(ch)
        }
      }
    }
  }
  sb.write_char('"')
  sb.to_string()
}

///|
fn hex_digit(v : Int32) -> Char {
  match v {
    0 => '0'
    1 => '1'
    2 => '2'
    3 => '3'
    4 => '4'
    5 => '5'
    6 => '6'
    7 => '7'
    8 => '8'
    9 => '9'
    10 => 'a'
    11 => 'b'
    12 => 'c'
    13 => 'd'
    14 => 'e'
    _ => 'f'
  }
}

///|
fn write_json_str_field(
  sb : StringBuilder,
  key : String,
  val : String,
  first : Bool,
) -> Unit {
  if !first {
    sb.write_char(',')
  }
  sb.write_string(json_escape_string(key))
  sb.write_char(':')
  sb.write_string(json_escape_string(val))
}

///|
fn write_json_opt_str_field(
  sb : StringBuilder,
  key : String,
  val : String?,
  first : Bool,
) -> Unit {
  if !first {
    sb.write_char(',')
  }
  sb.write_string(json_escape_string(key))
  sb.write_char(':')
  match val {
    Some(s) => sb.write_string(json_escape_string(s))
    None => sb.write_string("null")
  }
}

///|
fn write_json_int_field(
  sb : StringBuilder,
  key : String,
  val : Int32,
  first : Bool,
) -> Unit {
  if !first {
    sb.write_char(',')
  }
  sb.write_string(json_escape_string(key))
  sb.write_char(':')
  sb.write_string(val.to_string())
}
