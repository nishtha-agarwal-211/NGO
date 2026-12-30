import 'enums.dart';

/// Member model — maps to the `member` table in Supabase (PRD v2.0).
class Member {
  final String id;
  final String name;
  final String mobile;
  final String? email;
  final String? photo;
  final String? resolvedPhotoUrl;
  final DateTime? dateOfBirth;
  final DateTime? weddingAnniversary;
  final MemberRole role;
  final DateTime joinDate;
  final String? notes;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  const Member({
    required this.id,
    required this.name,
    required this.mobile,
    this.email,
    this.photo,
    this.resolvedPhotoUrl,
    this.dateOfBirth,
    this.weddingAnniversary,
    this.role = MemberRole.member,
    required this.joinDate,
    this.notes,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  /// Displayable photo URL (presigned R2 URL or legacy HTTP URL).
  String? get photoUrl =>
      resolvedPhotoUrl ??
      (photo != null && photo!.startsWith('http') ? photo : null);

  factory Member.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    return Member(
      id: json['id'] as String,
      name: json['name'] as String,
      mobile: json['mobile'] as String? ?? '',
      email: json['email'] as String?,
      photo: (json['photo'] ?? json['photo_url']) as String?,
      dateOfBirth: json['date_of_birth'] != null
          ? DateTime.parse(json['date_of_birth'] as String)
          : null,
      weddingAnniversary: json['wedding_anniversary'] != null
          ? DateTime.parse(json['wedding_anniversary'] as String)
          : null,
      role: MemberRole.fromString(json['role'] as String? ?? 'Member'),
      joinDate: json['join_date'] != null
          ? DateTime.parse(json['join_date'] as String)
          : now,
      notes: json['notes'] as String?,
      isActive: json['is_active'] as bool? ?? true,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : now,
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String)
          : now,
      deletedAt: json['deleted_at'] != null
          ? DateTime.parse(json['deleted_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'mobile': mobile,
      'email': email,
      'photo': photo,
      'date_of_birth': dateOfBirth?.toIso8601String().split('T').first,
      'wedding_anniversary':
          weddingAnniversary?.toIso8601String().split('T').first,
      'role': role.displayName,
      'join_date': joinDate.toIso8601String().split('T').first,
      'notes': notes,
      'is_active': isActive,
    };
  }

  Member copyWith({
    String? id,
    String? name,
    String? mobile,
    String? email,
    String? photo,
    String? resolvedPhotoUrl,
    DateTime? dateOfBirth,
    DateTime? weddingAnniversary,
    MemberRole? role,
    DateTime? joinDate,
    String? notes,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? deletedAt,
  }) {
    return Member(
      id: id ?? this.id,
      name: name ?? this.name,
      mobile: mobile ?? this.mobile,
      email: email ?? this.email,
      photo: photo ?? this.photo,
      resolvedPhotoUrl: resolvedPhotoUrl ?? this.resolvedPhotoUrl,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      weddingAnniversary: weddingAnniversary ?? this.weddingAnniversary,
      role: role ?? this.role,
      joinDate: joinDate ?? this.joinDate,
      notes: notes ?? this.notes,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }

  /// Get the member's initials for avatar display.
  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2 && parts.first.isNotEmpty && parts.last.isNotEmpty) {
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    }
    return name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : '?';
  }

  /// Current date in India Standard Time (Asia/Kolkata, UTC+05:30).
  static DateTime todayIst([DateTime? nowUtc]) {
    final ist = (nowUtc ?? DateTime.now().toUtc())
        .add(const Duration(hours: 5, minutes: 30));
    return DateTime(ist.year, ist.month, ist.day);
  }

  static int _daysUntilAnnualDate(DateTime date, DateTime today) {
    var next = _safeDate(today.year, date.month, date.day);
    if (next.isBefore(today)) {
      next = _safeDate(today.year + 1, date.month, date.day);
    }
    return next.difference(today).inDays;
  }

  static DateTime _safeDate(int year, int month, int day) {
    if (month == 2 && day == 29) {
      final isLeap = (year % 4 == 0 && year % 100 != 0) || (year % 400 == 0);
      if (!isLeap) return DateTime(year, 2, 28);
    }
    return DateTime(year, month, day);
  }

  /// Check if birthday is within the next [days] (India time).
  bool isBirthdayWithin(int days, {DateTime? todayOverride}) {
    if (dateOfBirth == null) return false;
    final today = todayOverride ?? todayIst();
    return _daysUntilAnnualDate(dateOfBirth!, today) <= days;
  }

  /// Check if anniversary is within the next [days] (India time).
  bool isAnniversaryWithin(int days, {DateTime? todayOverride}) {
    if (weddingAnniversary == null) return false;
    final today = todayOverride ?? todayIst();
    return _daysUntilAnnualDate(weddingAnniversary!, today) <= days;
  }

  /// Days until next birthday in India time (-1 if no DOB set).
  int get daysUntilBirthday {
    if (dateOfBirth == null) return -1;
    return _daysUntilAnnualDate(dateOfBirth!, todayIst());
  }

  /// Days until next wedding anniversary in India time (-1 if not set).
  int get daysUntilAnniversary {
    if (weddingAnniversary == null) return -1;
    return _daysUntilAnnualDate(weddingAnniversary!, todayIst());
  }
}
