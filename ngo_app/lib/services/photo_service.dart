import 'dart:io' as io;

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../models/photo.dart';
import '../config/constants.dart';
import '../config/supabase_config.dart';
import '../utils/media_utils.dart';
import 'auth_service.dart';

/// Service for photo upload, compression, thumbnail generation,
/// and gallery management via Supabase Storage + Database.
class PhotoService {
  final SupabaseClient _client;
  final _uuid = const Uuid();

  PhotoService(this._client);

  // ─── Photo CRUD ─────────────────────────────────────────────

  /// Fetch all photos for an event, ordered by creation date.
  Future<List<Photo>> getEventPhotos(String eventId) async {
    final response = await _client
        .from(AppConstants.photosTable)
        .select()
        .eq('event_id', eventId)
        .order('created_at', ascending: false);

    return (response as List).map((json) => Photo.fromJson(json)).toList();
  }

  /// Fetch featured photos for an event.
  Future<List<Photo>> getFeaturedPhotos(String eventId) async {
    final response = await _client
        .from(AppConstants.photosTable)
        .select()
        .eq('event_id', eventId)
        .eq('is_featured', true)
        .order('created_at', ascending: false);

    return (response as List).map((json) => Photo.fromJson(json)).toList();
  }

  /// Get photo count for an event.
  Future<int> getEventPhotoCount(String eventId) async {
    final response = await _client
        .from(AppConstants.photosTable)
        .select('id')
        .eq('event_id', eventId);

    return (response as List).length;
  }

  /// Delete a photo or video (removes from storage and database).
  ///
  /// For videos, we try [eventVideosBucket] first and then fall back to
  /// [eventPhotosBucket] because [uploadVideo] may have stored the file
  /// in either bucket depending on server configuration.
  Future<void> deletePhoto(Photo photo) async {
    // Externally hosted videos (YouTube/Vimeo) have no storage object.
    if (photo.storagePath.isEmpty || photo.isExternalVideo) {
      await _client.from(AppConstants.photosTable).delete().eq('id', photo.id);
      return;
    }

    // Use the stored bucket_name when available; fall back to guessing for
    // legacy rows that predate the bucket_name column.
    final knownBucket = photo.bucketName;

    if (knownBucket != null && knownBucket.isNotEmpty) {
      // Deterministic path — we know exactly where the file lives.
      try {
        await _client.storage.from(knownBucket).remove([photo.storagePath]);
        if (photo.thumbnailPath != null) {
          await _client.storage.from(knownBucket).remove([photo.thumbnailPath!]);
        }
      } catch (_) {
        // Storage deletion may fail if file doesn't exist — continue
      }
    } else {
      // Legacy fallback: guess based on media type, with a retry on the
      // alternative bucket for videos.
      try {
        final primaryBucket = photo.isVideo
            ? SupabaseConfig.eventVideosBucket
            : SupabaseConfig.eventPhotosBucket;

        await _client.storage.from(primaryBucket).remove([photo.storagePath]);
        if (photo.thumbnailPath != null) {
          await _client.storage.from(primaryBucket).remove([photo.thumbnailPath!]);
        }
      } catch (_) {
        if (photo.isVideo) {
          try {
            await _client.storage
                .from(SupabaseConfig.eventPhotosBucket)
                .remove([photo.storagePath]);
            if (photo.thumbnailPath != null) {
              await _client.storage
                  .from(SupabaseConfig.eventPhotosBucket)
                  .remove([photo.thumbnailPath!]);
            }
          } catch (_) {
            // Storage deletion may fail if file doesn't exist — continue
          }
        }
      }
    }

    // Remove from database
    await _client.from(AppConstants.photosTable).delete().eq('id', photo.id);
  }

  /// Toggle featured status of a photo.
  Future<void> toggleFeatured(String photoId, bool isFeatured) async {
    await _client
        .from(AppConstants.photosTable)
        .update({'is_featured': isFeatured})
        .eq('id', photoId);
  }

  /// Update photo caption.
  Future<void> updateCaption(String photoId, String? caption) async {
    await _client
        .from(AppConstants.photosTable)
        .update({'caption': caption})
        .eq('id', photoId);
  }

  // ─── Photo / Video Upload ─────────────────────────────────────────────

  /// Pick an image from camera or gallery.
  ///
  /// The picker only downsizes, it does not do the final encoding: the image
  /// is compressed once in [uploadPhoto] so quality loss is not doubled.
  Future<XFile?> pickImage({required ImageSource source}) async {
    final picker = ImagePicker();
    return await picker.pickImage(
      source: source,
      maxWidth: AppConstants.imageMaxWidth.toDouble(),
      maxHeight: AppConstants.imageMaxHeight.toDouble(),
      imageQuality: 100,
    );
  }

