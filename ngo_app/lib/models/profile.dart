import 'enums.dart';

/// User profile model mapping to PostgreSQL `public.profile`.
class UserProfile {
  final String id;
  final String? name;
  final String? photo;
  final String? resolvedPhotoUrl;
  final String? mobile;
  final AppRole role;
  final String? memberId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? createdBy;
  final DateTime? deletedAt;

  const UserProfile({
    required this.id,
    this.name,
    this.photo,
    this.resolvedPhotoUrl,
    this.mobile,
    this.role = AppRole.viewer,
    this.memberId,
    required this.createdAt,
    required this.updatedAt,
    this.createdBy,
    this.deletedAt,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      name: json['name'] as String?,
      photo: json['photo'] as String?,
      mobile: json['mobile'] as String?,
      role: AppRole.fromString(json['role'] as String?),
      memberId: json['member_id'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      createdBy: json['created_by'] as String?,
      deletedAt: json['deleted_at'] != null
          ? DateTime.parse(json['deleted_at'] as String)
          : null,
    );
  }

  /// Payload for F07 self-service profile updates.
  /// Excludes `role`, `member_id`, and audit columns enforced by `protect_profile_fields()`.
  static Map<String, dynamic> toSelfUpdateJson({
    String? name,
    String? mobile,
    String? photo,
  }) {
    return {
      'name': name?.trim().isEmpty == true ? null : name?.trim(),
      'mobile': mobile?.trim().isEmpty == true ? null : mobile?.trim(),
      'photo': photo?.trim().isEmpty == true ? null : photo?.trim(),
    };
  }

  /// Displayable photo URL (presigned R2 URL or legacy HTTP URL).
  String? get photoUrl =>
      resolvedPhotoUrl ??
      (photo != null && photo!.startsWith('http') ? photo : null);

  UserProfile copyWith({
    String? id,
    String? name,
    String? photo,
    String? resolvedPhotoUrl,
    String? mobile,
    AppRole? role,
    String? memberId,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? createdBy,
    DateTime? deletedAt,
  }) {
    return UserProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      photo: photo ?? this.photo,
      resolvedPhotoUrl: resolvedPhotoUrl ?? this.resolvedPhotoUrl,
      mobile: mobile ?? this.mobile,
      role: role ?? this.role,
      memberId: memberId ?? this.memberId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      createdBy: createdBy ?? this.createdBy,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }
}

/// Linked NGO member record mapping to PostgreSQL `public.member` for F07
/// own-profile viewing and personal-field editing.
class LinkedMember {
  final String id;
  final String name;
  final String mobile;
  final String? email;
  final String? photo;
  final String? resolvedPhotoUrl;
  final DateTime? dateOfBirth;
  final DateTime? weddingAnniversary;
  final String role;
  final DateTime joinDate;
  final String? notes;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  const LinkedMember({
    required this.id,
    required this.name,
    required this.mobile,
    this.email,
    this.photo,
    this.resolvedPhotoUrl,
    this.dateOfBirth,
    this.weddingAnniversary,
    this.role = 'Member',
    required this.joinDate,
    this.notes,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  factory LinkedMember.fromJson(Map<String, dynamic> json) {
    return LinkedMember(
      id: json['id'] as String,
      name: json['name'] as String,
      mobile: json['mobile'] as String,
      email: json['email'] as String?,
      photo: json['photo'] as String?,
      dateOfBirth: json['date_of_birth'] != null
          ? DateTime.parse(json['date_of_birth'] as String)
          : null,
      weddingAnniversary: json['wedding_anniversary'] != null
          ? DateTime.parse(json['wedding_anniversary'] as String)
          : null,
      role: (json['role'] as String?) ?? 'Member',
      joinDate: DateTime.parse(json['join_date'] as String),
      notes: json['notes'] as String?,
      isActive: json['is_active'] as bool? ?? true,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  /// Displayable photo URL (presigned R2 URL or legacy HTTP URL).
  String? get photoUrl =>
      resolvedPhotoUrl ??
      (photo != null && photo!.startsWith('http') ? photo : null);

  LinkedMember copyWith({
    String? id,
    String? name,
    String? mobile,
    String? email,
    String? photo,
    String? resolvedPhotoUrl,
    DateTime? dateOfBirth,
    DateTime? weddingAnniversary,
    String? role,
    DateTime? joinDate,
    String? notes,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return LinkedMember(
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
    );
  }

  /// Payload for F07 self-service linked member updates.
  /// Excludes `role`, `is_active`, `notes`, `join_date`, and audit columns
  /// enforced by PostgreSQL `protect_member_fields()`.
  static Map<String, dynamic> toSelfUpdateJson({
    required String name,
    required String mobile,
    String? email,
    String? photo,
    DateTime? dateOfBirth,
    DateTime? weddingAnniversary,
  }) {
    String? formatDate(DateTime? d) =>
        d?.toIso8601String().split('T').first;

    return {
      'name': name.trim(),
      'mobile': mobile.trim(),
      'email': email?.trim().isEmpty == true ? null : email?.trim(),
      'photo': photo?.trim().isEmpty == true ? null : photo?.trim(),
      'date_of_birth': formatDate(dateOfBirth),
      'wedding_anniversary': formatDate(weddingAnniversary),
    };
  }

  int get daysUntilBirthday {
    if (dateOfBirth == null) return -1;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    var next = DateTime(now.year, dateOfBirth!.month, dateOfBirth!.day);
    if (next.isBefore(today)) {
      next = DateTime(now.year + 1, dateOfBirth!.month, dateOfBirth!.day);
    }
    return next.difference(today).inDays;
  }
}
