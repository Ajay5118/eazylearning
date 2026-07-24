import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../../app/app_colors.dart';
import '../../app/theme.dart';
import '../../core/models/lesson_step.dart';
import 'step_frame.dart';

/// Stage 2 — watch a concept video or full-screen YouTube Short after theory.
class VideoStepView extends StatefulWidget {
  const VideoStepView({
    super.key,
    required this.step,
    required this.onInteracted,
    required this.satisfied,
    this.active = true,
  });

  final VideoStep step;
  final VoidCallback onInteracted;
  final bool satisfied;

  /// True when this step is the one currently on screen. Drives autoplay:
  /// the video starts as soon as the student scrolls onto it, and pauses
  /// once they scroll away.
  final bool active;

  @override
  State<VideoStepView> createState() => _VideoStepViewState();
}

class _VideoStepViewState extends State<VideoStepView> {
  YoutubePlayerController? _yt;
  bool _started = false;

  VideoStep get step => widget.step;
  bool get _isShort => step.youtube?.isShort ?? false;

  @override
  void initState() {
    super.initState();
    final ref = step.youtube;
    final cdn = step.videoUrl;
    if (ref != null) {
      _yt = YoutubePlayerController.fromVideoId(
        videoId: ref.videoId,
        autoPlay: widget.active,
        params: const YoutubePlayerParams(
          showFullscreenButton: true,
          mute: false,
          showControls: true,
          origin: 'https://www.youtube-nocookie.com',
        ),
      )..listen(_onPlayerEvent);
    } else if (cdn != null && cdn.isNotEmpty) {
      _started = false;
    }
  }

  @override
  void didUpdateWidget(VideoStepView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active == oldWidget.active || _yt == null) return;
    if (widget.active) {
      _yt!.playVideo();
    } else {
      _yt!.pauseVideo();
    }
  }

  void _onPlayerEvent(YoutubePlayerValue value) {
    if (_started) return;
    if (value.playerState == PlayerState.playing) {
      _started = true;
      widget.onInteracted();
    }
  }

  @override
  void dispose() {
    _yt?.close();
    super.dispose();
  }

  void _markWatched() {
    if (!widget.satisfied) widget.onInteracted();
  }

  Future<void> _openCdnVideo() async {
    final uri = Uri.tryParse(step.videoUrl ?? '');
    if (uri == null) return;
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
      _markWatched();
    }
  }

  Future<void> _openExternal() async {
    final uri = step.youtube?.externalUri;
    if (uri == null) return;
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
      _markWatched();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isShort && _yt != null) {
      return _buildShortFullscreen();
    }

    final asset = step.asset;
    final aspect = step.youtube?.aspectRatio ?? (16 / 9);

    return StepFrame(
      badge: 'Video',
      caption: step.caption,
      footer: widget.satisfied
          ? Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.check_circle, color: AppTheme.accent, size: 18),
                const SizedBox(width: 6),
                Text(
                  'Watched — keep scrolling',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.7)),
                ),
              ],
            )
          : Text(
              'Play the video to continue',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
            ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (step.title.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                step.title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          if (_yt != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: YoutubePlayer(
                controller: _yt!,
                aspectRatio: aspect,
              ),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: _openExternal,
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              label: const Text('Open in YouTube'),
            ),
          ] else if (step.videoUrl != null && step.videoUrl!.isNotEmpty) ...[
            FilledButton.icon(
              onPressed: _openCdnVideo,
              icon: const Icon(Icons.play_circle_outline_rounded),
              label: const Text('Play lesson video'),
            ),
          ] else if (asset != null && asset.isNotEmpty) ...[
            GestureDetector(
              onTap: _markWatched,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.asset(
                  asset,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => _PlaceholderMedia(
                    onContinue: _markWatched,
                  ),
                ),
              ),
            ),
          ] else
            _PlaceholderMedia(onContinue: _markWatched),
          if (!_started && !widget.satisfied) ...[
            const SizedBox(height: 12),
            FilledButton.tonal(
              onPressed: _markWatched,
              style: FilledButton.styleFrom(
                foregroundColor: AppColors.cardGoldStart,
              ),
              child: const Text('Mark as watched'),
            ),
          ],
        ],
      ),
    );
  }

  /// Edge-to-edge Short — no titles, captions, or buttons; play to unlock.
  Widget _buildShortFullscreen() {
    return ColoredBox(
      color: Colors.black,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          if (w <= 0 || h <= 0) return const SizedBox.shrink();

          return GestureDetector(
            onTap: () {
              if (!_started && !widget.satisfied) _markWatched();
            },
            behavior: HitTestBehavior.translucent,
            child: SizedBox(
              width: w,
              height: h,
              child: YoutubePlayer(
                controller: _yt!,
                aspectRatio: w / h,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PlaceholderMedia extends StatelessWidget {
  const _PlaceholderMedia({required this.onContinue});

  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onContinue,
      behavior: HitTestBehavior.opaque,
      child: ColoredBox(
        color: Colors.black,
        child: Center(
          child: Icon(
            Icons.play_circle_outline_rounded,
            size: 64,
            color: Colors.white.withValues(alpha: 0.4),
          ),
        ),
      ),
    );
  }
}

/// True when the step should use immersive Short layout (no lesson chrome).
bool isImmersiveShortStep(LessonStep step) =>
    step is VideoStep && (step.youtube?.isShort ?? false);
