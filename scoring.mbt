///|
/// Internal flags controlling each pass of Mozilla Readability's multi-pass fallback algorithm.
priv struct ExtractionFlags {
  strip_unlikelys : Bool
  weight_classes : Bool
  clean_conditionally : Bool
}

///|
/// Fast heuristic pre-check estimating whether an HTML document contains a readerable article,
/// following Mozilla Readability's `isProbablyReaderable` algorithm with CJK awareness.
pub fn is_probably_readerable(
  html : String,
  options~ : ReaderableOptions = ReaderableOptions::default(),
) -> Bool {
  let doc = parse_html(html)
  is_probably_readerable_doc(doc, options)
}

///|
/// Runs the `is_probably_readerable` heuristic on an already-parsed DOM tree.
pub fn is_probably_readerable_doc(
  doc : DomNode,
  options : ReaderableOptions,
) -> Bool {
  let score = Ref(0.0)
  walk_readerable(doc, options, score)
  score.val >= options.min_score
}

///|
fn walk_readerable(
  node : DomNode,
  options : ReaderableOptions,
  score : Ref[Double],
) -> Unit {
  if score.val >= options.min_score {
    return
  }
  match node {
    Text(_) => ()
    Element(el) => {
      if is_hidden_element(el) ||
        el.tag == "script" ||
        el.tag == "style" ||
        el.tag == "noscript" ||
        el.tag == "nav" ||
        el.tag == "footer" ||
        el.tag == "aside" {
        return
      }
      if is_unlikely_candidate(el) {
        return
      }
      let check_node = el.tag == "p" ||
        el.tag == "pre" ||
        el.tag == "article" ||
        (el.tag == "div" && has_direct_br(el))
      if check_node {
        let txt = normalize_whitespace(element_text(el))
        let len = effective_content_length(txt, true)
        if len >= options.min_content_length {
          let diff = (len - options.min_content_length).to_double()
          score.val = score.val + diff.sqrt()
          if score.val >= options.min_score {
            return
          }
        }
      }
      for child in el.children {
        walk_readerable(child, options, score)
      }
    }
  }
}

///|
fn has_direct_br(el : ElementData) -> Bool {
  for child in el.children {
    match child {
      Element(c) => if c.tag == "br" { return true }
      Text(_) => ()
    }
  }
  false
}

///|
/// Runs the full Mozilla Readability multi-pass extraction pipeline on a parsed DOM.
/// Returns `(cleaned_article_element, pass_used)` or `None` if no readable content exists.
fn extract_article_element(
  doc : DomNode,
  metadata : ArticleMetadata,
  options : ReadabilityOptions,
) -> (ElementData, Int32)? {
  let passes : Array[ExtractionFlags] = [
    { strip_unlikelys: true, weight_classes: true, clean_conditionally: true, },
    { strip_unlikelys: false, weight_classes: true, clean_conditionally: true, },
    {
      strip_unlikelys: false,
      weight_classes: false,
      clean_conditionally: true,
    },
    {
      strip_unlikelys: false,
      weight_classes: false,
      clean_conditionally: false,
    },
  ]

  let mut best_el : ElementData? = None
  let mut best_len = 0
  let mut best_pass = 0

  for pass_idx = 0; pass_idx < passes.length(); pass_idx = pass_idx + 1 {
    let flags = passes[pass_idx]
    let working_body = match find_first_by_tag(doc, "body") {
      Some(b) => clone_element(b)
      None =>
        match doc {
          Element(root) => clone_element(root)
          Text(s) => { tag: "div", attrs: [], children: [Text(s)], }
        }
    }
    working_body.tag = "div"
    match run_single_pass(working_body, metadata, options, flags) {
      Some(article_el) => {
        let txt = normalize_whitespace(element_text(article_el))
        let eff_len = effective_content_length(txt, options.cjk_aware)
        if eff_len >= options.char_threshold {
          return Some((article_el, pass_idx))
        }
        if eff_len > best_len {
          best_len = eff_len
          best_el = Some(article_el)
          best_pass = pass_idx
        }
      }
      None => ()
    }
  }

  match best_el {
    Some(el) => if best_len > 0 { Some((el, best_pass)) } else { None }
    None => None
  }
}

