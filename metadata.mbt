///|
/// Extracts rich article metadata from JSON-LD, OpenGraph, Twitter Cards, Dublin Core,
/// standard `<meta>` tags, `<time>`, `<html lang/dir>`, `<title>`, and `<h1>`.
pub fn extract_metadata(doc : DomNode) -> ArticleMetadata {
  let meta_values : Map[String, String] = Map([])
  let metas : Array[ElementData] = []
  collect_by_tag(doc, "meta", metas)

  for m in metas {
    let content = match get_attr(m, "content") {
      Some(v) => normalize_whitespace(v)
      None => ""
    }
    if content.is_empty() {
      continue
    }
    match get_attr(m, "property") {
      Some(prop) => {
        let key = prop.to_lower()
        if !meta_values.contains(key) {
          meta_values[key] = content
        }
      }
      None => ()
    }
    match get_attr(m, "name") {
      Some(name) => {
        let key = name.to_lower()
        if !meta_values.contains(key) {
          meta_values[key] = content
        }
      }
      None => ()
    }
  }

  let jsonld = extract_jsonld_metadata(doc)

  let mut lang : String? = None
  let mut dir : String? = None
  match find_first_by_tag(doc, "html") {
    Some(html_el) => {
      match get_attr(html_el, "lang") {
        Some(v) => {
          let t = normalize_whitespace(v)
          if !t.is_empty() {
            lang = Some(t)
          }
        }
        None => ()
      }
      match get_attr(html_el, "dir") {
        Some(v) => {
          let t = normalize_whitespace(v)
          if !t.is_empty() {
            dir = Some(t)
          }
        }
        None => ()
      }
    }
    None => ()
  }

  let title = first_non_empty([
    jsonld.0,
    map_get_opt(meta_values, "dc:title"),
    map_get_opt(meta_values, "dcterm:title"),
    map_get_opt(meta_values, "og:title"),
    map_get_opt(meta_values, "weibo:article:title"),
    map_get_opt(meta_values, "twitter:title"),
    Some(extract_article_title(doc)),
  ]).unwrap_or("")

  let byline = first_non_empty([
    jsonld.1,
    map_get_opt(meta_values, "dc:creator"),
    map_get_opt(meta_values, "dcterm:creator"),
    map_get_opt(meta_values, "author"),
    map_get_opt(meta_values, "article:author"),
    map_get_opt(meta_values, "parsely-author"),
    extract_rel_author(doc),
  ])

  let excerpt = first_non_empty([
    jsonld.2,
    map_get_opt(meta_values, "dc:description"),
    map_get_opt(meta_values, "dcterm:description"),
    map_get_opt(meta_values, "og:description"),
    map_get_opt(meta_values, "weibo:article:description"),
    map_get_opt(meta_values, "description"),
    map_get_opt(meta_values, "twitter:description"),
  ])

  let site_name = first_non_empty([
    jsonld.3,
    map_get_opt(meta_values, "og:site_name"),
    map_get_opt(meta_values, "application-name"),
  ])

  let published_time = first_non_empty([
    jsonld.4,
    map_get_opt(meta_values, "article:published_time"),
    map_get_opt(meta_values, "parsely-pub-date"),
    map_get_opt(meta_values, "pubdate"),
    map_get_opt(meta_values, "date"),
    map_get_opt(meta_values, "dc:date"),
    extract_time_datetime(doc),
  ])

  { title, byline, excerpt, site_name, published_time, lang, dir, }
}

///|
fn map_get_opt(m : Map[String, String], key : String) -> String? {
  m.get(key)
}

///|
fn first_non_empty(opts : Array[String?]) -> String? {
  for opt in opts {
    match opt {
      Some(s) => {
        let t = normalize_whitespace(s)
        if !t.is_empty() {
          return Some(t)
        }
      }
      None => ()
    }
  }
  None
}

///|
/// Extracts and cleans the document `<title>` following Mozilla Readability's separator-stripping rules.
fn extract_article_title(doc : DomNode) -> String {
  let orig_title = match find_first_by_tag(doc, "title") {
    Some(t) => normalize_whitespace(element_text(t))
    None => ""
  }
  let h1_title = match find_first_by_tag(doc, "h1") {
    Some(h1) => normalize_whitespace(element_text(h1))
    None => ""
  }
  if orig_title.is_empty() {
    return h1_title
  }
  let mut cur = orig_title
  let separators = [
    " | ", " - ", " \u{2014} ", " \u{2013} ", " :: ", " \u{00B7} ", " \u{00BB} ",
    " / ",
  ]
  for sep in separators {
    if cur.contains(sep) {
      let parts = split_by_separator(cur, sep)
      if parts.length() >= 2 {
        let left = normalize_whitespace(parts[0])
        let right = normalize_whitespace(parts[parts.length() - 1])
        // Usually "Article Title | Site Name"; pick left if substantive, otherwise right
        if count_words(left) >= 3 || left.char_length() >= 10 {
          cur = left
          break
        } else if count_words(right) >= 3 || right.char_length() >= 10 {
          cur = right
          break
        }
      }
    }
  }
  // If <title> was very long or stripped too short, prefer a clean <h1>
  if !h1_title.is_empty() &&
    (
      cur.char_length() < 8 ||
      (orig_title.char_length() > 150 && h1_title.char_length() >= 10)
    ) {
    return h1_title
  }
  cur
}

