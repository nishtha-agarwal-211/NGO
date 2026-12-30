import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ngo_app/config/constants.dart';
import 'package:ngo_app/models/photo.dart';
import 'package:ngo_app/utils/media_utils.dart';

void main() {
  group('formatBytes', () {
    test('formats bytes, KB and MB for user-facing messages', () {
      expect(MediaUtils.formatBytes(512), '512 B');
      expect(MediaUtils.formatBytes(400 * 1024), '400 KB');
      expect(MediaUtils.formatBytes(25 * 1024 * 1024), '25 MB');
      expect(MediaUtils.formatBytes(1536 * 1024), '1.5 MB');
    });
  });

  group('normalizeVideoLink', () {
    test('accepts YouTube watch, short and shorts links', () {
      expect(
        MediaUtils.normalizeVideoLink(
            'https://www.youtube.com/watch?v=dQw4w9WgXcQ'),
        'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
      );
      expect(
        MediaUtils.normalizeVideoLink('https://youtu.be/dQw4w9WgXcQ'),
        'https://youtu.be/dQw4w9WgXcQ',
      );
      expect(
        MediaUtils.normalizeVideoLink(
            'https://youtube.com/shorts/dQw4w9WgXcQ?feature=share'),
        'https://youtube.com/shorts/dQw4w9WgXcQ?feature=share',
      );
    });

    test('accepts Vimeo links', () {
      expect(
        MediaUtils.normalizeVideoLink('vimeo.com/123456789'),
        'https://vimeo.com/123456789',
      );
    });

    test('rejects unsupported hosts, blank input and malformed ids', () {
      expect(MediaUtils.normalizeVideoLink(''), isNull);
      expect(MediaUtils.normalizeVideoLink('   '), isNull);
      expect(
        MediaUtils.normalizeVideoLink('https://example.com/watch?v=abc'),
        isNull,
      );
      expect(
        MediaUtils.normalizeVideoLink('https://youtube.com/watch?v=tooShort'),
        isNull,
      );
      expect(MediaUtils.normalizeVideoLink('ftp://youtu.be/dQw4w9WgXcQ'), isNull);
    });
  });

  group('isExternalVideoUrl', () {
    test('distinguishes watch pages from direct media files', () {
      expect(
        MediaUtils.isExternalVideoUrl('https://youtu.be/dQw4w9WgXcQ'),
        isTrue,
      );
      expect(MediaUtils.isExternalVideoUrl('https://vimeo.com/123456789'), isTrue);
      expect(
        MediaUtils.isExternalVideoUrl('https://cdn.example.com/clip.mp4'),
        isFalse,
      );
    });
  });

  group('isDirectVideoUrl', () {
    test('accepts Supabase storage video URLs with tokens', () {
      expect(
        MediaUtils.isDirectVideoUrl(
          'https://xyz.supabase.co/storage/v1/object/public/event-videos/'
          'projects/p/events/e/videos/clip.mp4?token=abc',
        ),
        isTrue,
      );
      expect(
        MediaUtils.isDirectVideoUrl('https://cdn.example.com/clip.WEBM'),
        isTrue,
      );
    });

    test('rejects watch pages and non-http URLs', () {
      expect(
        MediaUtils.isDirectVideoUrl('https://www.youtube.com/watch?v=dQw4w9WgXcQ'),
        isFalse,
      );
      expect(MediaUtils.isDirectVideoUrl('/local/file.mp4'), isFalse);
      expect(MediaUtils.isDirectVideoUrl('file:///tmp/clip.mp4'), isFalse);
    });
  });

  group('externalVideoThumbnailUrl', () {
    test('builds a YouTube poster URL, but not for Vimeo', () {
      expect(
        MediaUtils.externalVideoThumbnailUrl(
            'https://www.youtube.com/watch?v=dQw4w9WgXcQ'),
        'https://img.youtube.com/vi/dQw4w9WgXcQ/hqdefault.jpg',
      );
      expect(
        MediaUtils.externalVideoThumbnailUrl('https://vimeo.com/123456789'),
        isNull,
      );
    });
  });

  group('normalizeGoogleDriveLink', () {
    test('accepts Google Drive file, folder, and open/uc links', () {
      expect(
        MediaUtils.normalizeGoogleDriveLink(
          'https://drive.google.com/file/d/1AbCdEfGhIjKlMnOpQrStUvWxYz/view?usp=sharing',
        ),
        'https://drive.google.com/file/d/1AbCdEfGhIjKlMnOpQrStUvWxYz/view?usp=sharing',
      );
      expect(
        MediaUtils.normalizeGoogleDriveLink(
          'drive.google.com/drive/folders/1AbCdEfGhIjKlMnOpQrStUvWxYz',
        ),
        'https://drive.google.com/drive/folders/1AbCdEfGhIjKlMnOpQrStUvWxYz',
      );
      expect(
        MediaUtils.normalizeGoogleDriveLink(
          'http://drive.google.com/open?id=1AbCdEfGhIjKlMnOpQrStUvWxYz',
        ),
        'https://drive.google.com/open?id=1AbCdEfGhIjKlMnOpQrStUvWxYz',
      );
    });

    test('rejects empty or non-Google-Drive links', () {
      expect(MediaUtils.normalizeGoogleDriveLink(''), isNull);
      expect(MediaUtils.normalizeGoogleDriveLink('   '), isNull);
      expect(
        MediaUtils.normalizeGoogleDriveLink('https://youtube.com/watch?v=dQw4w9WgXcQ'),
        isNull,
      );
      expect(
        MediaUtils.normalizeGoogleDriveLink('https://example.com/file/d/123'),
        isNull,
      );
      expect(
        MediaUtils.isGoogleDriveUrl('https://drive.google.com/drive/u/0/folders/abc123_XYZ'),
        isTrue,
      );
    });
  });

  group('Photo (public.media) model', () {
    test('maps R2 photo and Google Drive folder video rows', () {
      final photo = Photo.fromJson({
        'id': 'm1',
        'event_id': 'e1',
        'media_type': 'photo',
        'file_path': 'projects/p1/events/e1/photos/ph1.jpg',
        'thumbnail_path': 'projects/p1/events/e1/thumbnails/ph1.jpg',
        'title': 'Distribution',
        'size_bytes': 245000,
        'created_at': '2026-12-30T10:00:00Z',
      });

      expect(photo.isPhoto, isTrue);
      expect(photo.isVideo, isFalse);
      expect(photo.filePath, 'projects/p1/events/e1/photos/ph1.jpg');
      expect(photo.sizeBytes, 245000);

      final video = Photo.fromJson({
        'id': 'm2',
        'event_id': 'e1',
        'media_type': 'video',
        'external_url': 'https://drive.google.com/drive/folders/abc123',
        'title': 'Drive Folder',
        'created_at': '2026-12-30T10:00:00Z',
      });

      expect(video.isVideo, isTrue);
      expect(video.isDriveFolder, isTrue);
      expect(video.effectiveVideoUrl, 'https://drive.google.com/drive/folders/abc123');
    });
  });

  group('validateImageFile', () {
    test('accepts non-empty file within raw size cap and rejects empty or oversized files', () async {
      final validFile = XFile.fromData(Uint8List.fromList([1, 2, 3, 4]), name: 'photo.jpg');
      await MediaUtils.validateImageFile(validFile);

      final emptyFile = XFile.fromData(Uint8List(0), name: 'empty.jpg');
      await expectLater(
        () => MediaUtils.validateImageFile(emptyFile),
        throwsA(isA<MediaValidationException>()),
      );

      final oversized = XFile.fromData(
        Uint8List(AppConstants.imageRawMaxBytes + 1),
        name: 'huge.jpg',
      );
      await expectLater(
        () => MediaUtils.validateImageFile(oversized),
        throwsA(isA<MediaValidationException>()),
      );
    });
  });
}
