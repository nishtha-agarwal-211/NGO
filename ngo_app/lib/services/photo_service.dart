import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../config/constants.dart';
import '../config/supabase_config.dart';
import '../models/photo.dart';
import '../utils/media_utils.dart';
import 'auth_service.dart';

/// Service for event media management (PRD v2.0 F04):
/// - Client-side photo compression (~1600 px) and thumbnail generation
/// - Private Cloudflare R2 upload/read/delete via the `r2-media` Edge Function
/// - Manual Google Drive video/folder link attachment
/// - Soft-delete & batch delete in `public.media`
class PhotoService {
  static const String _r2FunctionName = 'r2-media';

  final SupabaseClient _client;
  final http.Client _httpClient;
  final _uuid = const Uuid();

  PhotoService(this._client, {http.Client? httpClient})
      : _httpClient = httpClient ?? http.Client();

  // ─── Media Queries ──────────────────────────────────────────

  /// Fetch all non-deleted media for an event, resolving temporary R2 read URLs
  /// for photos via the `r2-media` Edge Function.
  Future<List<Photo>> getEventPhotos(String eventId) async {
    final response = await _client
        .from(AppConstants.mediaTable)
        .select()
        .eq('event_id', eventId)
        .isFilter('deleted_at', null)
        .order('created_at', ascending: false);

    final items = (response as List)
        .map((json) => Photo.fromJson(json as Map<String, dynamic>))
        .toList();

    if (items.isEmpty) return items;

    final r2Paths = <String>{};
    for (final item in items) {
      if (item.isPhoto) {
        if (item.filePath != null && item.filePath!.isNotEmpty) {
          r2Paths.add(item.filePath!);
        }
        if (item.thumbnailPath != null && item.thumbnailPath!.isNotEmpty) {
          r2Paths.add(item.thumbnailPath!);
        }
      }
    }

    if (r2Paths.isEmpty) return items;

    final resolvedUrls = await _fetchPresignedReadUrls(r2Paths.toList());
    return items.map((item) {
      if (!item.isPhoto) return item;
      return item.copyWith(
        url: item.filePath != null ? resolvedUrls[item.filePath!] : null,
        thumbnailUrl:
            item.thumbnailPath != null ? resolvedUrls[item.thumbnailPath!] : null,
      );
    }).toList();
  }

  /// Get non-deleted media count for an event.
  Future<int> getEventPhotoCount(String eventId) async {
    final response = await _client
        .from(AppConstants.mediaTable)
        .select('id')
        .eq('event_id', eventId)
        .isFilter('deleted_at', null);

    return (response as List).length;
  }

  /// Update optional title/label on a photo or video link.
  Future<void> updateTitle(String mediaId, String? title) async {
    final trimmed = title?.trim();
    await _client
        .from(AppConstants.mediaTable)
        .update({'title': (trimmed == null || trimmed.isEmpty) ? null : trimmed})
        .eq('id', mediaId);
  }

  /// Soft-delete a single media item in `public.media` and remove any R2 objects.
  Future<void> deletePhoto(Photo photo) async {
    await deleteMultiplePhotos([photo]);
  }

  /// Batch soft-delete multiple media items in `public.media` and clean up R2.
  Future<void> deleteMultiplePhotos(List<Photo> photos) async {
    if (photos.isEmpty) return;

    final ids = photos.map((p) => p.id).toList();
    await _client
        .from(AppConstants.mediaTable)
        .update({'deleted_at': DateTime.now().toUtc().toIso8601String()})
        .inFilter('id', ids);

    final r2Paths = <String>[];
    for (final photo in photos) {
      if (photo.isPhoto) {
        if (photo.filePath != null && photo.filePath!.isNotEmpty) {
          r2Paths.add(photo.filePath!);
        }
        if (photo.thumbnailPath != null && photo.thumbnailPath!.isNotEmpty) {
          r2Paths.add(photo.thumbnailPath!);
        }
      }
    }

    if (r2Paths.isNotEmpty) {
      await _deleteR2Objects(r2Paths);
    }
  }

  // ─── Image Picking ──────────────────────────────────────────

  /// Pick an image from camera or gallery.
  Future<XFile?> pickImage({required ImageSource source}) async {
    final picker = ImagePicker();
    return await picker.pickImage(
      source: source,
      maxWidth: AppConstants.imageMaxWidth.toDouble(),
      maxHeight: AppConstants.imageMaxHeight.toDouble(),
      imageQuality: 100,
    );
  }

