/// Converts the small Markdown subset used in lesson content to HTML.
///
/// Handles: **bold**, *italic*, `inline code`, newlines → <br>.
String mdToHtml(String input) {
  var s = input;
  // `code` → <code>code</code> (before bold/italic so equations inside
  // backticks, e.g. `Fe + 4H₂O → Fe₃O₄ + H₂`, aren't touched by them).
  s = s.replaceAllMapped(
    RegExp(r'`([^`]+?)`'),
    (m) => '<code>${m[1]}</code>',
  );
  // **bold** → <b>bold</b>  (must run before italic)
  s = s.replaceAllMapped(
    RegExp(r'\*\*(.+?)\*\*', dotAll: true),
    (m) => '<b>${m[1]}</b>',
  );
  // *italic* → <i>italic</i>
  s = s.replaceAllMapped(
    RegExp(r'\*([^*]+?)\*'),
    (m) => '<i>${m[1]}</i>',
  );
  s = s.replaceAll('\n', '<br>');
  return s;
}
