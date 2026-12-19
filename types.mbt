///|
/// HTML DOM node representing either a text leaf or an element with attributes and children.
#derive(Eq, Debug)
pub(all) enum DomNode {
  Text(String)
  Element(ElementData)
}

///|
/// Structured data for an HTML element node.
#derive(Eq, Debug)
pub(all) struct ElementData {
  mut tag : String
  attrs : Array[(String, String)]
  children : Array[DomNode]
}

///|
/// Configuration options controlling Mozilla Readability extraction and Markdown export.
#derive(Eq, Debug)
pub(all) struct ReadabilityOptions {
  /// Minimum character count required for an extracted article candidate.
  char_threshold : Int32
  /// Number of top-scoring candidate nodes to compare when selecting the article root.
  nb_top_candidates : Int32
  /// Optional base URL (e.g. `https://example.com/posts/hello`) used to resolve relative links and images.
  base_url : String?
  /// Preserve element `class` attributes on the cleaned HTML output.
  keep_classes : Bool
  /// Link density modifier added to default link-density thresholds (default `0.0`).
  link_density_modifier : Double
  /// Promote lazy-loaded image attributes (`data-src`, `data-original`, `data-lazy-src`) to `src`.
  fix_lazy_images : Bool
  /// Remove heading elements that duplicate the extracted article title.
  strip_duplicate_title : Bool
  /// Enable CJK punctuation (`，`, `。`, `、`, `；`) and character-density scoring boosts.
  cjk_aware : Bool
}

///|
/// Returns the default `ReadabilityOptions`, matching Mozilla Readability defaults plus CJK awareness.
pub fn ReadabilityOptions::default() -> ReadabilityOptions {
  {
    char_threshold: 500,
    nb_top_candidates: 5,
    base_url: None,
    keep_classes: false,
    link_density_modifier: 0.0,
    fix_lazy_images: true,
    strip_duplicate_title: true,
    cjk_aware: true,
  }
}

///|
/// Options for the fast pre-filter `is_probably_readerable`.
#derive(Eq, Debug)
pub(all) struct ReaderableOptions {
  /// Minimum paragraph content length to contribute to the readability score.
  min_content_length : Int32
  /// Minimum cumulative score required to consider a document readerable.
  min_score : Double
}

///|
/// Returns default `ReaderableOptions` (`min_content_length = 140`, `min_score = 20.0`).
pub fn ReaderableOptions::default() -> ReaderableOptions {
  { min_content_length: 140, min_score: 20.0, }
}

///|
/// Metadata extracted from JSON-LD, OpenGraph, Twitter Cards, Dublin Core, and document markup.
#derive(Eq, Debug)
pub(all) struct ArticleMetadata {
  title : String
  byline : String?
  excerpt : String?
  site_name : String?
  published_time : String?
  lang : String?
  dir : String?
}

///|
/// Compression and LLM token-reduction metrics comparing raw HTML against extracted content.
#derive(Eq, Debug)
pub(all) struct TokenStats {
  raw_html_chars : Int32
  clean_html_chars : Int32
  markdown_chars : Int32
  text_chars : Int32
  word_count : Int32
  cjk_char_count : Int32
  reading_time_minutes : Int32
  estimated_raw_tokens : Int32
  estimated_markdown_tokens : Int32
  /// Percentage of estimated tokens saved relative to raw HTML (0.0 to 100.0).
  token_savings_percent : Double
}

///|
/// Extracted main article with metadata, clean HTML, plain text, LLM-ready Markdown, and token stats.
#derive(Eq, Debug)
pub(all) struct Article {
  title : String
  byline : String?
  excerpt : String?
  site_name : String?
  published_time : String?
  lang : String?
  dir : String?
  /// Sanitized article HTML fragment.
  content_html : String
  /// Normalized plain text of the extracted article.
  text_content : String
  /// Clean, token-efficient GitHub-Flavored Markdown representation.
  markdown : String
  /// Character length of `text_content`.
  length : Int32
  /// Compression and reading metrics.
  stats : TokenStats
  /// Which Readability cleaning pass succeeded (0 = strictest, higher = fallback passes).
  pass_used : Int32
}
