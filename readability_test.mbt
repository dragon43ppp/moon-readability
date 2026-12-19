///|
test "extracts clean English tech article while stripping nav, sidebar, ads, comments, and scripts" {
  let html =
    #|<!DOCTYPE html>
    #|<html lang="en" dir="ltr">
    #|<head>
    #|  <title>Why WebAssembly GC Changes Portable Libraries | Systems Weekly</title>
    #|  <meta property="og:site_name" content="Systems Weekly">
    #|  <meta name="author" content="Grace Hopper">
    #|  <meta property="article:published_time" content="2026-12-18">
    #|  <style>.nav { display: flex; } .ad { color: red; }</style>
    #|  <script>window.__DATA__ = "<p>fake script paragraph</p>";</script>
    #|</head>
    #|<body>
    #|  <header class="site-header" role="banner">
    #|    <nav><a href="/">Home</a> <a href="/news">News</a> <a href="/pricing">Pricing</a></nav>
    #|  </header>
    #|  <div class="cookie-banner">We use cookies to track everything. <button>Accept</button></div>
    #|  <main id="main-content" class="article-body">
    #|    <h1>Why WebAssembly GC Changes Portable Libraries</h1>
    #|    <p>Portable data-processing libraries have historically forced developers to pick between native performance, tiny bundle sizes, and ergonomic memory management. With WebAssembly GC maturing across runtimes, languages like MoonBit can compile rich tree algorithms into compact modules without bundling a heavy runtime.</p>
    #|    <p>Consider content extraction for AI agents, search pipelines, and browser reader modes. A single raw webpage frequently exceeds forty kilobytes of scripts, navigation menus, tracking beacons, and modal dialogs, even when the underlying prose is fewer than two thousand characters.</p>
    #|    <p>By running deterministic Readability scoring and Markdown serialization directly inside Wasm or native binaries, pipelines cut token consumption dramatically, improve citation accuracy, and eliminate fragile headless browser overhead across edge workers and desktop clients.</p>
    #|    <div class="share-bar"><a href="/share/x">Share on X</a> <a href="/share/hn">HN</a></div>
    #|  </main>
    #|  <aside class="sidebar related-posts">
    #|    <h3>Trending Now</h3>
    #|    <ul>
    #|      <li><a href="/p/1">Top 10 Clickbait Headlines</a></li>
    #|      <li><a href="/p/2">Subscribe to our Sponsor Newsletter</a></li>
    #|    </ul>
    #|  </aside>
    #|  <section id="disqus_thread" class="comments">
    #|    <p>First!! Great post, check out my crypto link.</p>
    #|  </section>
    #|  <footer>Copyright 2026 Systems Weekly. All rights reserved.</footer>
    #|</body>
    #|</html>
  assert_true(@readability.is_probably_readerable(html))
  match
    @readability.parse(
      html,
      base_url="https://systems.example.com/posts/wasm-gc",
    ) {
    None => fail("expected article to be extracted")
    Some(art) => {
      assert_eq(art.title, "Why WebAssembly GC Changes Portable Libraries")
      assert_eq(art.byline, Some("Grace Hopper"))
      assert_eq(art.site_name, Some("Systems Weekly"))
      assert_eq(art.published_time, Some("2026-12-18"))
      assert_eq(art.lang, Some("en"))
      assert_eq(art.dir, Some("ltr"))
      assert_eq(art.pass_used, 0)
      // Main article paragraphs preserved
      assert_true(art.text_content.contains("WebAssembly GC maturing"))
      assert_true(
        art.text_content.contains("cut token consumption dramatically"),
      )
      // Boilerplate completely removed
      assert_false(art.text_content.contains("fake script paragraph"))
      assert_false(art.text_content.contains("We use cookies"))
      assert_false(art.text_content.contains("Top 10 Clickbait"))
      assert_false(art.text_content.contains("crypto link"))
      assert_false(art.text_content.contains("All rights reserved"))
      assert_false(art.text_content.contains("Share on X"))
      // Duplicate H1 stripped from body HTML/Markdown
      assert_false(art.markdown.contains("# Why WebAssembly GC"))
      // Token compression stats valid
      assert_true(art.stats.raw_html_chars > art.stats.markdown_chars)
      assert_true(art.stats.token_savings_percent > 40.0)
      assert_true(art.stats.reading_time_minutes >= 1)
    }
  }
}

