import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../config/constants.dart';
import '../config/theme.dart';

/// Inline video player that only costs resources while it is on screen.
///
/// The parent decides visibility through [isActive] (for example
/// `index == currentPage` in a gallery). When the widget becomes inactive the
/// controller is paused and disposed, which stops buffering and frees the
/// platform decoder; when it scrolls back into view a fresh controller is
/// created lazily. The controller is also released when the route is popped
/// or the app is backgrounded.
class MediaVideoPlayer extends StatefulWidget {
  final String url;

  /// Whether this player is currently visible/selected.
  final bool isActive;

  /// Optional poster image (thumbnail) shown before playback starts.
  final String? posterUrl;

  /// Start playback automatically once initialized.
  final bool autoPlay;

  const MediaVideoPlayer({
    super.key,
    required this.url,
    required this.isActive,
    this.posterUrl,
    this.autoPlay = true,
  });

  @override
  State<MediaVideoPlayer> createState() => _MediaVideoPlayerState();
}

class _MediaVideoPlayerState extends State<MediaVideoPlayer>
    with WidgetsBindingObserver {
  VideoPlayerController? _controller;
  bool _isInitializing = false;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.isActive) {
      unawaited(_initialize());
    }
  }

  @override
  void didUpdateWidget(MediaVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _release();
      if (widget.isActive) unawaited(_initialize());
      return;
    }
    if (oldWidget.isActive == widget.isActive) return;

    if (widget.isActive) {
      unawaited(_initialize());
    } else {
      _release();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Stop buffering/decoding while the app is in the background.
    if (state != AppLifecycleState.resumed) {
      _controller?.pause();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _release();
    super.dispose();
  }

  Future<void> _initialize() async {
    if (_controller != null || _isInitializing || !widget.isActive) return;

    _isInitializing = true;
    final controller = VideoPlayerController.networkUrl(Uri.parse(widget.url));

    try {
      await controller.initialize();
      // The user may have swiped away while the decoder was warming up.
      if (!mounted || !widget.isActive) {
        await controller.dispose();
        return;
      }
      controller.addListener(_onControllerUpdate);
      await controller.setLooping(true);
      if (widget.autoPlay) {
        await controller.play();
      }
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _hasError = false;
      });
    } catch (e) {
      debugPrint('[MediaVideoPlayer] Failed to initialize $e');
      await controller.dispose();
      if (mounted && widget.isActive) {
        setState(() => _hasError = true);
      }
    } finally {
      _isInitializing = false;
    }
  }

  void _onControllerUpdate() {
    if (mounted) setState(() {});
  }

  /// Pause and dispose the controller so it stops buffering immediately.
  void _release() {
    final controller = _controller;
    _controller = null;
    if (controller == null) return;
    controller.removeListener(_onControllerUpdate);
    try {
      controller.pause();
    } catch (_) {
      // Controller may already be disposed.
    }
    unawaited(controller.dispose());
  }

  void _togglePlayback() {
    final controller = _controller;
    if (controller == null) {
      unawaited(_initialize());
      return;
    }
    setState(() {
      if (controller.value.isPlaying) {
        controller.pause();
      } else {
        controller.play();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;

    if (controller == null) {
      return _buildPosterOverlay();
    }

    return GestureDetector(
      onTap: _togglePlayback,
      child: Stack(
        alignment: Alignment.center,
        fit: StackFit.expand,
        children: [
          Center(
            child: AspectRatio(
              aspectRatio: controller.value.aspectRatio == 0
                  ? 16 / 9
                  : controller.value.aspectRatio,
              child: VideoPlayer(controller),
            ),
          ),
          if (controller.value.isBuffering)
            const Center(
              child: SizedBox(
                width: 36,
                height: 36,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Colors.white,
                ),
              ),
            ),
          if (!controller.value.isPlaying && !controller.value.isBuffering)
            Center(
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: 40,
                ),
              ),
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Row(
              children: [
                IconButton(
                  icon: Icon(
                    controller.value.isPlaying
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                  tooltip: controller.value.isPlaying ? 'Pause' : 'Play',
                  onPressed: _togglePlayback,
                ),
                Expanded(
                  child: VideoProgressIndicator(
                    controller,
                    allowScrubbing: true,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    colors: VideoProgressColors(
                      playedColor: AppTheme.primaryColor,
                      bufferedColor: Colors.white54,
                      backgroundColor: Colors.white24,
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(
                    controller.value.volume == 0
                        ? Icons.volume_off_rounded
                        : Icons.volume_up_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                  tooltip: controller.value.volume == 0 ? 'Unmute' : 'Mute',
                  onPressed: () {
                    controller.setVolume(
                      controller.value.volume == 0 ? 1 : 0,
                    );
                    setState(() {});
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Poster (thumbnail) with a play/spinner/error badge.
  Widget _buildPosterOverlay() {
    final poster = widget.posterUrl;
    return GestureDetector(
      onTap: _hasError ? null : () => unawaited(_initialize()),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (poster != null && poster.isNotEmpty)
            CachedNetworkImage(
              imageUrl: poster,
              fit: BoxFit.cover,
              memCacheWidth: AppConstants.detailImageCachePx,
              maxWidthDiskCache: AppConstants.detailImageCachePx,
              placeholder: (_, __) =>
                  Container(color: AppTheme.shimmerBase(context)),
              errorWidget: (_, __, ___) => const ColoredBox(color: Colors.black),
            )
          else
            const ColoredBox(color: Colors.black),
          Center(
            child: _hasError
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.videocam_off_outlined,
                        color: Colors.white70,
                        size: 44,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Video unavailable',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.8),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  )
                : _isInitializing
                    ? const SizedBox(
                        width: 36,
                        height: 36,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryColor.withValues(alpha: 0.85),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 44,
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}
