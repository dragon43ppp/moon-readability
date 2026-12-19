///|
/// Converts an arbitrary HTML fragment directly into clean GitHub-Flavored Markdown
/// without running Readability boilerplate extraction.
pub fn html_to_markdown(html : String, base_url? : String) -> String {
  let doc = parse_html(html)
  match doc {
    Element(el) => {
      let cloned = clone_element(el)
      fix_lazy_images_tree(cloned)
      resolve_urls_tree(cloned, base_url)
      dom_to_markdown(Element(cloned))
    }
    Text(s) => normalize_whitespace(s)
  }
}

///|
/// Converts a cleaned DOM subtree into deterministic, token-efficient GitHub-Flavored Markdown.
pub fn dom_to_markdown(node : DomNode) -> String {
  let sb = StringBuilder()
  render_md_node(node, sb, 0, false)
  normalize_markdown(sb.to_string())
}

///|
fn render_md_node(
  node : DomNode,
  sb : StringBuilder,
  list_depth : Int32,
  in_pre : Bool,
) -> Unit {
  match node {
    Text(s) =>
      if in_pre {
        sb.write_string(s)
      } else {
        let collapsed = collapse_inline_whitespace(s)
        if !collapsed.is_empty() {
          sb.write_string(collapsed)
        }
      }
    Element(el) =>
      match el.tag {
        "#document"
        | "html"
        | "body"
        | "main"
        | "article"
        | "section"
        | "div"
        | "figure" => {
          let is_wrapper = el.tag == "#document" ||
            el.tag == "html" ||
            el.tag == "body"
          if !is_wrapper {
            ensure_block_break(sb)
          }
          for child in el.children {
            render_md_node(child, sb, list_depth, in_pre)
          }
          if !is_wrapper {
            ensure_block_break(sb)
          }
        }
        "h1" | "h2" | "h3" | "h4" | "h5" | "h6" => {
          let level = heading_level(el.tag)
          let inner = render_inline_children(el)
          let trimmed = normalize_whitespace(inner)
          if !trimmed.is_empty() {
            ensure_block_break(sb)
            for _i = 0; _i < level; _i = _i + 1 {
              sb.write_char('#')
            }
            sb.write_char(' ')
            sb.write_string(trimmed)
            sb.write_string("\n\n")
          }
        }
        "p" | "figcaption" => {
          let inner = trim_ascii_whitespace(render_inline_children(el))
          if !inner.is_empty() {
            ensure_block_break(sb)
            sb.write_string(inner)
            sb.write_string("\n\n")
          }
        }
        "br" =>
          if in_pre {
            sb.write_char('\n')
          } else {
            sb.write_string("  \n")
          }
        "hr" => {
          ensure_block_break(sb)
          sb.write_string("---\n\n")
        }
        "strong" | "b" => {
          let inner = trim_ascii_whitespace(render_inline_children(el))
          if !inner.is_empty() {
            sb.write_string("**")
            sb.write_string(inner)
            sb.write_string("**")
          }
        }
        "em" | "i" => {
          let inner = trim_ascii_whitespace(render_inline_children(el))
          if !inner.is_empty() {
            sb.write_char('*')
            sb.write_string(inner)
            sb.write_char('*')
          }
        }
        "del" | "s" | "strike" => {
          let inner = trim_ascii_whitespace(render_inline_children(el))
          if !inner.is_empty() {
            sb.write_string("~~")
            sb.write_string(inner)
            sb.write_string("~~")
          }
        }
        "code" =>
          if in_pre {
            for child in el.children {
              render_md_node(child, sb, list_depth, true)
            }
          } else {
            let raw = element_text(el)
            if !raw.is_empty() {
              if raw.contains("`") {
                sb.write_string("`` ")
                sb.write_string(raw)
                sb.write_string(" ``")
              } else {
                sb.write_char('`')
                sb.write_string(raw)
                sb.write_char('`')
              }
            }
          }
        "pre" => {
          let lang = detect_code_language(el)
          let raw_code = extract_pre_text(el)
          let trimmed_code = trim_leading_trailing_blank_lines(raw_code)
          if !trimmed_code.is_empty() {
            ensure_block_break(sb)
            let fence = if trimmed_code.contains("```") {
              "````"
            } else {
              "```"
            }
            sb.write_string(fence)
            sb.write_string(lang)
            sb.write_char('\n')
            sb.write_string(trimmed_code)
            sb.write_char('\n')
            sb.write_string(fence)
            sb.write_string("\n\n")
          }
        }
        "blockquote" => {
          let inner_sb = StringBuilder()
          for child in el.children {
            render_md_node(child, inner_sb, list_depth, false)
          }
          let body = normalize_markdown(inner_sb.to_string())
          if !body.is_empty() {
            ensure_block_break(sb)
            let lines = split_lines(body)
            for line in lines {
              if line.is_empty() {
                sb.write_string(">\n")
              } else {
                sb.write_string("> ")
                sb.write_string(line)
                sb.write_char('\n')
              }
            }
            sb.write_char('\n')
          }
        }
        "ul" => render_list(el, sb, list_depth, false)
        "ol" => render_list(el, sb, list_depth, true)
        "a" => {
          let label = trim_ascii_whitespace(render_inline_children(el))
          let href = get_attr(el, "href").unwrap_or("")
          if href.is_empty() {
            sb.write_string(label)
          } else if label.is_empty() {
            sb.write_string(href)
          } else if label == href {
            sb.write_char('<')
            sb.write_string(href)
            sb.write_char('>')
          } else {
            sb.write_char('[')
            sb.write_string(label)
            sb.write_string("](")
            sb.write_string(href)
            sb.write_char(')')
          }
        }
        "img" => {
          let src = get_attr(el, "src").unwrap_or("")
          if !src.is_empty() {
            let alt = normalize_whitespace(get_attr(el, "alt").unwrap_or(""))
            sb.write_string("![")
            sb.write_string(alt)
            sb.write_string("](")
            sb.write_string(src)
            sb.write_char(')')
          }
        }
        "table" => render_gfm_table(el, sb)
        "script" | "style" | "noscript" => ()
        _ =>
          for child in el.children {
            render_md_node(child, sb, list_depth, in_pre)
          }
      }
  }
}

