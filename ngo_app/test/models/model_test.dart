import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:ngo_app/models/donation.dart';
import 'package:ngo_app/models/donor.dart';
import 'package:ngo_app/models/enums.dart';
import 'package:ngo_app/models/event.dart';
import 'package:ngo_app/models/event_volunteer.dart';
import 'package:ngo_app/models/member.dart';
import 'package:ngo_app/models/news_item.dart';
import 'package:ngo_app/models/project.dart';
import 'package:ngo_app/services/dashboard_service.dart';
import 'package:ngo_app/services/news_service.dart';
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
      expect(NewsType.fromString('clipping'), NewsType.clipping);
      expect(NewsType.fromString('video'), NewsType.video);
      expect(NewsType.fromString('unknown'), NewsType.article);
      expect(NewsType.clipping.displayName, 'Clipping');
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

    test('Project maps PRD v2.0 columns and extracts recurrenceDayOfWeek', () {
      final project = Project.fromJson({
        'id': 'p1',
        'name': 'Wednesday Food Drive',
        'type': 'recurring',
        'status': 'active',
        'recurrence_rule': 'Every Wednesday at 11:00 AM',
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      });

      expect(project.isRecurring, isTrue);
      expect(project.recurrenceDayOfWeek, 3);
      expect(project.recurrenceSummary, 'Every Wednesday at 11:00 AM');
      final json = project.toJson();
      expect(json['type'], 'recurring');
      expect(json['recurrence_rule'], 'Every Wednesday at 11:00 AM');
    });

    test('Event parses admin JSON and get_viewer_events() projection', () {
      final adminEvent = Event.fromJson({
        'id': 'e1',
        'project_id': 'p1',
        'event_date': '2026-12-31',
        'location': 'Main Chowk',
        'beneficiary_count': 120,
        'notes': 'Admin-only note',
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
        'project': {'name': 'Wednesday Food Drive'},
      });

      expect(adminEvent.projectName, 'Wednesday Food Drive');
      expect(adminEvent.location, 'Main Chowk');
      expect(adminEvent.beneficiaryCount, 120);
      expect(adminEvent.notes, 'Admin-only note');

      final viewerEvent = Event.fromViewerJson({
        'id': 'e1',
        'project_id': 'p1',
        'project_name': 'Wednesday Food Drive',
        'event_date': '2026-12-31',
        'location': 'Main Chowk',
        'beneficiary_count': 120,
      });

      expect(viewerEvent.projectName, 'Wednesday Food Drive');
      expect(viewerEvent.notes, isNull);
      expect(viewerEvent.beneficiaryCount, 120);

      final namedEvent = Event.fromViewerJson({
        'id': 'e2',
        'project_id': 'p2',
        'project_name': 'Annual Function',
        'name': '4th Annual',
        'event_date': '2026-12-30',
        'beneficiary_count': 0,
      });
      expect(namedEvent.name, '4th Annual');
      expect(namedEvent.displayTitle, '4th Annual');
      expect(namedEvent.toJson()['name'], '4th Annual');

      final completedProjectEvent = Event.fromViewerJson({
        'id': 'e3',
        'project_id': 'p3',
        'project_name': 'Sweater Distribution (MalMas)',
        'project_status': 'completed',
        'event_date': '2099-12-30',
        'beneficiary_count': 50,
      });
      expect(completedProjectEvent.projectStatus, ProjectStatus.completed);
      expect(completedProjectEvent.effectiveStatus, EventStatus.completed);
      expect(completedProjectEvent.isUpcoming, isFalse);
      expect(ProjectType.fromString('upcoming'), ProjectType.upcoming);
      expect(ProjectType.upcoming.displayName, 'Upcoming');
    });

    test('Event supports one-day and multi-day date ranges', () {
      final fmt = DateFormat('MMM d, yyyy');
      final oneDay = Event.fromJson({
        'id': 'e10',
        'project_id': 'p1',
        'event_date': '2026-12-30',
        'created_at': '2026-12-30T00:00:00Z',
        'updated_at': '2026-12-30T00:00:00Z',
      });
      expect(oneDay.isOneDay, isTrue);
      expect(oneDay.endDate, isNull);
      expect(oneDay.effectiveEndDate, DateTime(2026, 12, 30));
      expect(oneDay.formatDateRange(fmt), 'Dec 30, 2026');
      expect(oneDay.toJson()['end_date'], isNull);

      final multiDay = Event.fromViewerJson({
        'id': 'e11',
        'project_id': 'p1',
        'project_name': 'Winter Camp',
        'event_date': '2026-01-01',
        'end_date': '2099-01-05',
      });
      expect(multiDay.isOneDay, isFalse);
      expect(multiDay.effectiveEndDate, DateTime(2099, 1, 5));
      expect(multiDay.formatDateRange(fmt), 'Jan 1, 2026 – Jan 5, 2099');
      expect(multiDay.displayTitle, 'Winter Camp — Jan 1, 2026 – Jan 5, 2099');
      expect(multiDay.isPast, isFalse);
      expect(multiDay.isUpcoming, isTrue);
      expect(multiDay.toJson()['end_date'], '2099-01-05');
    });

    test('EventVolunteer, EventExpense, and EventSheet map PRD v2.0 columns', () {
      final volunteer = EventVolunteer.fromJson({
        'id': 'v1',
        'event_id': 'e1',
        'member_id': 'm1',
        'hours': 3.5,
        'role': 'Coordinator',
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
        'member': {'name': 'Asha Devi'},
      });
      expect(volunteer.displayName, 'Asha Devi');
      expect(volunteer.displayHours, '3.5h');

      final expense = EventExpense.fromJson({
        'id': 'ex1',
        'event_id': 'e1',
        'description': 'Food packets',
        'amount': 2500,
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      });
      expect(expense.displayAmount, '₹2500');

      final sheet = EventSheet.fromJson({
        'id': 's1',
        'event_id': 'e1',
        'sheet_url': 'https://docs.google.com/spreadsheets/d/abc',
        'title': 'Dec 30 Donors',
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      });
      expect(sheet.displayTitle, 'Dec 30 Donors');
    });
  });

  group('NewsItem & DashboardStats Tests (F05 & F06)', () {
    final now = DateTime.now();

    test('NewsItem maps PRD v2.0 public.news_item columns and video URLs', () {
      final ytItem = NewsItem.fromJson({
        'id': 'n1',
        'title': 'Food Drive Coverage',
        'source': 'YouTube',
        'published_date': '2026-12-20',
        'type': 'video',
        'link': 'https://youtu.be/dQw4w9WgXcQ',
        'file_path': null,
        'project_id': 'p1',
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
        'project': {'name': 'Wednesday Food Drive'},
      });

      expect(ytItem.source, 'YouTube');
      expect(ytItem.type, NewsType.video);
      expect(ytItem.projectName, 'Wednesday Food Drive');
      expect(ytItem.isYoutubeUrl, isTrue);
      expect(ytItem.youtubeVideoId, 'dQw4w9WgXcQ');
      expect(
        ytItem.youtubeThumbnailUrl,
        'https://img.youtube.com/vi/dQw4w9WgXcQ/hqdefault.jpg',
      );
      expect(ytItem.toJson()['type'], 'video');
      expect(ytItem.toJson()['source'], 'YouTube');

      final vimeoItem = NewsItem(
        id: 'n2',
        title: 'Annual Meet Video',
        source: 'Vimeo',
        publishedDate: DateTime(2026, 11, 10),
        type: NewsType.video,
        link: 'https://vimeo.com/123456789',
        createdAt: now,
        updatedAt: now,
      );
      expect(vimeoItem.isVimeoUrl, isTrue);
      expect(vimeoItem.vimeoVideoId, '123456789');

      expect(NewsItem.isValidVideoUrl('https://youtube.com/watch?v=abc123'), isTrue);
      expect(NewsItem.isValidVideoUrl('https://vimeo.com/987654'), isTrue);
      expect(NewsItem.isValidVideoUrl('https://example.com/not-video'), isFalse);
    });

    test('NewsListParams equality includes searchQuery, typeFilter, yearFilter', () {
      const a = NewsListParams(
        searchQuery: 'food',
        typeFilter: NewsType.clipping,
        yearFilter: 2026,
      );
      const b = NewsListParams(
        searchQuery: 'food',
        typeFilter: NewsType.clipping,
        yearFilter: 2026,
      );
      const c = NewsListParams(
        searchQuery: 'food',
        typeFilter: NewsType.clipping,
        yearFilter: 2025,
      );
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a, isNot(equals(c)));
    });

    test('DashboardStats parses admin and viewer get_dashboard_stats payloads', () {
      final adminStats = DashboardStats.fromJson({
        'active_member_count': 42,
        'upcoming_event_count': 5,
        'donor_count': 18,
        'this_month_donation_total': 12500.5,
        'upcoming_birthday_count': 3,
        'upcoming_anniversary_count': 2,
      });
      expect(adminStats.activeMemberCount, 42);
      expect(adminStats.upcomingEventCount, 5);
      expect(adminStats.donorCount, 18);
      expect(adminStats.thisMonthDonationTotal, 12500.5);
      expect(adminStats.totalCelebrationsCount, 5);

      final viewerStats = DashboardStats.fromJson({
        'active_member_count': 42,
        'upcoming_event_count': 5,
        'donor_count': null,
        'this_month_donation_total': null,
        'upcoming_birthday_count': null,
        'upcoming_anniversary_count': null,
      });
      expect(viewerStats.activeMemberCount, 42);
      expect(viewerStats.upcomingEventCount, 5);
      expect(viewerStats.donorCount, isNull);
      expect(viewerStats.thisMonthDonationTotal, isNull);
      expect(viewerStats.totalCelebrationsCount, 0);
    });

    test('Donation.showDonorPublicly defaults to false and serializes cleanly', () {
      final now = DateTime.now();
      final d1 = Donation.fromJson({
        'id': 'don-1',
        'donor_id': 'donor-1',
        'type': 'cash',
        'amount': 5000,
        'donation_date': '2026-12-30',
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      });
      expect(d1.showDonorPublicly, isFalse);
      expect(d1.toJson()['show_donor_publicly'], isFalse);

      final d2 = d1.copyWith(showDonorPublicly: true);
      expect(d2.showDonorPublicly, isTrue);
      expect(d2.toJson()['show_donor_publicly'], isTrue);
    });

    test('Event extracts approved publicDonorNames for admin and viewer', () {
      final viewerEvent = Event.fromViewerJson({
        'id': 'ev-1',
        'project_id': 'proj-1',
        'project_name': 'Food Drive',
        'event_date': '2026-12-30',
        'location': 'Community Hall',
        'beneficiary_count': 50,
        'public_donor_names': ['Aarav', 'Meera'],
      });
      expect(viewerEvent.publicDonorNames, ['Aarav', 'Meera']);

      final adminEvent = Event.fromJson({
        'id': 'ev-1',
        'project_id': 'proj-1',
        'event_date': '2026-12-30',
        'beneficiary_count': 50,
        'project': {'name': 'Food Drive'},
        'donation': [
          {
            'show_donor_publicly': true,
            'deleted_at': null,
            'donor': {'name': 'Zoya', 'deleted_at': null},
          },
          {
            'show_donor_publicly': false,
            'deleted_at': null,
            'donor': {'name': 'Private Donor', 'deleted_at': null},
          },
          {
            'show_donor_publicly': true,
            'deleted_at': '2026-12-30T10:00:00Z',
            'donor': {'name': 'Deleted Donation', 'deleted_at': null},
          },
          {
            'show_donor_publicly': true,
            'deleted_at': null,
            'donor': {'name': 'Aarav', 'deleted_at': null},
          },
          {
            'show_donor_publicly': true,
            'deleted_at': null,
            'donor': {'name': 'Aarav', 'deleted_at': null},
          },
        ],
      });
      expect(adminEvent.publicDonorNames, ['Aarav', 'Zoya']);
    });
  });
}
