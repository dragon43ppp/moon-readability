# Changelog

All notable changes to `fatedawn/readability` (`moon-readability`) are documented in this file.

## [0.1.0] - 2026-12-19

### Added
- **HTML5 Entities & RFC 3986 URLs** (`entities.mbt`, `url.mbt`): Named/decimal/hex HTML5 character entity decoding with Windows-1252 remapping; RFC 3986 relative/protocol-relative/dot-segment URL resolution with `javascript:` / `vbscript:` / `data:text/html` neutralization.
- **Zero-Dependency Tolerant HTML5 Parser** (`html_parser.mbt`): Void tags, implicit closing (`<p>`, `<li>`, `<dt>`, `<dd>`, `<tr>`, `<td>`, `<th>`, `<option>`, `<head>`), raw-text `<script>`/`<style>`/`<textarea>`/`<title>` scanning, comments/CDATA/DOCTYPE handling, DOM cloning, and escaped HTML serialization.
- **CJK-Aware Text & Token Metrics** (`text_metrics.mbt`): Mixed English/CJK word counting, full-width CJK punctuation clause detection (`，`, `、`, `；`, `。`), 3x CJK semantic density calibration, reading time estimation, and BPE-calibrated LLM token reduction metrics (`TokenStats`).
- **Multi-Source Metadata Extractor** (`metadata.mbt`): JSON-LD (`Article`, `NewsArticle`, `BlogPosting`), OpenGraph, Twitter Cards, Dublin Core, standard `<meta>`, `<time datetime>`, `<html lang/dir>`, and smart `<title>` site-name separator stripping.
- **Mozilla Readability Multi-Pass Engine** (`scoring.mbt`, `readability.mbt`): `is_probably_readerable`, 4-pass fallback retry loop, tree-indexed ancestor scoring, link-density adjustment, sibling merging, lazy-image `data-src` promotion, data-table vs layout-table classification, conditional cleaning, duplicate heading stripping, and attribute sanitization.
- **LLM-Ready GFM Markdown Exporter & CLI** (`markdown.mbt`, `cmd/main/main.mbt`): Fenced code blocks with language class detection, GFM tables with pipe escaping, nested lists, blockquotes, inline formatting, and runnable EN/ZH demo + 50-page batch check.
- **Multi-Target Verification**: 25+ tests passing in debug & release modes across `wasm`, `wasm-gc`, `js`, and `native` with `moon check --deny-warn`.
