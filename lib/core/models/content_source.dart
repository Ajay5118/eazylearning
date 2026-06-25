/// Where catalog and lesson content is loaded from at runtime.
enum ContentSource {
  /// EazyConcepts backend API.
  api,

  /// Bundled JSON under [assets/content].
  local,
}
