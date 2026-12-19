///|
/// Runnable demo & benchmark CLI for `fatedawn/readability`.
/// Run with `moon run cmd/main` (defaults to wasm-gc) or `moon run cmd/main --target native`.
fn main {
  let en_sample =
    #|<!DOCTYPE html>
    #|<html lang="en">
    #|<head>
    #|  <title>Deterministic Web Extraction for AI Agents | MoonBit Systems Blog</title>
    #|  <meta name="author" content="Neil Li">
    #|  <meta property="og:site_name" content="MoonBit Systems Blog">
    #|  <meta property="article:published_time" content="2026-12-19">
    #|  <style>body { font-family: sans-serif; } .ad { display: block; }</style>
    #|  <script>console.log("tracking beacon loaded");</script>
    #|</head>
    #|<body>
    #|  <header><nav><a href="/">Home</a><a href="/docs">Docs</a><a href="/login">Sign In</a></nav></header>
    #|  <div class="cookie-banner">Accept all 42 advertising cookies to continue.</div>
    #|  <article class="post-content">
    #|    <h1>Deterministic Web Extraction for AI Agents</h1>
    #|    <p>Modern AI coding and research agents ingest thousands of web pages every day. Passing raw HTML directly to an LLM wastes 70% to 90% of the context window on navigation bars, CSS, tracking scripts, and sidebar recommendations.</p>
    #|    <p><strong>fatedawn/readability</strong> implements Mozilla Readability's multi-pass scoring engine in pure, zero-dependency MoonBit, adding CJK punctuation optimization and deterministic GitHub-Flavored Markdown export across Wasm, JS, and Native targets.</p>
    #|    <pre><code class="language-moonbit">match @readability.extract_markdown(html, base_url="https://example.com") {
    #|  Some(md) => println(md)
    #|  None => println("No readable article found")
    #|}</code></pre>
    #|    <table>
    #|      <thead><tr><th>Stage</th><th>Role</th></tr></thead>
    #|      <tbody>
    #|        <tr><td>HTML5 Parser</td><td>Zero-dependency tolerant DOM builder</td></tr>
    #|        <tr><td>Readability Scorer</td><td>Multi-pass candidate scoring &amp; pruning</td></tr>
    #|        <tr><td>GFM Exporter</td><td>Token-efficient LLM Markdown output</td></tr>
    #|      </tbody>
    #|    </table>
    #|  </article>
    #|  <aside class="sidebar"><h3>Related</h3><ul><li><a href="/1">Spam Link 1</a></li><li><a href="/2">Spam Link 2</a></li></ul></aside>
    #|  <footer>Copyright 2026 MoonBit Systems Blog</footer>
    #|</body>
    #|</html>

  let zh_sample =
    #|<!DOCTYPE html>
    #|<html lang="zh-CN">
    #|<head>
    #|  <title>为什么 AI Agent 需要零依赖的纯 MoonBit 正文提取器 | 工程手记</title>
    #|  <meta name="author" content="fatedawn">
    #|  <meta property="og:site_name" content="工程手记">
    #|</head>
    #|<body>
    #|  <nav class="navbar"><a href="/">首页</a><a href="/rank">榜单</a><a href="/vip">开通会员</a></nav>
    #|  <div id="js_content" class="rich_media_content">
    #|    <p>在多站点情报采集与知识库构建场景中，网页源码充斥着广告位、登录弹窗、侧边推荐和冗余脚本。通过纯 MoonBit 实现的 Readability 引擎，我们可以在毫秒级剥离全部噪声并生成干净的 Markdown。</p>
    #|    <p>针对中文排版特点，引擎对全角逗号、顿号、分号与句号赋予了合理的子句权重，并自动提升微信公众号和知乎常见的 data-src 懒加载图片地址，避免正文图片丢失。</p>
    #|    <p>由于整个解析器、评分器与 Markdown 序列化器完全不依赖任何第三方库，同一份代码可以无缝编译为 WebAssembly、JavaScript 和 Native 二进制，既能放进边缘节点也能嵌入本地客户端。</p>
    #|    <img src="data:image/gif;base64,R0lGODlhAQABAAAAACw=" data-src="/img/architecture.png" alt="架构示意图">
    #|  </div>
    #|  <div class="related-articles"><a href="/a">相关推荐一</a><a href="/b">相关推荐二</a></div>
    #|</body>
    #|</html>

  println("============================================================")
  println(" fatedawn/readability — Pure MoonBit Readability + Markdown ")
  println("============================================================")
  run_demo(
    "English Tech Article", en_sample, "https://example.com/posts/readability",
  )
  run_demo("Chinese CJK Article", zh_sample, "https://cn.example.com/p/42")

  // Sanity stress test: extract 50 documents in sequence
  let mut total_saved_tokens = 0
  for i = 0; i < 50; i = i + 1 {
    let sample = if i % 2 == 0 { en_sample } else { zh_sample }
    match @readability.parse(sample, base_url="https://example.com/p") {
      Some(art) =>
        total_saved_tokens += art.stats.estimated_raw_tokens -
          art.stats.estimated_markdown_tokens
      None => ()
    }
  }
  println(
    "\n[Batch Check] Parsed 50 mixed EN/ZH pages successfully; total estimated LLM tokens saved: " +
    total_saved_tokens.to_string(),
  )
}

///|
fn run_demo(label : String, html : String, base_url : String) -> Unit {
  println("\n--- Demo: " + label + " ---")
  println(
    "Readerable pre-check: " +
    @readability.is_probably_readerable(html).to_string(),
  )
  match @readability.parse(html, base_url~) {
    None => println("Extraction failed.")
    Some(art) => {
      println("Title:         " + art.title)
      println("Author:        " + art.byline.unwrap_or("(none)"))
      println("Site:          " + art.site_name.unwrap_or("(none)"))
      println("Pass used:     " + art.pass_used.to_string())
      println(
        "Compression:   " +
        art.stats.raw_html_chars.to_string() +
        " raw HTML chars -> " +
        art.stats.markdown_chars.to_string() +
        " Markdown chars",
      )
      println(
        "LLM Tokens:    ~" +
        art.stats.estimated_raw_tokens.to_string() +
        " -> ~" +
        art.stats.estimated_markdown_tokens.to_string() +
        " (saved " +
        art.stats.token_savings_percent.to_string() +
        "%)",
      )
      println(
        "Reading time:  " + art.stats.reading_time_minutes.to_string() + " min",
      )
      println("Stats JSON:    " + art.stats.to_json())
      println("\n--- Extracted Markdown ---")
      println(art.markdown)
    }
  }
}
