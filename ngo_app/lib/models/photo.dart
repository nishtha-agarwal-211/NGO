/// Media type enum for distinguishing photos and videos.
enum MediaType {
  photo,
  video;

  String get displayName {
    switch (this) {
      case MediaType.photo:
        return 'Photo';
      case MediaType.video:
        return 'Video';
    }
  }

  static MediaType fromString(String? value) {
    if (value?.toLowerCase() == 'video') return MediaType.video;
    return MediaType.photo;
  }
}

/// Event media model — maps to `public.media` in PRD v2.0.
///
/// Photos are stored privately in Cloudflare R2 (`filePath`, `thumbnailPath`,
/// `sizeBytes`) and resolved to temporary presigned URLs at read time (`url`,
/// `thumbnailUrl`). Videos are attached manually as Google Drive file/folder
/// links (`externalUrl`) with an optional `title`.
class Photo {
  final String id;
  final String eventId;
  final MediaType mediaType;
  final String? filePath;
  final String? externalUrl;
  final String? title;
  final String? thumbnailPath;
  final int? sizeBytes;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final String? createdBy;
  final DateTime? deletedAt;

  /// Transient presigned R2 URL (for photos) or [externalUrl] (for videos).
  final String? url;

  /// Transient presigned R2 thumbnail URL (for photos).
  final String? thumbnailUrl;

  const Photo({
    required this.id,
    required this.eventId,
    this.mediaType = MediaType.photo,
    this.filePath,
    this.externalUrl,
    this.title,
    this.thumbnailPath,
    this.sizeBytes,
    required this.createdAt,
    this.updatedAt,
    this.createdBy,
    this.deletedAt,
    this.url,
    this.thumbnailUrl,
  });

  factory Photo.fromJson(Map<String, dynamic> json) {
    final mediaType = MediaType.fromString(json['media_type'] as String?);
    final externalUrl = json['external_url'] as String?;
    return Photo(
      id: json['id'] as String,
      eventId: json['event_id'] as String,
      mediaType: mediaType,
      filePath: json['file_path'] as String?,
      externalUrl: externalUrl,
      title: json['title'] as String?,
      thumbnailPath: json['thumbnail_path'] as String?,
      sizeBytes: (json['size_bytes'] as num?)?.toInt(),
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String)
          : null,
      createdBy: json['created_by'] as String?,
      deletedAt: json['deleted_at'] != null
          ? DateTime.parse(json['deleted_at'] as String)
          : null,
      url: json['url'] as String? ?? (mediaType == MediaType.video ? externalUrl : null),
      thumbnailUrl: json['thumbnail_url'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'event_id': eventId,
      'media_type': mediaType.name,
      'file_path': filePath,
      'external_url': externalUrl,
      'title': title,
      'thumbnail_path': thumbnailPath,
      'size_bytes': sizeBytes,
      'created_by': createdBy,
    };
  }

  Photo copyWith({
    String? id,
    String? eventId,
    MediaType? mediaType,
    String? filePath,
    String? externalUrl,
    String? title,
    String? thumbnailPath,
    int? sizeBytes,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? createdBy,
    DateTime? deletedAt,
    String? url,
    String? thumbnailUrl,
  }) {
    return Photo(
      id: id ?? this.id,
      eventId: eventId ?? this.eventId,
      mediaType: mediaType ?? this.mediaType,
      filePath: filePath ?? this.filePath,
      externalUrl: externalUrl ?? this.externalUrl,
      title: title ?? this.title,
      thumbnailPath: thumbnailPath ?? this.thumbnailPath,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      createdBy: createdBy ?? this.createdBy,
      deletedAt: deletedAt ?? this.deletedAt,
      url: url ?? this.url,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
    );
  }

  bool get isVideo => mediaType == MediaType.video;
  bool get isPhoto => mediaType == MediaType.photo;

  /// Best URL to display in grid tiles (thumbnail if resolved, else full URL).
  String get displayUrl => thumbnailUrl ?? url ?? '';

  /// Effective link for opening a video (prefers [externalUrl], falls back to [url]).
  String get effectiveVideoUrl => externalUrl ?? url ?? '';

  /// Whether this Google Drive link points to a Drive folder rather than a file.
  bool get isDriveFolder =>
      isVideo && effectiveVideoUrl.toLowerCase().contains('/folders/');
}
