///|
test "corpus: Wikipedia-style encyclopedia page with infobox, navbox, TOC, and citations" {
  let html =
    #|<!DOCTYPE html>
    #|<html lang="en">
    #|<head>
    #|  <title>WebAssembly - Wikipedia</title>
    #|  <meta property="og:site_name" content="Wikipedia">
    #|</head>
    #|<body>
    #|  <nav id="mw-navigation" role="navigation"><a href="/wiki/Main_Page">Main page</a><a href="/wiki/Contents">Contents</a></nav>
    #|  <div id="content" class="mw-body">
    #|    <h1 id="firstHeading">WebAssembly</h1>
    #|    <div id="mw-content-text" class="mw-parser-output">
    #|      <div class="toc" role="navigation"><h2>Contents</h2><ul><li><a href="#History">1 History</a></li><li><a href="#Design">2 Design</a></li></ul></div>
    #|      <p><b>WebAssembly</b> (abbreviated <i>Wasm</i>) is a binary instruction format for a stack-based virtual machine. Wasm is designed as a portable compilation target for programming languages, enabling deployment on the web for client and server applications.</p>
    #|      <p>First announced in 2015 and released in March 2017, WebAssembly became a World Wide Web Consortium recommendation in December 2019 and received the Programming Languages Software Award from ACM SIGPLAN in 2021.</p>
    #|      <h2>Design</h2>
    #|      <p>WebAssembly provides a compact binary format, deterministic execution semantics, linear memory safety, and garbage-collected managed structs via the WasmGC proposal, allowing modern functional languages to ship tiny standalone binaries.</p>
    #|      <table class="wikitable">
    #|        <thead><tr><th>Proposal</th><th>Status</th><th>Benefit</th></tr></thead>
    #|        <tbody>
    #|          <tr><td>WasmGC</td><td>Standardized</td><td>Managed structs &amp; arrays</td></tr>
    #|          <tr><td>Component Model</td><td>Active</td><td>Cross-language WIT interfaces</td></tr>
    #|        </tbody>
    #|      </table>
    #|    </div>
    #|  </div>
    #|  <footer id="footer"><a href="/wiki/Privacy">Privacy policy</a></footer>
    #|</body>
    #|</html>
  match
    @readability.parse(
      html,
      base_url="https://en.wikipedia.org/wiki/WebAssembly",
    ) {
    None => fail("expected Wikipedia article")
    Some(art) => {
      assert_eq(art.title, "WebAssembly")
      assert_true(art.markdown.contains("**WebAssembly**"))
      assert_true(art.markdown.contains("## Design"))
      assert_true(art.markdown.contains("| WasmGC | Standardized |"))
      assert_false(art.markdown.contains("Main page"))
      assert_false(art.markdown.contains("Privacy policy"))
      let js = art.to_json()
      assert_true(js.contains("\"title\":\"WebAssembly\""))
      assert_true(js.contains("\"stats\":{"))
    }
  }
}

