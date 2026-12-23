# fatedawn/readability (`moon-readability`)

[![CI](https://github.com/fatedawn/moon-readability/actions/workflows/stable_check.yml/badge.svg)](https://github.com/fatedawn/moon-readability/actions/workflows/stable_check.yml)
[![mooncakes.io](https://img.shields.io/badge/mooncakes.io-fatedawn%2Freadability-purple.svg)](https://mooncakes.io/docs/fatedawn/readability)
[![License: Apache-2.0](https://img.shields.io/badge/License-Apache--2.0-blue.svg)](LICENSE)

**Zero-dependency, pure MoonBit Mozilla Readability engine & LLM-ready GitHub-Flavored Markdown extractor with first-class CJK (Chinese/Japanese/Korean) scoring optimization — compiling natively to `wasm-gc`, `wasm`, `js`, and `native`.**

纯 MoonBit、零第三方依赖的网页正文提取与 AI/LLM 干净 Markdown 转换引擎。完整实现 Mozilla Readability 多轮评分、兄弟节点合并、数据表识别与条件清洗算法，并针对中文网页（微信公众号、知乎、技术专栏）做了全角标点权重、CJK 密度校准与懒加载图片提取优化。

---

## Why `fatedawn/readability`? / 为什么做这个库？

Modern AI Agents, RAG pipelines, web crawlers, and browser reader modes ingest raw HTML pages where **60%–90%** of bytes and LLM tokens are wasted on navigation bars, cookie modals, tracking scripts, sidebars, and footer links.

- **Zero external dependencies**: Self-contained tolerant HTML5 parser, entity decoder, RFC 3986 URL resolver, Readability scorer, and GFM Markdown serializer.
- **Portable everywhere**: Compiles cleanly with zero warnings (`moon check --deny-warn`) across **`wasm-gc`**, **`wasm`**, **`js`**, and **`native`**.
- **CJK-first calibration**: Standard Readability relies on ASCII commas (`,`) and Latin character lengths, often under-scoring Chinese/Japanese articles. `fatedawn/readability` counts full-width CJK clause separators (`，`, `、`, `；`, `。`) and calibrates CJK semantic density (`3x` per ideograph vs Latin characters), plus automatically promotes `data-src` / `data-original` / `data-lazy-src` images.
- **Security by default**: Strips `<script>`, `<style>`, `<noscript>`, `<form>`, inline event handlers (`onclick`, `onload`), and neutralizes `javascript:`, `vbscript:`, and `data:text/html` URIs.
- **Built-in LLM Token Compression Metrics**: Every extracted `Article` includes `TokenStats` (raw HTML chars vs Markdown chars, word & CJK counts, reading time, estimated token reduction %).

---

## Architecture / 核心流水线

```text
Raw HTML
  │
  ├─► html_parser.mbt   Tolerant HTML5 tokenizer & DOM tree (void tags, implicit closes, rawtext scripts, entities)
  │
  ├─► metadata.mbt      Multi-source metadata (JSON-LD, OpenGraph, Twitter Cards, Dublin Core, <time>, smart <title>)
  │
  ├─► scoring.mbt       Mozilla Readability 4-pass engine:
  │                       1. prep_document (strip scripts/styles/hidden, <br><br> -> <p>)
  │                       2. strip_unlikely_candidates & div-to-p promotion
  │                       3. Tree-indexed ancestor scoring + CJK clause/density boost + link density
  │                       4. Sibling merging + lazy-image promotion + RFC 3986 URL resolution
  │                       5. Data-table vs layout-table classification + conditional cleaning
  │                       6. Multi-pass fallback retry loop until char_threshold is met
  │
  └─► markdown.mbt      Deterministic GFM Markdown serializer (code fences + lang, tables, nested lists, quotes)
                        + TokenStats (compression & estimated LLM token savings)
```

---

## Quick Start / 快速上手

### Install from mooncakes.io / 安装

```bash
moon add fatedawn/readability
```

### Run Tests & CLI Demo / 运行测试与演示

```bash
# Check with warnings denied
moon check --deny-warn

# Run full test suite across wasm, wasm-gc, js, and native
moon test --target all

# Run the built-in English & Chinese extraction demo + 50-page batch check
moon run cmd/main --target wasm-gc
```

### Library Usage / 库调用示例

```mbt check
///|
test "readme quickstart example" {
  let html =
    #|<!DOCTYPE html>
    #|<html lang="en">
    #|<head>
    #|  <title>Zero-Dep MoonBit Extraction | Tech Blog</title>
    #|  <meta name="author" content="Ada Lovelace">
    #|</head>
    #|<body>
    #|  <nav><a href="/">Home</a><a href="/pricing">Pricing</a></nav>
    #|  <article class="post-content">
    #|    <h1>Zero-Dep MoonBit Extraction</h1>
    #|    <p>Raw web pages contain heavy navigation menus, ads, and scripts that pollute LLM context windows and hurt retrieval accuracy across agentic workflows.</p>
    #|    <p>With fatedawn/readability, a single pure MoonBit library extracts clean article prose, resolves <a href="/docs/api">relative links</a>, and outputs compact GitHub-Flavored Markdown.</p>
    #|  </article>
    #|  <footer>Copyright 2026</footer>
    #|</body>
    #|</html>
  let opts : @readability.ReadabilityOptions = {
    ..@readability.ReadabilityOptions::default(),
    char_threshold: 100,
    base_url: Some("https://example.com/blog/intro"),
  }
  match @readability.parse_with_options(html, opts) {
    Some(article) => {
      assert_eq(article.title, "Zero-Dep MoonBit Extraction")
      assert_eq(article.byline, Some("Ada Lovelace"))
      assert_true(
        article.markdown.contains(
          "[relative links](https://example.com/docs/api)",
        ),
      )
      assert_false(article.markdown.contains("Copyright 2026"))
      assert_true(article.stats.token_savings_percent > 30.0)
    }
    None => fail("expected article")
  }
}
```

### Public API Overview / 公共 API 一览

| Function | Description |
| :--- | :--- |
| `parse(html, base_url?) -> Article?` | Full Readability extraction returning metadata, clean HTML, plain text, GFM Markdown, and `TokenStats`. |
| `parse_with_options(html, options) -> Article?` | Custom extraction controlling `char_threshold`, `nb_top_candidates`, `keep_classes`, `fix_lazy_images`, `strip_duplicate_title`, `cjk_aware`, and `link_density_modifier`. |
| `extract_markdown(html, base_url?) -> String?` | One-call helper returning `# Title` + metadata subtitle + clean GFM Markdown ready for LLM prompts. |
| `is_probably_readerable(html, options?) -> Bool` | Fast pre-filter checking whether a page contains substantive article prose before running full extraction. |
| `html_to_markdown(html, base_url?) -> String` | Direct HTML fragment to GFM Markdown conversion without Readability boilerplate pruning. |
| `parse_html(html) -> DomNode` | Standalone tolerant HTML5 parser producing a clean inspectable DOM tree. |
| `serialize_html(node) -> String` | Escaped HTML5 serializer for DOM nodes. |
| `extract_metadata(doc) -> ArticleMetadata` | Extracts JSON-LD, OpenGraph, Twitter Card, Dublin Core, `<time>`, and `<title>` metadata. |
| `decode_html_entities(input) -> String` | HTML5 named, decimal, hex, and Windows-1252 entity decoder. |
| `resolve_url(href, base_url) -> String` | RFC 3986 relative URL resolver with XSS scheme neutralization. |
| `select_best_srcset_url(srcset) -> String?` | Selects the highest-resolution candidate URL from `srcset` width (`1600w`) or density (`2x`) descriptors. |
| `Article::to_json(self) -> String` | Zero-dependency RFC 8259 JSON serializer for `Article`, `ArticleMetadata`, and `TokenStats`. |

---

## Quantitative Benchmark vs Mozilla Readability.js / 性能基准对比

Reproducible 6-document multilingual benchmark (`en_tech`, `zh_wechat`, `wikipedia`, `substack`, `ja_tech`, `ko_tech`) × 100 iterations (**600 full parses** including HTML5 parsing, Readability scoring, and Markdown/text extraction) on Windows x64 + Node.js v24.12.0 (`cmd/bench` + `bench/run_bench.mjs`):

| Engine & Target | 600 Parses Total | Latency / Doc | Throughput | Speedup vs Readability.js | Success |
| :--- | ---: | ---: | ---: | ---: | ---: |
| **Mozilla `@mozilla/readability` + `jsdom`** | `17,699.8 ms` | `29.500 ms` | `34 docs/s` | `1.0x` | `600/600` |
| **`fatedawn/readability` (MoonBit `--target js`)** | `717.2 ms` | `1.195 ms` | `837 docs/s` | **`24.7x faster`** | `600/600` |
| **`fatedawn/readability` (MoonBit `--target native`)** | **`302.8 ms`** | **`0.505 ms`** | **`1,981 docs/s`** | **`58.5x faster`** | `600/600` |

- **LLM Token Compression**: Across the 6 multilingual pages, `fatedawn/readability` shrinks estimated tokens from `2,632 -> 1,449` (**45.0% savings**) with deterministic Markdown output (`298,500` chars identical across `native` and `js` targets).
- **Title Cleaning**: Automatically strips site suffixes (`- Wikipedia`, `— Engineering Letters`, `| 技術ブログ`) where Mozilla Readability.js leaves them attached.
- **Reproduce locally**:
  ```bash
  moon build --release --target native && moon build --release --target js
  cd bench && npm install && node run_bench.mjs
  ```

---

## Sample CLI Output / 运行效果示例

```text
--- Demo: English Tech Article ---
Readerable pre-check: true
Title:         Deterministic Web Extraction for AI Agents
Author:        Neil Li
Site:          MoonBit Systems Blog
Pass used:     0
Compression:   2011 raw HTML chars -> 841 Markdown chars
LLM Tokens:    ~588 -> ~214 (saved 63.6%)
Reading time:  1 min

--- Demo: Chinese CJK Article ---
Readerable pre-check: true
Title:         为什么 AI Agent 需要零依赖的纯 MoonBit 正文提取器
Author:        fatedawn
Site:          工程手记
Pass used:     0
Compression:   886 raw HTML chars -> 348 Markdown chars
LLM Tokens:    ~536 -> ~312 (saved 41.8%)
Reading time:  1 min
```

---

## Open-Source Compliance & Attribution / 开源合规与参考说明

- **License**: [Apache-2.0](LICENSE)
- **Algorithm Reference**: The multi-pass candidate scoring, link-density weighting, sibling inclusion, conditional cleaning, and `isProbablyReaderable` heuristics are inspired by and follow the public design specification of [Mozilla Readability.js](https://github.com/mozilla/readability) (Apache-2.0), independently implemented from scratch in pure MoonBit with original extensions for tolerant zero-dependency HTML5 parsing, CJK punctuation/density calibration, lazy-image promotion, and GFM Markdown export.

## Roadmap / 后续规划

- [x] **v0.1.0**: Zero-dependency HTML5 parser, entity decoder, RFC 3986 URL resolver, JSON-LD/OG metadata extractor, 4-pass Mozilla Readability engine, CJK density calibration, GFM Markdown exporter, TokenStats, multi-target CI (`wasm`, `wasm-gc`, `js`, `native`).
- [x] **v0.2.0**: `<picture><source>` and `srcset` highest-resolution image selector, RFC 8259 JSON serialization (`Article::to_json`), real-world corpus conformance suite (Wikipedia, Medium/Substack, GitHub README, Japanese, Korean, broken HTML — 33/33 passing across all 4 targets in debug & release), and reusable `SKILL.md` for AI agents.
- [x] **v0.2.1**: Published to [mooncakes.io](https://mooncakes.io/docs/fatedawn/readability) (`fatedawn/readability`) + reproducible multilingual benchmark suite (`cmd/bench` + `bench/run_bench.mjs`: **58.5x faster** Native / **24.7x faster** JS than `@mozilla/readability` + `jsdom`).
- [ ] **v0.3.0**: WebAssembly Component Model (WIT) bindings and streaming chunk API.