  /// Pick multiple images from gallery without pre-decoding in memory.
  Future<List<XFile>> pickMultipleImages() async {
    final picker = ImagePicker();
    return await picker.pickMultiImage();
  }

  // ─── R2 Photo Upload ────────────────────────────────────────

  /// Validate, compress (~1600 px), generate thumbnail, upload to private
  /// Cloudflare R2 via presigned URL, and insert into `public.media`.
  ///
  /// Cleans up uploaded R2 objects if the database insert fails so no
  /// broken/orphaned records remain.
  Future<Photo> uploadPhoto({
    required String eventId,
    required String projectId,
    required XFile file,
    String? title,
  }) async {
    await MediaUtils.validateImageFile(file);

    final compressedBytes = await MediaUtils.compressImage(file);
    final thumbnailBytes = await MediaUtils.generateThumbnail(file);

    final photoId = _uuid.v4();
    final filePath = SupabaseConfig.eventPhotoPath(projectId, eventId, photoId);
    final thumbnailPath =
        SupabaseConfig.eventThumbnailPath(projectId, eventId, photoId);

    final uploadUrl = await _requestPresignedUploadUrl(filePath);
    await _uploadBytesToR2(uploadUrl, compressedBytes);

    String? uploadedThumbnailPath;
    if (thumbnailBytes != null) {
      try {
        final thumbUploadUrl = await _requestPresignedUploadUrl(thumbnailPath);
        await _uploadBytesToR2(thumbUploadUrl, thumbnailBytes);
        uploadedThumbnailPath = thumbnailPath;
      } catch (e) {
        debugPrint('[PhotoService] Failed to upload thumbnail: $e');
      }
    }

    final userId = _client.auth.currentUser?.id;
    final trimmedTitle = title?.trim();

    try {
      final response = await _client
          .from(AppConstants.mediaTable)
          .insert({
            'event_id': eventId,
            'media_type': 'photo',
            'file_path': filePath,
            'thumbnail_path': uploadedThumbnailPath,
            'title': (trimmedTitle == null || trimmedTitle.isEmpty)
                ? null
                : trimmedTitle,
            'size_bytes': compressedBytes.length,
            'created_by': userId,
          })
          .select()
          .single();

      return Photo.fromJson(response);
    } catch (e) {
      // Best-effort cleanup so failed DB insert does not leave orphaned R2 files.
      await _deleteR2Objects([
        filePath,
        if (uploadedThumbnailPath != null) uploadedThumbnailPath,
      ]);
      rethrow;
    }
  }

  /// Upload multiple photos sequentially with per-item retries.
  Stream<PhotoUploadProgress> uploadMultiplePhotos({
    required String eventId,
    required String projectId,
    required List<XFile> files,
  }) async* {
    int uploadedCount = 0;
    int failedCount = 0;
    final failedFiles = <XFile>[];

    for (var i = 0; i < files.length; i++) {
      yield PhotoUploadProgress(
        current: i,
        total: files.length,
        uploadedCount: uploadedCount,
        failedCount: failedCount,
        failedFiles: List.unmodifiable(failedFiles),
        status: UploadStatus.uploading,
      );

      try {
        int attempts = 0;
        bool success = false;
        while (attempts < 3 && !success) {
          try {
            attempts++;
            await uploadPhoto(
              eventId: eventId,
              projectId: projectId,
              file: files[i],
            );
            success = true;
          } on MediaValidationException {
            rethrow;
          } catch (e) {
            debugPrint(
              '[PhotoService] Upload attempt $attempts failed for photo ${i + 1}: $e',
            );
            if (attempts >= 3) rethrow;
            await Future.delayed(Duration(milliseconds: 500 * attempts));
          }
        }

        uploadedCount++;
        yield PhotoUploadProgress(
          current: i + 1,
          total: files.length,
          uploadedCount: uploadedCount,
          failedCount: failedCount,
          failedFiles: List.unmodifiable(failedFiles),
          status: UploadStatus.uploading,
        );
      } catch (e) {
        failedCount++;
        failedFiles.add(files[i]);
        debugPrint(
          '[PhotoService] Giving up on photo ${i + 1}/${files.length}: $e',
        );
        yield PhotoUploadProgress(
          current: i + 1,
          total: files.length,
          uploadedCount: uploadedCount,
          failedCount: failedCount,
          failedFiles: List.unmodifiable(failedFiles),
          status: UploadStatus.error,
          errorMessage: 'Failed to upload photo ${i + 1}: $e',
        );
      }
    }

    yield PhotoUploadProgress(
      current: files.length,
      total: files.length,
      uploadedCount: uploadedCount,
      failedCount: failedCount,
      failedFiles: List.unmodifiable(failedFiles),
      status: UploadStatus.completed,
    );
  }