///|
fn split_by_separator(s : String, sep : String) -> Array[String] {
  let out : Array[String] = []
  let chars = s.to_array()
  let sep_chars = sep.to_array()
  let n = chars.length()
  let m = sep_chars.length()
  if m == 0 {
    out.push(s)
    return out
  }
  let mut start = 0
  let mut i = 0
  while i <= n - m {
    let mut matched = true
    for k = 0; k < m; k = k + 1 {
      if chars[i + k] != sep_chars[k] {
        matched = false
        break
      }
    }
    if matched {
      out.push(slice_chars(chars, start, i))
      i += m
      start = i
    } else {
      i += 1
    }
  }
  out.push(slice_chars(chars, start, n))
  out
}

///|
fn extract_rel_author(doc : DomNode) -> String? {
  let anchors : Array[ElementData] = []
  collect_by_tag(doc, "a", anchors)
  for a in anchors {
    match get_attr(a, "rel") {
      Some(rel) =>
        if rel.to_lower().contains("author") {
          let txt = normalize_whitespace(element_text(a))
          if !txt.is_empty() && txt.char_length() < 100 {
            return Some(txt)
          }
        }
      None => ()
    }
  }
  None
}

///|
fn extract_time_datetime(doc : DomNode) -> String? {
  let times : Array[ElementData] = []
  collect_by_tag(doc, "time", times)
  for t in times {
    match get_attr(t, "datetime") {
      Some(dt) => {
        let trimmed = normalize_whitespace(dt)
        if !trimmed.is_empty() {
          return Some(trimmed)
        }
      }
      None => ()
    }
  }
  None
}

///|
/// Lightweight zero-dependency JSON-LD scanner for `Article`/`NewsArticle`/`BlogPosting` scripts.
/// Returns `(title, byline, excerpt, site_name, published_time)`.
fn extract_jsonld_metadata(
  doc : DomNode,
) -> (String?, String?, String?, String?, String?) {
  let scripts : Array[ElementData] = []
  collect_by_tag(doc, "script", scripts)
  for sc in scripts {
    let typ = match get_attr(sc, "type") {
      Some(t) => t.to_lower()
      None => ""
    }
    if !typ.contains("ld+json") {
      continue
    }
    let raw = element_text(sc)
    let low = raw.to_lower()
    if !contains_any_substr(low, [
        "article", "blogposting", "newsarticle", "report", "scholarlyarticle",
      ]) {
      continue
    }
    let headline = json_find_string_field(raw, "headline")
    let title = match headline {
      Some(_) => headline
      None => json_find_string_field(raw, "name")
    }
    let excerpt = json_find_string_field(raw, "description")
    let published = json_find_string_field(raw, "datePublished")
    let author = extract_jsonld_nested_name(raw, "author")
    let publisher = extract_jsonld_nested_name(raw, "publisher")
    return (title, author, excerpt, publisher, published)
  }
  (None, None, None, None, None)
}

///|
fn extract_jsonld_nested_name(json : String, key : String) -> String? {
  // First check direct string value: "author": "Jane Doe"
  match json_find_string_field(json, key) {
    Some(direct) => return Some(direct)
    None => ()
  }
  // Otherwise locate `"key"` object/array block and read its `"name"` field
  let pat = "\"" + key + "\""
  let chars = json.to_array()
  let pos = find_substring_at(chars, 0, pat)
  if pos < 0 {
    return None
  }
  let sub = slice_chars(chars, pos + pat.length(), chars.length())
  json_find_string_field(sub, "name")
}

///|
/// Extracts the first JSON string value matching `"key": "value"` while respecting JSON escapes.
fn json_find_string_field(json : String, key : String) -> String? {
  let chars = json.to_array()
  let n = chars.length()
  let pat = "\"" + key + "\""
  let mut search_from = 0
  while search_from < n {
    let pos = find_substring_at(chars, search_from, pat)
    if pos < 0 {
      return None
    }
    let mut j = pos + pat.length()
    while j < n && is_whitespace_char(chars[j]) {
      j += 1
    }
    if j < n && chars[j] == ':' {
      j += 1
      while j < n && is_whitespace_char(chars[j]) {
        j += 1
      }
      if j < n && chars[j] == '"' {
        j += 1
        let sb = StringBuilder()
        while j < n {
          let ch = chars[j]
          if ch == '\\' && j + 1 < n {
            let esc = chars[j + 1]
            match esc {
              '"' => {
                sb.write_char('"')
                j += 2
              }
              '\\' => {
                sb.write_char('\\')
                j += 2
              }
              '/' => {
                sb.write_char('/')
                j += 2
              }
              'n' => {
                sb.write_char('\n')
                j += 2
              }
              'r' => {
                sb.write_char('\r')
                j += 2
              }
              't' => {
                sb.write_char('\t')
                j += 2
              }
              'u' =>
                if j + 5 < n {
                  let hex4 = [
                    chars[j + 2],
                    chars[j + 3],
                    chars[j + 4],
                    chars[j + 5],
                  ]
                  match parse_hex_codepoint(hex4, 0) {
                    Some(cp) =>
                      match codepoint_to_string(cp) {
                        Some(s) => sb.write_string(s)
                        None => ()
                      }
                    None => ()
                  }
                  j += 6
                } else {
                  j += 2
                }
              _ => {
                sb.write_char(esc)
                j += 2
              }
            }
          } else if ch == '"' {
            let val = normalize_whitespace(decode_html_entities(sb.to_string()))
            return if val.is_empty() { None } else { Some(val) }
          } else {
            sb.write_char(ch)
            j += 1
          }
        }
      }
    }
    search_from = pos + pat.length()
  }
  None
}
