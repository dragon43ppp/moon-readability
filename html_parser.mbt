///|
/// Parses an HTML5 string into a tolerant DOM tree rooted at an artificial `#document` element.
/// Handles void tags, implicit closing (`<p>`, `<li>`, `<tr>`, `<td>`, `<th>`, `<dt>`, `<dd>`),
/// raw-text elements (`<script>`, `<style>`, `<title>`, `<textarea>`), comments, DOCTYPE,
/// and entity decoding with zero external dependencies.
pub fn parse_html(html : String) -> DomNode {
  let chars = html.to_array()
  let n = chars.length()
  let root : ElementData = { tag: "#document", attrs: [], children: [], }
  let stack : Array[ElementData] = [root]
  let mut i = 0

  while i < n {
    let ch = chars[i]
    if ch != '<' {
      let start = i
      while i < n && chars[i] != '<' {
        i += 1
      }
      let raw = slice_chars(chars, start, i)
      let decoded = decode_html_entities(raw)
      if !decoded.is_empty() {
        append_text(stack[stack.length() - 1], decoded)
      }
      continue
    }

    // Check special constructs starting with '<'
    if i + 1 >= n {
      append_text(stack[stack.length() - 1], "<")
      break
    }
    let next = chars[i + 1]

    // Comment <!-- ... --> or DOCTYPE / CDATA <! ... >
    if next == '!' {
      if starts_with_at(chars, i, "<!--") {
        let close = find_substring_at(chars, i + 4, "-->")
        i = if close >= 0 { close + 3 } else { n }
        continue
      }
      if starts_with_ci_at(chars, i, "<![cdata[") {
        let close = find_substring_at(chars, i + 9, "]]>")
        if close >= 0 {
          let cdata = slice_chars(chars, i + 9, close)
          if !cdata.is_empty() {
            append_text(stack[stack.length() - 1], cdata)
          }
          i = close + 3
        } else {
          i = n
        }
        continue
      }
      // DOCTYPE or other declaration: skip until '>'
      let gt = find_char_at(chars, i + 2, '>')
      i = if gt >= 0 { gt + 1 } else { n }
      continue
    }

    // Processing instruction <? ... ?>
    if next == '?' {
      let gt = find_char_at(chars, i + 2, '>')
      i = if gt >= 0 { gt + 1 } else { n }
      continue
    }

    // Closing tag </tag ... >
    if next == '/' {
      let mut j = i + 2
      while j < n && is_ascii_space(chars[j]) {
        j += 1
      }
      let name_start = j
      while j < n && is_tag_name_char(chars[j]) {
        j += 1
      }
      let close_tag = slice_chars(chars, name_start, j).to_lower()
      let gt = find_char_at(chars, j, '>')
      i = if gt >= 0 { gt + 1 } else { n }
      if !close_tag.is_empty() {
        pop_to_matching_tag(stack, close_tag)
      }
      continue
    }

    // Must start with ASCII alpha to be a valid start tag; otherwise treat '<' as text
    if !is_ascii_alpha(next) {
      append_text(stack[stack.length() - 1], "<")
      i += 1
      continue
    }

    // Start tag <tag attr="val" ...>
    let name_start = i + 1
    let mut j = name_start
    while j < n && is_tag_name_char(chars[j]) {
      j += 1
    }
    let tag = slice_chars(chars, name_start, j).to_lower()
    let attrs : Array[(String, String)] = []
    let mut self_closing = false

    while j < n {
      while j < n && is_ascii_space(chars[j]) {
        j += 1
      }
      if j >= n {
        break
      }
      if chars[j] == '>' {
        j += 1
        break
      }
      if chars[j] == '/' {
        if j + 1 < n && chars[j + 1] == '>' {
          self_closing = true
          j += 2
          break
        }
        j += 1
        continue
      }
      // Parse attribute name
      let attr_start = j
      while j < n &&
            !is_ascii_space(chars[j]) &&
            chars[j] != '=' &&
            chars[j] != '>' &&
            chars[j] != '/' {
        j += 1
      }
      if j == attr_start {
        j += 1
        continue
      }
      let attr_name = slice_chars(chars, attr_start, j).to_lower()
      while j < n && is_ascii_space(chars[j]) {
        j += 1
      }
      let mut attr_val = ""
      if j < n && chars[j] == '=' {
        j += 1
        while j < n && is_ascii_space(chars[j]) {
          j += 1
        }
        if j < n && (chars[j] == '"' || chars[j] == '\'') {
          let quote = chars[j]
          j += 1
          let val_start = j
          while j < n && chars[j] != quote {
            j += 1
          }
          attr_val = decode_html_entities(slice_chars(chars, val_start, j))
          if j < n && chars[j] == quote {
            j += 1
          }
        } else {
          let val_start = j
          while j < n && !is_ascii_space(chars[j]) && chars[j] != '>' {
            if chars[j] == '/' && j + 1 < n && chars[j + 1] == '>' {
              break
            }
            j += 1
          }
          attr_val = decode_html_entities(slice_chars(chars, val_start, j))
        }
      }
      set_attr_in_list(attrs, attr_name, attr_val)
    }

    i = j
    apply_implicit_closes(stack, tag)
    let elem : ElementData = { tag, attrs, children: [], }
    stack[stack.length() - 1].children.push(Element(elem))

    if is_void_tag(tag) || self_closing {
      continue
    }

    // Raw-text / RCDATA elements: consume directly until matching closing tag
    if is_raw_text_tag(tag) {
      let end_marker = "</" + tag
      let close_pos = find_closing_raw_tag(chars, i, end_marker)
      if close_pos >= 0 {
        let raw_inner = slice_chars(chars, i, close_pos)
        let inner_text = if tag == "title" || tag == "textarea" {
          decode_html_entities(raw_inner)
        } else {
          raw_inner
        }
        if !inner_text.is_empty() {
          elem.children.push(Text(inner_text))
        }
        let gt = find_char_at(chars, close_pos + end_marker.length(), '>')
        i = if gt >= 0 { gt + 1 } else { n }
      } else {
        let raw_inner = slice_chars(chars, i, n)
        if !raw_inner.is_empty() {
          elem.children.push(Text(raw_inner))
        }
        i = n
      }
      continue
    }

    stack.push(elem)
  }

  Element(root)
}

