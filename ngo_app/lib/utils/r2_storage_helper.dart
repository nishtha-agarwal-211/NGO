import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'media_utils.dart';

/// Shared helper for uploading avatars and resolving temporary read URLs
/// via the `r2-media` Supabase Edge Function.
class R2StorageHelper {
  static const String functionName = 'r2-media';

  R2StorageHelper._();

  /// Validate, compress as an avatar JPEG, request a presigned PUT URL, and
  /// upload [file] to [storagePath] in Cloudflare R2. Returns [storagePath].
  static Future<String> uploadAvatar({
    required SupabaseClient client,
    required http.Client httpClient,
    required String storagePath,
    required XFile file,
  }) async {
    await MediaUtils.validateImageFile(file);
    final bytes = await MediaUtils.compressAvatar(file);

    final res = await client.functions.invoke(
      functionName,
      body: {
        'action': 'upload_url',
        'path': storagePath,
        'contentType': 'image/jpeg',
      },
    );
    final data = res.data;
    if (data is! Map || data['uploadUrl'] is! String) {
      throw Exception('Failed to obtain upload URL from server.');
    }

    final uploadResponse = await httpClient.put(
      Uri.parse(data['uploadUrl'] as String),
      headers: {'Content-Type': 'image/jpeg'},
      body: bytes,
    );
    if (uploadResponse.statusCode < 200 || uploadResponse.statusCode >= 300) {
      throw Exception(
        'Cloudflare R2 upload failed (HTTP ${uploadResponse.statusCode}).',
      );
    }

    return storagePath;
  }

  /// Resolve private R2 object [paths] to short-lived presigned GET URLs.
  /// Non-R2 HTTP(S) URLs and empty strings are ignored.
  static Future<Map<String, String>> resolveReadUrls(
    SupabaseClient client,
    Iterable<String?> paths,
  ) async {
    final r2Paths = <String>{
      for (final p in paths)
        if (p != null && p.trim().isNotEmpty && !p.trim().startsWith('http'))
          p.trim(),
    };
    if (r2Paths.isEmpty) return const {};

    final urls = <String, String>{};
    try {
      final pathList = r2Paths.toList();
      for (var i = 0; i < pathList.length; i += 100) {
        final chunk = pathList.sublist(i, (i + 100).clamp(0, pathList.length));
        final res = await client.functions.invoke(
          functionName,
          body: {'action': 'read_urls', 'paths': chunk},
        );
        final data = res.data;
        if (data is Map && data['urls'] is Map) {
          for (final entry in (data['urls'] as Map).entries) {
            if (entry.key is String && entry.value is String) {
              urls[entry.key as String] = entry.value as String;
            }
          }
        }
      }
    } catch (e) {
      debugPrint('[R2StorageHelper] Failed to resolve R2 URLs: $e');
    }
    return urls;
  }
}
