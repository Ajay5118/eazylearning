import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Plays short UI/feedback sounds mapped from logical names used in the
/// content JSON (e.g. "whoosh_soft", "chime").
///
/// At startup we probe `assets/sounds/` and pick the first file that exists
/// for each logical name, falling back to bundled sounds when a dedicated
/// clip is not present yet.
class AudioService {
  AudioService();

  bool _enabled = true;
  bool _poolReady = false;

  /// A tiny pool so overlapping cues (e.g. rapid slider ticks) don't cut off.
  List<AudioPlayer>? _pool;
  int _next = 0;

  /// Logical name → resolved asset path (relative to `assets/`, no prefix).
  final Map<String, String> _resolved = {};

  /// Preferred file per logical name, then fallbacks (first match wins).
  static const Map<String, List<String>> candidates = {
    'whoosh_soft': ['sounds/whoosh_soft.mp3'],
    'key_click': ['sounds/key_click.mp3'],
    'tick_per_token': ['sounds/tick.mp3', 'sounds/key_click.mp3'],
    'tick_per_unit': ['sounds/tick.mp3', 'sounds/key_click.mp3'],
    'tick': ['sounds/tick.mp3', 'sounds/key_click.mp3'],
    // Quiz / fill-blank / check-answer feedback
    'chime': [
      'sounds/correct_answer.wav',
      'sounds/chime.mp3',
      'sounds/whoosh_soft.mp3',
    ],
    'correct_answer': [
      'sounds/correct_answer.wav',
      'sounds/chime.mp3',
      'sounds/whoosh_soft.mp3',
    ],
    'success_chime': [
      'sounds/correct_answer.wav',
      'sounds/chime.mp3',
      'sounds/whoosh_soft.mp3',
    ],
    'thud': [
      'sounds/wrong_answer.wav',
      'sounds/thud.mp3',
      'sounds/key_click.mp3',
    ],
    'wrong_answer': [
      'sounds/wrong_answer.wav',
      'sounds/thud.mp3',
      'sounds/key_click.mp3',
    ],
    // Lesson / chapter celebrations
    'reward_jingle': [
      'sounds/lesson_complete.wav',
      'sounds/reward_jingle.mp3',
      'sounds/whoosh_soft.mp3',
    ],
    'lesson_complete': [
      'sounds/lesson_complete.wav',
      'sounds/reward_jingle.mp3',
      'sounds/whoosh_soft.mp3',
    ],
    'chapter_complete': [
      'sounds/chapter_complete.wav',
      'sounds/lesson_complete.wav',
      'sounds/reward_jingle.mp3',
      'sounds/whoosh_soft.mp3',
    ],
    'unlock_chime': [
      'sounds/unlock_chime.mp3',
      'sounds/correct_answer.wav',
      'sounds/whoosh_soft.mp3',
    ],
    'friction': ['sounds/friction.mp3', 'sounds/key_click.mp3'],
    'streak': [
      'sounds/streak.wav',
      'sounds/correct_answer.wav',
      'sounds/whoosh_soft.mp3',
    ],
  };

  final Set<String> _missing = {};

  void setEnabled(bool value) => _enabled = value;
  bool get enabled => _enabled;

  /// Resolved logical-name → asset path map (for debugging / tests).
  Map<String, String> get catalog => Map.unmodifiable(_resolved);

  Future<void> init() async {
    await _resolveCatalog();
  }

  /// Builds logical-name → asset path by probing bundled files.
  static Future<Map<String, String>> resolveCatalogFromAssets() async {
    final resolved = <String, String>{};
    for (final entry in candidates.entries) {
      for (final candidate in entry.value) {
        if (await _assetExists(candidate)) {
          resolved[entry.key] = candidate;
          break;
        }
      }
    }
    return resolved;
  }

  Future<void> _resolveCatalog() async {
    _resolved
      ..clear()
      ..addAll(await resolveCatalogFromAssets());

    if (kDebugMode) {
      debugPrint('AudioService catalog: $_resolved');
    }
  }

  static Future<bool> _assetExists(String assetPath) async {
    try {
      await rootBundle.load('assets/$assetPath');
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _ensurePool() async {
    if (_poolReady) return;
    _pool = List.generate(4, (_) => AudioPlayer());
    for (final p in _pool!) {
      try {
        await p.setReleaseMode(ReleaseMode.stop);
        await p.setPlayerMode(PlayerMode.lowLatency);
      } catch (_) {
        // Platform may not support configuration; ignore.
      }
    }
    _poolReady = true;
  }

  Future<void> play(String? name) async {
    if (!_enabled || name == null) return;

    final asset = _resolved[name];
    if (asset == null || _missing.contains(asset)) return;

    await _ensurePool();
    final pool = _pool!;
    final player = pool[_next];
    _next = (_next + 1) % pool.length;
    try {
      await player.stop();
      await player.play(AssetSource(asset), volume: 0.8);
    } catch (e) {
      _missing.add(asset);
      if (kDebugMode) {
        debugPrint('AudioService: could not play "$name" ($asset): $e');
      }
    }
  }

  Future<void> dispose() async {
    if (_pool == null) return;
    for (final p in _pool!) {
      await p.dispose();
    }
    _pool = null;
    _poolReady = false;
  }
}