///|
fn render_inline_children(el : ElementData) -> String {
  let sb = StringBuilder()
  for child in el.children {
    render_md_node(child, sb, 0, false)
  }
  sb.to_string()
}

///|
fn render_list(
  el : ElementData,
  sb : StringBuilder,
  depth : Int32,
  ordered : Bool,
) -> Unit {
  if depth == 0 {
    ensure_block_break(sb)
  } else {
    ensure_single_newline(sb)
  }
  let mut idx = 1
  for child in el.children {
    match child {
      Element(li) =>
        if li.tag == "li" {
          let indent = repeat_spaces(depth * 2)
          let prefix = if ordered { idx.to_string() + ". " } else { "- " }
          // Render inline text first, then any nested lists
          let text_sb = StringBuilder()
          let nested_lists : Array[ElementData] = []
          for sub in li.children {
            match sub {
              Element(c) =>
                if c.tag == "ul" || c.tag == "ol" {
                  nested_lists.push(c)
                } else {
                  render_md_node(sub, text_sb, depth + 1, false)
                }
              Text(_) => render_md_node(sub, text_sb, depth + 1, false)
            }
          }
          let item_text = normalize_whitespace(text_sb.to_string())
          if !item_text.is_empty() || !nested_lists.is_empty() {
            sb.write_string(indent)
            sb.write_string(prefix)
            sb.write_string(item_text)
            sb.write_char('\n')
            for nl in nested_lists {
              render_list(nl, sb, depth + 1, nl.tag == "ol")
            }
            idx += 1
          }
        }
      Text(_) => ()
    }
  }
  if depth == 0 {
    sb.write_char('\n')
  }
}