///|
test "corpus: Medium/Substack article with picture srcset upgrades to highest-res image" {
  let html =
    #|<!DOCTYPE html>
    #|<html lang="en">
    #|<head>
    #|  <title>How Modern Browsers Stream HTML — Engineering Letters</title>
    #|  <meta name="author" content="Maya Chen">
    #|  <meta property="og:site_name" content="Engineering Letters">
    #|</head>
    #|<body>
    #|  <div class="subscribe-banner"><form><input type="email"><button>Subscribe</button></form></div>
    #|  <article class="prose post-body">
    #|    <p>Streaming HTML tokenizers avoid buffering entire network responses before building the DOM tree. Instead, incremental state machines classify tags, attributes, and character references in a single linear pass over input code points.</p>
    #|    <figure>
    #|      <picture>
    #|        <source srcset="/img/flow-480.webp 480w, /img/flow-1600.webp 1600w, /img/flow-960.webp 960w" type="image/webp">
    #|        <img src="data:image/svg+xml,<svg/>" alt="Tokenizer state machine">
    #|      </picture>
    #|      <figcaption>Figure 1: Single-pass HTML5 tokenizer pipeline.</figcaption>
    #|    </figure>
    #|    <p>When paired with deterministic Readability scoring and Markdown export, downstream LLM agents receive clean prose, resolved high-resolution figure URLs, and structured metadata with minimal token waste.</p>
    #|  </article>
    #|  <div class="related-posts"><a href="/p/other">Read next issue</a></div>
    #|</body>
    #|</html>
  match
    @readability.parse(
      html,
      base_url="https://letters.example.com/p/html-streaming",
    ) {
    None => fail("expected article")
    Some(art) => {
      assert_eq(art.title, "How Modern Browsers Stream HTML")
      assert_eq(art.byline, Some("Maya Chen"))
      assert_true(
        art.markdown.contains(
          "![Tokenizer state machine](https://letters.example.com/img/flow-1600.webp)",
        ),
      )
      assert_false(art.markdown.contains("Read next issue"))
    }
  }
}

///|
test "corpus: Japanese technical article extracts cleanly with CJK scoring" {
  let html =
    #|<!DOCTYPE html>
    #|<html lang="ja">
    #|<head>
    #|  <title>MoonBit で実装する高速 HTML 抽出エンジン | 技術ブログ</title>
    #|  <meta name="author" content="佐藤健太">
    #|</head>
    #|<body>
    #|  <nav><a href="/">ホーム</a><a href="/tags">タグ一覧</a></nav>
    #|  <article class="entry-content">
    #|    <h1>MoonBit で実装する高速 HTML 抽出エンジン</h1>
    #|    <p>近年の生成 AI エージェントでは、Web ページから本文のみを正確に抽出し、不要なナビゲーションや広告バナーを取り除く前処理が不可欠です。生の HTML をそのまま入力すると、コンテキストウィンドウの大部分が無駄なマークアップに消費されます。</p>
    #|    <p>本ライブラリは依存ゼロの純粋な MoonBit で記述されており、日本語や中国語の句読点と文字密度を考慮したスコアリングを行います。さらに WebAssembly GC・JavaScript・Native のすべてのターゲットで同一のテストを通過します。</p>
    #|    <p>結果として、エッジ環境からローカル CLI まで幅広い環境で安全かつ決定論的に Markdown を生成できます。</p>
    #|  </article>
    #|  <aside class="sidebar"><a href="/ad">スポンサー記事</a></aside>
    #|</body>
    #|</html>
  assert_true(@readability.is_probably_readerable(html))
  match @readability.parse(html) {
    None => fail("expected Japanese article")
    Some(art) => {
      assert_eq(art.lang, Some("ja"))
      assert_eq(art.byline, Some("佐藤健太"))
      assert_true(art.markdown.contains("WebAssembly GC"))
      assert_false(art.markdown.contains("スポンサー記事"))
      assert_true(art.stats.cjk_char_count > 100)
    }
  }
}

///|
test "corpus: Korean engineering post extracts cleanly with Hangul CJK support" {
  let html =
    #|<!DOCTYPE html>
    #|<html lang="ko">
    #|<head>
    #|  <title>순수 MoonBit으로 만드는 웹 본문 추출기 - 개발 노트</title>
    #|</head>
    #|<body>
    #|  <header><nav><a href="/">홈</a><a href="/about">소개</a></nav></header>
    #|  <main class="article-content">
    #|    <p>AI 에이전트와 RAG 파이프라인에서 웹 페이지 원문을 그대로 입력하면 내비게이션, 광고, 쿠키 배너 등 불필요한 HTML 태그가 토큰을 크게 낭비합니다. 따라서 결정론적인 본문 추출과 마크다운 변환 단계가 매우 중요합니다.</p>
    #|    <p>이 라이브러리는 외부 의존성 없이 HTML5 파서, 메타데이터 추출기, 다단계 Readability 점수 계산기, 그리고 GFM 마크다운 변환기를 하나의 MoonBit 모듈로 제공합니다.</p>
    #|    <p>한글, 중국어, 일본어 문자의 정보 밀도를 반영하여 동아시아 언어 문서도 정확하게 판별하고 안정적으로 본문을 추출합니다.</p>
    #|  </main>
    #|  <footer><a href="/terms">이용약관</a></footer>
    #|</body>
    #|</html>
  assert_true(@readability.is_probably_readerable(html))
  match @readability.parse(html) {
    None => fail("expected Korean article")
    Some(art) => {
      assert_eq(art.lang, Some("ko"))
      assert_true(art.markdown.contains("GFM 마크다운 변환기"))
      assert_false(art.markdown.contains("이용약관"))
      assert_true(art.stats.cjk_char_count > 100)
    }
  }
}

