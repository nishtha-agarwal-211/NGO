import 'package:flutter_test/flutter_test.dart';
import 'package:ngo_app/models/donation.dart';
import 'package:ngo_app/models/donor.dart';
import 'package:ngo_app/models/enums.dart';
import 'package:ngo_app/models/member.dart';
import 'package:ngo_app/utils/export_utils.dart';

void main() {
  group('Enums Tests', () {
    test('MemberRole fromString (case-insensitive) and displayName', () {
      expect(MemberRole.fromString('admin'), MemberRole.admin);
      expect(MemberRole.fromString('Admin'), MemberRole.admin);
      expect(MemberRole.fromString('Volunteer'), MemberRole.volunteer);
      expect(MemberRole.fromString('Member'), MemberRole.member);
      expect(MemberRole.fromString('unknown'), MemberRole.member);

      expect(MemberRole.admin.displayName, 'Admin');
      expect(MemberRole.volunteer.displayName, 'Volunteer');
      expect(MemberRole.member.displayName, 'Member');
    });

    test('DonorType fromString and displayName', () {
      expect(DonorType.fromString('one_time'), DonorType.oneTime);
      expect(DonorType.fromString('recurring'), DonorType.recurring);
      expect(DonorType.fromString('invalid'), DonorType.oneTime);

      expect(DonorType.oneTime.displayName, 'One-time');
      expect(DonorType.recurring.displayName, 'Recurring');
    });

    test('DonationType fromString and displayName', () {
      expect(DonationType.fromString('cash'), DonationType.cash);
      expect(DonationType.fromString('kind'), DonationType.kind);
      expect(DonationType.fromString('service'), DonationType.service);
      expect(DonationType.fromString('invalid'), DonationType.cash);

      expect(DonationType.cash.displayName, 'Cash');
      expect(DonationType.kind.displayName, 'In-Kind');
      expect(DonationType.service.displayName, 'Service');
    });

    test('ProjectStatus and ProjectType fromString and displayName', () {
      expect(ProjectStatus.fromString('active'), ProjectStatus.active);
      expect(ProjectStatus.fromString('completed'), ProjectStatus.completed);
      expect(ProjectStatus.fromString('paused'), ProjectStatus.paused);
      expect(ProjectStatus.fromString('other'), ProjectStatus.active);

      expect(ProjectType.fromString('recurring'), ProjectType.recurring);
      expect(ProjectType.fromString('ongoing'), ProjectType.ongoing);
      expect(ProjectType.fromString('other'), ProjectType.ongoing);
    });

    test('EventStatus and NewsType fromString and displayName', () {
      expect(EventStatus.fromString('upcoming'), EventStatus.upcoming);
      expect(EventStatus.fromString('completed'), EventStatus.completed);
      expect(EventStatus.fromString('cancelled'), EventStatus.cancelled);
      expect(EventStatus.fromString('unknown'), EventStatus.upcoming);

      expect(NewsType.fromString('article'), NewsType.article);
      expect(NewsType.fromString('video'), NewsType.video);
      expect(NewsType.fromString('unknown'), NewsType.article);
    });
  });

  group('Member Model Tests', () {
    final now = DateTime.now();
    final sampleJson = {
      'id': 'mem-123',
      'name': 'Rahul Sharma',
      'photo': 'https://example.com/avatar.jpg',
      'mobile': '+919876543210',
      'email': 'rahul@example.com',
      'date_of_birth': '1990-05-15',
      'wedding_anniversary': '2018-12-10',
      'role': 'Volunteer',
      'join_date': '2022-01-01',
      'notes': 'Active volunteer',
      'is_active': true,
      'created_at': now.toIso8601String(),
      'updated_at': now.toIso8601String(),
    };

    test('Member.fromJson parses full admin row and viewer projection', () {
      final member = Member.fromJson(sampleJson);
      expect(member.id, 'mem-123');
      expect(member.name, 'Rahul Sharma');
      expect(member.photo, 'https://example.com/avatar.jpg');
      expect(member.mobile, '+919876543210');
      expect(member.role, MemberRole.volunteer);
      expect(member.isActive, true);

      // Viewer projection from get_viewer_members()
      final viewerMember = Member.fromJson({
        'id': 'mem-456',
        'name': 'Anita Verma',
        'photo': null,
        'role': 'Member',
      });
      expect(viewerMember.id, 'mem-456');
      expect(viewerMember.name, 'Anita Verma');
      expect(viewerMember.mobile, '');
      expect(viewerMember.role, MemberRole.member);
    });

    test('Member initials computation', () {
      final member1 = Member.fromJson(sampleJson);
      expect(member1.initials, 'RS');

      final memberSingle = member1.copyWith(name: 'Rahul');
      expect(memberSingle.initials, 'R');

      final memberEmpty = member1.copyWith(name: '');
      expect(memberEmpty.initials, '?');
    });

    test('Member.toJson serializes PRD v2.0 columns', () {
      final member = Member.fromJson(sampleJson);
      final json = member.toJson();

      expect(json['name'], 'Rahul Sharma');
      expect(json['role'], 'Volunteer');
      expect(json['mobile'], '+919876543210');
      expect(json['photo'], 'https://example.com/avatar.jpg');
      expect(json.containsKey('tags'), isFalse);
      expect(json.containsKey('address'), isFalse);
    });

    test('Member 7-day IST celebration checks', () {
      final member = Member.fromJson(sampleJson);
      // May 15 birthday checked from May 10 -> 5 days away (within 7)
      expect(
        member.isBirthdayWithin(7, todayOverride: DateTime(2026, 5, 10)),
        isTrue,
      );
      // May 15 birthday checked from May 1 -> 14 days away (outside 7)
      expect(
        member.isBirthdayWithin(7, todayOverride: DateTime(2026, 5, 1)),
        isFalse,
      );
      // Dec 10 anniversary checked from Dec 10 -> 0 days away (within 7)
      expect(
        member.isAnniversaryWithin(7, todayOverride: DateTime(2026, 12, 10)),
        isTrue,
      );
    });

    test('Member.copyWith creates updated copy', () {
      final member = Member.fromJson(sampleJson);
      final updated = member.copyWith(
        name: 'Rahul V. Sharma',
        role: MemberRole.admin,
      );

      expect(updated.name, 'Rahul V. Sharma');
      expect(updated.role, MemberRole.admin);
      expect(updated.id, member.id);
    });
  });

  group('Donor & Donation Model Tests', () {
    final now = DateTime.now();

    test('Donor.fromJson and toJson match PRD v2.0 schema', () {
      final donor = Donor.fromJson({
        'id': 'don-1',
        'name': 'Suresh Gupta',
        'mobile': '9876543210',
        'email': 'suresh@example.com',
        'address': 'Jaipur',
        'donor_type': 'recurring',
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      });

      expect(donor.initials, 'SG');
      expect(donor.donorType, DonorType.recurring);

      final json = donor.toJson();
      expect(json['donor_type'], 'recurring');
      expect(json.containsKey('notes'), isFalse);
    });

    test('Donation.fromJson and toJson map type and description', () {
      final donation = Donation.fromJson({
        'id': 'dtn-1',
        'donor_id': 'don-1',
        'project_id': 'prj-1',
        'event_id': 'evt-1',
        'type': 'kind',
        'amount': null,
        'description': '50 kg Rice',
        'donation_date': '2026-12-30',
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
        'project': {'name': 'Wednesday Food Drive'},
      });

      expect(donation.donationType, DonationType.kind);
      expect(donation.itemDescription, '50 kg Rice');
      expect(donation.projectName, 'Wednesday Food Drive');
      expect(donation.displayValue, '50 kg Rice');

      final json = donation.toJson();
      expect(json['type'], 'kind');
      expect(json['description'], '50 kg Rice');
    });

    test('ExportUtils escapes CSV formula prefixes and formats rows', () {
      expect(ExportUtils.csvEscape('=SUM(A1:A2)'), '"\'=SUM(A1:A2)"');
      expect(ExportUtils.csvEscape('Plain "Text"'), '"Plain ""Text"""');

      final member = Member(
        id: 'm1',
        name: 'Asha Devi',
        mobile: '9876543210',
        joinDate: DateTime(2025, 1, 15),
        createdAt: now,
        updatedAt: now,
      );
      final csv = ExportUtils.buildMembersCsv([member]);
      expect(csv, contains('ID,Name,Mobile,Email,Role,Active,Join Date,DOB,Anniversary,Notes'));
      expect(csv, contains('"Asha Devi"'));
    });
  });
}
