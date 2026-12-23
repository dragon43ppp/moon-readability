# Changelog

All notable changes to `fatedawn/readability` (`moon-readability`) are documented in this file.

## [0.2.1] - 2026-12-23

### Added
- **Published on `mooncakes.io`**: Officially published as `fatedawn/readability` (`moon add fatedawn/readability`).
- **Quantitative Benchmark Suite vs Mozilla Readability.js** (`cmd/bench` + `bench/run_bench.mjs`): Reproducible 6-document multilingual benchmark (EN, ZH, Wikipedia, Substack, JA, KO × 100 rounds = 600 parses), demonstrating **`58.5x` speedup on Native (`0.505 ms/doc`, `1,981 docs/s`)** and **`24.7x` speedup on JS (`1.195 ms/doc`, `837 docs/s`)** over `@mozilla/readability` + `jsdom` (`29.500 ms/doc`, `34 docs/s`), with 45.0% LLM token compression.

## [0.2.0] - 2026-12-19

### Added
- **High-Resolution `srcset` & `<picture>` Selector** (`srcset.mbt`): Parses width (`1600w`) and pixel-density (`2x`) descriptors while tolerating commas inside CDN URL parameters; promotes `<picture><source srcset>` onto child `<img>` elements.
- **RFC 8259 JSON Serialization** (`json_export.mbt`): Zero-dependency `Article::to_json()`, `ArticleMetadata::to_json()`, `TokenStats::to_json()`, and `json_escape_string()` for AI agent tool outputs and CLI piping.
- **Real-World Web Corpus Suite** (`corpus_test.mbt`): Added conformance tests for Wikipedia, Medium/Substack `<picture>`, GitHub README nested code fences, Japanese & Korean CJK articles, and malformed unclosed HTML (33/33 tests passing across `wasm`, `wasm-gc`, `js`, `native` in debug & release).
- **Agent Integration Skill** (`SKILL.md`): Reusable skill specification for AI coding and research agents.

## [0.1.0] - 2026-12-19

### Added
- **HTML5 Entities & RFC 3986 URLs** (`entities.mbt`, `url.mbt`): Named/decimal/hex HTML5 character entity decoding with Windows-1252 remapping; RFC 3986 relative/protocol-relative/dot-segment URL resolution with `javascript:` / `vbscript:` / `data:text/html` neutralization.
- **Zero-Dependency Tolerant HTML5 Parser** (`html_parser.mbt`): Void tags, implicit closing (`<p>`, `<li>`, `<dt>`, `<dd>`, `<tr>`, `<td>`, `<th>`, `<option>`, `<head>`), raw-text `<script>`/`<style>`/`<textarea>`/`<title>` scanning, comments/CDATA/DOCTYPE handling, DOM cloning, and escaped HTML serialization.
- **CJK-Aware Text & Token Metrics** (`text_metrics.mbt`): Mixed English/CJK word counting, full-width CJK punctuation clause detection (`，`, `、`, `；`, `。`), 3x CJK semantic density calibration, reading time estimation, and BPE-calibrated LLM token reduction metrics (`TokenStats`).
- **Multi-Source Metadata Extractor** (`metadata.mbt`): JSON-LD (`Article`, `NewsArticle`, `BlogPosting`), OpenGraph, Twitter Cards, Dublin Core, standard `<meta>`, `<time datetime>`, `<html lang/dir>`, and smart `<title>` site-name separator stripping.
- **Mozilla Readability Multi-Pass Engine** (`scoring.mbt`, `readability.mbt`): `is_probably_readerable`, 4-pass fallback retry loop, tree-indexed ancestor scoring, link-density adjustment, sibling merging, lazy-image `data-src` promotion, data-table vs layout-table classification, conditional cleaning, duplicate heading stripping, and attribute sanitization.
- **LLM-Ready GFM Markdown Exporter & CLI** (`markdown.mbt`, `cmd/main/main.mbt`): Fenced code blocks with language class detection, GFM tables with pipe escaping, nested lists, blockquotes, inline formatting, and runnable EN/ZH demo + 50-page batch check.
- **Multi-Target Verification**: 25+ tests passing in debug & release modes across `wasm`, `wasm-gc`, `js`, and `native` with `moon check --deny-warn`.