///|
test "corpus: GitHub README style documentation with nested code fences and images" {
  let html =
    #|<html><head><title>fatedawn/readability: Pure MoonBit Readability</title></head><body>
    #|<div class="markdown-body">
    #|  <p>A zero-dependency HTML5 article extraction and Markdown conversion toolkit designed for WebAssembly, JavaScript, and Native runtimes. Built to eliminate boilerplate tokens in AI agent workflows.</p>
    #|  <h2>Installation</h2>
    #|  <pre class="highlight-source-bash"><code>moon add fatedawn/readability
    #|moon test --target all</code></pre>
    #|  <h2>Nested Fence Example</h2>
    #|  <pre><code>```moonbit
    #|println("inside markdown")
    #|```</code></pre>
    #|  <p>Read the <a href="docs/spec.md">full specification</a> or inspect <img src="/assets/logo.png" srcset="/assets/logo@1x.png 1x, /assets/logo@2x.png 2x" alt="Logo"> for architecture diagrams and benchmark details.</p>
    #|</div></body></html>
  match
    @readability.parse(
      html,
      base_url="https://github.com/fatedawn/moon-readability/",
    ) {
    None => fail("expected README article")
    Some(art) => {
      assert_true(
        art.markdown.contains("```bash\nmoon add fatedawn/readability"),
      )
      // Embedded triple-backticks wrapped safely in 4-backtick fence
      assert_true(art.markdown.contains("````\n```moonbit"))
      // 2x retina image selected from srcset and resolved against base_url
      assert_true(
        art.markdown.contains("![Logo](https://github.com/assets/logo@2x.png)"),
      )
      assert_true(
        art.markdown.contains(
          "[full specification](https://github.com/fatedawn/moon-readability/docs/spec.md)",
        ),
      )
    }
  }
}

///|
test "corpus: malformed unclosed tags and stray closing tags still parse deterministically" {
  let broken =
    #|<html><head><title>Broken Markup Resilience</title></head><body>
    #|</div></span><article class="content">
    #|<p>Paragraph one has <b>unclosed bold and <i>nested italic markup, commas, and substantive prose explaining why real-world web crawlers constantly encounter invalid HTML documents in the wild.
    #|<p>Paragraph two opens without closing paragraph one, includes <img src="pic.jpg" alt="photo"> without a closing slash, and verifies that implicit HTML5 closing rules recover clean DOM structure cleanly.
    #|<p>Paragraph three closes out the resilience check with valid text, zero panics, and full deterministic Markdown output across Wasm, JS, and Native targets.
    #|</article></body>
  match
    @readability.parse(broken, base_url="https://broken.example.com/a/b.html") {
    None => fail("expected malformed HTML to extract")
    Some(art) => {
      assert_true(art.text_content.contains("Paragraph one has"))
      assert_true(art.text_content.contains("Paragraph two opens"))
      assert_true(art.text_content.contains("Paragraph three closes"))
      assert_true(
        art.markdown.contains("![photo](https://broken.example.com/a/pic.jpg)"),
      )
    }
  }
}
