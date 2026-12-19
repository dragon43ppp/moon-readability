///|
/// Decodes HTML5 named, decimal (`&#123;`), and hexadecimal (`&#x1F600;`) character references.
pub fn decode_html_entities(input : String) -> String {
  if !input.contains("&") {
    return input
  }
  let chars = input.to_array()
  let n = chars.length()
  let out = StringBuilder()
  let mut i = 0
  while i < n {
    if chars[i] == '&' {
      // Search for a closing semicolon within 32 characters
      let mut semi = -1
      let limit = if i + 32 < n { i + 32 } else { n }
      let mut j = i + 1
      while j < limit {
        let ch = chars[j]
        if ch == ';' {
          semi = j
          break
        }
        if ch == '&' || ch == '<' || ch == ' ' || ch == '\n' || ch == '\t' {
          break
        }
        j += 1
      }
      if semi > i + 1 {
        let name_buf = StringBuilder()
        for k = i + 1; k < semi; k = k + 1 {
          name_buf.write_char(chars[k])
        }
        let entity = name_buf.to_string()
        match decode_single_entity(entity) {
          Some(decoded) => {
            out.write_string(decoded)
            i = semi + 1
            continue
          }
          None => ()
        }
      }
    }
    out.write_char(chars[i])
    i += 1
  }
  out.to_string()
}

///|
fn decode_single_entity(entity : String) -> String? {
  let chars = entity.to_array()
  if chars.is_empty() {
    return None
  }
  if chars[0] == '#' {
    if chars.length() < 2 {
      return None
    }
    let code = if chars[1] == 'x' || chars[1] == 'X' {
      parse_hex_codepoint(chars, 2)
    } else {
      parse_dec_codepoint(chars, 1)
    }
    match code {
      Some(cp) => return codepoint_to_string(cp)
      None => return None
    }
  }
  lookup_named_entity(entity)
}

///|
fn parse_dec_codepoint(chars : Array[Char], start : Int32) -> Int32? {
  if start >= chars.length() {
    return None
  }
  let mut val = 0
  for i = start; i < chars.length(); i = i + 1 {
    let c = chars[i].to_int()
    if c < '0'.to_int() || c > '9'.to_int() {
      return None
    }
    val = val * 10 + (c - '0'.to_int())
    if val > 0x10FFFF {
      return None
    }
  }
  Some(val)
}

///|
fn parse_hex_codepoint(chars : Array[Char], start : Int32) -> Int32? {
  if start >= chars.length() {
    return None
  }
  let mut val = 0
  for i = start; i < chars.length(); i = i + 1 {
    let c = chars[i].to_int()
    let digit = if c >= '0'.to_int() && c <= '9'.to_int() {
      c - '0'.to_int()
    } else if c >= 'a'.to_int() && c <= 'f'.to_int() {
      10 + (c - 'a'.to_int())
    } else if c >= 'A'.to_int() && c <= 'F'.to_int() {
      10 + (c - 'A'.to_int())
    } else {
      return None
    }
    val = val * 16 + digit
    if val > 0x10FFFF {
      return None
    }
  }
  Some(val)
}

///|
/// Applies HTML5 numeric reference replacement rules (Windows-1252 C1 range + surrogate guard).
fn codepoint_to_string(cp : Int32) -> String? {
  if cp == 0 || cp > 0x10FFFF || (cp >= 0xD800 && cp <= 0xDFFF) {
    return Some("\u{FFFD}")
  }
  // HTML5 spec Windows-1252 remapping for 0x80..0x9F
  let mapped = match cp {
    0x80 => 0x20AC
    0x82 => 0x201A
    0x83 => 0x0192
    0x84 => 0x201E
    0x85 => 0x2026
    0x86 => 0x2020
    0x87 => 0x2021
    0x88 => 0x02C6
    0x89 => 0x2030
    0x8A => 0x0160
    0x8B => 0x2039
    0x8C => 0x0152
    0x8E => 0x017D
    0x91 => 0x2018
    0x92 => 0x2019
    0x93 => 0x201C
    0x94 => 0x201D
    0x95 => 0x2022
    0x96 => 0x2013
    0x97 => 0x2014
    0x98 => 0x02DC
    0x99 => 0x2122
    0x9A => 0x0161
    0x9B => 0x203A
    0x9C => 0x0153
    0x9E => 0x017E
    0x9F => 0x0178
    _ => cp
  }
  match mapped.to_char() {
    Some(ch) => {
      let sb = StringBuilder()
      sb.write_char(ch)
      Some(sb.to_string())
    }
    None => Some("\u{FFFD}")
  }
}

