// One-off: insert video step after theory in number_systems.json lessons.
// Run: dart run tool/insert_video_steps.dart

import 'dart:convert';
import 'dart:io';

void main() {
  const path = 'assets/content/math/number_systems.json';
  final file = File(path);
  final root = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;

  const videos = <String, Map<String, String>>{
    'les_ns_number_sets': {
      'title': 'Watch: Types of Numbers',
      'caption': 'See how N, W, Z, and Q build on each other — AP Class 9 style.',
      'youtube_id': 'TQSU0_ukEg8',
    },
    'les_ns_irrational': {
      'title': 'Watch: Rational vs Irrational',
      'caption': 'Why √2 and π cannot be written as p/q.',
      'youtube_id': 'hW6580Yl2zY',
    },
    'les_ns_decimal_expansions': {
      'title': 'Watch: Decimal Expansions',
      'caption': 'Terminating, recurring, and non-recurring decimals explained.',
      'youtube_id': '6-AKzKTB0Bg',
    },
    'les_ns_number_line': {
      'title': 'Watch: Locating on the Number Line',
      'caption': 'Zoom in to place decimals and irrationals on the real line.',
      'youtube_id': '4rcD1l4fBa4',
    },
    'les_ns_square_roots': {
      'title': 'Watch: Square Roots & Surds',
      'caption': 'Simplify radicals and rationalise denominators.',
      'youtube_id': '8Zf1p14N3DM',
    },
    'les_ns_exponents': {
      'title': 'Watch: Laws of Exponents',
      'caption': 'Product, quotient, and negative exponents for real numbers.',
      'youtube_id': 'yAVfj1xam3U',
    },
  };

  final modules = root['modules'] as List;
  for (final mod in modules) {
    final chapters = (mod as Map)['chapters'] as List;
    for (final ch in chapters) {
      final lessons = (ch as Map)['lessons'] as List;
      for (final les in lessons) {
        final lesson = les as Map<String, dynamic>;
        final id = lesson['id'] as String;
        final meta = videos[id];
        if (meta == null) continue;

        final steps = (lesson['steps'] as List).cast<Map<String, dynamic>>();
        if (steps.any((s) => s['type'] == 'video')) continue;

        final videoStep = {
          'step_number': 2,
          'type': 'video',
          'unlock_condition': 'interact',
          'content': {
            'title': meta['title'],
            'caption': meta['caption'],
            'youtube_id': meta['youtube_id'],
            'haptic': 'light_tap',
            'sound': 'whoosh_soft',
          },
        };

        final renumbered = <Map<String, dynamic>>[steps.first, videoStep];
        for (var i = 1; i < steps.length; i++) {
          final s = Map<String, dynamic>.from(steps[i]);
          s['step_number'] = (s['step_number'] as num).toInt() + 1;
          renumbered.add(s);
        }
        lesson['steps'] = renumbered;
        lesson['estimated_minutes'] =
            ((lesson['estimated_minutes'] as num?)?.toInt() ?? 7) + 2;
      }
    }
  }

  const encoder = JsonEncoder.withIndent('  ');
  file.writeAsStringSync('${encoder.convert(root)}\n');
  stdout.writeln('Inserted video steps into ${videos.length} lessons.');
}
