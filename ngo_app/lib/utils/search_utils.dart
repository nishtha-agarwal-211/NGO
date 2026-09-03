/// Utilities for sanitising user-supplied search terms before they are
/// interpolated into PostgREST filter strings (e.g. `.or()`).
///
/// PostgREST uses `,` to separate filter clauses and `.` to separate
/// column/operator/value triples inside an `.or()` string. If a raw
/// user search term contains these characters it can break the filter
/// syntax or — worse — return unintended data.
class SearchUtils {
  SearchUtils._();

  /// Strip characters that have structural meaning in PostgREST filter
  /// strings so the value can be safely interpolated into `.or()` / `.filter()`.
  ///
  /// Characters removed: `,` `.` `(` `)` `\` `"`
  static String sanitize(String term) {
    return term.replaceAll(RegExp(r'[,.()\\""]'), '');
  }
}
