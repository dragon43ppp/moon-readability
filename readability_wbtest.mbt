///|
test "decode_html_entities handles named, decimal, hex, and win1252 entities" {
  assert_eq(
    decode_html_entities("AT&amp;T &lt;tag&gt; &quot;hi&quot; &apos;ok&apos;"),
    "AT&T <tag> \"hi\" 'ok'",
  )
  assert_eq(
    decode_html_entities("Hello&mdash;world&hellip;&copy;2026"),
    "Hello\u{2014}world\u{2026}\u{00A9}2026",
  )
  assert_eq(decode_html_entities("&#65;&#x42;&#x4E2D;&#x6587;"), "AB中文")
  // Windows-1252 remapping for 0x93 / 0x94 smart quotes
  assert_eq(decode_html_entities("&#147;quote&#148;"), "\u{201C}quote\u{201D}")
  // Unknown and malformed entities remain intact
  assert_eq(
    decode_html_entities("a &notarealentity; b & c &;"),
    "a &notarealentity; b & c &;",
  )
}

///|
test "escape_html_text and escape_html_attr escape reserved chars" {
  assert_eq(escape_html_text("a < b & c > d"), "a &lt; b &amp; c &gt; d")
  assert_eq(
    escape_html_attr("say \"hi\" & <ok>"),
    "say &quot;hi&quot; &amp; &lt;ok&gt;",
  )
}

///|
test "resolve_url resolves relative, root, protocol-relative, and dot paths" {
  let base = Some("https://blog.example.com/2026/12/article.html")
  assert_eq(
    resolve_url("img/diagram.png", base),
    "https://blog.example.com/2026/12/img/diagram.png",
  )
  assert_eq(
    resolve_url("../assets/hero.webp?w=800", base),
    "https://blog.example.com/2026/assets/hero.webp?w=800",
  )
  assert_eq(
    resolve_url("/about/team", base),
    "https://blog.example.com/about/team",
  )
  assert_eq(
    resolve_url("//cdn.example.com/a.jpg", base),
    "https://cdn.example.com/a.jpg",
  )
  assert_eq(
    resolve_url("?page=2", base),
    "https://blog.example.com/2026/12/article.html?page=2",
  )
  assert_eq(resolve_url("#section-1", base), "#section-1")
  assert_eq(resolve_url("https://other.dev/x", base), "https://other.dev/x")
}

///|
test "resolve_url neutralizes dangerous script URIs" {
  let base = Some("https://example.com/")
  assert_eq(resolve_url("javascript:alert(1)", base), "")
  assert_eq(resolve_url("  JaVaScRiPt:alert(1)", base), "")
  assert_eq(resolve_url("vbscript:msgbox(1)", base), "")
  assert_eq(resolve_url("data:text/html,<script>x</script>", base), "")
  // Safe data:image URI passes through
  assert_eq(
    resolve_url("data:image/png;base64,AAA", base),
    "data:image/png;base64,AAA",
  )
}

///|
test "parse_html handles void elements, implicit closes, raw scripts, and entities" {
  let html = "<!DOCTYPE html><html lang='en'><head><title>AT&amp;T News</title><script>if (a < b && c > d) { var s = '<p>fake</p>'; }</script></head><body><!-- comment --><p>First paragraph<p>Second with <img src=\"a.png\" alt=\"pic\"><br>line two<ul><li>Item 1<li>Item 2</ul><table><tr><td>A<td>B<tr><td>C<td>D</table></body></html>"
  let doc = parse_html(html)
  match find_first_by_tag(doc, "title") {
    Some(t) => assert_eq(element_text(t), "AT&T News")
    None => fail("expected <title>")
  }
  let paragraphs : Array[ElementData] = []
  collect_by_tag(doc, "p", paragraphs)
  // Script's fake <p> must NOT be parsed as a DOM paragraph
  assert_eq(paragraphs.length(), 2)
  assert_eq(element_text(paragraphs[0]), "First paragraph")
  let items : Array[ElementData] = []
  collect_by_tag(doc, "li", items)
  assert_eq(items.length(), 2)
  assert_eq(element_text(items[0]), "Item 1")
  assert_eq(element_text(items[1]), "Item 2")
  let rows : Array[ElementData] = []
  collect_by_tag(doc, "tr", rows)
  assert_eq(rows.length(), 2)
}

