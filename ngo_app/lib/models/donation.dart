import 'enums.dart';

/// Donation model — maps to the `donation` table in Supabase (PRD v2.0).
class Donation {
  final String id;
  final String donorId;
  final String? projectId;
  final String? eventId;
  final DonationType donationType;
  final double? amount;
  final String? itemDescription;
  final DateTime donationDate;
  final bool showDonorPublicly;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  // Joined fields (populated when fetching with relations)
  final String? donorName;
  final String? projectName;
  final String? eventTitle;

  const Donation({
    required this.id,
    required this.donorId,
    this.projectId,
    this.eventId,
    this.donationType = DonationType.cash,
    this.amount,
    this.itemDescription,
    required this.donationDate,
    this.showDonorPublicly = false,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.donorName,
    this.projectName,
    this.eventTitle,
  });

  factory Donation.fromJson(Map<String, dynamic> json) {
    final donorObj = json['donor'] ?? json['donors'];
    final projectObj = json['project'] ?? json['projects'];
    final eventObj = json['event'] ?? json['events'];

    return Donation(
      id: json['id'] as String,
      donorId: json['donor_id'] as String,
      projectId: json['project_id'] as String?,
      eventId: json['event_id'] as String?,
      donationType: DonationType.fromString(
        (json['type'] ?? json['donation_type']) as String? ?? 'cash',
      ),
      amount: (json['amount'] as num?)?.toDouble(),
      itemDescription: (json['description'] ?? json['item_description']) as String?,
      donationDate: DateTime.parse(json['donation_date'] as String),
      showDonorPublicly: json['show_donor_publicly'] as bool? ?? false,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      deletedAt: json['deleted_at'] != null
          ? DateTime.parse(json['deleted_at'] as String)
          : null,
      donorName: donorObj is Map ? donorObj['name'] as String? : null,
      projectName: projectObj is Map ? projectObj['name'] as String? : null,
      eventTitle: eventObj is Map
          ? (eventObj['name'] ??
                  eventObj['title'] ??
                  eventObj['location'] ??
                  eventObj['event_date'])
              as String?
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'donor_id': donorId,
      'project_id': projectId,
      'event_id': eventId,
      'type': donationType.name,
      'amount': amount,
      'description': itemDescription,
      'donation_date': donationDate.toIso8601String().split('T').first,
      'show_donor_publicly': showDonorPublicly,
    };
  }

  Donation copyWith({
    String? id,
    String? donorId,
    String? projectId,
    String? eventId,
    DonationType? donationType,
    double? amount,
    String? itemDescription,
    DateTime? donationDate,
    bool? showDonorPublicly,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? deletedAt,
    String? donorName,
    String? projectName,
    String? eventTitle,
  }) {
    return Donation(
      id: id ?? this.id,
      donorId: donorId ?? this.donorId,
      projectId: projectId ?? this.projectId,
      eventId: eventId ?? this.eventId,
      donationType: donationType ?? this.donationType,
      amount: amount ?? this.amount,
      itemDescription: itemDescription ?? this.itemDescription,
      donationDate: donationDate ?? this.donationDate,
      showDonorPublicly: showDonorPublicly ?? this.showDonorPublicly,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      donorName: donorName ?? this.donorName,
      projectName: projectName ?? this.projectName,
      eventTitle: eventTitle ?? this.eventTitle,
    );
  }

  /// Display string for the donation value.
  String get displayValue {
    if (donationType == DonationType.cash && amount != null) {
      return '₹${amount!.toStringAsFixed(amount! == amount!.roundToDouble() ? 0 : 2)}';
    }
    return itemDescription ?? 'N/A';
  }
}
