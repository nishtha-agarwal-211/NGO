import 'enums.dart';

/// Project model — maps to `public.project` in Supabase (PRD v2.0).
class Project {
  final String id;
  final String name;
  final ProjectType type;
  final ProjectStatus status;
  final String? recurrenceRule;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  // Computed / UI fields
  final int? eventCount;

  const Project({
    required this.id,
    required this.name,
    this.type = ProjectType.ongoing,
    this.status = ProjectStatus.active,
    this.recurrenceRule,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.eventCount,
  });

  factory Project.fromJson(Map<String, dynamic> json) {
    return Project(
      id: json['id'] as String,
      name: json['name'] as String,
      type: ProjectType.fromString(json['type'] as String? ?? 'ongoing'),
      status: ProjectStatus.fromString(json['status'] as String? ?? 'active'),
      recurrenceRule: json['recurrence_rule'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      deletedAt: json['deleted_at'] != null
          ? DateTime.parse(json['deleted_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'type': type.name,
      'status': status.name,
      'recurrence_rule': recurrenceRule,
    };
  }

  Project copyWith({
    String? id,
    String? name,
    ProjectType? type,
    ProjectStatus? status,
    String? recurrenceRule,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? deletedAt,
    int? eventCount,
  }) {
    return Project(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      status: status ?? this.status,
      recurrenceRule: recurrenceRule ?? this.recurrenceRule,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      eventCount: eventCount ?? this.eventCount,
    );
  }

  bool get isRecurring => type == ProjectType.recurring;

  /// Human-readable recurrence summary.
  String get recurrenceSummary => isRecurring ? (recurrenceRule ?? '') : '';

  /// Best-effort extraction of weekday (0=Sunday..6=Saturday) from [recurrenceRule].
  int? get recurrenceDayOfWeek {
    if (!isRecurring || recurrenceRule == null) return null;
    final lower = recurrenceRule!.toLowerCase();
    const days = [
      'sunday',
      'monday',
      'tuesday',
      'wednesday',
      'thursday',
      'friday',
      'saturday',
    ];
    for (var i = 0; i < days.length; i++) {
      if (lower.contains(days[i])) return i;
    }
    return null;
  }
}