///|
test "serialize_html round-trips clean elements and escapes attributes" {
  let doc = parse_html(
    "<div class=\"box\" data-x='a&amp;b'><p>Hello &lt;world&gt;</p><hr></div>",
  )
  assert_eq(
    serialize_html(doc),
    "<div class=\"box\" data-x=\"a&amp;b\"><p>Hello &lt;world&gt;</p><hr></div>",
  )
}

///|
test "text_metrics supports mixed English and CJK word counts, clauses, and similarity" {
  assert_eq(normalize_whitespace("  hello \n\t  world  "), "hello world")
  assert_eq(count_cjk_chars("MoonBit 是一种现代编程语言"), 9)
  assert_eq(count_words("MoonBit 是一种现代编程语言"), 10)
  assert_eq(
    count_clause_separators(
      "第一句，第二句、第三句；结束。", true,
    ),
    4,
  )
  assert_eq(count_clause_separators("a, b, c", false), 2)
  assert_true(
    text_similarity(
      "Introducing MoonBit WebAssembly", "Introducing MoonBit WebAssembly!",
    ) >
    0.9,
  )
  assert_true(
    text_similarity("Unrelated Sidebar", "Deep Dive into Compilers") < 0.1,
  )
}

///|
test "extract_metadata reads JSON-LD, OpenGraph, title stripping, and lang/dir" {
  let html = "<!DOCTYPE html><html lang=\"zh-CN\" dir=\"ltr\"><head><title>深入理解 WebAssembly GC | 技术周刊</title><meta property=\"og:site_name\" content=\"技术周刊\"><meta name=\"description\" content=\"本文分析 Wasm GC 的内存模型与性能。\"><script type=\"application/ld+json\">{\"@type\":\"BlogPosting\",\"headline\":\"深入理解 WebAssembly GC\",\"author\":{\"@type\":\"Person\",\"name\":\"张三\"},\"datePublished\":\"2026-12-18T10:00:00Z\",\"publisher\":{\"name\":\"技术周刊\"}}</script></head><body><h1>深入理解 WebAssembly GC</h1></body></html>"
  let doc = parse_html(html)
  let meta = extract_metadata(doc)
  assert_eq(meta.title, "深入理解 WebAssembly GC")
  assert_eq(meta.byline, Some("张三"))
  assert_eq(meta.site_name, Some("技术周刊"))
  assert_eq(meta.published_time, Some("2026-12-18T10:00:00Z"))
  assert_eq(
    meta.excerpt,
    Some("本文分析 Wasm GC 的内存模型与性能。"),
  )
  assert_eq(meta.lang, Some("zh-CN"))
  assert_eq(meta.dir, Some("ltr"))
}

///|
test "extract_metadata strips site name separator from title when no JSON-LD exists" {
  let html = "<html><head><title>Building Fast Parsers in MoonBit - Engineering Blog</title></head><body><time datetime=\"2026-12-19\">Dec 19</time><a rel=\"author\" href=\"/me\">Alice Lin</a></body></html>"
  let meta = extract_metadata(parse_html(html))
  assert_eq(meta.title, "Building Fast Parsers in MoonBit")
  assert_eq(meta.byline, Some("Alice Lin"))
  assert_eq(meta.published_time, Some("2026-12-19"))
}

