import 'dart:io' as io;

import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:video_player/video_player.dart';

import '../config/constants.dart';

/// Thrown when a picked media file breaks the client-side upload rules.
///
/// The [message] is user-facing, so callers can show it directly in a snack
/// bar without leaking plugin/platform error text.
class MediaValidationException implements Exception {
  final String message;

  const MediaValidationException(this.message);

  @override
  String toString() => message;
}

/// Client-side media helpers shared by every upload path.
///
/// Keeping compression, validation and link parsing in one place means event
/// photos, member avatars and news clippings all obey the same limits, and
/// video checks cannot be bypassed by adding a new upload screen.
class MediaUtils {
  MediaUtils._();

  /// Compress [file] and downscale it to fit inside [maxWidth]x[maxHeight].
  ///
  /// Starts at [quality] and, while the result is still heavier than
  /// [targetMaxBytes], lowers quality and then the target resolution. Returns
  /// the smallest JPEG the platform could produce; if compression is
  /// unavailable (unsupported platform/codec) the original bytes are returned
  /// so an upload never fails because of compression alone.
  static Future<Uint8List> compressImage(
    XFile file, {
    int maxWidth = AppConstants.imageMaxWidth,
    int maxHeight = AppConstants.imageMaxHeight,
    int quality = AppConstants.imageQuality,
    int targetMaxBytes = AppConstants.imageTargetMaxBytes,
  }) async {
    var width = maxWidth;
    var height = maxHeight;
    var currentQuality = quality;

    Uint8List? smallest;

    // Walk quality down first (cheap, no visible resampling loss), then shrink
    // the box and restart. Bounded so a worst-case image cannot loop forever.
    for (var attempt = 0; attempt < 9; attempt++) {
      final bytes = await _compressOnce(
        file,
        width: width,
        height: height,
        quality: currentQuality,
      );

      if (smallest == null || bytes.length < smallest.length) {
        smallest = bytes;
      }
      if (bytes.length <= targetMaxBytes) return bytes;

      if (currentQuality > 55) {
        currentQuality -= 10;
      } else {
        // Quality alone is not enough — shrink the box and restart the ladder.
        width = (width * 0.8).round();
        height = (height * 0.8).round();
        currentQuality = quality;
        if (width < 720 || height < 720) break;
      }
    }

    debugPrint(
      '[MediaUtils] Compression stopped at ${formatBytes(smallest!.length)} '
      '(target ${formatBytes(targetMaxBytes)})',
    );
    return smallest;
  }

  /// Generate a small square thumbnail for grids and list rows.
  ///
  /// Returns `null` when the platform cannot process the image; callers then
  /// fall back to the full-size URL.
  static Future<Uint8List?> generateThumbnail(
    XFile file, {
    int width = AppConstants.thumbnailWidth,
    int height = AppConstants.thumbnailHeight,
    int quality = AppConstants.thumbnailQuality,
  }) async {
    try {
      final bytes = await _compressOnce(
        file,
        width: width,
        height: height,
        quality: quality,
      );
      return bytes.isEmpty ? null : bytes;
    } catch (e) {
      debugPrint('[MediaUtils] Thumbnail generation failed: $e');
      return null;
    }
  }

  /// Compress a member profile photo: square-ish, small and cheap to serve.
  static Future<Uint8List> compressAvatar(XFile file) {
    return compressImage(
      file,
      maxWidth: AppConstants.avatarMaxSize,
      maxHeight: AppConstants.avatarMaxSize,
      quality: AppConstants.avatarQuality,
      targetMaxBytes: AppConstants.avatarTargetMaxBytes,
    );
  }

  /// Run one compression pass, preferring the native file API (lower memory
  /// than decoding the whole bitmap in Dart) and falling back to bytes so the
  /// same code works on web.
  static Future<Uint8List> _compressOnce(
    XFile file, {
    required int width,
    required int height,
    required int quality,
  }) async {
    if (!kIsWeb) {
      try {
        final result = await FlutterImageCompress.compressWithFile(
          file.path,
          minWidth: width,
          minHeight: height,
          quality: quality,
          format: CompressFormat.jpeg,
          keepExif: false,
        );
        if (result != null) return result;
      } catch (e) {
        debugPrint('[MediaUtils] Native compression failed, using byte fallback: $e');
      }
    }

    final raw = await file.readAsBytes();
    try {
      return await FlutterImageCompress.compressWithList(
        raw,
        minWidth: width,
        minHeight: height,
        quality: quality,
        format: CompressFormat.jpeg,
        keepExif: false,
      );
    } catch (e) {
      debugPrint('[MediaUtils] Byte compression failed: $e');
      return raw;
    }
  }

  // ─── Video Validation ─────────────────────────────────────────────