///|
fn append_text(parent : ElementData, text : String) -> Unit {
  if !parent.children.is_empty() {
    let last_idx = parent.children.length() - 1
    match parent.children[last_idx] {
      Text(prev) => {
        parent.children[last_idx] = Text(prev + text)
        return
      }
      _ => ()
    }
  }
  parent.children.push(Text(text))
}

///|
fn set_attr_in_list(
  attrs : Array[(String, String)],
  name : String,
  value : String,
) -> Unit {
  for idx = 0; idx < attrs.length(); idx = idx + 1 {
    if attrs[idx].0 == name {
      return
    }
  }
  attrs.push((name, value))
}

///|
fn pop_to_matching_tag(stack : Array[ElementData], close_tag : String) -> Unit {
  // Search backwards (never pop root at index 0)
  let mut match_idx = -1
  let mut k = stack.length() - 1
  while k >= 1 {
    if stack[k].tag == close_tag {
      match_idx = k
      break
    }
    k -= 1
  }
  if match_idx >= 1 {
    while stack.length() > match_idx {
      let _ = stack.pop()
    }
  }
}

///|
fn apply_implicit_closes(stack : Array[ElementData], opening : String) -> Unit {
  if stack.length() <= 1 {
    return
  }
  let top = stack[stack.length() - 1].tag
  // Opening a block element closes an open <p>
  if top == "p" && is_p_closing_tag(opening) {
    let _ = stack.pop()
    return
  }
  // <li> closes previous open <li> up to nearest <ul>/<ol>/<menu>
  if opening == "li" {
    let mut k = stack.length() - 1
    while k >= 1 {
      let t = stack[k].tag
      if t == "li" {
        while stack.length() > k {
          let _ = stack.pop()
        }
        return
      }
      if t == "ul" || t == "ol" || t == "menu" {
        return
      }
      k -= 1
    }
  }
  // <dt>/<dd> close sibling <dt>/<dd>
  if opening == "dt" || opening == "dd" {
    let mut k = stack.length() - 1
    while k >= 1 {
      let t = stack[k].tag
      if t == "dt" || t == "dd" {
        while stack.length() > k {
          let _ = stack.pop()
        }
        return
      }
      if t == "dl" {
        return
      }
      k -= 1
    }
  }
  // <td>/<th> close sibling <td>/<th> inside same <tr>
  if opening == "td" || opening == "th" {
    let mut k = stack.length() - 1
    while k >= 1 {
      let t = stack[k].tag
      if t == "td" || t == "th" {
        while stack.length() > k {
          let _ = stack.pop()
        }
        return
      }
      if t == "tr" || t == "table" {
        return
      }
      k -= 1
    }
  }
  // <tr> closes previous <tr> inside same table
  if opening == "tr" {
    let mut k = stack.length() - 1
    while k >= 1 {
      let t = stack[k].tag
      if t == "tr" {
        while stack.length() > k {
          let _ = stack.pop()
        }
        return
      }
      if t == "table" || t == "tbody" || t == "thead" || t == "tfoot" {
        return
      }
      k -= 1
    }
  }
  // <option> closes previous <option>
  if opening == "option" && top == "option" {
    let _ = stack.pop()
  }
  // <head> closed implicitly when <body> starts
  if opening == "body" {
    pop_to_matching_tag(stack, "head")
  }
}