///|
fn run_single_pass(
  body : ElementData,
  metadata : ArticleMetadata,
  options : ReadabilityOptions,
  flags : ExtractionFlags,
) -> ElementData? {
  // 1. Prepare document: remove scripts/styles/hidden elements, normalize br/font
  prep_document(body, flags.strip_unlikelys)

  // 2. Strip unlikely boilerplate nodes when flag enabled
  if flags.strip_unlikelys {
    strip_unlikely_tree(body)
  }

  // 3. Convert phrasing-only <div> into <p>
  convert_divs_to_paragraphs(body)

  // 4. Index tree with parent pointers for O(1) ancestor scoring
  let nodes : Array[ElementData] = []
  let parents : Array[Int32] = []
  index_tree(body, -1, nodes, parents)

  // 5. Score elements and propagate to ancestors
  let scores : Map[Int32, Double] = Map([])
  for id = 0; id < nodes.length(); id = id + 1 {
    let el = nodes[id]
    if !is_scoreable_tag(el.tag) {
      continue
    }
    let parent_id = parents[id]
    if parent_id < 0 {
      continue
    }
    let txt = normalize_whitespace(element_text(el))
    let eff_len = effective_content_length(txt, options.cjk_aware)
    if eff_len < 25 {
      continue
    }
    let commas = count_clause_separators(txt, options.cjk_aware)
    let len_bonus = {
      let b = eff_len / 100
      if b > 3 {
        3
      } else {
        b
      }
    }
    let content_score = 1.0 + commas.to_double() + len_bonus.to_double()

    // Propagate up to 5 ancestor levels (parent=1, grandparent=2, level>=2 => level*3)
    let mut anc = parent_id
    let mut level = 0
    while anc >= 0 && level < 5 {
      if !scores.contains(anc) {
        scores[anc] = init_node_score(nodes[anc], flags.weight_classes)
      }
      let divider = if level == 0 {
        1.0
      } else if level == 1 {
        2.0
      } else {
        (level * 3).to_double()
      }
      let prev = scores.get(anc).unwrap_or(0.0)
      scores[anc] = prev + content_score / divider
      anc = parents[anc]
      level += 1
    }
  }

  // 6. Adjust candidate scores by link density and pick top N candidates
  let ranked : Array[(Int32, Double)] = []
  scores.each(fn(id, raw_score) {
    let ld = get_link_density(nodes[id])
    let final_score = raw_score * (1.0 - ld)
    scores[id] = final_score
    ranked.push((id, final_score))
  })

  if ranked.is_empty() {
    let fallback = clone_element(body)
    prep_article(fallback, metadata, options, flags)
    return Some(fallback)
  }

  // Sort descending by score (insertion sort on candidate list)
  sort_candidates_desc(ranked)

  let top_limit = if options.nb_top_candidates < ranked.length() {
    options.nb_top_candidates
  } else {
    ranked.length()
  }
  let mut top_id = ranked[0].0
  let mut top_score = ranked[0].1

  // If top candidate is the whole root div, look for a better focused child if one exists
  if top_id == 0 && top_limit > 1 {
    let second_id = ranked[1].0
    let second_score = ranked[1].1
    if second_score >= top_score * 0.65 && nodes[second_id].tag != "p" {
      top_id = second_id
      top_score = second_score
    }
  }

  // Walk upward if an immediate ancestor holds >=75% of top_score (captures multi-section wrappers)
  let mut cur_parent = parents[top_id]
  while cur_parent > 0 {
    let p_score = scores.get(cur_parent).unwrap_or(0.0)
    if p_score >= top_score * 0.75 && p_score > 0.0 {
      // Only promote if parent isn't dramatically noisier with links
      if get_link_density(nodes[cur_parent]) <= 0.3 {
        top_id = cur_parent
        top_score = p_score
        cur_parent = parents[top_id]
        continue
      }
    }
    break
  }

  // 7. Sibling inclusion around top_candidate
  let article_container : ElementData = {
    tag: "div",
    attrs: [("id", "readability-page-1")],
    children: [],
  }
  let top_parent_id = parents[top_id]
  if top_parent_id < 0 {
    article_container.children.push(Element(clone_element(nodes[top_id])))
  } else {
    let parent_el = nodes[top_parent_id]
    let top_el = nodes[top_id]
    let top_class = get_attr(top_el, "class").unwrap_or("")
    let sibling_threshold = {
      let t = top_score * 0.2
      if t > 10.0 {
        t
      } else {
        10.0
      }
    }
    // Map direct child ElementData -> indexed node id for fast score lookup
    let child_ids = direct_child_ids(top_parent_id, parents)
    let mut elem_cursor = 0
    for child in parent_el.children {
      match child {
        Text(_) => ()
        Element(sib) => {
          let sib_id = if elem_cursor < child_ids.length() {
            child_ids[elem_cursor]
          } else {
            -1
          }
          elem_cursor += 1
          let mut append = sib_id == top_id
          if !append && sib_id >= 0 {
            let mut bonus = 0.0
            let sib_class = get_attr(sib, "class").unwrap_or("")
            if !top_class.is_empty() && sib_class == top_class {
              bonus = top_score * 0.2
            }
            let sib_score = scores.get(sib_id).unwrap_or(0.0)
            if sib_score + bonus >= sibling_threshold {
              append = true
            } else if sib.tag == "p" {
              let ld = get_link_density(sib)
              let txt = normalize_whitespace(element_text(sib))
              let len = effective_content_length(txt, options.cjk_aware)
              if len >= 80 && ld < 0.25 {
                append = true
              } else if len > 0 &&
                len < 80 &&
                ld == 0.0 &&
                ends_with_sentence_punct(txt) {
                append = true
              }
            }
          }
          if append {
            let cloned = clone_element(sib)
            if !is_alter_to_div_exempt(cloned.tag) {
              cloned.tag = "div"
            }
            article_container.children.push(Element(cloned))
          }
        }
      }
    }
  }

  // 8. Clean and sanitize the extracted article container
  prep_article(article_container, metadata, options, flags)
  Some(article_container)
}