  // ─── Google Drive Video Links (F04) ─────────────────────────

  /// Attach a Google Drive video or folder link to an event with an optional
  /// title/label.
  Future<Photo> addGoogleDriveVideoLink({
    required String eventId,
    required String link,
    String? title,
  }) async {
    final normalized = MediaUtils.normalizeGoogleDriveLink(link);
    if (normalized == null) {
      throw const MediaValidationException(
        'Enter a valid Google Drive file or folder link.',
      );
    }

    final userId = _client.auth.currentUser?.id;
    final trimmedTitle = title?.trim();
    final response = await _client
        .from(AppConstants.mediaTable)
        .insert({
          'event_id': eventId,
          'media_type': 'video',
          'external_url': normalized,
          'title': (trimmedTitle == null || trimmedTitle.isEmpty)
              ? null
              : trimmedTitle,
          'created_by': userId,
        })
        .select()
        .single();

    return Photo.fromJson(response);
  }

  // ─── R2 Edge Function Helpers ───────────────────────────────

  Future<Map<String, String>> _fetchPresignedReadUrls(List<String> paths) async {
    final urls = <String, String>{};
    for (var i = 0; i < paths.length; i += 100) {
      final chunk = paths.sublist(i, (i + 100).clamp(0, paths.length));
      final res = await _client.functions.invoke(
        _r2FunctionName,
        body: {'action': 'read_urls', 'paths': chunk},
      );
      final data = res.data;
      if (data is Map && data['urls'] is Map) {
        final rawMap = data['urls'] as Map;
        for (final entry in rawMap.entries) {
          if (entry.key is String && entry.value is String) {
            urls[entry.key as String] = entry.value as String;
          }
        }
      }
    }
    return urls;
  }

  Future<String> _requestPresignedUploadUrl(String path) async {
    final res = await _client.functions.invoke(
      _r2FunctionName,
      body: {
        'action': 'upload_url',
        'path': path,
        'contentType': 'image/jpeg',
      },
    );
    final data = res.data;
    if (data is Map && data['uploadUrl'] is String) {
      return data['uploadUrl'] as String;
    }
    throw Exception('Failed to obtain upload URL from server.');
  }

  Future<void> _uploadBytesToR2(String uploadUrl, Uint8List bytes) async {
    final response = await _httpClient.put(
      Uri.parse(uploadUrl),
      headers: {'Content-Type': 'image/jpeg'},
      body: bytes,
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'Cloudflare R2 upload failed (HTTP ${response.statusCode}).',
      );
    }
  }

  Future<void> _deleteR2Objects(List<String> paths) async {
    for (var i = 0; i < paths.length; i += 100) {
      final chunk = paths.sublist(i, (i + 100).clamp(0, paths.length));
      try {
        await _client.functions.invoke(
          _r2FunctionName,
          body: {'action': 'delete', 'paths': chunk},
        );
      } catch (e) {
        debugPrint('[PhotoService] R2 cleanup failed: $e');
      }
    }
  }
}

// ─── Upload Progress Model ──────────────────────────────────────

enum UploadStatus { uploading, completed, error }

class PhotoUploadProgress {
  final int current;
  final int total;
  final int uploadedCount;
  final int failedCount;
  final List<XFile> failedFiles;
  final UploadStatus status;
  final String? errorMessage;

  const PhotoUploadProgress({
    required this.current,
    required this.total,
    this.uploadedCount = 0,
    this.failedCount = 0,
    this.failedFiles = const [],
    required this.status,
    this.errorMessage,
  });

  double get progress => total > 0 ? current / total : 0;
  bool get isCompleted => status == UploadStatus.completed;
  bool get hasError => status == UploadStatus.error;
}

// ─── Riverpod Providers ─────────────────────────────────────────

final photoServiceProvider = Provider<PhotoService>((ref) {
  return PhotoService(ref.watch(supabaseClientProvider));
});

final eventPhotosProvider =
    FutureProvider.family<List<Photo>, String>((ref, eventId) async {
  return ref.watch(photoServiceProvider).getEventPhotos(eventId);
});

final eventPhotoCountProvider =
    FutureProvider.family<int, String>((ref, eventId) async {
  return ref.watch(photoServiceProvider).getEventPhotoCount(eventId);
});
