import 'package:flutter_test/flutter_test.dart';

import 'package:eazylearning/core/services/audio_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AudioService', () {
    test('resolves bundled whoosh_soft and key_click', () async {
      final catalog = await AudioService.resolveCatalogFromAssets();

      expect(catalog['whoosh_soft'], 'sounds/whoosh_soft.mp3');
      expect(catalog['key_click'], 'sounds/key_click.mp3');
    });

    test('falls back tick and chime to bundled sounds', () async {
      final catalog = await AudioService.resolveCatalogFromAssets();

      expect(catalog['tick_per_unit'], 'sounds/key_click.mp3');
      expect(catalog['chime'], 'sounds/whoosh_soft.mp3');
      expect(catalog['reward_jingle'], 'sounds/whoosh_soft.mp3');
    });
  });
}
