import 'package:intl/intl.dart';

import 'enums.dart';

/// Event model — maps to `public.event` (admin) or `get_viewer_events()` (viewer) in Supabase (PRD v2.0).
class Event {
  final String id;
  final String projectId;
  final String? name;
  final DateTime eventDate;
  final DateTime? endDate;
  final String? location;
  final int beneficiaryCount;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  // Joined fields
  final String? projectName;
  final ProjectStatus? projectStatus;
  final int? photoCount;
  final int? volunteerCount;
  final int? donationCount;
  final List<String> publicDonorNames;

  const Event({
    required this.id,
    required this.projectId,
    this.name,
    required this.eventDate,
    this.endDate,
    this.location,
    this.beneficiaryCount = 0,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.projectName,
    this.projectStatus,
    this.photoCount,
    this.volunteerCount,
    this.donationCount,
    this.publicDonorNames = const [],
  });

  /// Parses an admin `public.event` row (with optional `project(name)` and `donation(...)` joins).
  factory Event.fromJson(Map<String, dynamic> json) {
    final projectJoin = json['project'];
    final joinedProjectName = projectJoin is Map<String, dynamic>
        ? projectJoin['name'] as String?
        : json['project_name'] as String?;
    final rawProjectStatus = projectJoin is Map<String, dynamic>
        ? projectJoin['status'] as String?
        : json['project_status'] as String?;
    final joinedProjectStatus = rawProjectStatus != null
        ? ProjectStatus.fromString(rawProjectStatus)
        : null;

    final publicDonors = _extractPublicDonorNames(json);

    return Event(
      id: json['id'] as String,
      projectId: json['project_id'] as String,
      name: json['name'] as String?,
      eventDate: DateTime.parse(json['event_date'] as String),
      endDate: json['end_date'] != null
          ? DateTime.parse(json['end_date'] as String)
          : null,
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
      projectStatus: joinedProjectStatus,
      publicDonorNames: publicDonors,
    );
  }

  static List<String> _extractPublicDonorNames(Map<String, dynamic> json) {
    final direct = json['public_donor_names'];
    if (direct is List) {
      return direct.whereType<String>().where((n) => n.trim().isNotEmpty).toList();
    }
    final donations = json['donation'];
    if (donations is! List) return const [];
    final names = <String>{};
    for (final item in donations) {
      if (item is! Map<String, dynamic>) continue;
      if (item['deleted_at'] != null) continue;
      if (item['show_donor_publicly'] != true) continue;
      final donor = item['donor'];
      if (donor is! Map<String, dynamic>) continue;
      if (donor['deleted_at'] != null) continue;
      final name = donor['name'] as String?;
      if (name != null && name.trim().isNotEmpty) {
        names.add(name.trim());
      }
    }
    final sorted = names.toList()..sort();
    return sorted;
  }

  /// Parses a row from `get_viewer_events()` RPC (F03 viewer projection).
  factory Event.fromViewerJson(Map<String, dynamic> json) {
    final parsedDate = DateTime.parse(json['event_date'] as String);
    final parsedEndDate = json['end_date'] != null
        ? DateTime.parse(json['end_date'] as String)
        : null;
    final rawDonors = json['public_donor_names'];
    final publicDonors = rawDonors is List
        ? rawDonors
            .whereType<String>()
            .where((n) => n.trim().isNotEmpty)
            .toList()
        : const <String>[];
    final rawProjectStatus = json['project_status'] as String?;
    return Event(
      id: json['id'] as String,
      projectId: json['project_id'] as String,
      projectName: json['project_name'] as String?,
      projectStatus: rawProjectStatus != null
          ? ProjectStatus.fromString(rawProjectStatus)
          : null,
      name: json['name'] as String?,
      eventDate: parsedDate,
      endDate: parsedEndDate,
      location: json['location'] as String?,
      beneficiaryCount: json['beneficiary_count'] as int? ?? 0,
      publicDonorNames: publicDonors,
      createdAt: parsedDate,
      updatedAt: parsedDate,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'project_id': projectId,
      'name': name,
      'event_date': eventDate.toIso8601String().split('T').first,
      'end_date': endDate?.toIso8601String().split('T').first,
      'location': location,
      'beneficiary_count': beneficiaryCount,
      'notes': notes,
    };
  }

  Event copyWith({
    String? id,
    String? projectId,
    String? name,
    DateTime? eventDate,
    DateTime? endDate,
    bool clearEndDate = false,
    String? location,
    int? beneficiaryCount,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? deletedAt,
    String? projectName,
    ProjectStatus? projectStatus,
    int? photoCount,
    int? volunteerCount,
    int? donationCount,
    List<String>? publicDonorNames,
  }) {
    return Event(
      id: id ?? this.id,
      projectId: projectId ?? this.projectId,
      name: name ?? this.name,
      eventDate: eventDate ?? this.eventDate,
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      location: location ?? this.location,
      beneficiaryCount: beneficiaryCount ?? this.beneficiaryCount,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      projectName: projectName ?? this.projectName,
      projectStatus: projectStatus ?? this.projectStatus,
      photoCount: photoCount ?? this.photoCount,
      volunteerCount: volunteerCount ?? this.volunteerCount,
      donationCount: donationCount ?? this.donationCount,
      publicDonorNames: publicDonorNames ?? this.publicDonorNames,
    );
  }

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// True when the event takes place on a single day (`endDate` is null or same day).
  bool get isOneDay {
    if (endDate == null) return true;
    return _dateOnly(endDate!) == _dateOnly(eventDate);
  }

  /// Inclusive end date (falls back to [eventDate] for one-day events).
  DateTime get effectiveEndDate {
    final start = _dateOnly(eventDate);
    if (endDate == null) return start;
    final end = _dateOnly(endDate!);
    return end.isAfter(start) ? end : start;
  }

  /// Formats [eventDate] or `start – end` using [format].
  String formatDateRange(DateFormat format) {
    if (isOneDay) return format.format(eventDate);
    return '${format.format(eventDate)} – ${format.format(effectiveEndDate)}';
  }

  /// Display title — uses event name if set, otherwise project name + date.
  String get displayTitle {
    final trimmedName = name?.trim();
    if (trimmedName != null && trimmedName.isNotEmpty) {
      return trimmedName;
    }
    final dateLabel = isOneDay
        ? _formatDate(eventDate)
        : '${_formatDate(eventDate)} – ${_formatDate(effectiveEndDate)}';
    return projectName != null && projectName!.isNotEmpty
        ? '$projectName — $dateLabel'
        : 'Event on $dateLabel';
  }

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
    return effectiveEndDate.isBefore(todayIst);
  }

  EventStatus get effectiveStatus {
    if (projectStatus == ProjectStatus.completed || isPast) {
      return EventStatus.completed;
    }
    return EventStatus.upcoming;
  }

  bool get isUpcoming => effectiveStatus == EventStatus.upcoming;
  bool get isCompleted => effectiveStatus == EventStatus.completed;
}
