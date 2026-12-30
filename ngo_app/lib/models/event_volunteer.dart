/// EventVolunteer model — maps to `public.event_volunteer` (PRD v2.0).
class EventVolunteer {
  final String id;
  final String eventId;
  final String memberId;
  final double hours;
  final String? role;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  // Joined field
  final String? memberName;

  const EventVolunteer({
    required this.id,
    required this.eventId,
    required this.memberId,
    this.hours = 0,
    this.role,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.memberName,
  });

  factory EventVolunteer.fromJson(Map<String, dynamic> json) {
    final memberJoin = json['member'];
    final joinedMemberName = memberJoin is Map<String, dynamic>
        ? memberJoin['name'] as String?
        : null;

    return EventVolunteer(
      id: json['id'] as String,
      eventId: json['event_id'] as String,
      memberId: json['member_id'] as String,
      hours: (json['hours'] as num?)?.toDouble() ?? 0,
      role: json['role'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String)
          : DateTime.parse(json['created_at'] as String),
      deletedAt: json['deleted_at'] != null
          ? DateTime.parse(json['deleted_at'] as String)
          : null,
      memberName: joinedMemberName,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'event_id': eventId,
      'member_id': memberId,
      'hours': hours,
      'role': role,
    };
  }

  String get displayName => memberName ?? 'Member';

  String get displayHours =>
      '${hours.toStringAsFixed(hours == hours.roundToDouble() ? 0 : 1)}h';
}

/// EventExpense model — maps to `public.expense` (PRD v2.0).
class EventExpense {
  final String id;
  final String eventId;
  final String description;
  final double amount;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  const EventExpense({
    required this.id,
    required this.eventId,
    required this.description,
    required this.amount,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  factory EventExpense.fromJson(Map<String, dynamic> json) {
    return EventExpense(
      id: json['id'] as String,
      eventId: json['event_id'] as String,
      description: json['description'] as String,
      amount: (json['amount'] as num).toDouble(),
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String)
          : DateTime.parse(json['created_at'] as String),
      deletedAt: json['deleted_at'] != null
          ? DateTime.parse(json['deleted_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'event_id': eventId,
      'description': description,
      'amount': amount,
    };
  }

  String get displayAmount =>
      '₹${amount.toStringAsFixed(amount == amount.roundToDouble() ? 0 : 2)}';
}

/// EventSheet model — maps to `public.event_sheet` (admin-only Google Sheet link, PRD v2.0).
class EventSheet {
  final String id;
  final String eventId;
  final String sheetUrl;
  final String? title;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  const EventSheet({
    required this.id,
    required this.eventId,
    required this.sheetUrl,
    this.title,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  factory EventSheet.fromJson(Map<String, dynamic> json) {
    return EventSheet(
      id: json['id'] as String,
      eventId: json['event_id'] as String,
      sheetUrl: json['sheet_url'] as String,
      title: json['title'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String)
          : DateTime.parse(json['created_at'] as String),
      deletedAt: json['deleted_at'] != null
          ? DateTime.parse(json['deleted_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'event_id': eventId,
      'sheet_url': sheetUrl,
      'title': title,
    };
  }

  String get displayTitle =>
      (title != null && title!.trim().isNotEmpty) ? title!.trim() : 'Donor Spreadsheet';
}
