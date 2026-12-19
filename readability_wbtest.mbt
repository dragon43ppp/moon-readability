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
