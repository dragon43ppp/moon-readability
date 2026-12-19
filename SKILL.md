---
name: moon-readability
description: Zero-dependency pure MoonBit web article extraction, Mozilla Readability scoring, CJK calibration, and LLM-ready GFM Markdown conversion (`fatedawn/readability`).
---

# `fatedawn/readability` Agent Skill

Use `fatedawn/readability` whenever a MoonBit application, AI agent, web crawler, or WebAssembly worker needs to turn raw HTML into clean article prose, structured metadata, JSON payloads, or token-efficient GitHub-Flavored Markdown.

## Installation

```bash
moon add fatedawn/readability
```

Import in `moon.pkg`:

```moonbit
import {
  "fatedawn/readability" @readability,
}
```

## Recommended Patterns

### 1. Fast Pre-Filter Before Full Extraction

```moonbit
if @readability.is_probably_readerable(raw_html) {
  match @readability.extract_markdown(raw_html, base_url=page_url) {
    Some(md) => use_markdown(md)
    None => fallback()
  }
}
```

### 2. Full Extraction + JSON Tool Response + Token Stats

```moonbit
match @readability.parse(raw_html, base_url=page_url) {
  Some(article) => {
    let payload_json = article.to_json()
    let saved_pct = article.stats.token_savings_percent
    // Return payload_json directly from an MCP / Agent tool
  }
  None => ()
}
```

### 3. Direct HTML Fragment to Markdown

```moonbit
let md = @readability.html_to_markdown(html_fragment, base_url=page_url)
```

## Key Guarantees

- Zero external dependencies; passes `moon check --deny-warn` and `moon test --target all --release` on `wasm`, `wasm-gc`, `js`, and `native`.
- CJK-aware scoring (`cjk_aware = true` by default): counts full-width CJK clause separators (`，`, `、`, `；`, `。`) and calibrates CJK character density (`3x`).
- Automatic lazy-image (`data-src`, `data-original`, `data-lazy-src`) and `<picture><source srcset>` highest-resolution image promotion.
- Security sanitization: removes scripts/styles/event handlers and neutralizes `javascript:`, `vbscript:`, and `data:text/html` URIs.