///|
fn index_tree(
  el : ElementData,
  parent_id : Int32,
  nodes : Array[ElementData],
  parents : Array[Int32],
) -> Unit {
  let my_id = nodes.length()
  nodes.push(el)
  parents.push(parent_id)
  for child in el.children {
    match child {
      Element(c) => index_tree(c, my_id, nodes, parents)
      Text(_) => ()
    }
  }
}

///|
fn direct_child_ids(parent_id : Int32, parents : Array[Int32]) -> Array[Int32] {
  let ids : Array[Int32] = []
  for id = 0; id < parents.length(); id = id + 1 {
    if parents[id] == parent_id {
      ids.push(id)
    }
  }
  ids
}

///|
fn sort_candidates_desc(arr : Array[(Int32, Double)]) -> Unit {
  let n = arr.length()
  for i = 1; i < n; i = i + 1 {
    let key = arr[i]
    let mut j = i - 1
    while j >= 0 && arr[j].1 < key.1 {
      arr[j + 1] = arr[j]
      j -= 1
    }
    arr[j + 1] = key
  }
}

///|
fn is_scoreable_tag(tag : String) -> Bool {
  match tag {
    "p" | "pre" | "td" | "blockquote" | "section" | "article" | "li" => true
    _ => false
  }
}

///|
fn is_alter_to_div_exempt(tag : String) -> Bool {
  match tag {
    "div"
    | "p"
    | "article"
    | "section"
    | "blockquote"
    | "pre"
    | "ul"
    | "ol"
    | "table"
    | "figure"
    | "h1"
    | "h2"
    | "h3"
    | "h4"
    | "h5"
    | "h6" => true
    _ => false
  }
}

///|
fn init_node_score(el : ElementData, weight_classes : Bool) -> Double {
  let base = match el.tag {
    "div" | "article" | "main" => 5.0
    "pre" | "td" | "blockquote" => 3.0
    "address" | "ol" | "ul" | "dl" | "dd" | "dt" | "li" | "form" => -3.0
    "h1" | "h2" | "h3" | "h4" | "h5" | "h6" | "th" => -5.0
    _ => 0.0
  }
  if weight_classes {
    base + get_class_weight(el)
  } else {
    base
  }
}