///|
fn lookup_named_entity(name : String) -> String? {
  match name {
    // Core XML / HTML
    "amp" | "AMP" => Some("&")
    "lt" | "LT" => Some("<")
    "gt" | "GT" => Some(">")
    "quot" | "QUOT" => Some("\"")
    "apos" => Some("'")
    "nbsp" | "NonBreakingSpace" => Some("\u{00A0}")
    "ensp" => Some("\u{2002}")
    "emsp" => Some("\u{2003}")
    "thinsp" => Some("\u{2009}")
    "zwnj" => Some("\u{200C}")
    "zwj" => Some("\u{200D}")
    "shy" => Some("")
    // Punctuation & Typography
    "ndash" => Some("\u{2013}")
    "mdash" => Some("\u{2014}")
    "lsquo" => Some("\u{2018}")
    "rsquo" => Some("\u{2019}")
    "sbquo" => Some("\u{201A}")
    "ldquo" => Some("\u{201C}")
    "rdquo" => Some("\u{201D}")
    "bdquo" => Some("\u{201E}")
    "laquo" => Some("\u{00AB}")
    "raquo" => Some("\u{00BB}")
    "lsaquo" => Some("\u{2039}")
    "rsaquo" => Some("\u{203A}")
    "hellip" => Some("\u{2026}")
    "bull" => Some("\u{2022}")
    "middot" => Some("\u{00B7}")
    "prime" => Some("\u{2032}")
    "Prime" => Some("\u{2033}")
    "dagger" => Some("\u{2020}")
    "Dagger" => Some("\u{2021}")
    "permil" => Some("\u{2030}")
    "sect" => Some("\u{00A7}")
    "para" => Some("\u{00B6}")
    "iexcl" => Some("\u{00A1}")
    "iquest" => Some("\u{00BF}")
    "sol" => Some("/")
    "bsol" => Some("\\")
    "colon" => Some(":")
    "semi" => Some(";")
    "comma" => Some(",")
    "period" => Some(".")
    "excl" => Some("!")
    "quest" => Some("?")
    "num" => Some("#")
    "dollar" => Some("$")
    "percnt" => Some("%")
    "ast" => Some("*")
    "plus" => Some("+")
    "equals" => Some("=")
    "lpar" => Some("(")
    "rpar" => Some(")")
    "lsqb" => Some("[")
    "rsqb" => Some("]")
    "lcub" => Some("{")
    "rcub" => Some("}")
    "verbar" | "vert" => Some("|")
    "lowbar" => Some("_")
    "grave" => Some("`")
    "circ" => Some("^")
    "tilde" => Some("~")
    "commat" => Some("@")
    // Legal & Currency
    "copy" | "COPY" => Some("\u{00A9}")
    "reg" | "REG" => Some("\u{00AE}")
    "trade" => Some("\u{2122}")
    "cent" => Some("\u{00A2}")
    "pound" => Some("\u{00A3}")
    "yen" => Some("\u{00A5}")
    "euro" => Some("\u{20AC}")
    "curren" => Some("\u{00A4}")
    // Math & Arrows
    "times" => Some("\u{00D7}")
    "divide" => Some("\u{00F7}")
    "plusmn" => Some("\u{00B1}")
    "minus" => Some("\u{2212}")
    "deg" => Some("\u{00B0}")
    "micro" => Some("\u{00B5}")
    "sup1" => Some("\u{00B9}")
    "sup2" => Some("\u{00B2}")
    "sup3" => Some("\u{00B3}")
    "frac14" => Some("\u{00BC}")
    "frac12" => Some("\u{00BD}")
    "frac34" => Some("\u{00BE}")
    "le" => Some("\u{2264}")
    "ge" => Some("\u{2265}")
    "ne" => Some("\u{2260}")
    "asymp" => Some("\u{2248}")
    "equiv" => Some("\u{2261}")
    "infin" => Some("\u{221E}")
    "sum" => Some("\u{2211}")
    "prod" => Some("\u{220F}")
    "radic" => Some("\u{221A}")
    "int" => Some("\u{222B}")
    "part" => Some("\u{2202}")
    "nabla" => Some("\u{2207}")
    "forall" => Some("\u{2200}")
    "exist" => Some("\u{2203}")
    "empty" => Some("\u{2205}")
    "isin" => Some("\u{2208}")
    "notin" => Some("\u{2209}")
    "sub" => Some("\u{2282}")
    "sup" => Some("\u{2283}")
    "cap" => Some("\u{2229}")
    "cup" => Some("\u{222A}")
    "and" => Some("\u{2227}")
    "or" => Some("\u{2228}")
    "not" => Some("\u{00AC}")
    "larr" => Some("\u{2190}")
    "uarr" => Some("\u{2191}")
    "rarr" => Some("\u{2192}")
    "darr" => Some("\u{2193}")
    "harr" => Some("\u{2194}")
    "lArr" => Some("\u{21D0}")
    "rArr" => Some("\u{21D2}")
    "hArr" => Some("\u{21D4}")
    // Greek letters
    "alpha" => Some("\u{03B1}")
    "beta" => Some("\u{03B2}")
    "gamma" => Some("\u{03B3}")
    "delta" => Some("\u{03B4}")
    "epsilon" => Some("\u{03B5}")
    "theta" => Some("\u{03B8}")
    "lambda" => Some("\u{03BB}")
    "mu" => Some("\u{03BC}")
    "pi" => Some("\u{03C0}")
    "sigma" => Some("\u{03C3}")
    "tau" => Some("\u{03C4}")
    "phi" => Some("\u{03C6}")
    "omega" => Some("\u{03C9}")
    "Delta" => Some("\u{0394}")
    "Lambda" => Some("\u{039B}")
    "Pi" => Some("\u{03A0}")
    "Sigma" => Some("\u{03A3}")
    "Omega" => Some("\u{03A9}")
    // Common Latin accented letters
    "aacute" => Some("\u{00E1}")
    "agrave" => Some("\u{00E0}")
    "acirc" => Some("\u{00E2}")
    "auml" => Some("\u{00E4}")
    "atilde" => Some("\u{00E3}")
    "aring" => Some("\u{00E5}")
    "aelig" => Some("\u{00E6}")
    "ccedil" => Some("\u{00E7}")
    "eacute" => Some("\u{00E9}")
    "egrave" => Some("\u{00E8}")
    "ecirc" => Some("\u{00EA}")
    "euml" => Some("\u{00EB}")
    "iacute" => Some("\u{00ED}")
    "igrave" => Some("\u{00EC}")
    "icirc" => Some("\u{00EE}")
    "iuml" => Some("\u{00EF}")
    "ntilde" => Some("\u{00F1}")
    "oacute" => Some("\u{00F3}")
    "ograve" => Some("\u{00F2}")
    "ocirc" => Some("\u{00F4}")
    "ouml" => Some("\u{00F6}")
    "otilde" => Some("\u{00F5}")
    "oslash" => Some("\u{00F8}")
    "uacute" => Some("\u{00FA}")
    "ugrave" => Some("\u{00F9}")
    "ucirc" => Some("\u{00FB}")
    "uuml" => Some("\u{00FC}")
    "szlig" => Some("\u{00DF}")
    "Aacute" => Some("\u{00C1}")
    "Agrave" => Some("\u{00C0}")
    "Auml" => Some("\u{00C4}")
    "Ccedil" => Some("\u{00C7}")
    "Eacute" => Some("\u{00C9}")
    "Egrave" => Some("\u{00C8}")
    "Ntilde" => Some("\u{00D1}")
    "Oacute" => Some("\u{00D3}")
    "Ouml" => Some("\u{00D6}")
    "Uacute" => Some("\u{00DA}")
    "Uuml" => Some("\u{00DC}")
    _ => None
  }
}

///|
/// Escapes text for safe serialization inside HTML text nodes.
pub fn escape_html_text(input : String) -> String {
  let out = StringBuilder()
  for ch in input {
    match ch {
      '&' => out.write_string("&amp;")
      '<' => out.write_string("&lt;")
      '>' => out.write_string("&gt;")
      _ => out.write_char(ch)
    }
  }
  out.to_string()
}

///|
/// Escapes text for safe serialization inside double-quoted HTML attributes.
pub fn escape_html_attr(input : String) -> String {
  let out = StringBuilder()
  for ch in input {
    match ch {
      '&' => out.write_string("&amp;")
      '<' => out.write_string("&lt;")
      '>' => out.write_string("&gt;")
      '"' => out.write_string("&quot;")
      _ => out.write_char(ch)
    }
  }
  out.to_string()
}
