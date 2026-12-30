import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/member.dart';
import '../models/donor.dart';

/// CSV Export and Share utilities for Member and Donor records.
class ExportUtils {
  ExportUtils._();

  static final DateFormat _dateFormat = DateFormat('yyyy-MM-dd');

  /// Escape string fields for CSV safety, including formula-injection prevention.
  static String csvEscape(String? field) {
    if (field == null) return '""';
    var safe = field;
    if (safe.isNotEmpty &&
        const {'=', '+', '-', '@', '\t', '\r'}.contains(safe[0])) {
      safe = "'$safe";
    }
    final escaped = safe.replaceAll('"', '""');
    return '"$escaped"';
  }

  /// Build CSV string for [members].
  static String buildMembersCsv(List<Member> members) {
    final buffer = StringBuffer();
    buffer.writeln('ID,Name,Mobile,Email,Role,Active,Join Date,DOB,Anniversary,Notes');

    for (final member in members) {
      final dobStr = member.dateOfBirth != null
          ? _dateFormat.format(member.dateOfBirth!)
          : '';
      final annivStr = member.weddingAnniversary != null
          ? _dateFormat.format(member.weddingAnniversary!)
          : '';
      final joinStr = _dateFormat.format(member.joinDate);

      buffer.writeln([
        csvEscape(member.id),
        csvEscape(member.name),
        csvEscape(member.mobile),
        csvEscape(member.email),
        csvEscape(member.role.displayName),
        csvEscape(member.isActive ? 'Yes' : 'No'),
        csvEscape(joinStr),
        csvEscape(dobStr),
        csvEscape(annivStr),
        csvEscape(member.notes),
      ].join(','));
    }
    return buffer.toString();
  }

  /// Build CSV string for [donors].
  static String buildDonorsCsv(List<Donor> donors) {
    final buffer = StringBuffer();
    buffer.writeln(
        'ID,Name,Mobile,Email,Donor Type,Total Donations,Total Amount,Created Date,Address');

    for (final donor in donors) {
      final createdStr = _dateFormat.format(donor.createdAt);

      buffer.writeln([
        csvEscape(donor.id),
        csvEscape(donor.name),
        csvEscape(donor.mobile),
        csvEscape(donor.email),
        csvEscape(donor.donorType.displayName),
        donor.donationCount ?? 0,
        donor.totalDonated ?? 0.0,
        csvEscape(createdStr),
        csvEscape(donor.address),
      ].join(','));
    }
    return buffer.toString();
  }

  /// Export list of members to CSV and share file.
  /// Returns `false` on web where local file sharing is unavailable.
  static Future<bool> exportMembersToCsv(List<Member> members) async {
    if (kIsWeb) return false; // dart:io is unavailable on web
    final csv = buildMembersCsv(members);

    final tempDir = await getTemporaryDirectory();
    final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final filePath = '${tempDir.path}/members_export_$timestamp.csv';
    final file = File(filePath);
    await file.writeAsString(csv);

    await Share.shareXFiles(
      [XFile(filePath)],
      subject: 'Members Export - Shree Shyam Seva Samiti',
      text: 'Exported ${members.length} member records.',
    );
    return true;
  }

  /// Export list of donors to CSV and share file.
  /// Returns `false` on web where local file sharing is unavailable.
  static Future<bool> exportDonorsToCsv(List<Donor> donors) async {
    if (kIsWeb) return false; // dart:io is unavailable on web
    final csv = buildDonorsCsv(donors);

    final tempDir = await getTemporaryDirectory();
    final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final filePath = '${tempDir.path}/donors_export_$timestamp.csv';
    final file = File(filePath);
    await file.writeAsString(csv);

    await Share.shareXFiles(
      [XFile(filePath)],
      subject: 'Donors Export - Shree Shyam Seva Samiti',
      text: 'Exported ${donors.length} donor records.',
    );
    return true;
  }
}
