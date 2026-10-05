import 'package:flutter_test/flutter_test.dart';
import 'package:ngo_app/models/enums.dart';
import 'package:ngo_app/models/member.dart';

void main() {
  group('Enums Tests', () {
    test('MemberRole fromString and displayName', () {
      expect(MemberRole.fromString('admin'), MemberRole.admin);
      expect(MemberRole.fromString('volunteer'), MemberRole.volunteer);
      expect(MemberRole.fromString('member'), MemberRole.member);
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
      'photo_url': 'https://example.com/avatar.jpg',
      'photo_storage_path': 'avatars/mem-123.jpg',
      'mobile': '+919876543210',
      'email': 'rahul@example.com',
      'address': '123 Main St, New Delhi',
      'date_of_birth': '1990-05-15',
      'wedding_anniversary': '2018-12-10',
      'role': 'volunteer',
      'join_date': '2022-01-01',
      'notes': 'Active volunteer',
      'tags': ['medical', 'blood-donation'],
      'is_active': true,
      'auth_user_id': 'auth-user-999',
      'created_at': now.toIso8601String(),
      'updated_at': now.toIso8601String(),
    };

    test('Member.fromJson parses correctly', () {
      final member = Member.fromJson(sampleJson);

      expect(member.id, 'mem-123');
      expect(member.name, 'Rahul Sharma');
      expect(member.mobile, '+919876543210');
      expect(member.role, MemberRole.volunteer);
      expect(member.tags, ['medical', 'blood-donation']);
      expect(member.isActive, true);
    });

    test('Member initials computation', () {
      final member1 = Member.fromJson(sampleJson);
      expect(member1.initials, 'RS');

      final memberSingle = member1.copyWith(name: 'Rahul');
      expect(memberSingle.initials, 'R');

      final memberEmpty = member1.copyWith(name: '');
      expect(memberEmpty.initials, '?');
    });

    test('Member.toJson serializes correctly', () {
      final member = Member.fromJson(sampleJson);
      final json = member.toJson();

      expect(json['name'], 'Rahul Sharma');
      expect(json['role'], 'volunteer');
      expect(json['mobile'], '+919876543210');
      expect(json['tags'], ['medical', 'blood-donation']);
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
}