///|
fn get_class_weight(el : ElementData) -> Double {
  let mut weight = 0.0
  let cls = get_attr(el, "class").unwrap_or("").to_lower()
  let id = get_attr(el, "id").unwrap_or("").to_lower()
  if !cls.is_empty() {
    if is_negative_match(cls) {
      weight -= 25.0
    }
    if is_positive_match(cls) {
      weight += 25.0
    }
  }
  if !id.is_empty() {
    if is_negative_match(id) {
      weight -= 25.0
    }
    if is_positive_match(id) {
      weight += 25.0
    }
  }
  weight
}

///|
fn is_positive_match(s : String) -> Bool {
  contains_any_substr(s, [
    "article", "body", "content", "entry", "hentry", "h-entry", "main", "page", "post",
    "text", "blog", "story", "prose", "markdown", "rich_media_content", "post-content",
    "article-body",
  ])
}

///|
fn is_negative_match(s : String) -> Bool {
  contains_any_substr(s, [
    "-ad-", "hidden", "banner", "combx", "comment", "com-", "contact", "foot", "footer",
    "footnote", "gdpr", "masthead", "media", "meta", "outbrain", "promo", "related",
    "scroll", "share", "shoutbox", "sidebar", "skyscraper", "sponsor", "shopping",
    "tags", "tool", "widget", "nav", "menu", "cookie", "recommend", "newsletter",
    "subscribe", "breadcrumb", "popup", "modal",
  ])
}

///|
fn is_unlikely_candidate(el : ElementData) -> Bool {
  if el.tag == "body" || el.tag == "a" || el.tag == "html" || el.tag == "main" {
    return false
  }
  let role = get_attr(el, "role").unwrap_or("").to_lower()
  if role == "navigation" ||
    role == "banner" ||
    role == "complementary" ||
    role == "contentinfo" ||
    role == "dialog" ||
    role == "alertdialog" ||
    role == "search" ||
    role == "menu" ||
    role == "menubar" {
    return true
  }
  let cls = get_attr(el, "class").unwrap_or("").to_lower()
  let id = get_attr(el, "id").unwrap_or("").to_lower()
  let match_str = cls + " " + id
  if trim_ascii_whitespace(match_str).is_empty() {
    return false
  }
  let unlikely = contains_any_substr(match_str, [
    "-ad-", "ai2html", "banner", "breadcrumbs", "breadcrumb", "combx", "comment",
    "community", "cover-wrap", "disqus", "extra", "footer", "gdpr", "header", "legends",
    "menu", "related", "remark", "replies", "rss", "shoutbox", "sidebar", "skyscraper",
    "social", "sponsor", "supplemental", "ad-break", "agegate", "pagination", "pager",
    "popup", "yom-remote", "cookie", "newsletter", "subscribe", "share-bar", "sharebar",
    "toolbar", "promo", "recommend", "hot-list", "login-modal", "paywall",
  ])
  if !unlikely {
    return false
  }
  let ok_maybe = contains_any_substr(match_str, [
    "article", "body", "column", "content", "main", "shadow", "post-body", "entry-content",
    "prose", "markdown-body", "rich_media_content",
  ])
  !ok_maybe
}

///|
fn is_hidden_element(el : ElementData) -> Bool {
  match get_attr(el, "hidden") {
    Some(_) => return true
    None => ()
  }
  match get_attr(el, "aria-hidden") {
    Some(v) => if v.to_lower() == "true" { return true }
    None => ()
  }
  match get_attr(el, "style") {
    Some(st) => {
      let compact = strip_all_spaces(st.to_lower())
      if compact.contains("display:none") ||
        compact.contains("visibility:hidden") {
        return true
      }
    }
    None => ()
  }
  false
}

///|
fn strip_all_spaces(s : String) -> String {
  let sb = StringBuilder()
  for ch in s {
    if !is_whitespace_char(ch) {
      sb.write_char(ch)
    }
  }
  sb.to_string()
}

