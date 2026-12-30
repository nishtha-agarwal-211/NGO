import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/project.dart';
import '../models/event.dart';
import '../models/enums.dart';
import '../config/constants.dart';
import '../utils/search_utils.dart';
import 'auth_service.dart';

/// Service for project CRUD operations via Supabase (PRD v2.0).
///
/// Admin queries `public.project` and `public.event` directly.
/// Viewers read permitted project/event summaries strictly via `get_viewer_events()`.
class ProjectService {
  final SupabaseClient _client;

  ProjectService(this._client);

  /// Fetch all projects (admin-only base table).
  Future<List<Project>> getProjects({
    String? searchQuery,
    ProjectStatus? statusFilter,
    ProjectType? typeFilter,
  }) async {
    var query = _client
        .from(AppConstants.projectTable)
        .select()
        .isFilter('deleted_at', null);

    if (statusFilter != null) {
      query = query.eq('status', statusFilter.name);
    }

    if (typeFilter != null) {
      query = query.eq('type', typeFilter.name);
    }

    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final sanitized = SearchUtils.sanitize(searchQuery.trim());
      final term = '%$sanitized%';
      query = query.or('name.ilike.$term,recurrence_rule.ilike.$term');
    }

    final response = await query.order('name', ascending: true);
    return (response as List)
        .map((json) => Project.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  /// Fetch viewer-permitted events via `get_viewer_events()` RPC.
  Future<List<Event>> getViewerEvents() async {
    final response = await _client.rpc('get_viewer_events');
    return (response as List)
        .map((json) => Event.fromViewerJson(json as Map<String, dynamic>))
        .toList();
  }

  /// Derive project folders from `get_viewer_events()` for signed-in viewers.
  Future<List<Project>> getViewerProjects({String? searchQuery}) async {
    final events = await getViewerEvents();
    final grouped = <String, List<Event>>{};
    for (final e in events) {
      grouped.putIfAbsent(e.projectId, () => []).add(e);
    }

    var projects = grouped.entries.map((entry) {
      final first = entry.value.first;
      return Project(
        id: entry.key,
        name: first.projectName ?? 'Project',
        createdAt: first.eventDate,
        updatedAt: first.eventDate,
        eventCount: entry.value.length,
      );
    }).toList();

    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final q = searchQuery.trim().toLowerCase();
      projects = projects.where((p) => p.name.toLowerCase().contains(q)).toList();
    }

    projects.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return projects;
  }

  /// Fetch a single project by ID (admin: `public.project`; viewer: derived from `get_viewer_events()`).
  Future<Project?> getProjectById(String id, {bool isAdmin = true}) async {
    if (!isAdmin) {
      final projects = await getViewerProjects();
      for (final p in projects) {
        if (p.id == id) return p;
      }
      return null;
    }

    final response = await _client
        .from(AppConstants.projectTable)
        .select()
        .eq('id', id)
        .isFilter('deleted_at', null)
        .maybeSingle();

    if (response == null) return null;
    return Project.fromJson(response);
  }

  /// Create a new project (admin-only).
  Future<Project> createProject(Project project) async {
    final payload = {
      ...project.toJson(),
      'created_by': _client.auth.currentUser?.id,
    };
    final response = await _client
        .from(AppConstants.projectTable)
        .insert(payload)
        .select()
        .single();

    return Project.fromJson(response);
  }

  /// Update an existing project (admin-only).
  Future<Project> updateProject(Project project) async {
    final response = await _client
        .from(AppConstants.projectTable)
        .update(project.toJson())
        .eq('id', project.id)
        .isFilter('deleted_at', null)
        .select()
        .single();

    return Project.fromJson(response);
  }

  /// Soft-delete a project (admin-only).
  Future<void> deleteProject(String id) async {
    await _client
        .from(AppConstants.projectTable)
        .update({'deleted_at': DateTime.now().toUtc().toIso8601String()})
        .eq('id', id);
  }

  /// Get events for a project, ordered by date descending.
  Future<List<Event>> getProjectEvents(
    String projectId, {
    bool isAdmin = true,
  }) async {
    if (!isAdmin) {
      final viewerEvents = await getViewerEvents();
      return viewerEvents.where((e) => e.projectId == projectId).toList();
    }

    final response = await _client
        .from(AppConstants.eventTable)
        .select('*, project(name, status)')
        .eq('project_id', projectId)
        .isFilter('deleted_at', null)
        .order('event_date', ascending: false);

    return (response as List)
        .map((json) => Event.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  /// Get active project count (admin-only).
  Future<int> getActiveProjectCount() async {
    final response = await _client
        .from(AppConstants.projectTable)
        .select('id')
        .eq('status', 'active')
        .isFilter('deleted_at', null);

    return (response as List).length;
  }
}

// ─── Riverpod Providers ─────────────────────────────────────────

final projectServiceProvider = Provider<ProjectService>((ref) {
  return ProjectService(ref.watch(supabaseClientProvider));
});

class ProjectListParams {
  final String? searchQuery;
  final ProjectStatus? statusFilter;
  final ProjectType? typeFilter;

  const ProjectListParams({this.searchQuery, this.statusFilter, this.typeFilter});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ProjectListParams &&
          runtimeType == other.runtimeType &&
          searchQuery == other.searchQuery &&
          statusFilter == other.statusFilter &&
          typeFilter == other.typeFilter;

  @override
  int get hashCode => Object.hash(searchQuery, statusFilter, typeFilter);
}

final projectListProvider =
    FutureProvider.family<List<Project>, ProjectListParams>((ref, params) async {
  final isAdmin = await ref.watch(isAdminProvider.future);
  final service = ref.watch(projectServiceProvider);
  if (!isAdmin) {
    return service.getViewerProjects(searchQuery: params.searchQuery);
  }
  return service.getProjects(
    searchQuery: params.searchQuery,
    statusFilter: params.statusFilter,
    typeFilter: params.typeFilter,
  );
});

final projectDetailProvider =
    FutureProvider.family<Project?, String>((ref, projectId) async {
  final isAdmin = await ref.watch(isAdminProvider.future);
  return ref
      .watch(projectServiceProvider)
      .getProjectById(projectId, isAdmin: isAdmin);
});

final projectEventsProvider =
    FutureProvider.family<List<Event>, String>((ref, projectId) async {
  final isAdmin = await ref.watch(isAdminProvider.future);
  return ref
      .watch(projectServiceProvider)
      .getProjectEvents(projectId, isAdmin: isAdmin);
});

final activeProjectCountProvider = FutureProvider<int>((ref) async {
  final isAdmin = await ref.watch(isAdminProvider.future);
  if (!isAdmin) return 0;
  return ref.watch(projectServiceProvider).getActiveProjectCount();
});
