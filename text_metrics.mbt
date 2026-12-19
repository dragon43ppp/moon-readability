///|
/// Collapses consecutive whitespace into single ASCII spaces and trims leading/trailing whitespace.
pub fn normalize_whitespace(input : String) -> String {
  let sb = StringBuilder()
  let mut in_ws = true
  for ch in input {
    if is_whitespace_char(ch) {
      if !in_ws {
        sb.write_char(' ')
        in_ws = true
      }
    } else {
      sb.write_char(ch)
      in_ws = false
    }
  }
  let s = sb.to_string()
  if s.has_suffix(" ") {
    let chars = s.to_array()
    slice_chars(chars, 0, chars.length() - 1)
  } else {
    s
  }
}

///|
/// Returns true if `ch` is a CJK ideograph, Hiragana, Katakana, or Hangul syllable.
pub fn is_cjk_char(ch : Char) -> Bool {
  let cp = ch.to_int()
  (cp >= 0x4E00 && cp <= 0x9FFF) ||
  (cp >= 0x3400 && cp <= 0x4DBF) ||
  (cp >= 0xF900 && cp <= 0xFAFF) ||
  (cp >= 0x3040 && cp <= 0x30FF) ||
  (cp >= 0xAC00 && cp <= 0xD7AF)
}

///|
/// Counts CJK characters in `input`.
pub fn count_cjk_chars(input : String) -> Int32 {
  let mut count = 0
  for ch in input {
    if is_cjk_char(ch) {
      count += 1
    }
  }
  count
}

///|
/// Counts words in mixed Latin/CJK text: each space-delimited Latin token counts as 1 word
/// and each CJK character counts as 1 word unit.
pub fn count_words(input : String) -> Int32 {
  let mut words = 0
  let mut in_word = false
  for ch in input {
    if is_cjk_char(ch) {
      if in_word {
        words += 1
        in_word = false
      }
      words += 1
    } else if is_ascii_alnum(ch) || ch == '\'' || ch == '-' || ch == '_' {
      in_word = true
    } else if ch.to_int() > 0x7F && !is_whitespace_char(ch) && !is_cjk_punct(ch) {
      in_word = true
    } else if in_word {
      words += 1
      in_word = false
    }
  }
  if in_word {
    words += 1
  }
  words
}

///|
fn is_cjk_punct(ch : Char) -> Bool {
  match ch {
    '，'
    | '。'
    | '、'
    | '；'
    | '：'
    | '？'
    | '！'
    | '（'
    | '）'
    | '【'
    | '】'
    | '《'
    | '》'
    | '「'
    | '」'
    | '『'
    | '』'
    | '“'
    | '”'
    | '‘'
    | '’'
    | '—'
    | '…' => true
    _ => false
  }
}

///|
/// Counts comma-like clause separators for Mozilla Readability paragraph scoring.
/// When `cjk_aware` is enabled, full-width CJK punctuation (`，`, `、`, `；`, `。`) also counts.
pub fn count_clause_separators(input : String, cjk_aware : Bool) -> Int32 {
  let mut count = 0
  for ch in input {
    if ch == ',' {
      count += 1
    } else if cjk_aware &&
      (ch == '，' || ch == '、' || ch == '；' || ch == '。') {
      count += 1
    }
  }
  count
}

///|
/// Effective character length for Readability thresholds: CJK ideographs carry ~3x higher semantic
/// density per code point than Latin letters (a 2-char Chinese word corresponds to ~6 Latin chars
/// including space), so `cjk_aware` weights each CJK character as 3 units.
pub fn effective_content_length(input : String, cjk_aware : Bool) -> Int32 {
  let trimmed = normalize_whitespace(input)
  if !cjk_aware {
    return trimmed.char_length()
  }
  let mut weighted = 0
  for ch in trimmed {
    if is_cjk_char(ch) {
      weighted += 3
    } else {
      weighted += 1
    }
  }
  weighted
}

