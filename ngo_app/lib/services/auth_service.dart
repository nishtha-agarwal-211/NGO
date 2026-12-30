import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/constants.dart';
import '../config/supabase_config.dart';
import '../models/enums.dart';
import '../models/profile.dart';
import '../utils/r2_storage_helper.dart';

/// Authentication, role, and F07 profile service wrapping Supabase Auth & PostgreSQL.
class AuthService {
  final SupabaseClient _client;
  final http.Client _httpClient;

  AuthService(this._client, {http.Client? httpClient})
      : _httpClient = httpClient ?? http.Client();

  /// Current authenticated user, if any.
  User? get currentUser => _client.auth.currentUser;

  /// Whether the user is currently authenticated.
  bool get isAuthenticated => currentUser != null;

  /// Stream of auth state changes.
  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  /// Sign in with email and password.
  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    return await _client.auth.signInWithPassword(
      email: email,
      password: password,
    );
  }

  /// Sign up a new user with email and password.
  /// PostgreSQL `handle_new_user()` trigger creates `public.profile` with `role = 'viewer'`.
  Future<AuthResponse> signUp({
    required String email,
    required String password,
    String? fullName,
    String? mobile,
  }) async {
    final data = <String, dynamic>{};
    if (fullName != null && fullName.trim().isNotEmpty) {
      data['full_name'] = fullName.trim();
    }
    if (mobile != null && mobile.trim().isNotEmpty) {
      data['mobile'] = mobile.trim();
    }

    final response = await _client.auth.signUp(
      email: email,
      password: password,
      data: data.isNotEmpty ? data : null,
    );

    // If sign-up immediately established a session and mobile was provided,
    // persist mobile on the newly created profile row.
    if (response.session != null &&
        response.user != null &&
        mobile != null &&
        mobile.trim().isNotEmpty) {
      try {
        await _client
            .from(AppConstants.profileTable)
            .update({'mobile': mobile.trim()})
            .eq('id', response.user!.id);
      } catch (e) {
        debugPrint('[AuthService] Could not save initial mobile on sign-up: $e');
      }
    }

    return response;
  }

  /// Sign in with Google OAuth.
  Future<bool> signInWithGoogle() async {
    String? redirectTo;
    if (kIsWeb) {
      final uri = Uri.base;
      if (uri.scheme == 'http' || uri.scheme == 'https') {
        redirectTo = uri.origin;
      }
    } else {
      redirectTo = 'io.supabase.ngoapp://login-callback';
    }

    return await _client.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: redirectTo,
    );
  }

  /// Sign out.
  Future<void> signOut() async {
    await _client.auth.signOut();
  }

  /// Get the current user's role from `public.profile`.
  /// Defaults to [AppRole.viewer] when unauthenticated or missing.
  Future<AppRole> getCurrentUserRole() async {
    final user = currentUser;
    if (user == null) return AppRole.viewer;

    try {
      final response = await _client
          .from(AppConstants.profileTable)
          .select('role')
          .eq('id', user.id)
          .isFilter('deleted_at', null)
          .maybeSingle();

      if (response == null) return AppRole.viewer;
      return AppRole.fromString(response['role'] as String?);
    } catch (e) {
      return AppRole.viewer;
    }
  }

  /// Check if current user is admin.
  Future<bool> isAdmin() async {
    final role = await getCurrentUserRole();
    return role == AppRole.admin;
  }

  /// Fetch complete user profile data including `public.profile` and admin-linked `public.member`.
  Future<UserProfileData?> getCurrentUserProfileData() async {
    final user = currentUser;
    if (user == null) return null;

    UserProfile? profile;
    try {
      final profileRes = await _client
          .from(AppConstants.profileTable)
          .select()
          .eq('id', user.id)
          .isFilter('deleted_at', null)
          .maybeSingle();

      if (profileRes != null) {
        profile = UserProfile.fromJson(profileRes);
      }
    } catch (e) {
      debugPrint('[AuthService] Error fetching user profile: $e');
    }

    LinkedMember? member;
    final memberId = profile?.memberId;
    if (memberId != null) {
      try {
        final memberRes = await _client
            .from(AppConstants.memberTable)
            .select()
            .eq('id', memberId)
            .isFilter('deleted_at', null)
            .maybeSingle();
        if (memberRes != null) {
          member = LinkedMember.fromJson(memberRes);
        }
      } catch (e) {
        debugPrint('[AuthService] Error fetching linked member record: $e');
      }
    }

    if (profile != null && member != null) {
      final profileName = profile.name?.trim();
      final profileMobile = profile.mobile?.trim();
      final profilePhoto = profile.photo?.trim();
      final memberPhoto = member.photo?.trim();

      final needsSync = (profilePhoto ?? '') != (memberPhoto ?? '') ||
          (profileName != null &&
              profileName.isNotEmpty &&
              profileName != member.name.trim()) ||
          (profileMobile != null &&
              profileMobile.isNotEmpty &&
              profileMobile != member.mobile.trim());

      if (needsSync) {
        try {
          if (profile.updatedAt.isAfter(member.updatedAt)) {
            final syncedName =
                (profileName != null && profileName.isNotEmpty)
                    ? profileName
                    : member.name;
            final syncedMobile =
                (profileMobile != null && profileMobile.isNotEmpty)
                    ? profileMobile
                    : member.mobile;
            final syncedPhoto =
                (profilePhoto != null && profilePhoto.isNotEmpty)
                    ? profilePhoto
                    : null;

            final updatedMember = await _client
                .from(AppConstants.memberTable)
                .update({
                  'name': syncedName,
                  'mobile': syncedMobile,
                  'photo': syncedPhoto,
                })
                .eq('id', member.id)
                .select()
                .single();
            member = LinkedMember.fromJson(updatedMember);
          } else {
            final updatedProfile = await _client
                .from(AppConstants.profileTable)
                .update({
                  'name': member.name,
                  'mobile': member.mobile,
                  'photo': member.photo,
                })
                .eq('id', user.id)
                .select()
                .single();
            profile = UserProfile.fromJson(updatedProfile);
          }
        } catch (e) {
          debugPrint('[AuthService] Could not reconcile profile/member: $e');
        }
      }
    }

    final urls = await R2StorageHelper.resolveReadUrls(_client, [
      profile?.photo,
      member?.photo,
    ]);
    if (urls.isNotEmpty) {
      if (profile?.photo != null && !profile!.photo!.startsWith('http')) {
        profile = profile.copyWith(resolvedPhotoUrl: urls[profile.photo!]);
      }
      if (member?.photo != null && !member!.photo!.startsWith('http')) {
        member = member.copyWith(resolvedPhotoUrl: urls[member.photo!]);
      }
    }

    return UserProfileData(
      user: user,
      profile: profile,
      role: profile?.role ?? AppRole.viewer,
      member: member,
    );
  }

  /// F07: Upload own profile photo to private Cloudflare R2 via `r2-media`
  /// and return the stored R2 object path (`profiles/<userId>/profile.jpg`).
  Future<String> uploadOwnProfilePhoto(XFile file) {
    final user = currentUser;
    if (user == null) {
      throw StateError('Authentication required to upload profile photo.');
    }
    return R2StorageHelper.uploadAvatar(
      client: _client,
      httpClient: _httpClient,
      storagePath: SupabaseConfig.userProfilePhotoPath(user.id),
      file: file,
    );
  }

  /// F07: Upload linked member profile photo to private Cloudflare R2 via `r2-media`
  /// and return the stored R2 object path (`members/<memberId>/profile.jpg`).
  Future<String> uploadLinkedMemberPhoto(String memberId, XFile file) {
    if (currentUser == null) {
      throw StateError('Authentication required to upload profile photo.');
    }
    return R2StorageHelper.uploadAvatar(
      client: _client,
      httpClient: _httpClient,
      storagePath: SupabaseConfig.memberPhotoPath(memberId),
      file: file,
    );
  }

  /// F07: Update own `public.profile` fields (`name`, `mobile`, `photo`).
  /// When [linkedMember] is provided, also syncs `name`, `mobile`, and `photo`
  /// to the linked `public.member` record.
  /// Restricted fields (`role`, `member_id`, audit columns) are never sent and
  /// are enforced by PostgreSQL `protect_profile_fields()`.
  Future<UserProfile> updateOwnProfile({
    String? name,
    String? mobile,
    String? photo,
    LinkedMember? linkedMember,
  }) async {
    final user = currentUser;
    if (user == null) {
      throw StateError('Authentication required to update profile.');
    }

    final payload = UserProfile.toSelfUpdateJson(
      name: name,
      mobile: mobile,
      photo: photo,
    );

    final updated = await _client
        .from(AppConstants.profileTable)
        .update(payload)
        .eq('id', user.id)
        .select()
        .single();

    final targetMemberId = linkedMember?.id ?? (updated['member_id'] as String?);
    if (targetMemberId != null) {
      final memberPatch = <String, dynamic>{
        'photo': photo?.trim().isEmpty == true ? null : photo?.trim(),
      };
      if (name?.trim().isNotEmpty == true) {
        memberPatch['name'] = name!.trim();
      } else if (linkedMember != null) {
        memberPatch['name'] = linkedMember.name;
      }
      if (mobile?.trim().isNotEmpty == true) {
        memberPatch['mobile'] = mobile!.trim();
      } else if (linkedMember != null) {
        memberPatch['mobile'] = linkedMember.mobile;
      }

      await _client
          .from(AppConstants.memberTable)
          .update(memberPatch)
          .eq('id', targetMemberId);
    }

    return UserProfile.fromJson(updated);
  }

  /// F07: Update own linked `public.member` personal fields
  /// (`name`, `mobile`, `email`, `photo`, `date_of_birth`, `wedding_anniversary`)
  /// and sync `name`, `mobile`, and `photo` back to `public.profile`.
  /// Restricted fields (`role`, `is_active`, `notes`, `join_date`, audit columns)
  /// are never sent and are enforced by PostgreSQL `protect_member_fields()`.
  Future<LinkedMember> updateLinkedMember({
    required String memberId,
    required String name,
    required String mobile,
    String? email,
    String? photo,
    DateTime? dateOfBirth,
    DateTime? weddingAnniversary,
  }) async {
    final user = currentUser;
    if (user == null) {
      throw StateError('Authentication required to update linked member.');
    }

    final payload = LinkedMember.toSelfUpdateJson(
      name: name,
      mobile: mobile,
      email: email,
      photo: photo,
      dateOfBirth: dateOfBirth,
      weddingAnniversary: weddingAnniversary,
    );

    final updated = await _client
        .from(AppConstants.memberTable)
        .update(payload)
        .eq('id', memberId)
        .select()
        .single();

    await _client
        .from(AppConstants.profileTable)
        .update(UserProfile.toSelfUpdateJson(
          name: name,
          mobile: mobile,
          photo: photo,
        ))
        .eq('id', user.id);

    return LinkedMember.fromJson(updated);
  }

  /// Admin-only: list all active user profiles for role/member-link management.
  Future<List<UserProfile>> listProfilesForAdmin() async {
    final rows = await _client
        .from(AppConstants.profileTable)
        .select()
        .isFilter('deleted_at', null)
        .order('created_at', ascending: false);

    return (rows as List<dynamic>)
        .map((row) => UserProfile.fromJson(row as Map<String, dynamic>))
        .toList();
  }

  /// Admin-only: list active members to link a profile to a member record.
  Future<List<LinkedMember>> listMembersForAdminLinking() async {
    final rows = await _client
        .from(AppConstants.memberTable)
        .select()
        .isFilter('deleted_at', null)
        .order('name', ascending: true);

    return (rows as List<dynamic>)
        .map((row) => LinkedMember.fromJson(row as Map<String, dynamic>))
        .toList();
  }

  /// Admin-only: update a user's `role` and/or `member_id` link on `public.profile`.
  Future<UserProfile> adminUpdateProfileLinkAndRole({
    required String profileId,
    required AppRole role,
    String? memberId,
  }) async {
    final updated = await _client
        .from(AppConstants.profileTable)
        .update({
          'role': role.dbValue,
          'member_id': memberId,
        })
        .eq('id', profileId)
        .select()
        .single();

    return UserProfile.fromJson(updated);
  }
}

