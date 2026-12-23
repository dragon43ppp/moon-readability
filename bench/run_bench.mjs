import { execFileSync } from "node:child_process";
import { performance } from "node:perf_hooks";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { JSDOM } from "jsdom";
import { Readability } from "@mozilla/readability";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(__dirname, "..");

const docs = [
  {
    name: "en_tech",
    url: "https://example.com/posts/readability",
    html: `<!DOCTYPE html><html lang="en"><head><title>Deterministic Web Extraction for AI Agents | MoonBit Blog</title><meta name="author" content="Neil Li"><style>.ad{display:block}</style><script>console.log(1)</script></head><body><header><nav><a href="/">Home</a><a href="/docs">Docs</a><a href="/login">Sign In</a></nav></header><div class="cookie-banner">Accept 42 cookies</div><article class="post-content"><h1>Deterministic Web Extraction for AI Agents</h1><p>Modern AI coding and research agents ingest thousands of web pages every day. Passing raw HTML directly to an LLM wastes 70% to 90% of the context window on navigation bars, CSS, tracking scripts, and sidebar recommendations.</p><p><strong>fatedawn/readability</strong> implements Mozilla Readability multi-pass scoring in pure, zero-dependency MoonBit, adding CJK punctuation optimization and deterministic GitHub-Flavored Markdown export across Wasm, JS, and Native targets.</p><pre><code class="language-moonbit">match @readability.extract_markdown(html) { Some(md) => println(md) None => () }</code></pre><table><thead><tr><th>Stage</th><th>Role</th></tr></thead><tbody><tr><td>HTML5 Parser</td><td>Zero-dependency tolerant DOM</td></tr><tr><td>Scorer</td><td>Multi-pass pruning</td></tr></tbody></table></article><aside class="sidebar"><a href="/1">Spam 1</a><a href="/2">Spam 2</a></aside><footer>Copyright 2026</footer></body></html>`,
  },
  {
    name: "zh_wechat",
    url: "https://cn.example.com/p/42",
    html: `<!DOCTYPE html><html lang="zh-CN"><head><title>为什么 AI Agent 需要零依赖的纯 MoonBit 正文提取器 | 工程手记</title><meta name="author" content="fatedawn"></head><body><nav class="navbar"><a href="/">首页</a><a href="/rank">榜单</a><a href="/vip">会员</a></nav><div id="js_content" class="rich_media_content"><p>在多站点情报采集与知识库构建场景中，网页源码充斥着广告位、登录弹窗、侧边推荐和冗余脚本。通过纯 MoonBit 实现的 Readability 引擎，我们可以在毫秒级剥离全部噪声并生成干净的 Markdown。</p><p>针对中文排版特点，引擎对全角逗号、顿号、分号与句号赋予了合理的子句权重，并自动提升微信公众号和知乎常见的 data-src 懒加载图片地址，避免正文图片丢失。</p><p>由于整个解析器、评分器与 Markdown 序列化器完全不依赖任何第三方库，同一份代码可以无缝编译为 WebAssembly、JavaScript 和 Native 二进制，既能放进边缘节点也能嵌入本地客户端。</p><img src="data:image/gif;base64,R0lGODlhAQABAAAAACw=" data-src="/img/architecture.png" alt="架构示意图"></div><div class="related-articles"><a href="/a">相关推荐一</a><a href="/b">相关推荐二</a></div></body></html>`,
  },
  {
    name: "wikipedia",
    url: "https://en.wikipedia.org/wiki/WebAssembly",
    html: `<!DOCTYPE html><html lang="en"><head><title>WebAssembly - Wikipedia</title><meta property="og:site_name" content="Wikipedia"></head><body><nav id="mw-navigation" role="navigation"><a href="/wiki/Main_Page">Main page</a><a href="/wiki/Contents">Contents</a></nav><div id="content" class="mw-body"><h1 id="firstHeading">WebAssembly</h1><div id="mw-content-text" class="mw-parser-output"><div class="toc" role="navigation"><h2>Contents</h2><ul><li><a href="#History">1 History</a></li><li><a href="#Design">2 Design</a></li></ul></div><p><b>WebAssembly</b> (abbreviated <i>Wasm</i>) is a binary instruction format for a stack-based virtual machine. Wasm is designed as a portable compilation target for programming languages, enabling deployment on the web for client and server applications.</p><p>First announced in 2015 and released in March 2017, WebAssembly became a World Wide Web Consortium recommendation in December 2019 and received the Programming Languages Software Award from ACM SIGPLAN in 2021.</p><h2>Design</h2><p>WebAssembly provides a compact binary format, deterministic execution semantics, linear memory safety, and garbage-collected managed structs via the WasmGC proposal, allowing modern functional languages to ship tiny standalone binaries.</p><table class="wikitable"><thead><tr><th>Proposal</th><th>Status</th></tr></thead><tbody><tr><td>WasmGC</td><td>Standardized</td></tr><tr><td>Component Model</td><td>Active</td></tr></tbody></table></div></div><footer id="footer"><a href="/wiki/Privacy">Privacy policy</a></footer></body></html>`,
  },
  {
    name: "substack",
    url: "https://letters.example.com/p/html-streaming",
    html: `<!DOCTYPE html><html lang="en"><head><title>How Modern Browsers Stream HTML — Engineering Letters</title><meta name="author" content="Maya Chen"></head><body><div class="subscribe-banner"><form><input type="email"><button>Subscribe</button></form></div><article class="prose post-body"><p>Streaming HTML tokenizers avoid buffering entire network responses before building the DOM tree. Instead, incremental state machines classify tags, attributes, and character references in a single linear pass over input code points.</p><figure><picture><source srcset="/img/flow-480.webp 480w, /img/flow-1600.webp 1600w, /img/flow-960.webp 960w" type="image/webp"><img src="data:image/svg+xml,<svg/>" alt="Tokenizer state machine"></picture><figcaption>Figure 1: Single-pass HTML5 tokenizer pipeline.</figcaption></figure><p>When paired with deterministic Readability scoring and Markdown export, downstream LLM agents receive clean prose, resolved high-resolution figure URLs, and structured metadata with minimal token waste.</p></article><div class="related-posts"><a href="/p/other">Read next issue</a></div></body></html>`,
  },
  {
    name: "ja_tech",
    url: "https://jp.example.com/posts/moonbit",
    html: `<!DOCTYPE html><html lang="ja"><head><title>MoonBit で実装する高速 HTML 抽出エンジン | 技術ブログ</title><meta name="author" content="佐藤健太"></head><body><nav><a href="/">ホーム</a><a href="/tags">タグ一覧</a></nav><article class="entry-content"><h1>MoonBit で実装する高速 HTML 抽出エンジン</h1><p>近年の生成 AI エージェントでは、Web ページから本文のみを正確に抽出し、不要なナビゲーションや広告バナーを取り除く前処理が不可欠です。生の HTML をそのまま入力すると、コンテキストウィンドウの大部分が無駄なマークアップに消費されます。</p><p>本ライブラリは依存ゼロの純粋な MoonBit で記述されており、日本語や中国語の句読点と文字密度を考慮したスコアリングを行います。さらに WebAssembly GC・JavaScript・Native のすべてのターゲットで同一のテストを通過します。</p><p>結果として、エッジ環境からローカル CLI まで幅広い環境で安全かつ決定論的に Markdown を生成できます。</p></article><aside class="sidebar"><a href="/ad">スポンサー記事</a></aside></body></html>`,
  },
  {
    name: "ko_tech",
    url: "https://kr.example.com/posts/moonbit",
    html: `<!DOCTYPE html><html lang="ko"><head><title>순수 MoonBit으로 만드는 웹 본문 추출기 - 개발 노트</title></head><body><header><nav><a href="/">홈</a><a href="/about">소개</a></nav></header><main class="article-content"><p>AI 에이전트와 RAG 파이프라인에서 웹 페이지 원문을 그대로 입력하면 내비게이션, 광고, 쿠키 배너 등 불필요한 HTML 태그가 토큰을 크게 낭비합니다. 따라서 결정론적인 본문 추출과 마크다운 변환 단계가 매우 중요합니다.</p><p>이 라이브러리는 외부 의존성 없이 HTML5 파서, 메타데이터 추출기, 다단계 Readability 점수 계산기, 그리고 GFM 마크다운 변환기를 하나의 MoonBit 모듈로 제공합니다.</p><p>한글, 중국어, 일본어 문자의 정보 밀도를 반영하여 동아시아 언어 문서도 정확하게 판별하고 안정적으로 본문을 추출합니다.</p></main><footer><a href="/terms">이용약관</a></footer></body></html>`,
  },
];

