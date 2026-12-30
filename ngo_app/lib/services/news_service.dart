import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../config/constants.dart';
import '../config/supabase_config.dart';
import '../models/enums.dart';
import '../models/news_item.dart';
import '../utils/media_utils.dart';
import '../utils/search_utils.dart';
import 'auth_service.dart';

/// Service for press archive (`public.news_item`) CRUD & private R2 clippings
/// per PRD v2.0 F05.
class NewsService {
  static const String _r2FunctionName = 'r2-media';

  final SupabaseClient _client;
  final http.Client _httpClient;
  final _uuid = const Uuid();

  NewsService(this._client, {http.Client? httpClient})
      : _httpClient = httpClient ?? http.Client();

  /// Fetch all non-deleted news items, optionally filtered by search, type, and year.
  Future<List<NewsItem>> getNewsItems({
    String? searchQuery,
    NewsType? typeFilter,
    int? yearFilter,
  }) async {
    var query = _client
        .from(AppConstants.newsItemTable)
        .select('*, project(name), event(name)')
        .isFilter('deleted_at', null);

    if (typeFilter != null) {
      query = query.eq('type', typeFilter.dbValue);
    }

    if (yearFilter != null) {
      query = query
          .gte('published_date', '$yearFilter-01-01')
          .lte('published_date', '$yearFilter-12-31');
    }

    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final sanitized = SearchUtils.sanitize(searchQuery.trim());
      final term = '%$sanitized%';
      query = query.or('title.ilike.$term,source.ilike.$term');
    }

    final response = await query.order('published_date', ascending: false);
    final items = (response as List)
        .map((json) => NewsItem.fromJson(json as Map<String, dynamic>))
        .toList();