/// Data bundle containing the current user's auth user, `public.profile`, role,
/// and optional admin-linked `public.member`.
class UserProfileData {
  final User user;
  final UserProfile? profile;
  final AppRole role;
  final LinkedMember? member;

  const UserProfileData({
    required this.user,
    this.profile,
    required this.role,
    this.member,
  });

  String get displayName {
    final profileName = profile?.name?.trim();
    if (profileName != null && profileName.isNotEmpty) {
      return profileName;
    }
    if (member != null && member!.name.trim().isNotEmpty) {
      return member!.name.trim();
    }
    final metaName =
        (user.userMetadata?['full_name'] ?? user.userMetadata?['name'])
            as String?;
    if (metaName != null && metaName.trim().isNotEmpty) {
      return metaName.trim();
    }
    if (user.email != null && user.email!.contains('@')) {
      final prefix = user.email!.split('@').first;
      if (prefix.isNotEmpty) {
        return prefix[0].toUpperCase() + prefix.substring(1);
      }
    }
    return 'User Profile';
  }

  String? get photoUrl {
    final p = profile?.photoUrl?.trim();
    if (p != null && p.isNotEmpty) return p;
    final m = member?.photoUrl?.trim();
    if (m != null && m.isNotEmpty) return m;
    return null;
  }

