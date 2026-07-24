import '../config/app_config.dart';

/// Backend sends media paths relative to the API host (e.g.
/// `/static/course/images/...` or `assets/images/...`) rather than full
/// URLs — resolve against [AppConfig.apiBaseUrl] unless already absolute.
String? resolveMediaUrl(String? raw) {
  if (raw == null || raw.isEmpty) return raw;
  if (raw.startsWith('http://') || raw.startsWith('https://')) return raw;
  final base = AppConfig.apiBaseUrl.replaceFirst(RegExp(r'/+$'), '');
  final path = raw.startsWith('/') ? raw : '/$raw';
  return '$base$path';
}
