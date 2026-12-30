import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/constants.dart';
import '../config/supabase_config.dart';
import '../models/enums.dart';
import '../models/member.dart';
import '../utils/media_utils.dart';
import '../utils/search_utils.dart';
import 'auth_service.dart';

/// Service for member CRUD operations and viewer-safe projections via Supabase.
class MemberService {
  static const String _r2FunctionName = 'r2-media';

  final SupabaseClient _client;
  final http.Client _httpClient;

  MemberService(this._client, {http.Client? httpClient})
      : _httpClient = httpClient ?? http.Client();

  /// Fetch members ordered by name.
  ///
  /// When [isAdmin] is false, queries the viewer-safe `get_viewer_members` RPC
  /// which returns only active members' `id`, `name`, `photo`, and `role`.
  Future<List<Member>> getMembers({
    String? searchQuery,
    MemberRole? roleFilter,
    bool? isActive,
    bool isAdmin = true,
    int? limit,
    int? offset,
  }) async {
    if (!isAdmin) {
      final response = await _client.rpc('get_viewer_members');
      var members = (response as List)
          .map((json) => Member.fromJson(Map<String, dynamic>.from(json as Map)))
          .toList();

      if (roleFilter != null) {
        members = members.where((m) => m.role == roleFilter).toList();
      }

      if (searchQuery != null && searchQuery.trim().isNotEmpty) {
        final q = searchQuery.trim().toLowerCase();
        members = members
            .where((m) =>
                m.name.toLowerCase().contains(q) ||
                m.role.displayName.toLowerCase().contains(q))
            .toList();
      }

      return _resolveMemberPhotos(members);
    }

    var query = _client
        .from(AppConstants.memberTable)
        .select()
        .isFilter('deleted_at', null);

    if (isActive != null) {
      query = query.eq('is_active', isActive);
    }

    if (roleFilter != null) {
      query = query.ilike('role', roleFilter.name);
    }

    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final sanitized = SearchUtils.sanitize(searchQuery.trim());
      final term = '%$sanitized%';
      query = query.or('name.ilike.$term,mobile.ilike.$term,email.ilike.$term');
    }

    final orderedQuery = query.order('name', ascending: true);

    final List<dynamic> response;
    if (limit != null && offset != null) {
      response = await orderedQuery.range(offset, offset + limit - 1);
    } else if (limit != null) {
      response = await orderedQuery.limit(limit);
    } else {
      response = await orderedQuery;
    }

