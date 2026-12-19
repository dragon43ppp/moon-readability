///|
/// Extracts the main article, metadata, clean HTML, plain text, LLM-ready Markdown,
/// and token-compression statistics from an HTML document using default options.
pub fn parse(html : String, base_url? : String) -> Article? {
  let defaults = ReadabilityOptions::default()
  let opts : ReadabilityOptions = { ..defaults, base_url, }
  parse_with_options(html, opts)
}

///|
/// Extracts the main article from an HTML document with custom `ReadabilityOptions`.
pub fn parse_with_options(
  html : String,
  options : ReadabilityOptions,
) -> Article? {
  if trim_ascii_whitespace(html).is_empty() {
    return None
  }
  let doc = parse_html(html)
  let metadata = extract_metadata(doc)
  match extract_article_element(doc, metadata, options) {
    None => None
    Some((article_el, pass_used)) => {
      let markdown = dom_to_markdown(Element(article_el))
      // After Markdown captured code language classes, strip remaining code classes unless keep_classes
      if !options.keep_classes {
        strip_remaining_code_classes(article_el)
      }
      let content_html = serialize_html(Element(article_el))
      let text_content = normalize_article_text(element_text(article_el))
      if text_content.is_empty() && markdown.is_empty() {
        return None
      }
      let excerpt = match metadata.excerpt {
        Some(e) => Some(e)
        None => first_paragraph_excerpt(article_el)
      }
      let stats = compute_token_stats(
        html, content_html, markdown, text_content,
      )
      Some({
        title: metadata.title,
        byline: metadata.byline,
        excerpt,
        site_name: metadata.site_name,
        published_time: metadata.published_time,
        lang: metadata.lang,
        dir: metadata.dir,
        content_html,
        text_content,
        markdown,
        length: text_content.char_length(),
        stats,
        pass_used,
      })
    }
  }
}

///|
/// Convenience helper for AI Agents & RAG pipelines: extracts the article and formats it as a
/// self-contained Markdown document with `# Title` header and optional author/date front-line.
pub fn extract_markdown(html : String, base_url? : String) -> String? {
  match parse(html, base_url?) {
    None => None
    Some(article) => {
      let sb = StringBuilder()
      if !article.title.is_empty() {
        sb.write_string("# ")
        sb.write_string(article.title)
        sb.write_string("\n\n")
      }
      let meta_parts : Array[String] = []
      match article.byline {
        Some(b) => meta_parts.push("By " + b)
        None => ()
      }
      match article.site_name {
        Some(s) => meta_parts.push(s)
        None => ()
      }
      match article.published_time {
        Some(t) => meta_parts.push(t)
        None => ()
      }
      if !meta_parts.is_empty() {
        sb.write_char('*')
        for i = 0; i < meta_parts.length(); i = i + 1 {
          if i > 0 {
            sb.write_string(" \u{00B7} ")
          }
          sb.write_string(meta_parts[i])
        }
        sb.write_string("*\n\n")
      }
      sb.write_string(article.markdown)
      Some(normalize_markdown(sb.to_string()))
    }
  }
}

///|
fn strip_remaining_code_classes(el : ElementData) -> Unit {
  if el.tag == "code" || el.tag == "pre" {
    remove_attr(el, "class")
  }
  for child in el.children {
    match child {
      Element(c) => strip_remaining_code_classes(c)
      Text(_) => ()
    }
  }
}

///|
fn first_paragraph_excerpt(el : ElementData) -> String? {
  let ps : Array[ElementData] = []
  collect_by_tag(Element(el), "p", ps)
  for p in ps {
    let txt = normalize_whitespace(element_text(p))
    if txt.char_length() >= 20 {
      return Some(txt)
    }
  }
  None
}

///|
fn normalize_article_text(raw : String) -> String {
  let lines = split_lines(raw)
  let out : Array[String] = []
  for line in lines {
    let clean = normalize_whitespace(line)
    if !clean.is_empty() {
      out.push(clean)
    }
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