///|
fn prep_document(el : ElementData, strip_hidden : Bool) -> Unit {
  let kept : Array[DomNode] = []
  for child in el.children {
    match child {
      Text(s) => kept.push(Text(s))
      Element(c) => {
        if c.tag == "script" ||
          c.tag == "style" ||
          c.tag == "noscript" ||
          c.tag == "template" ||
          c.tag == "link" ||
          c.tag == "meta" ||
          c.tag == "dialog" ||
          c.tag == "svg" ||
          c.tag == "canvas" {
          continue
        }
        if strip_hidden && is_hidden_element(c) {
          continue
        }
        if c.tag == "font" {
          c.tag = "span"
        }
        prep_document(c, strip_hidden)
        kept.push(Element(c))
      }
    }
  }
  el.children.clear()
  for node in kept {
    el.children.push(node)
  }
  replace_double_brs(el)
}

///|
/// Converts consecutive `<br><br>` breaks inside `<div>` / `<p>` into paragraph blocks.
fn replace_double_brs(el : ElementData) -> Unit {
  if el.tag != "div" && el.tag != "section" && el.tag != "article" {
    return
  }
  let mut br_pairs = 0
  let n = el.children.length()
  let mut i = 0
  while i < n {
    if is_br_node(el.children[i]) {
      let mut j = i + 1
      while j < n && is_blank_text(el.children[j]) {
        j += 1
      }
      if j < n && is_br_node(el.children[j]) {
        br_pairs += 1
        i = j + 1
        continue
      }
    }
    i += 1
  }
  if br_pairs == 0 {
    return
  }
  // Split phrasing segments around <br><br> into <p> elements
  let new_children : Array[DomNode] = []
  let mut cur_p : Array[DomNode] = []
  let mut idx = 0
  while idx < n {
    let node = el.children[idx]
    if is_br_node(node) {
      let mut j = idx + 1
      while j < n && is_blank_text(el.children[j]) {
        j += 1
      }
      if j < n && is_br_node(el.children[j]) {
        if !cur_p.is_empty() {
          new_children.push(Element({ tag: "p", attrs: [], children: cur_p, }))
          cur_p = []
        }
        idx = j + 1
        while idx < n &&
              (is_br_node(el.children[idx]) || is_blank_text(el.children[idx])) {
          idx += 1
        }
        continue
      }
    }
    match node {
      Element(c) =>
        if is_block_container_tag(c.tag) {
          if !cur_p.is_empty() {
            new_children.push(
              Element({ tag: "p", attrs: [], children: cur_p, }),
            )
            cur_p = []
          }
          new_children.push(node)
        } else {
          cur_p.push(node)
        }
      Text(_) => cur_p.push(node)
    }
    idx += 1
  }
  if !cur_p.is_empty() {
    let p_el : ElementData = { tag: "p", attrs: [], children: cur_p, }
    if !normalize_whitespace(element_text(p_el)).is_empty() {
      new_children.push(Element(p_el))
    }
  }
  el.children.clear()
  for node in new_children {
    el.children.push(node)
  }
}

///|
fn is_br_node(node : DomNode) -> Bool {
  match node {
    Element(e) => e.tag == "br"
    Text(_) => false
  }
}

///|
fn is_blank_text(node : DomNode) -> Bool {
  match node {
    Text(s) => normalize_whitespace(s).is_empty()
    Element(_) => false
  }
}

///|
fn strip_unlikely_tree(el : ElementData) -> Unit {
  let kept : Array[DomNode] = []
  for child in el.children {
    match child {
      Text(s) => kept.push(Text(s))
      Element(c) => {
        if c.tag == "nav" ||
          c.tag == "footer" ||
          c.tag == "aside" ||
          c.tag == "button" ||
          c.tag == "input" ||
          c.tag == "select" ||
          c.tag == "textarea" {
          continue
        }
        if is_unlikely_candidate(c) {
          continue
        }
        strip_unlikely_tree(c)
        kept.push(Element(c))
      }
    }
  }
  el.children.clear()
  for node in kept {
    el.children.push(node)
  }
}

///|
fn convert_divs_to_paragraphs(el : ElementData) -> Unit {
  for child in el.children {
    match child {
      Element(c) => {
        convert_divs_to_paragraphs(c)
        if c.tag == "div" && !has_block_descendant(c) {
          let txt = normalize_whitespace(element_text(c))
          if !txt.is_empty() {
            c.tag = "p"
          }
        }
      }
      Text(_) => ()
    }
  }
}

