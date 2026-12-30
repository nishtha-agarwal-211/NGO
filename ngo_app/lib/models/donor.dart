import 'enums.dart';

/// Donor model — maps to the `donor` table in Supabase (PRD v2.0).
class Donor {
  final String id;
  final String name;
  final String mobile;
  final String? email;
  final String? address;
  final DonorType donorType;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  // Computed fields (not stored in DB, populated by joins/aggregates)
  final double? totalDonated;
  final int? donationCount;

  const Donor({
    required this.id,
    required this.name,
    required this.mobile,
    this.email,
    this.address,
    this.donorType = DonorType.oneTime,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.totalDonated,
    this.donationCount,
  });

  factory Donor.fromJson(Map<String, dynamic> json) {
    return Donor(
      id: json['id'] as String,
      name: json['name'] as String,
      mobile: json['mobile'] as String,
      email: json['email'] as String?,
      address: json['address'] as String?,
      donorType:
          DonorType.fromString(json['donor_type'] as String? ?? 'one_time'),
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
      'mobile': mobile,
      'email': email,
      'address': address,
      'donor_type': donorType.dbValue,
    };
  }

  Donor copyWith({
    String? id,
    String? name,
    String? mobile,
    String? email,
    String? address,
    DonorType? donorType,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? deletedAt,
    double? totalDonated,
    int? donationCount,
  }) {
    return Donor(
      id: id ?? this.id,
      name: name ?? this.name,
      mobile: mobile ?? this.mobile,
      email: email ?? this.email,
      address: address ?? this.address,
      donorType: donorType ?? this.donorType,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      totalDonated: totalDonated ?? this.totalDonated,
      donationCount: donationCount ?? this.donationCount,
    );
  }

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2 && parts.first.isNotEmpty && parts.last.isNotEmpty) {
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    }
    return name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : '?';
  }
}