const ROUNDS = 100;
const TOTAL = ROUNDS * docs.length;

// 1. Mozilla Readability.js + JSDOM
let mozOk = 0;
let mozTextLen = 0;
const mozTitles = {};
// Warmup
for (const d of docs) {
  const dom = new JSDOM(d.html, { url: d.url });
  const a = new Readability(dom.window.document).parse();
  mozTitles[d.name] = a ? a.title : null;
}
const tMoz0 = performance.now();
for (let r = 0; r < ROUNDS; r++) {
  for (const d of docs) {
    const dom = new JSDOM(d.html, { url: d.url });
    const a = new Readability(dom.window.document).parse();
    if (a) {
      mozOk++;
      mozTextLen += a.textContent.length;
    }
  }
}
const mozMs = performance.now() - tMoz0;

// 2. MoonBit Native release (600 docs inside binary)
const nativeBin = path.join(root, "_build", "native", "release", "build", "cmd", "bench", "bench.exe");
execFileSync(nativeBin, { encoding: "utf8" }); // warmup
const tNat0 = performance.now();
const natOut = execFileSync(nativeBin, { encoding: "utf8" }).trim();
const natMs = performance.now() - tNat0;

// 3. MoonBit JS release (600 docs in Node)
const jsBin = path.join(root, "_build", "js", "release", "build", "cmd", "bench", "bench.js");
execFileSync(process.execPath, [jsBin], { encoding: "utf8" }); // warmup
const tJs0 = performance.now();
const jsOut = execFileSync(process.execPath, [jsBin], { encoding: "utf8" }).trim();
const jsMs = performance.now() - tJs0;

console.log("=== Quantitative Benchmark (600 parses = 6 multilingual HTML docs x 100 rounds) ===");
console.log(`Mozilla Readability.js + JSDOM : ${mozMs.toFixed(1)} ms (${(mozMs / TOTAL).toFixed(3)} ms/doc, ${((TOTAL * 1000) / mozMs).toFixed(0)} docs/s) ok=${mozOk}/${TOTAL}`);
console.log(`MoonBit JS (--target js)       : ${jsMs.toFixed(1)} ms (${(jsMs / TOTAL).toFixed(3)} ms/doc, ${((TOTAL * 1000) / jsMs).toFixed(0)} docs/s) -> ${(mozMs / jsMs).toFixed(1)}x faster | ${jsOut}`);
console.log(`MoonBit Native (--target native): ${natMs.toFixed(1)} ms (${(natMs / TOTAL).toFixed(3)} ms/doc, ${((TOTAL * 1000) / natMs).toFixed(0)} docs/s) -> ${(mozMs / natMs).toFixed(1)}x faster | ${natOut}`);
console.log("Mozilla extracted titles:", mozTitles);