///|
fn has_block_descendant(el : ElementData) -> Bool {
  for child in el.children {
    match child {
      Element(c) => {
        if is_block_container_tag(c.tag) {
          return true
        }
        if has_block_descendant(c) {
          return true
        }
      }
      Text(_) => ()
    }
  }
  false
}

///|
fn is_block_container_tag(tag : String) -> Bool {
  match tag {
    "blockquote"
    | "dl"
    | "div"
    | "img"
    | "ol"
    | "p"
    | "pre"
    | "table"
    | "ul"
    | "section"
    | "article"
    | "figure"
    | "h1"
    | "h2"
    | "h3"
    | "h4"
    | "h5"
    | "h6" => true
    _ => false
  }
}

///|
/// Computes ratio of anchor link text length to total element text length (`0.0..1.0`).
pub fn get_link_density(el : ElementData) -> Double {
  let total_len = normalize_whitespace(element_text(el)).char_length()
  if total_len == 0 {
    return 0.0
  }
  let link_len = Ref(0.0)
  collect_link_text_len(el, link_len)
  let ratio = link_len.val / total_len.to_double()
  if ratio > 1.0 {
    1.0
  } else {
    ratio
  }
}

///|
fn collect_link_text_len(el : ElementData, acc : Ref[Double]) -> Unit {
  for child in el.children {
    match child {
      Text(_) => ()
      Element(c) =>
        if c.tag == "a" {
          let href = get_attr(c, "href").unwrap_or("")
          let coeff = if href.has_prefix("#") { 0.3 } else { 1.0 }
          let len = normalize_whitespace(element_text(c)).char_length()
          acc.val = acc.val + len.to_double() * coeff
        } else {
          collect_link_text_len(c, acc)
        }
    }
  }
}

///|
fn ends_with_sentence_punct(s : String) -> Bool {
  let chars = s.to_array()
  if chars.is_empty() {
    return false
  }
  let last = chars[chars.length() - 1]
  last == '.' ||
  last == '!' ||
  last == '?' ||
  last == '。' ||
  last == '！' ||
  last == '？'
}

///|
/// Post-processes the selected article container: fixes lazy images, resolves URLs,
/// removes boilerplate tags/headers/forms, classifies data tables, applies conditional cleaning,
/// strips duplicate title headings, sanitizes attributes, and prunes empty nodes.
fn prep_article(
  article : ElementData,
  metadata : ArticleMetadata,
  options : ReadabilityOptions,
  flags : ExtractionFlags,
) -> Unit {
  if options.fix_lazy_images {
    fix_lazy_images_tree(article)
  }
  resolve_urls_tree(article, options.base_url)
  clean_unwanted_tags(article)
  if options.strip_duplicate_title && !metadata.title.is_empty() {
    strip_duplicate_title_heading(article, metadata.title)
  }
  if flags.clean_conditionally {
    clean_conditionally_tree(article, options, flags.weight_classes)
  }
  sanitize_attributes_tree(article, options.keep_classes)
  prune_empty_nodes(article)
}

///|
fn fix_lazy_images_tree(el : ElementData) -> Unit {
  if el.tag == "picture" {
    promote_picture_sources(el)
  }
  if el.tag == "img" {
    let cur_src = get_attr(el, "src").unwrap_or("")
    let is_placeholder = cur_src.is_empty() ||
      cur_src.has_prefix("data:image/svg") ||
      cur_src.has_prefix("data:image/gif") ||
      cur_src.contains("placeholder") ||
      cur_src.contains("spacer")
    if is_placeholder {
      let lazy_attrs = [
        "data-src", "data-original", "data-lazy-src", "data-actualsrc", "data-url",
      ]
      let mut promoted = false
      for attr in lazy_attrs {
        match get_attr(el, attr) {
          Some(v) => {
            let trimmed = trim_ascii_whitespace(v)
            if !trimmed.is_empty() {
              set_attr(el, "src", trimmed)
              promoted = true
              break
            }
          }
          None => ()
        }
      }
      if !promoted {
        let srcset = match get_attr(el, "data-srcset") {
          Some(v) => v
          None => get_attr(el, "srcset").unwrap_or("")
        }
        match select_best_srcset_url(srcset) {
          Some(best) => set_attr(el, "src", best)
          None => ()
        }
      }
    } else if !cur_src.has_prefix("data:") {
      // Upgrade low-res img src when a higher-resolution srcset is declared
      match get_attr(el, "srcset") {
        Some(ss) =>
          match select_best_srcset_url(ss) {
            Some(best) => set_attr(el, "src", best)
            None => ()
          }
        None => ()
      }
    }
  }
  for child in el.children {
    match child {
      Element(c) => fix_lazy_images_tree(c)
      Text(_) => ()
    }
  }
}