///|
fn render_gfm_table(table : ElementData, sb : StringBuilder) -> Unit {
  let rows : Array[ElementData] = []
  collect_by_tag(Element(table), "tr", rows)
  if rows.is_empty() {
    return
  }
  let grid : Array[Array[String]] = []
  let mut max_cols = 0
  for row in rows {
    let cells : Array[String] = []
    for child in row.children {
      match child {
        Element(c) =>
          if c.tag == "th" || c.tag == "td" {
            let cell_md = normalize_whitespace(render_inline_children(c))
            cells.push(escape_table_pipe(cell_md))
          }
        Text(_) => ()
      }
    }
    if !cells.is_empty() {
      if cells.length() > max_cols {
        max_cols = cells.length()
      }
      grid.push(cells)
    }
  }
  if grid.is_empty() || max_cols == 0 {
    return
  }
  ensure_block_break(sb)
  // Header row
  write_table_row(sb, grid[0], max_cols)
  // Separator row
  sb.write_char('|')
  for _c = 0; _c < max_cols; _c = _c + 1 {
    sb.write_string(" --- |")
  }
  sb.write_char('\n')
  // Data rows
  for r = 1; r < grid.length(); r = r + 1 {
    write_table_row(sb, grid[r], max_cols)
  }
  sb.write_char('\n')
}

///|
fn write_table_row(
  sb : StringBuilder,
  row : Array[String],
  max_cols : Int32,
) -> Unit {
  sb.write_char('|')
  for c = 0; c < max_cols; c = c + 1 {
    let val = if c < row.length() { row[c] } else { "" }
    sb.write_char(' ')
    sb.write_string(val)
    sb.write_string(" |")
  }
  sb.write_char('\n')
}

///|
fn escape_table_pipe(s : String) -> String {
  let sb = StringBuilder()
  for ch in s {
    if ch == '|' {
      sb.write_string("\\|")
    } else {
      sb.write_char(ch)
    }
  }
  sb.to_string()
}

///|
fn heading_level(tag : String) -> Int32 {
  match tag {
    "h1" => 1
    "h2" => 2
    "h3" => 3
    "h4" => 4
    "h5" => 5
    _ => 6
  }
}

///|
fn detect_code_language(pre : ElementData) -> String {
  let from_pre = extract_lang_from_class(get_attr(pre, "class").unwrap_or(""))
  if !from_pre.is_empty() {
    return from_pre
  }
  match find_first_by_tag(Element(pre), "code") {
    Some(code_el) =>
      extract_lang_from_class(get_attr(code_el, "class").unwrap_or(""))
    None => ""
  }
}

///|
fn extract_lang_from_class(cls : String) -> String {
  if cls.is_empty() {
    return ""
  }
  let tokens = split_ascii_words(cls)
  let prefixes = ["language-", "lang-", "highlight-source-", "brush:"]
  for tok in tokens {
    let low = tok.to_lower()
    for p in prefixes {
      if low.has_prefix(p) && low.char_length() > p.char_length() {
        let chars = low.to_array()
        return slice_chars(chars, p.char_length(), chars.length())
      }
    }
  }
  ""
}

///|
fn split_ascii_words(s : String) -> Array[String] {
  let out : Array[String] = []
  let cur = StringBuilder()
  for ch in s {
    if is_whitespace_char(ch) {
      let w = cur.to_string()
      if !w.is_empty() {
        out.push(w)
        cur.reset()
      }
    } else {
      cur.write_char(ch)
    }
  }
  let tail = cur.to_string()
  if !tail.is_empty() {
    out.push(tail)
  }
  out
}

///|
fn extract_pre_text(el : ElementData) -> String {
  let sb = StringBuilder()
  collect_pre_text(Element(el), sb)
  sb.to_string()
}

///|
fn collect_pre_text(node : DomNode, sb : StringBuilder) -> Unit {
  match node {
    Text(s) => sb.write_string(s)
    Element(el) =>
      if el.tag == "br" {
        sb.write_char('\n')
      } else {
        for child in el.children {
          collect_pre_text(child, sb)
        }
      }
  }
}

///|
fn collapse_inline_whitespace(s : String) -> String {
  let sb = StringBuilder()
  let mut prev_ws = false
  for ch in s {
    if is_whitespace_char(ch) {
      if !prev_ws {
        sb.write_char(' ')
        prev_ws = true
      }
    } else {
      sb.write_char(ch)
      prev_ws = false
    }
  }
  sb.to_string()
}

