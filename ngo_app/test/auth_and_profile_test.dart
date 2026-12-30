import 'package:flutter_test/flutter_test.dart';
import 'package:ngo_app/config/router.dart';
import 'package:ngo_app/config/supabase_config.dart';
import 'package:ngo_app/models/enums.dart';
import 'package:ngo_app/models/profile.dart';

void main() {
  group('AppRole', () {
    test('defaults to viewer for unknown or null values', () {
      expect(AppRole.fromString('admin'), AppRole.admin);
      expect(AppRole.fromString('viewer'), AppRole.viewer);
      expect(AppRole.fromString(null), AppRole.viewer);
      expect(AppRole.fromString('unknown'), AppRole.viewer);
      expect(AppRole.admin.displayName, 'Admin');
      expect(AppRole.viewer.displayName, 'Viewer');
    });
  });

  group('F07 Profile & LinkedMember payloads', () {
    test('UserProfile.fromJson parses and toSelfUpdateJson omits restricted fields', () {
      final now = DateTime.utc(2026, 12, 30, 10, 0);
      final profile = UserProfile.fromJson({
        'id': 'user-1',
        'name': 'Asha Verma',
        'photo': 'https://example.com/p.jpg',
        'mobile': '9876543210',
        'role': 'viewer',
        'member_id': 'mem-1',
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
        'created_by': 'user-1',
      });

      expect(profile.role, AppRole.viewer);
      expect(profile.memberId, 'mem-1');

      final payload = UserProfile.toSelfUpdateJson(
        name: '  Asha V.  ',
        mobile: '',
        photo: 'https://example.com/p2.jpg',
      );
      expect(payload, {
        'name': 'Asha V.',
        'mobile': null,
        'photo': 'https://example.com/p2.jpg',
      });
      expect(payload.containsKey('role'), isFalse);
      expect(payload.containsKey('member_id'), isFalse);
    });

    test('LinkedMember.toSelfUpdateJson includes only F07 personal fields', () {
      final payload = LinkedMember.toSelfUpdateJson(
        name: 'Rohan Gupta',
        mobile: '9988776655',
        email: 'rohan@example.com',
        photo: null,
        dateOfBirth: DateTime(1992, 4, 15),
        weddingAnniversary: DateTime(2020, 11, 22),
      );

      expect(payload, {
        'name': 'Rohan Gupta',
        'mobile': '9988776655',
        'email': 'rohan@example.com',
        'photo': null,
        'date_of_birth': '1992-04-15',
        'wedding_anniversary': '2020-11-22',
      });
      expect(payload.containsKey('role'), isFalse);
      expect(payload.containsKey('is_active'), isFalse);
      expect(payload.containsKey('notes'), isFalse);
      expect(payload.containsKey('join_date'), isFalse);
    });

    test('UserProfile and LinkedMember resolve R2 photo paths only via resolvedPhotoUrl', () {
      final now = DateTime.utc(2026, 12, 30, 10, 0);
      final profileWithR2 = UserProfile(
        id: 'user-1',
        photo: 'profiles/user-1/profile.jpg',
        createdAt: now,
        updatedAt: now,
      );
      expect(profileWithR2.photoUrl, isNull);
      expect(
        profileWithR2
            .copyWith(resolvedPhotoUrl: 'https://r2.example.com/signed-p')
            .photoUrl,
        'https://r2.example.com/signed-p',
      );

      final memberWithR2 = LinkedMember(
        id: 'mem-1',
        name: 'Asha',
        mobile: '9876543210',
        photo: 'members/mem-1/profile.jpg',
        joinDate: now,
        createdAt: now,
        updatedAt: now,
      );
      expect(memberWithR2.photoUrl, isNull);
      expect(
        memberWithR2
            .copyWith(resolvedPhotoUrl: 'https://r2.example.com/signed-m')
            .photoUrl,
        'https://r2.example.com/signed-m',
      );

      expect(
        SupabaseConfig.userProfilePhotoPath('user-1'),
        'profiles/user-1/profile.jpg',
      );
      expect(
        SupabaseConfig.memberPhotoPath('mem-1'),
        'members/mem-1/profile.jpg',
      );
    });
  });

  group('GoRouter mandatory auth & role guards', () {
    test('unauthenticated users are redirected to /login for all app routes including /news', () async {
      Future<bool> neverAdmin() async => false;

      for (final loc in [
        AppRoutes.dashboard,
        AppRoutes.news,
        '/news/item-1',
        AppRoutes.members,
        AppRoutes.donors,
        AppRoutes.projects,
        AppRoutes.profile,
      ]) {
        final redirect = await evaluateAuthRedirect(
          isLoggedIn: false,
          matchedLocation: loc,
          checkIsAdmin: neverAdmin,
        );
        expect(redirect, AppRoutes.login, reason: 'Expected redirect for $loc');
      }

      expect(
        await evaluateAuthRedirect(
          isLoggedIn: false,
          matchedLocation: AppRoutes.login,
          checkIsAdmin: neverAdmin,
        ),
        isNull,
      );
      expect(
        await evaluateAuthRedirect(
          isLoggedIn: false,
          matchedLocation: AppRoutes.signup,
          checkIsAdmin: neverAdmin,
        ),
        isNull,
      );
    });

    test('authenticated viewers are blocked from admin routes and allowed on viewer routes', () async {
      Future<bool> viewerCheck() async => false;

      expect(
        await evaluateAuthRedirect(
          isLoggedIn: true,
          matchedLocation: AppRoutes.login,
          checkIsAdmin: viewerCheck,
        ),
        AppRoutes.dashboard,
      );

      for (final viewerLoc in [
        AppRoutes.dashboard,
        AppRoutes.members,
        AppRoutes.projects,
        AppRoutes.news,
        AppRoutes.profile,
      ]) {
        expect(
          await evaluateAuthRedirect(
            isLoggedIn: true,
            matchedLocation: viewerLoc,
            checkIsAdmin: viewerCheck,
          ),
          isNull,
          reason: 'Viewer should be allowed on $viewerLoc',
        );
      }

      for (final adminLoc in [
        AppRoutes.donors,
        AppRoutes.donorAdd,
        AppRoutes.memberAdd,
        '/members/123/edit',
        AppRoutes.projectAdd,
        AppRoutes.eventAdd,
        AppRoutes.newsAdd,
        '/news/123/edit',
      ]) {
        expect(
          await evaluateAuthRedirect(
            isLoggedIn: true,
            matchedLocation: adminLoc,
            checkIsAdmin: viewerCheck,
          ),
          AppRoutes.dashboard,
          reason: 'Viewer should be redirected from $adminLoc',
        );
      }
    });

    test('authenticated admin is allowed on admin routes', () async {
      Future<bool> adminCheck() async => true;

      for (final adminLoc in [
        AppRoutes.donors,
        AppRoutes.memberAdd,
        '/members/123/edit',
        AppRoutes.newsAdd,
      ]) {
        expect(
          await evaluateAuthRedirect(
            isLoggedIn: true,
            matchedLocation: adminLoc,
            checkIsAdmin: adminCheck,
          ),
          isNull,
        );
      }
    });
  });
}
