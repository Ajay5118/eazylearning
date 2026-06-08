/// Parses YouTube watch links, Shorts links, and bare video ids from lesson JSON.
class YoutubeVideoRef {
  const YoutubeVideoRef({
    required this.videoId,
    this.isShort = false,
  });

  final String videoId;
  final bool isShort;

  /// Accepts:
  /// - bare id: `TQSU0_ukEg8`
  /// - watch: `https://youtube.com/watch?v=ID`
  /// - shorts: `https://youtube.com/shorts/ID`
  /// - youtu.be: `https://youtu.be/ID`
  static YoutubeVideoRef? parse({
    String? youtubeId,
    String? youtubeUrl,
    String? format,
  }) {
    final explicitShort = format?.toLowerCase() == 'short' ||
        format?.toLowerCase() == 'shorts';

    if (youtubeUrl != null && youtubeUrl.trim().isNotEmpty) {
      return _fromUrl(youtubeUrl.trim(), explicitShort: explicitShort);
    }

    if (youtubeId == null || youtubeId.trim().isEmpty) return null;

    final raw = youtubeId.trim();
    if (raw.contains('youtube.com') || raw.contains('youtu.be')) {
      return _fromUrl(raw, explicitShort: explicitShort);
    }

    return YoutubeVideoRef(videoId: raw, isShort: explicitShort);
  }

  static YoutubeVideoRef? _fromUrl(String url, {required bool explicitShort}) {
    var normalized = url;
    if (!normalized.startsWith('http')) {
      normalized = 'https://$normalized';
    }

    final uri = Uri.tryParse(normalized);
    if (uri == null) return null;

    final host = uri.host.toLowerCase();
    if (!host.contains('youtube.com') && !host.contains('youtu.be')) {
      return null;
    }

    // youtube.com/shorts/VIDEO_ID
    if (uri.pathSegments.length >= 2 && uri.pathSegments.first == 'shorts') {
      final id = uri.pathSegments[1];
      if (id.isNotEmpty) {
        return YoutubeVideoRef(videoId: id, isShort: true);
      }
    }

    // youtu.be/VIDEO_ID
    if (host.contains('youtu.be') && uri.pathSegments.isNotEmpty) {
      final id = uri.pathSegments.first;
      if (id.isNotEmpty) {
        return YoutubeVideoRef(videoId: id, isShort: explicitShort);
      }
    }

    // watch?v=VIDEO_ID
    final v = uri.queryParameters['v'];
    if (v != null && v.isNotEmpty) {
      return YoutubeVideoRef(videoId: v, isShort: explicitShort);
    }

    // /embed/VIDEO_ID
    if (uri.pathSegments.length >= 2 && uri.pathSegments.first == 'embed') {
      final id = uri.pathSegments[1];
      if (id.isNotEmpty) {
        return YoutubeVideoRef(videoId: id, isShort: explicitShort);
      }
    }

    return null;
  }

  Uri get externalUri => isShort
      ? Uri.parse('https://www.youtube.com/shorts/$videoId')
      : Uri.parse('https://www.youtube.com/watch?v=$videoId');

  double get aspectRatio => isShort ? 9 / 16 : 16 / 9;
}