///|
fn ensure_block_break(sb : StringBuilder) -> Unit {
  let cur = sb.to_string()
  if cur.is_empty() || cur.has_suffix("\n\n") {
    return
  }
  if cur.has_suffix("\n") {
    sb.write_char('\n')
  } else {
    sb.write_string("\n\n")
  }
}

///|
fn ensure_single_newline(sb : StringBuilder) -> Unit {
  let cur = sb.to_string()
  if cur.is_empty() || cur.has_suffix("\n") {
    return
  }
  sb.write_char('\n')
}

///|
fn repeat_spaces(n : Int32) -> String {
  let sb = StringBuilder()
  for _i = 0; _i < n; _i = _i + 1 {
    sb.write_char(' ')
  }
  sb.to_string()
}

///|
fn split_lines(s : String) -> Array[String] {
  let out : Array[String] = []
  let cur = StringBuilder()
  let chars = s.to_array()
  let mut i = 0
  while i < chars.length() {
    let ch = chars[i]
    if ch == '\r' {
      out.push(cur.to_string())
      cur.reset()
      if i + 1 < chars.length() && chars[i + 1] == '\n' {
        i += 2
      } else {
        i += 1
      }
    } else if ch == '\n' {
      out.push(cur.to_string())
      cur.reset()
      i += 1
    } else {
      cur.write_char(ch)
      i += 1
    }
  }
  out.push(cur.to_string())
  out
}

///|
fn trim_leading_trailing_blank_lines(s : String) -> String {
  let lines = split_lines(s)
  let mut lo = 0
  let mut hi = lines.length()
  while lo < hi && normalize_whitespace(lines[lo]).is_empty() {
    lo += 1
  }
  while hi > lo && normalize_whitespace(lines[hi - 1]).is_empty() {
    hi -= 1
  }
  let sb = StringBuilder()
  for i = lo; i < hi; i = i + 1 {
    if i > lo {
      sb.write_char('\n')
    }
    sb.write_string(lines[i])
  }
  sb.to_string()
}

///|
fn normalize_markdown(raw : String) -> String {
  let lines = split_lines(raw)
  let out : Array[String] = []
  let mut blank_run = 0
  let mut in_fence = false
  for line in lines {
    let trimmed_right = trim_trailing_spaces(line)
    let is_fence = trimmed_right.has_prefix("```") ||
      trimmed_right.has_prefix("````")
    if is_fence {
      in_fence = !in_fence
      blank_run = 0
      out.push(trimmed_right)
      continue
    }
    if in_fence {
      out.push(trimmed_right)
      continue
    }
    let clean_line = if trimmed_right.has_prefix("  ") ||
      trimmed_right.has_prefix("- ") ||
      trimmed_right.has_prefix("> ") {
      trimmed_right
    } else {
      trim_leading_spaces(trimmed_right)
    }
    if clean_line.is_empty() {
      blank_run += 1
      if blank_run <= 1 && !out.is_empty() {
        out.push("")
      }
    } else {
      blank_run = 0
      out.push(clean_line)
    }
  }
  while !out.is_empty() && out[out.length() - 1].is_empty() {
    let _ = out.pop()
  }
  let sb = StringBuilder()
  for i = 0; i < out.length(); i = i + 1 {
    if i > 0 {
      sb.write_char('\n')
    }
    sb.write_string(out[i])
  }
  sb.to_string()
}

///|
fn trim_trailing_spaces(s : String) -> String {
  let chars = s.to_array()
  let mut hi = chars.length()
  while hi > 0 && (chars[hi - 1] == ' ' || chars[hi - 1] == '\t') {
    hi -= 1
  }
  slice_chars(chars, 0, hi)
}

///|
fn trim_leading_spaces(s : String) -> String {
  let chars = s.to_array()
  let mut lo = 0
  while lo < chars.length() && (chars[lo] == ' ' || chars[lo] == '\t') {
    lo += 1
  }
  slice_chars(chars, lo, chars.length())
}