  /// Pick a video from camera or gallery.
  ///
  /// Camera recordings are capped while recording; gallery picks are fully
  /// validated (size + duration) by [uploadVideo].
  Future<XFile?> pickVideo({required ImageSource source}) async {
    final picker = ImagePicker();
    return await picker.pickVideo(
      source: source,
      maxDuration: Duration(seconds: AppConstants.videoMaxDurationSeconds),
    );
  }

  /// Pick multiple images from gallery.
  ///
  /// Intentionally omits `maxWidth` / `maxHeight` / `imageQuality` so the
  /// native picker does not decode and re-encode dozens of full-resolution
  /// bitmaps in memory before returning. Each image is downscaled and
  /// compressed one-by-one in [uploadPhoto] via [MediaUtils.compressImage].
  Future<List<XFile>> pickMultipleImages() async {
    final picker = ImagePicker();
    return await picker.pickMultiImage();
  }

  /// Upload a photo: compress, generate thumbnail, upload to storage, insert DB row.
  /// Returns the created Photo record.
  Future<Photo> uploadPhoto({
    required String eventId,
    required String projectId,
    required XFile file,
    String? caption,
  }) async {
    final photoId = _uuid.v4();
    final storagePath = SupabaseConfig.eventPhotoPath(projectId, eventId, photoId);
    final thumbnailStoragePath = SupabaseConfig.eventThumbnailPath(projectId, eventId, photoId);

    // Compress + downscale on device, then generate the list thumbnail from
    // the same source. Both calls are bounded by AppConstants image limits.
    final compressedBytes = await MediaUtils.compressImage(file);
    final thumbnailBytes = await MediaUtils.generateThumbnail(file);

    // Upload original
    await _client.storage
        .from(SupabaseConfig.eventPhotosBucket)
        .uploadBinary(
          storagePath,
          compressedBytes,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            upsert: true,
          ),
        );

    final url = _client.storage
        .from(SupabaseConfig.eventPhotosBucket)
        .getPublicUrl(storagePath);

    // Upload thumbnail if available
    String? thumbnailUrl;
    if (thumbnailBytes != null) {
      try {
        await _client.storage
            .from(SupabaseConfig.eventPhotosBucket)
            .uploadBinary(
              thumbnailStoragePath,
              thumbnailBytes,
              fileOptions: const FileOptions(
                contentType: 'image/jpeg',
                upsert: true,
              ),
            );

        thumbnailUrl = _client.storage
            .from(SupabaseConfig.eventPhotosBucket)
            .getPublicUrl(thumbnailStoragePath);
      } catch (e) {
        debugPrint('[PhotoService] Failed to generate/upload thumbnail: $e');
      }
    }

    // Insert database record
    final userId = _client.auth.currentUser?.id;
    final response = await _insertPhotoRecord({
      'event_id': eventId,
      'storage_path': storagePath,
      'thumbnail_path': thumbnailStoragePath,
      'url': url,
      'thumbnail_url': thumbnailUrl,
      'caption': caption,
      'is_featured': false,
      'uploaded_by': userId,
      'media_type': 'photo',
      'content_type': 'image/jpeg',
      'bucket_name': SupabaseConfig.eventPhotosBucket,
    });