///|
fn is_p_closing_tag(tag : String) -> Bool {
  match tag {
    "address"
    | "article"
    | "aside"
    | "blockquote"
    | "details"
    | "div"
    | "dl"
    | "fieldset"
    | "figcaption"
    | "figure"
    | "footer"
    | "form"
    | "h1"
    | "h2"
    | "h3"
    | "h4"
    | "h5"
    | "h6"
    | "header"
    | "hgroup"
    | "hr"
    | "main"
    | "menu"
    | "nav"
    | "ol"
    | "p"
    | "pre"
    | "search"
    | "section"
    | "table"
    | "ul" => true
    _ => false
  }
}

///|
fn is_void_tag(tag : String) -> Bool {
  match tag {
    "area"
    | "base"
    | "br"
    | "col"
    | "embed"
    | "hr"
    | "img"
    | "input"
    | "link"
    | "meta"
    | "param"
    | "source"
    | "track"
    | "wbr" => true
    _ => false
  }
}

///|
fn is_raw_text_tag(tag : String) -> Bool {
  match tag {
    "script"
    | "style"
    | "textarea"
    | "title"
    | "xmp"
    | "noembed"
    | "noframes" => true
    _ => false
  }
}

///|
fn is_ascii_space(ch : Char) -> Bool {
  ch == ' ' || ch == '\t' || ch == '\n' || ch == '\r' || ch == '\u{000C}'
}

///|
fn is_tag_name_char(ch : Char) -> Bool {
  is_ascii_alnum(ch) || ch == '-' || ch == ':' || ch == '_'
}

///|
fn starts_with_at(chars : Array[Char], pos : Int32, pattern : String) -> Bool {
  let pat = pattern.to_array()
  if pos + pat.length() > chars.length() {
    return false
  }
  for k = 0; k < pat.length(); k = k + 1 {
    if chars[pos + k] != pat[k] {
      return false
    }
  }
  true
}

///|
fn starts_with_ci_at(
  chars : Array[Char],
  pos : Int32,
  pattern : String,
) -> Bool {
  let pat = pattern.to_array()
  if pos + pat.length() > chars.length() {
    return false
  }
  for k = 0; k < pat.length(); k = k + 1 {
    if ascii_to_lower(chars[pos + k]) != ascii_to_lower(pat[k]) {
      return false
    }
  }
  true
}

///|
fn find_char_at(chars : Array[Char], start : Int32, target : Char) -> Int32 {
  for i = start; i < chars.length(); i = i + 1 {
    if chars[i] == target {
      return i
    }
  }
  -1
}

///|
fn find_substring_at(
  chars : Array[Char],
  start : Int32,
  pattern : String,
) -> Int32 {
  let pat = pattern.to_array()
  let m = pat.length()
  if m == 0 {
    return start
  }
  let limit = chars.length() - m
  for i = start; i <= limit; i = i + 1 {
    let mut ok = true
    for k = 0; k < m; k = k + 1 {
      if chars[i + k] != pat[k] {
        ok = false
        break
      }
    }
    if ok {
      return i
    }
  }
  -1
}

///|
fn find_closing_raw_tag(
  chars : Array[Char],
  start : Int32,
  end_marker : String,
) -> Int32 {
  let pat = end_marker.to_array()
  let m = pat.length()
  let n = chars.length()
  let limit = n - m
  for i = start; i <= limit; i = i + 1 {
    let mut ok = true
    for k = 0; k < m; k = k + 1 {
      if ascii_to_lower(chars[i + k]) != ascii_to_lower(pat[k]) {
        ok = false
        break
      }
    }
    if ok {
      let after = i + m
      if after >= n ||
        chars[after] == '>' ||
        is_ascii_space(chars[after]) ||
        chars[after] == '/' {
        return i
      }
    }
  }
  -1
}

///|
/// Serializes a DOM node back to clean HTML5 markup.
pub fn serialize_html(node : DomNode) -> String {
  let sb = StringBuilder()
  write_html_node(sb, node)
  sb.to_string()
}

///|
/// Serializes only the child nodes of an element to HTML5 markup.
pub fn serialize_inner_html(el : ElementData) -> String {
  let sb = StringBuilder()
  for child in el.children {
    write_html_node(sb, child)
  }
  sb.to_string()
}