    final members = response.map((json) => Member.fromJson(json)).toList();
    return _resolveMemberPhotos(members);
  }

  /// Fetch a single member by ID (admin or linked self).
  Future<Member?> getMemberById(String id) async {
    final response = await _client
        .from(AppConstants.memberTable)
        .select()
        .eq('id', id)
        .isFilter('deleted_at', null)
        .maybeSingle();

    if (response == null) return null;
    final resolved = await _resolveMemberPhotos([Member.fromJson(response)]);
    return resolved.first;
  }

  /// Create a new member (admin-only).
  Future<Member> createMember(Member member) async {
    final response = await _client
        .from(AppConstants.memberTable)
        .insert(member.toJson())
        .select()
        .single();

    return Member.fromJson(response);
  }

  /// Update an existing member (admin-only).
  Future<Member> updateMember(Member member) async {
    final response = await _client
        .from(AppConstants.memberTable)
        .update(member.toJson())
        .eq('id', member.id)
        .select()
        .single();

    return Member.fromJson(response);
  }

  /// Deactivate a member by setting `is_active = false`.
  Future<void> deactivateMember(String id) async {
    await _client
        .from(AppConstants.memberTable)
        .update({'is_active': false})
        .eq('id', id);
  }

  /// Reactivate a member by setting `is_active = true`.
  Future<void> activateMember(String id) async {
    await _client
        .from(AppConstants.memberTable)
        .update({'is_active': true})
        .eq('id', id);
  }

  /// Soft-delete a member by setting `deleted_at`.
  Future<void> deleteMember(String id) async {
    await _client
        .from(AppConstants.memberTable)
        .update({'deleted_at': DateTime.now().toUtc().toIso8601String()})
        .eq('id', id);
  }

  /// Get active members with upcoming birthdays within [withinDays] (India time, admin-only).
  Future<List<Member>> getUpcomingBirthdays({int withinDays = 7}) async {
    final response = await _client.rpc(
      'get_upcoming_birthdays',
      params: {'within_days': withinDays},
    );

    final members = (response as List)
        .map((json) => Member.fromJson(Map<String, dynamic>.from(json as Map)))
        .toList();
    return _resolveMemberPhotos(members);
  }

  /// Get active members with upcoming wedding anniversaries within [withinDays] (India time, admin-only).
  Future<List<Member>> getUpcomingAnniversaries({int withinDays = 7}) async {
    final response = await _client.rpc(
      'get_upcoming_anniversaries',
      params: {'within_days': withinDays},
    );

    final members = (response as List)
        .map((json) => Member.fromJson(Map<String, dynamic>.from(json as Map)))
        .toList();
    return _resolveMemberPhotos(members);
  }

  /// Upload a member profile photo to private Cloudflare R2 via `r2-media`
  /// and return the stored R2 object path (`members/<id>/profile.jpg`).
  Future<String> uploadProfilePhoto(String memberId, XFile file) async {
    await MediaUtils.validateImageFile(file);
    final storagePath = SupabaseConfig.memberPhotoPath(memberId);
    final bytes = await MediaUtils.compressAvatar(file);

    final res = await _client.functions.invoke(
      _r2FunctionName,
      body: {
        'action': 'upload_url',
        'path': storagePath,
        'contentType': 'image/jpeg',
      },
    );
    final data = res.data;
    if (data is! Map || data['uploadUrl'] is! String) {
      throw Exception('Failed to obtain upload URL from server.');
    }

    final uploadResponse = await _httpClient.put(
      Uri.parse(data['uploadUrl'] as String),
      headers: {'Content-Type': 'image/jpeg'},
      body: bytes,
    );
    if (uploadResponse.statusCode < 200 || uploadResponse.statusCode >= 300) {
      throw Exception(
        'Cloudflare R2 upload failed (HTTP ${uploadResponse.statusCode}).',
      );
    }

    return storagePath;
  }

  /// Resolve private R2 object paths on [members] to temporary presigned URLs.
  Future<List<Member>> _resolveMemberPhotos(List<Member> members) async {
    final r2Paths = <String>{};
    for (final m in members) {
      if (m.photo != null &&
          m.photo!.isNotEmpty &&
          !m.photo!.startsWith('http')) {
        r2Paths.add(m.photo!);
      }
    }
    if (r2Paths.isEmpty) return members;

    try {
      final urls = <String, String>{};
      final pathList = r2Paths.toList();
      for (var i = 0; i < pathList.length; i += 100) {
        final chunk = pathList.sublist(i, (i + 100).clamp(0, pathList.length));
        final res = await _client.functions.invoke(
          _r2FunctionName,
          body: {'action': 'read_urls', 'paths': chunk},
        );
        final data = res.data;
        if (data is Map && data['urls'] is Map) {
          for (final entry in (data['urls'] as Map).entries) {
            if (entry.key is String && entry.value is String) {
              urls[entry.key as String] = entry.value as String;
            }
          }
        }
      }

      return members.map((m) {
        if (m.photo == null || m.photo!.startsWith('http')) return m;
        return m.copyWith(resolvedPhotoUrl: urls[m.photo!]);
      }).toList();
    } catch (e) {
      debugPrint('[MemberService] Failed to resolve R2 member photos: $e');
      return members;
    }
  }

  /// Get active member count.
  Future<int> getMemberCount({bool isAdmin = true}) async {
    if (!isAdmin) {
      final response = await _client.rpc('get_viewer_members');
      return (response as List).length;
    }
    final response = await _client
        .from(AppConstants.memberTable)
        .select('id')
        .eq('is_active', true)
        .isFilter('deleted_at', null);

    return (response as List).length;
  }

  /// Check if a mobile number already exists for another non-deleted member.
  Future<bool> isMobileNumberTaken(String mobile,
      {String? excludeMemberId}) async {
    var query = _client
        .from(AppConstants.memberTable)
        .select('id')
        .eq('mobile', mobile)
        .isFilter('deleted_at', null);

    if (excludeMemberId != null) {
      query = query.neq('id', excludeMemberId);
    }

    final response = await query.limit(1);
    return (response as List).isNotEmpty;
  }
}

// ─── Riverpod Providers ─────────────────────────────────────────

/// Provider for the MemberService.
final memberServiceProvider = Provider<MemberService>((ref) {
  return MemberService(ref.watch(supabaseClientProvider));
});

/// Future provider for the member list.
final memberListProvider =
    FutureProvider.family<List<Member>, MemberListParams>((ref, params) async {
  return ref.watch(memberServiceProvider).getMembers(
        searchQuery: params.searchQuery,
        roleFilter: params.roleFilter,
        isActive: params.isActive,
        isAdmin: params.isAdmin,
      );
});

/// Future provider for a single member.
final memberDetailProvider =
    FutureProvider.family<Member?, String>((ref, memberId) async {
  return ref.watch(memberServiceProvider).getMemberById(memberId);
});

/// Future provider for upcoming birthdays (next 7 days, IST).
final upcomingBirthdaysProvider = FutureProvider<List<Member>>((ref) async {
  return ref.watch(memberServiceProvider).getUpcomingBirthdays();
});

/// Future provider for upcoming wedding anniversaries (next 7 days, IST).
final upcomingAnniversariesProvider =
    FutureProvider<List<Member>>((ref) async {
  return ref.watch(memberServiceProvider).getUpcomingAnniversaries();
});

/// Future provider for member count.
final memberCountProvider = FutureProvider<int>((ref) async {
  final isAdmin = await ref.watch(isAdminProvider.future);
  return ref.watch(memberServiceProvider).getMemberCount(isAdmin: isAdmin);
});

/// Parameters for member list query.
class MemberListParams {
  final String? searchQuery;
  final MemberRole? roleFilter;
  final bool? isActive;
  final bool isAdmin;

  const MemberListParams({
    this.searchQuery,
    this.roleFilter,
    this.isActive = true,
    this.isAdmin = true,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MemberListParams &&
          runtimeType == other.runtimeType &&
          searchQuery == other.searchQuery &&
          roleFilter == other.roleFilter &&
          isActive == other.isActive &&
          isAdmin == other.isAdmin;

  @override
  int get hashCode => Object.hash(searchQuery, roleFilter, isActive, isAdmin);
}
