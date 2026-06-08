import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:vibration/vibration.dart';

/// Maps logical haptic profile names from the content JSON to concrete
/// device feedback. Prefers rich patterns via the `vibration` package, and
/// falls back to Flutter's built-in [HapticFeedback] on devices/platforms
/// without a custom vibrator. Silently no-ops where neither is available.
class HapticService {
  HapticService();

  bool _enabled = true;
  bool _hasCustomVibrator = false;
  bool _hasAmplitudeControl = false;

  void setEnabled(bool value) => _enabled = value;
  bool get enabled => _enabled;

  Future<void> init() async {
    try {
      _hasCustomVibrator = await Vibration.hasVibrator() ?? false;
      _hasAmplitudeControl =
          _hasCustomVibrator && (await Vibration.hasAmplitudeControl() ?? false);
    } catch (_) {
      _hasCustomVibrator = false;
      _hasAmplitudeControl = false;
    }
  }

  /// Fire a named haptic profile. Names mirror the content schema.
  Future<void> fire(String? profile) async {
    if (!_enabled || profile == null) return;
    try {
      switch (profile) {
        case 'light_tap':
          await _impact(HapticFeedback.lightImpact, duration: 12);
          break;
        case 'tick_per_token':
        case 'tick_per_unit':
          await HapticFeedback.selectionClick();
          break;
        case 'buzz_on_drag':
          await _impact(HapticFeedback.selectionClick, duration: 8);
          break;
        case 'gentle_rumble':
          await _pattern(const [0, 40, 60, 40], intensities: const [0, 90, 0, 90]);
          break;
        case 'double_burst':
          await _pattern(const [0, 40, 80, 40],
              intensities: const [0, 255, 0, 255],
              fallback: HapticFeedback.mediumImpact);
          break;
        case 'single_hard':
          await _impact(HapticFeedback.heavyImpact, duration: 120, amplitude: 255);
          break;
        case 'medium_pulse':
          await _impact(HapticFeedback.mediumImpact, duration: 60, amplitude: 160);
          break;
        case 'long_rich':
          await _pattern(const [0, 120, 60, 200, 80, 300],
              intensities: const [0, 160, 0, 210, 0, 255],
              fallback: HapticFeedback.heavyImpact);
          break;
        default:
          await HapticFeedback.selectionClick();
      }
    } catch (_) {
      // Never let feedback failures bubble up into the UI.
    }
  }

  Future<void> _impact(
    Future<void> Function() builtIn, {
    required int duration,
    int amplitude = 128,
  }) async {
    if (_hasCustomVibrator) {
      await Vibration.vibrate(
        duration: duration,
        amplitude: _hasAmplitudeControl ? amplitude : -1,
      );
    } else {
      await builtIn();
    }
  }

  Future<void> _pattern(
    List<int> pattern, {
    List<int>? intensities,
    Future<void> Function()? fallback,
  }) async {
    if (_hasCustomVibrator) {
      await Vibration.vibrate(
        pattern: pattern,
        intensities: _hasAmplitudeControl ? (intensities ?? const []) : const [],
      );
    } else {
      await (fallback ?? HapticFeedback.mediumImpact)();
    }
  }
}