///|
fn write_html_node(sb : StringBuilder, node : DomNode) -> Unit {
  match node {
    Text(s) => sb.write_string(escape_html_text(s))
    Element(el) => {
      if el.tag == "#document" {
        for child in el.children {
          write_html_node(sb, child)
        }
        return
      }
      sb.write_char('<')
      sb.write_string(el.tag)
      for kv in el.attrs {
        sb.write_char(' ')
        sb.write_string(kv.0)
        sb.write_string("=\"")
        sb.write_string(escape_html_attr(kv.1))
        sb.write_char('"')
      }
      sb.write_char('>')
      if is_void_tag(el.tag) {
        return
      }
      if is_raw_text_tag(el.tag) {
        for child in el.children {
          match child {
            Text(raw) => sb.write_string(raw)
            Element(_) => write_html_node(sb, child)
          }
        }
      } else {
        for child in el.children {
          write_html_node(sb, child)
        }
      }
      sb.write_string("</")
      sb.write_string(el.tag)
      sb.write_char('>')
    }
  }
}

///|
/// Returns the value of attribute `name` (case-insensitive) on an element, if present.
pub fn get_attr(el : ElementData, name : String) -> String? {
  let target = name.to_lower()
  for kv in el.attrs {
    if kv.0 == target {
      return Some(kv.1)
    }
  }
  None
}

///|
/// Inserts or updates attribute `name` on an element.
pub fn set_attr(el : ElementData, name : String, value : String) -> Unit {
  let target = name.to_lower()
  for i = 0; i < el.attrs.length(); i = i + 1 {
    if el.attrs[i].0 == target {
      el.attrs[i] = (target, value)
      return
    }
  }
  el.attrs.push((target, value))
}

///|
/// Removes attribute `name` from an element if present.
pub fn remove_attr(el : ElementData, name : String) -> Unit {
  let target = name.to_lower()
  let mut i = 0
  while i < el.attrs.length() {
    if el.attrs[i].0 == target {
      let _ = el.attrs.remove(i)
    } else {
      i += 1
    }
  }
}

///|
/// Deep-clones a `DomNode` so extraction passes can mutate DOM trees safely without side effects.
pub fn clone_node(node : DomNode) -> DomNode {
  match node {
    Text(s) => Text(s)
    Element(el) => Element(clone_element(el))
  }
}

///|
/// Deep-clones an `ElementData`.
pub fn clone_element(el : ElementData) -> ElementData {
  let attrs : Array[(String, String)] = []
  for kv in el.attrs {
    attrs.push((kv.0, kv.1))
  }
  let children : Array[DomNode] = []
  for child in el.children {
    children.push(clone_node(child))
  }
  { tag: el.tag, attrs, children, }
}

///|
/// Extracts concatenated raw text content from a DOM subtree.
pub fn node_text(node : DomNode) -> String {
  let sb = StringBuilder()
  collect_node_text(node, sb)
  sb.to_string()
}

///|
/// Extracts concatenated raw text content from an element subtree.
pub fn element_text(el : ElementData) -> String {
  let sb = StringBuilder()
  for child in el.children {
    collect_node_text(child, sb)
  }
  sb.to_string()
}

///|
fn collect_node_text(node : DomNode, sb : StringBuilder) -> Unit {
  match node {
    Text(s) => sb.write_string(s)
    Element(el) => {
      if el.tag == "script" || el.tag == "style" {
        return
      }
      if el.tag == "br" {
        sb.write_char('\n')
        return
      }
      for child in el.children {
        collect_node_text(child, sb)
      }
      if is_block_text_break(el.tag) {
        sb.write_char('\n')
      }
    }
  }
}

///|
fn is_block_text_break(tag : String) -> Bool {
  match tag {
    "p"
    | "div"
    | "h1"
    | "h2"
    | "h3"
    | "h4"
    | "h5"
    | "h6"
    | "li"
    | "tr"
    | "blockquote"
    | "pre"
    | "section"
    | "article"
    | "hr" => true
    _ => false
  }
}

///|
/// Finds the first descendant element matching `tag` in document order.
fn find_first_by_tag(node : DomNode, tag : String) -> ElementData? {
  match node {
    Text(_) => None
    Element(el) => {
      if el.tag == tag {
        return Some(el)
      }
      for child in el.children {
        match find_first_by_tag(child, tag) {
          Some(found) => return Some(found)
          None => ()
        }
      }
      None
    }
  }
}

///|
/// Collects all descendant elements matching `tag` in document order.
fn collect_by_tag(
  node : DomNode,
  tag : String,
  out : Array[ElementData],
) -> Unit {
  match node {
    Text(_) => ()
    Element(el) => {
      if el.tag == tag {
        out.push(el)
      }
      for child in el.children {
        collect_by_tag(child, tag, out)
      }
    }
  }
}