///|
/// Estimates LLM token count (BPE-calibrated heuristic for mixed English, HTML markup, and CJK).
pub fn estimate_tokens(input : String) -> Int32 {
  if input.is_empty() {
    return 0
  }
  let mut cjk = 0
  let mut markup_symbols = 0
  let mut other = 0
  for ch in input {
    if is_cjk_char(ch) {
      cjk += 1
    } else if ch == '<' || ch == '>' || ch == '=' || ch == '"' || ch == '/' {
      markup_symbols += 1
    } else {
      other += 1
    }
  }
  // CJK ~1.4 tokens/char, markup delimiters ~0.6 tokens/char, prose ASCII ~0.25 tokens/char
  let est = cjk.to_double() * 1.4 +
    markup_symbols.to_double() * 0.55 +
    other.to_double() * 0.25
  let rounded = (est + 0.5).to_int()
  if rounded < 1 {
    1
  } else {
    rounded
  }
}

///|
/// Computes compression, reading time, and LLM token-reduction metrics.
pub fn compute_token_stats(
  raw_html : String,
  clean_html : String,
  markdown : String,
  text_content : String,
) -> TokenStats {
  let raw_chars = raw_html.char_length()
  let clean_chars = clean_html.char_length()
  let md_chars = markdown.char_length()
  let txt_chars = text_content.char_length()
  let words = count_words(text_content)
  let cjk_chars = count_cjk_chars(text_content)
  // Average reading speed: ~220 Latin words/min, ~350 CJK chars/min
  let latin_words = if words > cjk_chars { words - cjk_chars } else { 0 }
  let raw_minutes = latin_words.to_double() / 220.0 +
    cjk_chars.to_double() / 350.0
  let reading_min = if txt_chars == 0 {
    0
  } else {
    let m = (raw_minutes + 0.99).to_int()
    if m < 1 {
      1
    } else {
      m
    }
  }
  let est_raw = estimate_tokens(raw_html)
  let est_md = estimate_tokens(markdown)
  let savings = if est_raw <= 0 {
    0.0
  } else {
    let pct = (est_raw - est_md).to_double() * 100.0 / est_raw.to_double()
    if pct < 0.0 {
      0.0
    } else if pct > 100.0 {
      100.0
    } else {
      // Round to 1 decimal place
      (pct * 10.0 + 0.5).to_int().to_double() / 10.0
    }
  }
  {
    raw_html_chars: raw_chars,
    clean_html_chars: clean_chars,
    markdown_chars: md_chars,
    text_chars: txt_chars,
    word_count: words,
    cjk_char_count: cjk_chars,
    reading_time_minutes: reading_min,
    estimated_raw_tokens: est_raw,
    estimated_markdown_tokens: est_md,
    token_savings_percent: savings,
  }
}

///|
/// Computes token-level similarity in `[0.0, 1.0]` between two strings (used for duplicate title stripping).
pub fn text_similarity(a : String, b : String) -> Double {
  let tok_a = tokenize_for_similarity(a)
  let tok_b = tokenize_for_similarity(b)
  if tok_a.is_empty() || tok_b.is_empty() {
    return 0.0
  }
  let set_a : Map[String, Bool] = Map([])
  for t in tok_a {
    set_a[t] = true
  }
  let mut matched = 0
  let mut total_b = 0
  for t in tok_b {
    total_b += 1
    if set_a.contains(t) {
      matched += 1
    }
  }
  let mut matched_a = 0
  let set_b : Map[String, Bool] = Map([])
  for t in tok_b {
    set_b[t] = true
  }
  for t in tok_a {
    if set_b.contains(t) {
      matched_a += 1
    }
  }
  let r1 = matched.to_double() / total_b.to_double()
  let r2 = matched_a.to_double() / tok_a.length().to_double()
  (r1 + r2) / 2.0
}

///|
fn tokenize_for_similarity(s : String) -> Array[String] {
  let out : Array[String] = []
  let cur = StringBuilder()
  for ch in s {
    if is_cjk_char(ch) {
      let w = cur.to_string()
      if !w.is_empty() {
        out.push(w)
        cur.reset()
      }
      let csb = StringBuilder()
      csb.write_char(ch)
      out.push(csb.to_string())
    } else if is_ascii_alnum(ch) {
      cur.write_char(ascii_to_lower(ch))
    } else {
      let w = cur.to_string()
      if !w.is_empty() {
        out.push(w)
        cur.reset()
      }
    }
  }
  let tail = cur.to_string()
  if !tail.is_empty() {
    out.push(tail)
  }
  out
}

///|
/// Checks if string `haystack` (assumed lowercase) contains any token from `needles`.
fn contains_any_substr(haystack : String, needles : Array[String]) -> Bool {
  for needle in needles {
    if haystack.contains(needle) {
      return true
    }
  }
  false
}