///|
test "extracts Chinese WeChat/Zhihu style article with CJK scoring and lazy data-src images" {
  let html =
    #|<!DOCTYPE html>
    #|<html lang="zh-CN">
    #|<head>
    #|  <title>纯 MoonBit 实现高性能网页正文提取引擎 — 开源技术专栏</title>
    #|  <meta property="og:site_name" content="开源技术专栏">
    #|  <script type="application/ld+json">
    #|    {"@type":"NewsArticle","headline":"纯 MoonBit 实现高性能网页正文提取引擎","author":{"name":"林知行"},"datePublished":"2026-12-19"}
    #|  </script>
    #|</head>
    #|<body>
    #|  <nav class="top-menu"><a href="/">首页</a><a href="/hot">热榜</a><a href="/login">登录</a></nav>
    #|  <div id="js_content" class="rich_media_content">
    #|    <h1>纯 MoonBit 实现高性能网页正文提取引擎</h1>
    #|    <p>在大模型与智能体（AI Agent）应用中，直接把原始网页 HTML 塞进上下文窗口不仅会浪费大量 Token，还会引入导航栏、侧边栏推荐、弹窗脚本等噪声，显著干扰检索增强生成（RAG）的准确度。</p>
    #|    <p>传统的英文正文提取算法往往依赖英文逗号计数和词长阈值，直接套用到中文网页时经常因为缺少半角逗号、字符数较短而被误判丢弃。因此，我们针对中文全角标点（如逗号、顿号、分号、句号）与汉字信息密度进行了专门优化。</p>
    #|    <figure>
    #|      <img src="data:image/gif;base64,R0lGODlhAQABAAAAACw=" data-src="/images/pipeline.png" alt="正文提取架构图">
    #|      <figcaption>图 1：零依赖容错解析、多轮评分与 Markdown 导出流水线</figcaption>
    #|    </figure>
    #|    <p>该引擎不依赖任何第三方 C 库或浏览器运行时，一套代码即可编译到 Native、JavaScript 与 WebAssembly GC，方便直接嵌入本地爬虫、边缘计算节点与浏览器扩展。</p>
    #|  </div>
    #|  <div class="recommend-box">
    #|    <a href="/r/1">猜你喜欢：点击领取免费优惠券</a>
    #|    <a href="/r/2">热门推荐：十个必看工具</a>
    #|  </div>
    #|</body>
    #|</html>
  assert_true(@readability.is_probably_readerable(html))
  match @readability.parse(html, base_url="https://zh.example.com/p/1001") {
    None => fail("expected Chinese article extraction to succeed")
    Some(art) => {
      assert_eq(
        art.title,
        "纯 MoonBit 实现高性能网页正文提取引擎",
      )
      assert_eq(art.byline, Some("林知行"))
      assert_eq(art.published_time, Some("2026-12-19"))
      assert_true(art.markdown.contains("大模型与智能体"))
      assert_true(art.markdown.contains("零依赖容错解析"))
      // Lazy data-src image promoted AND resolved against base_url
      assert_true(
        art.markdown.contains(
          "![正文提取架构图](https://zh.example.com/images/pipeline.png)",
        ),
      )
      // Recommendation box & top menu excluded
      assert_false(art.markdown.contains("免费优惠券"))
      assert_false(art.markdown.contains("热榜"))
      // CJK stats populated accurately
      assert_true(art.stats.cjk_char_count > 150)
      assert_true(art.stats.word_count >= art.stats.cjk_char_count)
    }
  }
}

///|
test "preserves code blocks with language tags, GFM data tables, nested lists, and blockquotes" {
  let html =
    #|<html><head><title>MoonBit Pattern Matching Guide</title></head><body>
    #|<article class="post-content">
    #|  <p>MoonBit provides exhaustive algebraic data types and clean pattern matching that compiles efficiently across Wasm, JavaScript, and Native backends. Below is a practical reference covering syntax, performance benchmarks, and common idioms.</p>
    #|  <h2>Quick Example</h2>
    #|  <pre><code class="language-moonbit">fn fib(n : Int) -> Int {
    #|  match n {
    #|    0 | 1 => n
    #|    _ => fib(n - 1) + fib(n - 2)
    #|  }
    #|}</code></pre>
    #|  <blockquote><p>Always run <code>moon check --deny-warn</code> before shipping a package.</p></blockquote>
    #|  <h2>Backend Comparison</h2>
    #|  <table>
    #|    <thead><tr><th>Target</th><th>Output</th><th>Notes</th></tr></thead>
    #|    <tbody>
    #|      <tr><td>wasm-gc</td><td>.wasm</td><td>Tiny binary | fast startup</td></tr>
    #|      <tr><td>js</td><td>.js</td><td>Browser &amp; Node ready</td></tr>
    #|      <tr><td>native</td><td>binary</td><td>Zero VM overhead</td></tr>
    #|    </tbody>
    #|  </table>
    #|  <h2>Checklist</h2>
    #|  <ul>
    #|    <li>Write <strong>unit tests</strong> and <em>benchmarks</em><ul><li>Cover edge cases</li><li>Verify UTF-8 &amp; CJK</li></ul></li>
    #|    <li>Avoid <del>deprecated</del> APIs</li>
    #|  </ul>
    #|</article></body></html>
  match @readability.parse(html) {
    None => fail("expected article")
    Some(art) => {
      assert_true(art.markdown.contains("## Quick Example"))
      assert_true(art.markdown.contains("```moonbit\nfn fib(n : Int) -> Int {"))
      assert_true(
        art.markdown.contains(
          "> Always run `moon check --deny-warn` before shipping a package.",
        ),
      )
      // Data table converted to GFM table with escaped pipe
      assert_true(art.markdown.contains("| Target | Output | Notes |"))
      assert_true(art.markdown.contains("| --- | --- | --- |"))
      assert_true(
        art.markdown.contains(
          "| wasm-gc | .wasm | Tiny binary \\| fast startup |",
        ),
      )
      // Nested list & inline formatting preserved
      assert_true(
        art.markdown.contains("- Write **unit tests** and *benchmarks*"),
      )
      assert_true(art.markdown.contains("  - Cover edge cases"))
      assert_true(art.markdown.contains("- Avoid ~~deprecated~~ APIs"))
      // Code class stripped from final clean HTML when keep_classes is false
      assert_false(art.content_html.contains("language-moonbit"))
    }
  }
}

