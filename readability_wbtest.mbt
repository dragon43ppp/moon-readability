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