  /// Enforce the client-side video limits before anything is uploaded.
  ///
  /// File size is checked first because it is instant; duration needs the
  /// platform decoder, so it is probed with a short-lived player that is always
  /// disposed. If the duration cannot be determined (unsupported codec) the
  /// size limit still applies, and the caller proceeds.
  static Future<Duration?> validateVideo(XFile file) async {
    final bytes = await file.length();
    if (bytes > AppConstants.videoMaxBytes) {
      throw MediaValidationException(
        'Video is ${formatBytes(bytes)}. Please pick a video under '
        '${AppConstants.videoMaxSizeMB} MB.',
      );
    }

    final duration = await probeVideoDuration(file);
    if (duration != null &&
        duration.inSeconds > AppConstants.videoMaxDurationSeconds) {
      throw MediaValidationException(
        'Video is ${_formatDuration(duration)}. Please pick a clip under '
        '${AppConstants.videoMaxDurationSeconds} seconds.',
      );
    }

    return duration;
  }

  /// Read a video's duration without keeping the player alive.
  static Future<Duration?> probeVideoDuration(XFile file) async {
    VideoPlayerController? controller;
    try {
      controller = kIsWeb
          ? VideoPlayerController.networkUrl(Uri.parse(file.path))
          : VideoPlayerController.file(io.File(file.path));
      await controller.initialize().timeout(const Duration(seconds: 10));
      final duration = controller.value.duration;
      return duration.inMilliseconds > 0 ? duration : null;
    } catch (e) {
      debugPrint('[MediaUtils] Could not read video duration: $e');
      return null;
    } finally {
      await controller?.dispose();
    }
  }

  // ─── External Video Links ─────────────────────────────────────────

  static final RegExp _youtubeRegex = RegExp(
    r'^(?:https?:\/\/)?(?:www\.|m\.)?(?:youtube\.com\/(?:watch\?(?:.*&)?v=|embed\/|shorts\/|live\/)|youtu\.be\/)([A-Za-z0-9_-]{11})(?:[&?#].*)?$',
    caseSensitive: false,
  );

  static final RegExp _vimeoRegex = RegExp(
    r'^(?:https?:\/\/)?(?:www\.)?(?:player\.)?vimeo\.com\/(?:video\/)?(\d{6,})(?:[?#/].*)?$',
    caseSensitive: false,
  );

  static final RegExp _directVideoRegex = RegExp(
    r'\.(mp4|m4v|mov|webm|mkv)(?:$|[?#])',
    caseSensitive: false,
  );

  /// Whether [url] points at a playable video file (`.mp4`, `.mov`, …).
  static bool isDirectVideoUrl(String url) {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || !uri.hasScheme) return false;
    if (uri.scheme != 'http' && uri.scheme != 'https') return false;
    return _directVideoRegex.hasMatch(uri.path.isEmpty ? url : uri.path);
  }

  /// Whether [url] is a YouTube/Vimeo watch page rather than a media file.
  static bool isExternalVideoUrl(String url) {
    return _youtubeRegex.hasMatch(url.trim()) || _vimeoRegex.hasMatch(url.trim());
  }

  /// Normalize and validate a user-pasted YouTube/Vimeo link.
  ///
  /// Returns the canonical absolute URL, or `null` when the input is not a
  /// supported video link. Only these hosts are accepted so the app never
  /// stores an arbitrary/unsafe URL as playable media.
  static String? normalizeVideoLink(String input) {
    var value = input.trim();
    if (value.isEmpty) return null;
    if (!value.contains('://')) {
      value = 'https://$value';
    }

    final uri = Uri.tryParse(value);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return null;
    }

    final normalized = uri.toString();
    if (_youtubeRegex.hasMatch(normalized) || _vimeoRegex.hasMatch(normalized)) {
      return normalized;
    }
    return null;
  }

  /// Poster image for a supported external video, when the host provides a
  /// predictable thumbnail (YouTube). Vimeo thumbnails need an API call, so
  /// `null` is returned and the UI shows a generic video tile.
  static String? externalVideoThumbnailUrl(String url) {
    final match = _youtubeRegex.firstMatch(url.trim());
    if (match == null) return null;
    final id = match.group(1);
    if (id == null) return null;
    return 'https://img.youtube.com/vi/$id/hqdefault.jpg';
  }

  // ─── Formatting ───────────────────────────────────────────────────

  /// Human-readable file size, e.g. `380 KB` or `12.4 MB`.
  static String formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    final kb = bytes / 1024;
    if (kb < 1024) return '${kb.round()} KB';
    final mb = kb / 1024;
    return '${mb.toStringAsFixed(mb >= 10 ? 0 : 1)} MB';
  }

  static String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }
}