///|
test "is_data_table distinguishes genuine data tables from layout tables" {
  let data_tbl = match
    find_first_by_tag(
      parse_html(
        "<table><thead><tr><th>Name</th><th>Score</th></tr></thead><tbody><tr><td>A</td><td>99</td></tr></tbody></table>",
      ),
      "table",
    ) {
    Some(t) => t
    None => fail("expected table")
  }
  assert_true(is_data_table(data_tbl))

  let layout_tbl = match
    find_first_by_tag(
      parse_html(
        "<table role=\"presentation\"><tr><td>Sidebar</td></tr></table>",
      ),
      "table",
    ) {
    Some(t) => t
    None => fail("expected table")
  }
  assert_false(is_data_table(layout_tbl))

  let single_col = match
    find_first_by_tag(
      parse_html("<table><tr><td>Only one cell</td></tr></table>"),
      "table",
    ) {
    Some(t) => t
    None => fail("expected table")
  }
  assert_false(is_data_table(single_col))
}

///|
test "get_link_density computes accurate anchor ratio including hash-link discount" {
  let nav_el = match
    find_first_by_tag(
      parse_html("<div><a href=\"/a\">One</a> <a href=\"/b\">Two</a></div>"),
      "div",
    ) {
    Some(d) => d
    None => fail("expected div")
  }
  assert_true(get_link_density(nav_el) > 0.85)

  let prose_el = match
    find_first_by_tag(
      parse_html(
        "<p>This is a full prose sentence with just one <a href=\"/ref\">link</a> inside it.</p>",
      ),
      "p",
    ) {
    Some(p) => p
    None => fail("expected p")
  }
  assert_true(get_link_density(prose_el) < 0.15)
}

///|
test "compute_token_stats measures savings and clamps bounds" {
  let raw = "<html><nav><ul><li>Menu 1</li><li>Menu 2</li></ul></nav><script>var a=1234567890;</script><article><p>Hello world.</p></article></html>"
  let md = "Hello world."
  let stats = compute_token_stats(
    raw, "<p>Hello world.</p>", md, "Hello world.",
  )
  assert_true(stats.estimated_raw_tokens > stats.estimated_markdown_tokens)
  assert_true(stats.token_savings_percent > 70.0)
  assert_true(stats.token_savings_percent <= 100.0)
  assert_eq(stats.word_count, 2)
  assert_eq(stats.reading_time_minutes, 1)
}

///|
test "select_best_srcset_url picks highest width/density candidate and handles query commas" {
  assert_eq(
    select_best_srcset_url(
      "/img/small.jpg 480w, /img/large.jpg 1600w, /img/medium.jpg 960w",
    ),
    Some("/img/large.jpg"),
  )
  assert_eq(
    select_best_srcset_url("hero-1x.png 1x, hero-2x.png 2x, hero-1.5x.png 1.5x"),
    Some("hero-2x.png"),
  )
  // URL containing commas inside CDN resize path parameters
  assert_eq(
    select_best_srcset_url(
      "https://cdn.example.com/w_400,f_auto/a.jpg 400w, https://cdn.example.com/w_1200,f_auto/a.jpg 1200w",
    ),
    Some("https://cdn.example.com/w_1200,f_auto/a.jpg"),
  )
  assert_eq(select_best_srcset_url("javascript:alert(1) 2x"), None)
}

///|
test "json_export serializes Article, ArticleMetadata, and TokenStats cleanly" {
  assert_eq(
    json_escape_string("line1\n\"quoted\"\\tab\t"),
    "\"line1\\n\\\"quoted\\\"\\\\tab\\t\"",
  )
  let meta : ArticleMetadata = {
    title: "Test \"Title\"",
    byline: Some("Neil"),
    excerpt: None,
    site_name: Some("Lab"),
    published_time: None,
    lang: Some("en"),
    dir: None,
  }
  let mj = meta.to_json()
  assert_true(mj.contains("\"title\":\"Test \\\"Title\\\"\""))
  assert_true(mj.contains("\"byline\":\"Neil\""))
  assert_true(mj.contains("\"excerpt\":null"))
}
