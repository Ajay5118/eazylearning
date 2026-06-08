import 'package:flutter_test/flutter_test.dart';

import 'package:eazylearning/core/utils/youtube_video.dart';

void main() {
  test('parses bare video id', () {
    final ref = YoutubeVideoRef.parse(youtubeId: 'TQSU0_ukEg8');
    expect(ref?.videoId, 'TQSU0_ukEg8');
    expect(ref?.isShort, isFalse);
  });

  test('parses watch URL', () {
    final ref = YoutubeVideoRef.parse(
      youtubeUrl: 'https://www.youtube.com/watch?v=abc123XYZ',
    );
    expect(ref?.videoId, 'abc123XYZ');
    expect(ref?.isShort, isFalse);
  });

  test('parses Shorts URL as vertical', () {
    final ref = YoutubeVideoRef.parse(
      youtubeUrl: 'https://www.youtube.com/shorts/dQw4w9WgXcQ',
    );
    expect(ref?.videoId, 'dQw4w9WgXcQ');
    expect(ref?.isShort, isTrue);
    expect(ref?.aspectRatio, closeTo(9 / 16, 0.001));
  });

  test('format short forces vertical layout for bare id', () {
    final ref = YoutubeVideoRef.parse(
      youtubeId: 'abc123XYZ',
      format: 'short',
    );
    expect(ref?.isShort, isTrue);
  });

  test('shorts id in youtube_id field', () {
    final ref = YoutubeVideoRef.parse(
      youtubeId: 'https://youtube.com/shorts/xyz789',
    );
    expect(ref?.videoId, 'xyz789');
    expect(ref?.isShort, isTrue);
  });
}