    return Photo.fromJson(response);
  }

  /// Upload a video: validate limits, upload binary, insert DB row.
  ///
  /// Throws [MediaValidationException] with a user-facing message when the
  /// clip is over the duration or size limit, so callers can surface it
  /// before any bytes are sent to Supabase.
  Future<Photo> uploadVideo({
    required String eventId,
    required String projectId,
    required XFile videoFile,
    String? caption,
  }) async {
    final duration = await MediaUtils.validateVideo(videoFile);

    final videoId = _uuid.v4();
    final extension = _videoExtension(videoFile);
    final contentType = _videoContentType(extension);
    final storagePath = SupabaseConfig.eventVideoPath(
      projectId,
      eventId,
      videoId,
      extension,
    );

    // Determine bucket (try eventVideosBucket first, fallback to eventPhotosBucket if needed)
    String bucketName = SupabaseConfig.eventVideosBucket;

    try {
      await _uploadVideoFile(bucketName, storagePath, videoFile, contentType);
    } catch (_) {
      // Fallback to eventPhotosBucket if eventVideosBucket is not configured on server
      bucketName = SupabaseConfig.eventPhotosBucket;
      await _uploadVideoFile(bucketName, storagePath, videoFile, contentType);
    }

    final url = _client.storage.from(bucketName).getPublicUrl(storagePath);
    final userId = _client.auth.currentUser?.id;

    final response = await _insertPhotoRecord({
      'event_id': eventId,
      'storage_path': storagePath,
      'url': url,
      'caption': caption,
      'is_featured': false,
      'uploaded_by': userId,
      'media_type': 'video',
      'content_type': contentType,
      'video_duration_seconds': duration?.inSeconds,
      'bucket_name': bucketName,
    });

    return Photo.fromJson(response);
  }

  /// Inserts a row into [AppConstants.photosTable], falling back without
  /// `bucket_name` if the remote schema hasn't applied migration 005 yet.
  Future<Map<String, dynamic>> _insertPhotoRecord(
    Map<String, dynamic> row,
  ) async {
    try {
      return await _client
          .from(AppConstants.photosTable)
          .insert(row)
          .select()
          .single();
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST204' &&
          row.containsKey('bucket_name') &&
          e.message.contains('bucket_name')) {
        final fallbackRow = Map<String, dynamic>.from(row)
          ..remove('bucket_name');
        return await _client
            .from(AppConstants.photosTable)
            .insert(fallbackRow)
            .select()
            .single();
      }
      rethrow;
    }
  }

  /// Stream a video file to storage where possible.
  ///
  /// On mobile the bytes are read from disk by the storage client, so a 25 MB
  /// clip never sits in RAM; web has no file system access, so it falls back
  /// to uploading the in-memory bytes.
  Future<void> _uploadVideoFile(
    String bucketName,
    String storagePath,
    XFile videoFile,
    String contentType,
  ) async {
    final options = FileOptions(contentType: contentType, upsert: true);

    if (!kIsWeb) {
      await _client.storage
          .from(bucketName)
          .upload(storagePath, io.File(videoFile.path), fileOptions: options);
      return;
    }

    await _client.storage.from(bucketName).uploadBinary(
          storagePath,
          await videoFile.readAsBytes(),
          fileOptions: options,
        );
  }

  /// Lower-case container extension, defaulting to mp4 for extension-less
  /// picks (camera returns a cache path on some Android devices).
  static String _videoExtension(XFile file) {
    final name = file.name.isNotEmpty ? file.name : file.path;
    final dot = name.lastIndexOf('.');
    if (dot == -1 || dot == name.length - 1) return 'mp4';
    final extension = name.substring(dot + 1).toLowerCase();
    return const {'mp4', 'm4v', 'mov', 'webm'}.contains(extension)
        ? extension
        : 'mp4';
  }

  static String _videoContentType(String extension) {
    switch (extension) {
      case 'mov':
        return 'video/quicktime';
      case 'webm':
        return 'video/webm';
      case 'm4v':
        return 'video/x-m4v';
      default:
        return 'video/mp4';
    }
  }

  /// Attach an external YouTube/Vimeo link instead of uploading a file.
  ///
  /// This costs zero storage and bandwidth, and the player opens the link in
  /// the native app/browser. The link is stored in `url` with
  /// `content_type = 'video/embed'` so it can be deleted without touching
  /// storage (see [deletePhoto]).
  Future<Photo> addExternalVideoLink({
    required String eventId,
    required String link,
    String? caption,
  }) async {
    final normalized = MediaUtils.normalizeVideoLink(link);
    if (normalized == null) {
      throw const MediaValidationException(
        'Enter a valid YouTube or Vimeo video link.',
      );
    }

    final userId = _client.auth.currentUser?.id;
    final response = await _client
        .from(AppConstants.photosTable)
        .insert({
          'event_id': eventId,
          'storage_path': '',
          'thumbnail_url': MediaUtils.externalVideoThumbnailUrl(normalized),
          'url': normalized,
          'caption': caption,
          'is_featured': false,
          'uploaded_by': userId,
          'media_type': 'video',
          'content_type': 'video/embed',
        })
        .select()
        .single();

    return Photo.fromJson(response);
  }

  /// Upload multiple photos sequentially with per-item retries.
  /// Returns a stream of progress updates.
  Stream<PhotoUploadProgress> uploadMultiplePhotos({
    required String eventId,
    required String projectId,
    required List<XFile> files,
  }) async* {
    int uploadedCount = 0;
    int failedCount = 0;

    for (var i = 0; i < files.length; i++) {
      yield PhotoUploadProgress(
        current: i,
        total: files.length,
        uploadedCount: uploadedCount,
        failedCount: failedCount,
        status: UploadStatus.uploading,
      );

      try {
        // Automatic retry loop for network dropouts in field environments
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
          } catch (e) {
            debugPrint('[PhotoService] Upload attempt $attempts failed for photo ${i + 1}: $e');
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
          status: UploadStatus.uploading,
        );
      } catch (e) {
        failedCount++;
        debugPrint('[PhotoService] Giving up on photo ${i + 1}/${files.length}: $e');
        yield PhotoUploadProgress(
          current: i + 1,
          total: files.length,
          uploadedCount: uploadedCount,
          failedCount: failedCount,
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
      status: UploadStatus.completed,
    );
  }
}

// ─── Upload Progress Model ──────────────────────────────────────

enum UploadStatus { uploading, completed, error }

class PhotoUploadProgress {
  final int current;
  final int total;
  final int uploadedCount;
  final int failedCount;
  final UploadStatus status;
  final String? errorMessage;

  const PhotoUploadProgress({
    required this.current,
    required this.total,
    this.uploadedCount = 0,
    this.failedCount = 0,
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