///|
fn resolve_urls_tree(el : ElementData, base_url : String?) -> Unit {
  if el.tag == "a" {
    match get_attr(el, "href") {
      Some(href) => {
        let resolved = resolve_url(href, base_url)
        if resolved.is_empty() {
          remove_attr(el, "href")
        } else {
          set_attr(el, "href", resolved)
        }
      }
      None => ()
    }
  } else if el.tag == "img" || el.tag == "source" || el.tag == "video" {
    match get_attr(el, "src") {
      Some(src) => {
        let resolved = resolve_url(src, base_url)
        if resolved.is_empty() {
          remove_attr(el, "src")
        } else {
          set_attr(el, "src", resolved)
        }
      }
      None => ()
    }
  }
  for child in el.children {
    match child {
      Element(c) => resolve_urls_tree(c, base_url)
      Text(_) => ()
    }
  }
}

///|
fn clean_unwanted_tags(el : ElementData) -> Unit {
  let kept : Array[DomNode] = []
  for child in el.children {
    match child {
      Text(s) => kept.push(Text(s))
      Element(c) => {
        if c.tag == "form" ||
          c.tag == "fieldset" ||
          c.tag == "object" ||
          c.tag == "embed" ||
          c.tag == "footer" ||
          c.tag == "nav" ||
          c.tag == "aside" ||
          c.tag == "button" ||
          c.tag == "input" ||
          c.tag == "textarea" ||
          c.tag == "select" ||
          c.tag == "script" ||
          c.tag == "style" ||
          c.tag == "noscript" {
          continue
        }
        if c.tag == "iframe" && !is_allowed_video_iframe(c) {
          continue
        }
        clean_unwanted_tags(c)
        kept.push(Element(c))
      }
    }
  }
  el.children.clear()
  for node in kept {
    el.children.push(node)
  }
}

///|
fn is_allowed_video_iframe(el : ElementData) -> Bool {
  let src = get_attr(el, "src").unwrap_or("").to_lower()
  contains_any_substr(src, [
    "youtube.com/embed", "youtube-nocookie.com/embed", "player.vimeo.com", "player.bilibili.com",
  ])
}

///|
fn strip_duplicate_title_heading(el : ElementData, title : String) -> Unit {
  let kept : Array[DomNode] = []
  for child in el.children {
    match child {
      Text(s) => kept.push(Text(s))
      Element(c) => {
        if c.tag == "h1" || c.tag == "h2" {
          let heading = normalize_whitespace(element_text(c))
          if !heading.is_empty() && text_similarity(heading, title) > 0.75 {
            continue
          }
        }
        strip_duplicate_title_heading(c, title)
        kept.push(Element(c))
      }
    }
  }
  el.children.clear()
  for node in kept {
    el.children.push(node)
  }
}

///|
/// Classifies whether an HTML `<table>` is a genuine data table vs a layout table.
pub fn is_data_table(table : ElementData) -> Bool {
  if get_attr(table, "role").unwrap_or("").to_lower() == "presentation" {
    return false
  }
  if get_attr(table, "datatable").unwrap_or("") == "0" {
    return false
  }
  if get_attr(table, "summary") is Some(_) {
    return true
  }
  let ths : Array[ElementData] = []
  collect_by_tag(Element(table), "th", ths)
  if !ths.is_empty() {
    return true
  }
  let captions : Array[ElementData] = []
  collect_by_tag(Element(table), "caption", captions)
  if !captions.is_empty() {
    return true
  }
  let theads : Array[ElementData] = []
  collect_by_tag(Element(table), "thead", theads)
  if !theads.is_empty() {
    return true
  }
  // Check row & column dimensions
  let rows : Array[ElementData] = []
  collect_by_tag(Element(table), "tr", rows)
  let mut max_cols = 0
  for row in rows {
    let mut cols = 0
    for cell in row.children {
      match cell {
        Element(c) => if c.tag == "td" || c.tag == "th" { cols += 1 }
        Text(_) => ()
      }
    }
    if cols > max_cols {
      max_cols = cols
    }
  }
  rows.length() >= 2 && max_cols >= 2
}