///|
test "resolves relative URLs and neutralizes XSS script links and event handlers" {
  let html =
    #|<html><head><title>Security Audit Report</title></head><body>
    #|<article class="article-content">
    #|  <p onclick="evil()">Read our <a href="../docs/security.html">security whitepaper</a>, inspect the <a href="/changelog#v1">release notes</a>, or check <a href="//cdn.example.org/spec.pdf">hosted spec</a> for full details on input sanitization and zero-trust URL filtering across HTML pipelines.</p>
    #|  <p>Dangerous links like <a href="javascript:alert(1)">click me</a> and <a href="data:text/html,<script>x</script>">payload</a> must lose their unsafe href attributes while preserving surrounding readable prose for downstream LLM agents.</p>
    #|  <p>Additional paragraph ensuring sufficient article length, comma structure, and deterministic candidate scoring so the primary pass succeeds cleanly without needing fallback heuristics.</p>
    #|</article></body></html>
  match
    @readability.parse(html, base_url="https://sec.example.com/blog/2026/post") {
    None => fail("expected article")
    Some(art) => {
      assert_true(
        art.markdown.contains(
          "[security whitepaper](https://sec.example.com/blog/docs/security.html)",
        ),
      )
      assert_true(
        art.markdown.contains(
          "[release notes](https://sec.example.com/changelog#v1)",
        ),
      )
      assert_true(
        art.markdown.contains("[hosted spec](https://cdn.example.org/spec.pdf)"),
      )
      // Dangerous URIs and inline event handlers stripped
      assert_false(art.content_html.contains("javascript:"))
      assert_false(art.content_html.contains("data:text/html"))
      assert_false(art.content_html.contains("onclick"))
      assert_false(art.markdown.contains("javascript:"))
      assert_true(art.markdown.contains("click me"))
    }
  }
}

///|
test "converts double-br and div-only legacy blog posts into clean paragraphs" {
  let html =
    #|<html><head><title>Legacy Blog Post</title></head><body>
    #|<div id="wrapper">
    #|  <div class="post">
    #|    This is an older hand-written webpage that uses double line breaks instead of semantic paragraph tags, which is surprisingly common in archived newsletters, mailing lists, and early personal blogs.<br><br>
    #|    The Readability preprocessing pipeline should recognize consecutive br tags, promote text runs into clean paragraphs, score the container reliably, and output clean separated Markdown paragraphs without losing a single sentence.<br><br>
    #|    Finally, a third paragraph ensures the character threshold is exceeded comfortably on the very first extraction pass.
    #|  </div>
    #|</div></body></html>
  match @readability.parse(html) {
    None => fail("expected legacy post to extract")
    Some(art) => {
      assert_true(art.markdown.contains("older hand-written webpage"))
      assert_true(art.markdown.contains("recognize consecutive br tags"))
      assert_true(art.markdown.contains("third paragraph ensures"))
      assert_true(art.markdown.contains("\n\n"))
    }
  }
}

///|
test "multi-pass fallback recovers article wrapped in unlikely class name" {
  let html =
    #|<html><head><title>Fallback Recovery Test</title></head><body>
    #|<div class="comment-wrapper">
    #|  <p>Sometimes an unconventional CMS assigns a class name like comment-wrapper or sidebar-main to the real article body. On the strictest pass, Mozilla Readability strips unlikely candidates before scoring.</p>
    #|  <p>When the strict pass fails to meet the character threshold, the multi-pass fallback loop automatically retries with strip_unlikelys disabled, then weight_classes disabled, ensuring the genuine prose is still recovered cleanly.</p>
    #|  <p>This guarantees resilience across quirky blogs, forum essays, and legacy government portals without sacrificing precision on standard news pages.</p>
    #|</div></body></html>
  match @readability.parse(html) {
    None => fail("expected fallback pass to recover article")
    Some(art) => {
      assert_true(art.pass_used >= 1)
      assert_true(art.text_content.contains("unconventional CMS"))
      assert_true(art.text_content.contains("multi-pass fallback loop"))
    }
  }
}