    return _resolveClippingUrls(items);
  }

  /// Fetch distinct years (descending) from non-deleted news items for filtering.
  Future<List<int>> getAvailableYears() async {
    final response = await _client
        .from(AppConstants.newsItemTable)
        .select('published_date')
        .isFilter('deleted_at', null)
        .order('published_date', ascending: false);

    final years = <int>{};
    for (final row in (response as List)) {
      final dateStr = (row as Map<String, dynamic>)['published_date'] as String?;
      if (dateStr != null && dateStr.length >= 4) {
        final y = int.tryParse(dateStr.substring(0, 4));
        if (y != null) years.add(y);
      }
    }
    return years.toList()..sort((a, b) => b.compareTo(a));
  }

  /// Fetch all non-deleted news items linked to a specific [eventId].
  Future<List<NewsItem>> getNewsForEvent(String eventId) async {
    final response = await _client
        .from(AppConstants.newsItemTable)
        .select('*, project(name), event(name)')
        .eq('event_id', eventId)
        .isFilter('deleted_at', null)
        .order('published_date', ascending: false);

    final items = (response as List)
        .map((json) => NewsItem.fromJson(json as Map<String, dynamic>))
        .toList();

    return _resolveClippingUrls(items);
  }

  /// Fetch a single non-deleted news item by ID.
  Future<NewsItem?> getNewsItemById(String id) async {
    final response = await _client
        .from(AppConstants.newsItemTable)
        .select('*, project(name), event(name)')
        .eq('id', id)
        .isFilter('deleted_at', null)
        .maybeSingle();

    if (response == null) return null;
    final item = NewsItem.fromJson(response);
    final resolved = await _resolveClippingUrls([item]);
    return resolved.first;
  }

  /// Create a new news item (admin-only via RLS).
  ///
  /// If [pendingClippingFile] is provided, compresses and uploads it to R2
  /// before inserting into `public.news_item`, cleaning up R2 on DB failure.
  Future<NewsItem> createNewsItem(
    NewsItem newsItem, {
    XFile? pendingClippingFile,
  }) async {
    final itemId = newsItem.id.isNotEmpty ? newsItem.id : _uuid.v4();
    String? uploadedPath = newsItem.filePath;

    if (pendingClippingFile != null) {
      uploadedPath = await uploadClippingImage(itemId, pendingClippingFile);
    }

    final payload = <String, dynamic>{
      'id': itemId,
      ...newsItem.toJson(),
      'file_path': uploadedPath,
      'created_by': _client.auth.currentUser?.id,
    };

    try {
      final response = await _client
          .from(AppConstants.newsItemTable)
          .insert(payload)
          .select('*, project(name)')
          .single();

      final created = NewsItem.fromJson(response);
      final resolved = await _resolveClippingUrls([created]);
      return resolved.first;
    } catch (e) {
      if (pendingClippingFile != null && uploadedPath != null) {
        await deleteR2Objects([uploadedPath]);
      }
      rethrow;
    }
  }

  /// Update an existing news item (admin-only via RLS).
  ///
  /// If [pendingClippingFile] is provided, uploads the new clipping to R2
  /// first and removes any old R2 object if its path changed.
  Future<NewsItem> updateNewsItem(
    NewsItem newsItem, {
    XFile? pendingClippingFile,
    String? previousFilePath,
  }) async {
    String? uploadedPath = newsItem.filePath;
    if (pendingClippingFile != null) {
      uploadedPath = await uploadClippingImage(newsItem.id, pendingClippingFile);
    }

    final payload = <String, dynamic>{
      ...newsItem.toJson(),
      'file_path': uploadedPath,
    };

    final response = await _client
        .from(AppConstants.newsItemTable)
        .update(payload)
        .eq('id', newsItem.id)
        .select('*, project(name)')
        .single();

    if (previousFilePath != null &&
        previousFilePath.isNotEmpty &&
        previousFilePath != uploadedPath) {
      await deleteR2Objects([previousFilePath]);
    }

    final updated = NewsItem.fromJson(response);
    final resolved = await _resolveClippingUrls([updated]);
    return resolved.first;
  }

  /// Soft-delete a news item and remove any R2 clipping object.
  Future<void> deleteNewsItem(String id) async {
    final item = await getNewsItemById(id);

    await _client
        .from(AppConstants.newsItemTable)
        .update({'deleted_at': DateTime.now().toUtc().toIso8601String()})
        .eq('id', id);

    if (item?.filePath != null && item!.filePath!.isNotEmpty) {
      await deleteR2Objects([item.filePath!]);
    }
  }

  /// Validate, compress, and upload a news clipping image to private R2 via
  /// the `r2-media` Edge Function. Returns the R2 object path (`file_path`).
  Future<String> uploadClippingImage(String newsId, XFile file) async {
    await MediaUtils.validateImageFile(file);
    final bytes = await MediaUtils.compressImage(file);
    final storagePath = SupabaseConfig.newsClippingPath(newsId);

    final uploadUrl = await _requestPresignedUploadUrl(storagePath);
    final response = await _httpClient.put(
      Uri.parse(uploadUrl),
      headers: const {'Content-Type': 'image/jpeg'},
      body: bytes,
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'Failed to upload clipping to R2 (HTTP ${response.statusCode})',
      );
    }

    return storagePath;
  }

  /// Get recent non-deleted news items.
  Future<List<NewsItem>> getRecentNews({int limit = 5}) async {
    final response = await _client
        .from(AppConstants.newsItemTable)
        .select('*, project(name)')
        .isFilter('deleted_at', null)
        .order('published_date', ascending: false)
        .limit(limit);

    final items = (response as List)
        .map((json) => NewsItem.fromJson(json as Map<String, dynamic>))
        .toList();
    return _resolveClippingUrls(items);
  }

  // ─── R2 Edge Function Helpers ───────────────────────────────

  Future<List<NewsItem>> _resolveClippingUrls(List<NewsItem> items) async {
    final paths = items
        .map((i) => i.filePath)
        .whereType<String>()
        .where((p) => p.isNotEmpty)
        .toSet()
        .toList();

    if (paths.isEmpty) return items;

    try {
      final urls = await _fetchPresignedReadUrls(paths);
      return items.map((item) {
        if (item.filePath == null || item.filePath!.isEmpty) return item;
        return item.copyWith(clippingImageUrl: urls[item.filePath!]);
      }).toList();
    } catch (e) {
      debugPrint('[NewsService] Failed to resolve R2 clipping URLs: $e');
      return items;
    }
  }

  Future<Map<String, String>> _fetchPresignedReadUrls(List<String> paths) async {
    final res = await _client.functions.invoke(
      _r2FunctionName,
      body: {'action': 'read_urls', 'paths': paths},
    );
    if (res.status != 200) {
      throw Exception('Failed to get media URLs (${res.status})');
    }
    final data = res.data as Map<String, dynamic>?;
    final rawUrls = data?['urls'] as Map<String, dynamic>? ?? const {};
    return rawUrls.map((k, v) => MapEntry(k, v.toString()));
  }

  Future<String> _requestPresignedUploadUrl(String path) async {
    final res = await _client.functions.invoke(
      _r2FunctionName,
      body: {
        'action': 'upload_url',
        'path': path,
        'content_type': 'image/jpeg',
      },
    );
    if (res.status != 200) {
      throw Exception('Failed to get upload URL (${res.status})');
    }
    final data = res.data as Map<String, dynamic>?;
    final uploadUrl = data?['upload_url'] as String?;
    if (uploadUrl == null || uploadUrl.isEmpty) {
      throw Exception('Missing upload_url from r2-media function');
    }
    return uploadUrl;
  }

  Future<void> deleteR2Objects(List<String> paths) async {
    if (paths.isEmpty) return;
    try {
      await _client.functions.invoke(
        _r2FunctionName,
        body: {'action': 'delete', 'paths': paths},
      );
    } catch (e) {
      debugPrint('[NewsService] Failed to delete R2 objects: $e');
    }
  }
}

// ─── Riverpod Providers ─────────────────────────────────────────

final newsServiceProvider = Provider<NewsService>((ref) {
  return NewsService(ref.watch(supabaseClientProvider));
});

class NewsListParams {
  final String? searchQuery;
  final NewsType? typeFilter;
  final int? yearFilter;

  const NewsListParams({
    this.searchQuery,
    this.typeFilter,
    this.yearFilter,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NewsListParams &&
          runtimeType == other.runtimeType &&
          searchQuery == other.searchQuery &&
          typeFilter == other.typeFilter &&
          yearFilter == other.yearFilter;

  @override
  int get hashCode => Object.hash(searchQuery, typeFilter, yearFilter);
}

final newsListProvider =
    FutureProvider.family<List<NewsItem>, NewsListParams>((ref, params) async {
  return ref.watch(newsServiceProvider).getNewsItems(
        searchQuery: params.searchQuery,
        typeFilter: params.typeFilter,
        yearFilter: params.yearFilter,
      );
});

final newsAvailableYearsProvider = FutureProvider<List<int>>((ref) async {
  return ref.watch(newsServiceProvider).getAvailableYears();
});

final newsDetailProvider =
    FutureProvider.family<NewsItem?, String>((ref, newsId) async {
  return ref.watch(newsServiceProvider).getNewsItemById(newsId);
});

final recentNewsProvider = FutureProvider<List<NewsItem>>((ref) async {
  return ref.watch(newsServiceProvider).getRecentNews();
});

final eventNewsProvider =
    FutureProvider.family<List<NewsItem>, String>((ref, eventId) async {
  return ref.watch(newsServiceProvider).getNewsForEvent(eventId);
});