///|
fn clean_conditionally_tree(
  el : ElementData,
  options : ReadabilityOptions,
  weight_classes : Bool,
) -> Unit {
  let kept : Array[DomNode] = []
  for child in el.children {
    match child {
      Text(s) => kept.push(Text(s))
      Element(c) => {
        clean_conditionally_tree(c, options, weight_classes)
        if should_drop_conditionally(c, options, weight_classes) {
          continue
        }
        kept.push(Element(c))
      }
    }
  }
  el.children.clear()
  for node in kept {
    el.children.push(node)
  }
}

///|
fn should_drop_conditionally(
  el : ElementData,
  options : ReadabilityOptions,
  weight_classes : Bool,
) -> Bool {
  if el.tag != "div" &&
    el.tag != "ul" &&
    el.tag != "ol" &&
    el.tag != "section" &&
    el.tag != "table" {
    return false
  }
  if el.tag == "table" && is_data_table(el) {
    return false
  }
  // Never drop elements containing code blocks
  let pres : Array[ElementData] = []
  collect_by_tag(Element(el), "pre", pres)
  if !pres.is_empty() {
    return false
  }
  let weight = if weight_classes { get_class_weight(el) } else { 0.0 }
  if weight < 0.0 {
    return true
  }
  let txt = normalize_whitespace(element_text(el))
  let commas = count_clause_separators(txt, options.cjk_aware)
  if commas >= 10 {
    return false
  }
  let ld = get_link_density(el)
  let eff_len = effective_content_length(txt, options.cjk_aware)
  let is_list = el.tag == "ul" || el.tag == "ol"
  let ld_limit = (if weight >= 25.0 { 0.5 } else { 0.25 }) +
    options.link_density_modifier
  // Drop link-heavy navigation / related-post lists or widget boxes
  if is_list && ld > 0.6 && eff_len < 300 {
    return true
  }
  if !is_list && ld > ld_limit && eff_len < 250 {
    return true
  }
  false
}

///|
fn sanitize_attributes_tree(el : ElementData, keep_classes : Bool) -> Unit {
  let kept_attrs : Array[(String, String)] = []
  for kv in el.attrs {
    let k = kv.0
    let keep = match k {
      "href"
      | "src"
      | "alt"
      | "title"
      | "colspan"
      | "rowspan"
      | "lang"
      | "dir" => true
      "class" => keep_classes || el.tag == "code" || el.tag == "pre"
      _ => false
    }
    if keep {
      kept_attrs.push(kv)
    }
  }
  el.attrs.clear()
  for kv in kept_attrs {
    el.attrs.push(kv)
  }
  for child in el.children {
    match child {
      Element(c) => sanitize_attributes_tree(c, keep_classes)
      Text(_) => ()
    }
  }
}

///|
fn prune_empty_nodes(el : ElementData) -> Unit {
  let kept : Array[DomNode] = []
  for child in el.children {
    match child {
      Text(s) => kept.push(Text(s))
      Element(c) => {
        prune_empty_nodes(c)
        if is_prunable_empty(c) {
          continue
        }
        kept.push(Element(c))
      }
    }
  }
  el.children.clear()
  for node in kept {
    el.children.push(node)
  }
}

///|
fn is_prunable_empty(el : ElementData) -> Bool {
  if el.tag == "img" ||
    el.tag == "br" ||
    el.tag == "hr" ||
    el.tag == "iframe" ||
    el.tag == "td" ||
    el.tag == "th" {
    return false
  }
  let txt = normalize_whitespace(element_text(el))
  if !txt.is_empty() {
    return false
  }
  let imgs : Array[ElementData] = []
  collect_by_tag(Element(el), "img", imgs)
  if !imgs.is_empty() {
    return false
  }
  let iframes : Array[ElementData] = []
  collect_by_tag(Element(el), "iframe", iframes)
  iframes.is_empty()
}
