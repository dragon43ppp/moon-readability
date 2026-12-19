///|
/// Parses an HTML `srcset` attribute (width descriptors like `1200w` or pixel density descriptors
/// like `2x`) and selects the highest-resolution candidate URL.
pub fn select_best_srcset_url(srcset : String) -> String? {
  let trimmed = trim_ascii_whitespace(srcset)
  if trimmed.is_empty() {
    return None
  }
  let candidates = split_srcset_candidates(trimmed)
  let mut best_url : String? = None
  let mut best_score = -1.0
  for raw_cand in candidates {
    let cand = trim_ascii_whitespace(raw_cand)
    if cand.is_empty() {
      continue
    }
    let parts = split_ascii_words(cand)
    if parts.is_empty() {
      continue
    }
    let url = parts[0]
    if url.is_empty() || is_dangerous_uri(url) {
      continue
    }
    let score = if parts.length() >= 2 {
      parse_srcset_descriptor(parts[1])
    } else {
      1.0
    }
    if score > best_score {
      best_score = score
      best_url = Some(url)
    }
  }
  best_url
}

///|
/// Splits a `srcset` attribute into candidate entries while tolerating commas inside URL paths/queries
/// (a candidate ends at `,` only when followed by whitespace or after a descriptor).
fn split_srcset_candidates(srcset : String) -> Array[String] {
  let out : Array[String] = []
  let chars = srcset.to_array()
  let n = chars.length()
  let mut i = 0
  while i < n {
    while i < n && (is_whitespace_char(chars[i]) || chars[i] == ',') {
      i += 1
    }
    if i >= n {
      break
    }
    // Parse URL part (runs until whitespace, or until trailing comma if no descriptor)
    let url_start = i
    while i < n && !is_whitespace_char(chars[i]) {
      i += 1
    }
    let mut url_end = i
    let mut ended_with_comma = false
    while url_end > url_start && chars[url_end - 1] == ',' {
      url_end -= 1
      ended_with_comma = true
    }
    let url = slice_chars(chars, url_start, url_end)
    if ended_with_comma {
      out.push(url)
      continue
    }
    // Skip whitespace between URL and optional descriptor
    while i < n && is_whitespace_char(chars[i]) {
      i += 1
    }
    if i >= n {
      out.push(url)
      break
    }
    if chars[i] == ',' {
      out.push(url)
      i += 1
      continue
    }
    // Read descriptor until comma
    let desc_start = i
    while i < n && chars[i] != ',' {
      i += 1
    }
    let desc = trim_ascii_whitespace(slice_chars(chars, desc_start, i))
    if desc.is_empty() {
      out.push(url)
    } else {
      out.push(url + " " + desc)
    }
    if i < n && chars[i] == ',' {
      i += 1
    }
  }
  out
}

///|
/// Converts a `srcset` descriptor (`1200w` -> 1200.0, `2x` -> 2000.0, `1.5x` -> 1500.0) into a comparable score.
fn parse_srcset_descriptor(desc : String) -> Double {
  let low = trim_ascii_whitespace(desc).to_lower()
  if low.has_suffix("w") {
    let chars = low.to_array()
    let num_str = slice_chars(chars, 0, chars.length() - 1)
    parse_positive_double(num_str).unwrap_or(1.0)
  } else if low.has_suffix("x") {
    let chars = low.to_array()
    let num_str = slice_chars(chars, 0, chars.length() - 1)
    // Scale density descriptors into width-comparable range when mixed, preserving relative order
    parse_positive_double(num_str).unwrap_or(1.0) * 1000.0
  } else {
    1.0
  }
}

///|
fn parse_positive_double(s : String) -> Double? {
  let chars = s.to_array()
  if chars.is_empty() {
    return None
  }
  let mut int_part = 0.0
  let mut frac_part = 0.0
  let mut frac_div = 1.0
  let mut seen_dot = false
  let mut seen_digit = false
  for ch in chars {
    if ch == '.' {
      if seen_dot {
        return None
      }
      seen_dot = true
    } else if is_ascii_digit(ch) {
      seen_digit = true
      let d = (ch.to_int() - '0'.to_int()).to_double()
      if !seen_dot {
        int_part = int_part * 10.0 + d
      } else {
        frac_div = frac_div * 10.0
        frac_part = frac_part + d / frac_div
      }
    } else {
      return None
    }
  }
  if !seen_digit {
    None
  } else {
    Some(int_part + frac_part)
  }
}

///|
/// Promotes `<picture><source srcset="...">` candidates onto a placeholder or missing-src child `<img>`.
fn promote_picture_sources(picture : ElementData) -> Unit {
  let mut best_src : String? = None
  let mut img_child : ElementData? = None
  for child in picture.children {
    match child {
      Element(c) =>
        if c.tag == "source" {
          let srcset = match get_attr(c, "srcset") {
            Some(v) => v
            None => get_attr(c, "data-srcset").unwrap_or("")
          }
          match select_best_srcset_url(srcset) {
            Some(u) => if best_src is None { best_src = Some(u) }
            None => ()
          }
        } else if c.tag == "img" {
          img_child = Some(c)
        }
      Text(_) => ()
    }
  }
  match (img_child, best_src) {
    (Some(img), Some(url)) => {
      let cur = get_attr(img, "src").unwrap_or("")
      if cur.is_empty() ||
        cur.has_prefix("data:image/svg") ||
        cur.has_prefix("data:image/gif") {
        set_attr(img, "src", url)
      }
    }
    _ => ()
  }
}