  String? get mobile {
    final p = profile?.mobile?.trim();
    if (p != null && p.isNotEmpty) return p;
    final m = member?.mobile.trim();
    if (m != null && m.isNotEmpty) return m;
    return null;
  }

  String get initials {
    final name = displayName;
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    }
    return name.isNotEmpty ? name[0].toUpperCase() : '?';
  }
}

// ─── Riverpod 3 Providers ───────────────────────────────────────

/// Provider for the Supabase client instance.
final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});

/// Provider for [AuthService].
final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService(ref.watch(supabaseClientProvider));
});

/// Stream provider for Supabase auth state changes.
final authStateProvider = StreamProvider<AuthState>((ref) {
  return ref.watch(authServiceProvider).authStateChanges;
});

/// Provider for current authenticated [User], reacting to auth state changes.
final currentUserProvider = Provider<User?>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(authServiceProvider).currentUser;
});

/// Future provider for the current user's [AppRole].
final currentUserRoleProvider = FutureProvider<AppRole>((ref) async {
  ref.watch(currentUserProvider);
  return ref.watch(authServiceProvider).getCurrentUserRole();
});

/// Future provider for whether the current user is an admin.
final isAdminProvider = FutureProvider<bool>((ref) async {
  ref.watch(currentUserProvider);
  return ref.watch(authServiceProvider).isAdmin();
});

/// Future provider for the current user's profile and linked member data.
final userProfileProvider = FutureProvider<UserProfileData?>((ref) async {
  ref.watch(currentUserProvider);
  return ref.watch(authServiceProvider).getCurrentUserProfileData();
});
