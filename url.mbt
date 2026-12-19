///|
/// Resolves a relative or protocol-relative URL against an optional base URL according to RFC 3986.
/// Dangerous URI schemes (`javascript:`, `vbscript:`, `data:text/html`) are neutralized to `""`.
pub fn resolve_url(raw_href : String, base_url : String?) -> String {
  let trimmed = trim_ascii_whitespace(raw_href)
  if trimmed.is_empty() {
    return ""
  }
  if is_dangerous_uri(trimmed) {
    return ""
  }
  // Keep fragment-only links as-is
  if trimmed.has_prefix("#") {
    return trimmed
  }
  // Already absolute scheme (http:, https:, mailto:, data:image/...)
  if has_uri_scheme(trimmed) {
    return trimmed
  }
  match base_url {
    None => trimmed
    Some(base_raw) => {
      let base = trim_ascii_whitespace(base_raw)
      match parse_base_url(base) {
        None => trimmed
        Some((scheme, authority, base_path)) => {
          // Protocol-relative URL: //cdn.example.com/a.png
          if trimmed.has_prefix("//") {
            return scheme + ":" + trimmed
          }
          // Query-only relative URL: ?page=2
          if trimmed.has_prefix("?") {
            return scheme + "://" + authority + base_path + trimmed
          }
          let (rel_path, suffix) = split_path_and_suffix(trimmed)
          let merged = if rel_path.has_prefix("/") {
            rel_path
          } else {
            let dir = base_directory(base_path)
            dir + rel_path
          }
          let normalized = remove_dot_segments(merged)
          scheme + "://" + authority + normalized + suffix
        }
      }
    }
  }
}

///|
/// Checks whether a URI uses an unsafe script/HTML-injection scheme.
pub fn is_dangerous_uri(uri : String) -> Bool {
  // Strip control characters and whitespace before scheme inspection
  let cleaned = StringBuilder()
  for ch in uri {
    let code = ch.to_int()
    if code > 0x20 {
      cleaned.write_char(ascii_to_lower(ch))
    }
  }
  let low = cleaned.to_string()
  low.has_prefix("javascript:") ||
  low.has_prefix("vbscript:") ||
  low.has_prefix("data:text/html") ||
  low.has_prefix("data:application/xhtml")
}

///|
fn has_uri_scheme(s : String) -> Bool {
  let chars = s.to_array()
  if chars.is_empty() || !is_ascii_alpha(chars[0]) {
    return false
  }
  for i = 1; i < chars.length(); i = i + 1 {
    let ch = chars[i]
    if ch == ':' {
      return true
    }
    if !(is_ascii_alnum(ch) || ch == '+' || ch == '-' || ch == '.') {
      return false
    }
  }
  false
}

///|
/// Parses `scheme://authority/path?query#frag` into `(scheme, authority, path)`.
fn parse_base_url(base : String) -> (String, String, String)? {
  let chars = base.to_array()
  let n = chars.length()
  let mut colon = -1
  for i = 0; i < n; i = i + 1 {
    if chars[i] == ':' {
      colon = i
      break
    }
  }
  if colon <= 0 || colon + 2 >= n {
    return None
  }
  if chars[colon + 1] != '/' || chars[colon + 2] != '/' {
    return None
  }
  let scheme = slice_chars(chars, 0, colon).to_lower()
  let auth_start = colon + 3
  let mut auth_end = n
  for i = auth_start; i < n; i = i + 1 {
    let ch = chars[i]
    if ch == '/' || ch == '?' || ch == '#' {
      auth_end = i
      break
    }
  }
  if auth_end <= auth_start {
    return None
  }
  let authority = slice_chars(chars, auth_start, auth_end)
  let mut path_end = n
  for i = auth_end; i < n; i = i + 1 {
    if chars[i] == '?' || chars[i] == '#' {
      path_end = i
      break
    }
  }
  let path = if auth_end < path_end {
    slice_chars(chars, auth_end, path_end)
  } else {
    "/"
  }
  Some((scheme, authority, path))
}

///|
fn split_path_and_suffix(s : String) -> (String, String) {
  let chars = s.to_array()
  for i = 0; i < chars.length(); i = i + 1 {
    if chars[i] == '?' || chars[i] == '#' {
      return (slice_chars(chars, 0, i), slice_chars(chars, i, chars.length()))
    }
  }
  (s, "")
}

///|
fn base_directory(path : String) -> String {
  let chars = path.to_array()
  let mut last_slash = -1
  for i = 0; i < chars.length(); i = i + 1 {
    if chars[i] == '/' {
      last_slash = i
    }
  }
  if last_slash < 0 {
    "/"
  } else {
    slice_chars(chars, 0, last_slash + 1)
  }
}

///|
fn remove_dot_segments(path : String) -> String {
  let trailing_slash = path.has_suffix("/") ||
    path.has_suffix("/.") ||
    path.has_suffix("/..")
  let stack : Array[String] = []
  let chars = path.to_array()
  let mut start = 0
  let n = chars.length()
  while start <= n {
    let mut end = start
    while end < n && chars[end] != '/' {
      end += 1
    }
    let seg = slice_chars(chars, start, end)
    if seg == ".." {
      if !stack.is_empty() {
        let _ = stack.pop()
      }
    } else if seg != "" && seg != "." {
      stack.push(seg)
    }
    start = end + 1
  }
  if stack.is_empty() {
    return "/"
  }
  let sb = StringBuilder()
  for seg in stack {
    sb.write_char('/')
    sb.write_string(seg)
  }
  if trailing_slash {
    sb.write_char('/')
  }
  sb.to_string()
}

///|
fn slice_chars(chars : Array[Char], start : Int32, end : Int32) -> String {
  let sb = StringBuilder()
  let lo = if start < 0 { 0 } else { start }
  let hi = if end > chars.length() { chars.length() } else { end }
  for i = lo; i < hi; i = i + 1 {
    sb.write_char(chars[i])
  }
  sb.to_string()
}

///|
fn ascii_to_lower(ch : Char) -> Char {
  let code = ch.to_int()
  if code >= 'A'.to_int() && code <= 'Z'.to_int() {
    match (code + 32).to_char() {
      Some(c) => c
      None => ch
    }
  } else {
    ch
  }
}

///|
fn is_ascii_alpha(ch : Char) -> Bool {
  let c = ch.to_int()
  (c >= 'a'.to_int() && c <= 'z'.to_int()) ||
  (c >= 'A'.to_int() && c <= 'Z'.to_int())
}

///|
fn is_ascii_digit(ch : Char) -> Bool {
  let c = ch.to_int()
  c >= '0'.to_int() && c <= '9'.to_int()
}

///|
fn is_ascii_alnum(ch : Char) -> Bool {
  is_ascii_alpha(ch) || is_ascii_digit(ch)
}

///|
fn is_whitespace_char(ch : Char) -> Bool {
  ch == ' ' ||
  ch == '\t' ||
  ch == '\n' ||
  ch == '\r' ||
  ch == '\u{000C}' ||
  ch == '\u{00A0}' ||
  ch == '\u{3000}'
}

///|
fn trim_ascii_whitespace(s : String) -> String {
  let chars = s.to_array()
  let mut lo = 0
  let mut hi = chars.length()
  while lo < hi && is_whitespace_char(chars[lo]) {
    lo += 1
  }
  while hi > lo && is_whitespace_char(chars[hi - 1]) {
    hi -= 1
  }
  slice_chars(chars, lo, hi)
}
