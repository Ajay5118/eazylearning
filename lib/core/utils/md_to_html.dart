/// Converts the small Markdown subset used in lesson content to HTML.
///
/// Handles: **bold**, *italic*, newlines → <br>.
String mdToHtml(String input) {
  var s = input;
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