///|
test "includes high-scoring sibling blocks in multi-part articles" {
  let html =
    #|<html><head><title>Two Part Engineering Story</title></head><body>
    #|<div class="page-body">
    #|  <div class="story-part">
    #|    <p>Part one introduces the architecture of a zero-dependency parser written in MoonBit, detailing how token streams, implicit HTML5 closing rules, and entity decoding work together cleanly without regular expression backtracking.</p>
    #|    <p>We measured memory allocations across diverse pages, verifying that single-pass tokenization avoids quadratic blowups even on deeply nested markup with unclosed formatting elements.</p>
    #|  </div>
    #|  <div class="story-part">
    #|    <p>Part two focuses on sibling merging: when an editorial platform splits long-form articles into separate card sections sharing the same CSS class, the sibling threshold pulls subsequent sections into the unified article container.</p>
    #|    <p>As a result, both parts appear seamlessly in the final Markdown export.</p>
    #|  </div>
    #|</div></body></html>
  match @readability.parse(html) {
    None => fail("expected merged article")
    Some(art) => {
      assert_true(art.text_content.contains("Part one introduces"))
      assert_true(
        art.text_content.contains("Part two focuses on sibling merging"),
      )
    }
  }
}

///|
test "is_probably_readerable returns false on nav-only landing page" {
  let landing =
    #|<html><head><title>App Home</title></head><body>
    #|<nav><a href="/a">Features</a><a href="/b">Pricing</a><a href="/c">Login</a></nav>
    #|<div class="hero"><h1>Ship faster</h1><button>Get Started</button></div>
    #|<footer><a href="/terms">Terms</a><a href="/privacy">Privacy</a></footer>
    #|</body></html>
  assert_false(@readability.is_probably_readerable(landing))
}

///|
test "extract_markdown formats title and metadata line cleanly" {
  let html =
    #|<html><head><title>Concise Note</title><meta name="author" content="Neil"><meta property="og:site_name" content="Lab"></head>
    #|<body><article><p>A focused engineering note demonstrating extract_markdown formatting, metadata headers, and clean body output for direct prompt injection into agent context windows.</p></article></body></html>
  let opts : @readability.ReadabilityOptions = {
    ..@readability.ReadabilityOptions::default(),
    char_threshold: 50,
  }
  match @readability.parse_with_options(html, opts) {
    None => fail("expected article")
    Some(art) => assert_eq(art.byline, Some("Neil"))
  }
  match @readability.extract_markdown(html) {
    None => fail("expected markdown")
    Some(md) => {
      assert_true(md.has_prefix("# Concise Note\n\n*By Neil \u{00B7} Lab*"))
      assert_true(md.contains("focused engineering note"))
    }
  }
}

///|
test "respects strip_duplicate_title and keep_classes options" {
  let html =
    #|<html><head><title>Custom Options Demo</title></head><body>
    #|<article class="keep-me"><h1>Custom Options Demo</h1>
    #|<p class="lead">Paragraph one with plenty of words, clauses, punctuation, and details to comfortably clear the custom threshold during extraction.</p>
    #|</article></body></html>
  let opts : @readability.ReadabilityOptions = {
    ..@readability.ReadabilityOptions::default(),
    char_threshold: 50,
    keep_classes: true,
    strip_duplicate_title: false,
  }
  match @readability.parse_with_options(html, opts) {
    None => fail("expected article")
    Some(art) => {
      assert_true(art.content_html.contains("class=\"lead\""))
      assert_true(art.markdown.contains("# Custom Options Demo"))
    }
  }
}

///|
test "html_to_markdown handles ordered lists, inline backticks, hr, and self-links" {
  let frag = "<ol><li>Use <code>`foo`</code> safely</li><li>Visit <a href=\"https://moonbitlang.com\">https://moonbitlang.com</a></li></ol><hr><p>Done.</p>"
  let md = @readability.html_to_markdown(frag)
  assert_true(md.contains("1. Use `` `foo` `` safely"))
  assert_true(md.contains("2. Visit <https://moonbitlang.com>"))
  assert_true(md.contains("---"))
  assert_true(md.contains("Done."))
}

///|
test "handles empty, whitespace-only, and script-only HTML gracefully" {
  assert_eq(@readability.parse(""), None)
  assert_eq(@readability.parse("   \n\t  "), None)
  assert_eq(
    @readability.parse(
      "<html><head><script>var x=1;</script><style>p{}</style></head><body></body></html>",
    ),
    None,
  )
}
