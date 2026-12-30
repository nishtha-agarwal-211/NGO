import 'enums.dart';

/// NewsItem model — maps to PRD v2.0 `public.news_item` in Supabase.
class NewsItem {
  final String id;
  final String title;
  final String source;
  final DateTime publishedDate;
  final NewsType type;
  final String? link;
  final String? filePath;
  final String? projectId;
  final String? eventId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? createdBy;
  final DateTime? deletedAt;

  // Joined / transient fields
  final String? projectName;
  final String? eventName;
  final String? clippingImageUrl;

  const NewsItem({
    required this.id,
    required this.title,
    required this.source,
    required this.publishedDate,
    required this.type,
    this.link,
    this.filePath,
    this.projectId,
    this.eventId,
    required this.createdAt,
    required this.updatedAt,
    this.createdBy,
    this.deletedAt,
    this.projectName,
    this.eventName,
    this.clippingImageUrl,
  });

  factory NewsItem.fromJson(Map<String, dynamic> json) {
    final projectObj = json['project'] as Map<String, dynamic>?;
    final eventObj = json['event'] as Map<String, dynamic>?;
    return NewsItem(
      id: json['id'] as String,
      title: json['title'] as String,
      source: json['source'] as String,
      publishedDate: DateTime.parse(json['published_date'] as String),
      type: NewsType.fromString(json['type'] as String? ?? 'article'),
      link: json['link'] as String?,
      filePath: json['file_path'] as String?,
      projectId: json['project_id'] as String?,
      eventId: json['event_id'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      createdBy: json['created_by'] as String?,
      deletedAt: json['deleted_at'] != null
          ? DateTime.parse(json['deleted_at'] as String)
          : null,
      projectName: projectObj?['name'] as String?,
      eventName: eventObj?['name'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'source': source,
      'published_date': publishedDate.toIso8601String().split('T').first,
      'type': type.dbValue,
      'link': link,
      'file_path': filePath,
      'project_id': projectId,
      'event_id': eventId,
    };
  }

  NewsItem copyWith({
    String? id,
    String? title,
    String? source,
    DateTime? publishedDate,
    NewsType? type,
    String? link,
    String? filePath,
    String? projectId,
    String? eventId,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? createdBy,
    DateTime? deletedAt,
    String? projectName,
    String? eventName,
    String? clippingImageUrl,
  }) {
    return NewsItem(
      id: id ?? this.id,
      title: title ?? this.title,
      source: source ?? this.source,
      publishedDate: publishedDate ?? this.publishedDate,
      type: type ?? this.type,
      link: link ?? this.link,
      filePath: filePath ?? this.filePath,
      projectId: projectId ?? this.projectId,
      eventId: eventId ?? this.eventId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      createdBy: createdBy ?? this.createdBy,
      deletedAt: deletedAt ?? this.deletedAt,
      projectName: projectName ?? this.projectName,
      eventName: eventName ?? this.eventName,
      clippingImageUrl: clippingImageUrl ?? this.clippingImageUrl,
    );
  }

  bool get isVideo => type == NewsType.video;
  bool get isArticle => type == NewsType.article;
  bool get isClipping => type == NewsType.clipping;
  bool get hasClippingImage => filePath != null && filePath!.isNotEmpty;

  /// Extract YouTube video ID from [link] (supports youtube.com, youtu.be, shorts).
  String? get youtubeVideoId {
    if (link == null || link!.trim().isEmpty) return null;
    final uri = Uri.tryParse(link!.trim());
    if (uri == null) return null;
    final host = uri.host.toLowerCase();

    if (host == 'youtu.be' || host.endsWith('.youtu.be')) {
      return uri.pathSegments.isNotEmpty ? uri.pathSegments.first : null;
    }
    if (host.contains('youtube.com')) {
      if (uri.queryParameters['v'] != null &&
          uri.queryParameters['v']!.isNotEmpty) {
        return uri.queryParameters['v'];
      }
      if (uri.pathSegments.length >= 2 &&
          (uri.pathSegments.first == 'shorts' ||
              uri.pathSegments.first == 'embed')) {
        return uri.pathSegments[1];
      }
    }
    return null;
  }

  /// Extract Vimeo video ID from [link].
  String? get vimeoVideoId {
    if (link == null || link!.trim().isEmpty) return null;
    final uri = Uri.tryParse(link!.trim());
    if (uri == null) return null;
    final host = uri.host.toLowerCase();
    if (!host.contains('vimeo.com')) return null;

    for (final segment in uri.pathSegments.reversed) {
      if (RegExp(r'^\d+$').hasMatch(segment)) {
        return segment;
      }
    }
    return null;
  }

  bool get isYoutubeUrl => youtubeVideoId != null;
  bool get isVimeoUrl => vimeoVideoId != null;

  /// Thumbnail URL for YouTube video.
  String? get youtubeThumbnailUrl {
    final videoId = youtubeVideoId;
    if (videoId == null) return null;
    return 'https://img.youtube.com/vi/$videoId/hqdefault.jpg';
  }

  /// Validates that [rawUrl] is a valid YouTube or Vimeo link for video news items.
  static bool isValidVideoUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return false;
    }
    final probe = NewsItem(
      id: '',
      title: '',
      source: '',
      publishedDate: DateTime(2026),
      type: NewsType.video,
      link: trimmed,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
    return probe.isYoutubeUrl || probe.isVimeoUrl;
  }
}
