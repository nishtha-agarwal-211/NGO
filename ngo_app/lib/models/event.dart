import 'enums.dart';

/// Event model — maps to `public.event` (admin) or `get_viewer_events()` (viewer) in Supabase (PRD v2.0).
class Event {
  final String id;
  final String projectId;
  final DateTime eventDate;
  final String? location;
  final int beneficiaryCount;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  // Joined fields
  final String? projectName;
  final int? photoCount;
  final int? volunteerCount;
  final int? donationCount;

  const Event({
    required this.id,
    required this.projectId,
    required this.eventDate,
    this.location,
    this.beneficiaryCount = 0,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.projectName,
    this.photoCount,
    this.volunteerCount,
    this.donationCount,
  });

  /// Parses an admin `public.event` row (with optional `project(name)` join).
  factory Event.fromJson(Map<String, dynamic> json) {
    final projectJoin = json['project'];
    final joinedProjectName = projectJoin is Map<String, dynamic>
        ? projectJoin['name'] as String?
        : json['project_name'] as String?;

    return Event(
      id: json['id'] as String,
      projectId: json['project_id'] as String,
      eventDate: DateTime.parse(json['event_date'] as String),
      location: json['location'] as String?,
      beneficiaryCount: json['beneficiary_count'] as int? ?? 0,
      notes: json['notes'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String)
          : DateTime.now(),
      deletedAt: json['deleted_at'] != null
          ? DateTime.parse(json['deleted_at'] as String)
          : null,
      projectName: joinedProjectName,
    );
  }

  /// Parses a row from `get_viewer_events()` RPC (F03 viewer projection).
  factory Event.fromViewerJson(Map<String, dynamic> json) {
    final parsedDate = DateTime.parse(json['event_date'] as String);
    return Event(
      id: json['id'] as String,
      projectId: json['project_id'] as String,
      projectName: json['project_name'] as String?,
      eventDate: parsedDate,
      location: json['location'] as String?,
      beneficiaryCount: json['beneficiary_count'] as int? ?? 0,
      createdAt: parsedDate,
      updatedAt: parsedDate,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'project_id': projectId,
      'event_date': eventDate.toIso8601String().split('T').first,
      'location': location,
      'beneficiary_count': beneficiaryCount,
      'notes': notes,
    };
  }

  Event copyWith({
    String? id,
    String? projectId,
    DateTime? eventDate,
    String? location,
    int? beneficiaryCount,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? deletedAt,
    String? projectName,
    int? photoCount,
    int? volunteerCount,
    int? donationCount,
  }) {
    return Event(
      id: id ?? this.id,
      projectId: projectId ?? this.projectId,
      eventDate: eventDate ?? this.eventDate,
      location: location ?? this.location,
      beneficiaryCount: beneficiaryCount ?? this.beneficiaryCount,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      projectName: projectName ?? this.projectName,
      photoCount: photoCount ?? this.photoCount,
      volunteerCount: volunteerCount ?? this.volunteerCount,
      donationCount: donationCount ?? this.donationCount,
    );
  }

  /// Display title — uses project name + date.
  String get displayTitle => projectName != null && projectName!.isNotEmpty
      ? '$projectName — ${_formatDate(eventDate)}'
      : 'Event on ${_formatDate(eventDate)}';

  String _formatDate(DateTime date) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  /// Current date in India Standard Time (UTC+05:30).
  static DateTime get todayIst {
    final istNow = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
    return DateTime(istNow.year, istNow.month, istNow.day);
  }

  bool get isPast {
    final d = DateTime(eventDate.year, eventDate.month, eventDate.day);
    return d.isBefore(todayIst);
  }

  EventStatus get effectiveStatus =>
      isPast ? EventStatus.completed : EventStatus.upcoming;

  bool get isUpcoming => effectiveStatus == EventStatus.upcoming;
  bool get isCompleted => effectiveStatus == EventStatus.completed;
}
