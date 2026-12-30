import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../config/theme.dart';
import '../../config/router.dart';
import '../../models/project.dart';
import '../../models/enums.dart';
import '../../services/project_service.dart';
import '../../services/auth_service.dart';
import '../../utils/error_utils.dart';
import '../../widgets/scale_tap_wrapper.dart';

/// Projects & Events screen — shows projects as folder cards.
/// Tapping a card opens the date-wise event folder view for that project.
/// Viewers see only project names derived from `get_viewer_events()`.
class ProjectListScreen extends ConsumerStatefulWidget {
  const ProjectListScreen({super.key});

  @override
  ConsumerState<ProjectListScreen> createState() => _ProjectListScreenState();
}

class _ProjectListScreenState extends ConsumerState<ProjectListScreen> {
  final _searchController = TextEditingController();
  ProjectStatus? _statusFilter;
  ProjectType? _typeFilter;
  bool _showSearch = false;
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  ProjectListParams get _currentParams => ProjectListParams(
        searchQuery: _searchQuery.isEmpty ? null : _searchQuery,
        statusFilter: _statusFilter,
        typeFilter: _typeFilter,
      );

  void _onSearchChanged(String value) {
    setState(() => _searchQuery = value);
  }

  void _toggleSearch() {
    setState(() {
      _showSearch = !_showSearch;
      if (!_showSearch) {
        _searchController.clear();
        _searchQuery = '';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final projectListAsync = ref.watch(projectListProvider(_currentParams));
    final isAdmin = ref.watch(isAdminProvider).value ?? false;

    return Scaffold(
      appBar: AppBar(
        title: _showSearch
            ? TextField(
                controller: _searchController,
                autofocus: true,
                onChanged: _onSearchChanged,
                style: GoogleFonts.inter(
                  fontSize: 16,
                  color: AppTheme.dynamicTextPrimary(context),
                ),
                decoration: InputDecoration(
                  hintText: 'Search projects...',
                  hintStyle: GoogleFonts.inter(
                    color: AppTheme.dynamicTextHint(context),
                  ),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  fillColor: Colors.transparent,
                  filled: true,
                ),
              )
            : const Text('Projects & Events'),
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_month_outlined),
            tooltip: 'Calendar',
            onPressed: () => context.push(AppRoutes.calendar),
          ),
          IconButton(
            icon: Icon(_showSearch ? Icons.close : Icons.search),
            onPressed: _toggleSearch,
          ),
          if (isAdmin)
            PopupMenuButton<String>(
              icon: Icon(
                Icons.filter_list,
                color: (_statusFilter != null || _typeFilter != null)
                    ? AppTheme.secondaryColor
                    : null,
              ),
              onSelected: (value) {
                if (value == 'clear') {
                  setState(() {
                    _statusFilter = null;
                    _typeFilter = null;
                  });
                } else if (value.startsWith('status_')) {
                  final name = value.replaceFirst('status_', '');
                  setState(() => _statusFilter =
                      name == 'all' ? null : ProjectStatus.fromString(name));
                } else if (value.startsWith('type_')) {
                  final name = value.replaceFirst('type_', '');
                  setState(() => _typeFilter =
                      name == 'all' ? null : ProjectType.fromString(name));
                }
              },
              itemBuilder: (ctx) => [
                const PopupMenuItem(value: 'clear', child: Text('Clear Filters')),
                const PopupMenuDivider(),
                PopupMenuItem(
                  value: 'status_all',
                  child: Text(
                    'All Statuses',
                    style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                  ),
                ),
                ...ProjectStatus.values.map(
                  (s) => PopupMenuItem(
                    value: 'status_${s.name}',
                    child: Row(
                      children: [
                        Icon(_statusIcon(s), size: 18, color: _statusColor(s)),
                        const SizedBox(width: 8),
                        Text(s.displayName),
                        if (_statusFilter == s) ...[
                          const Spacer(),
                          Icon(
                            Icons.check,
                            size: 18,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const PopupMenuDivider(),
                PopupMenuItem(
                  value: 'type_all',
                  child: Text(
                    'All Types',
                    style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                  ),
                ),
                ...ProjectType.values.map(
                  (t) => PopupMenuItem(
                    value: 'type_${t.name}',
                    child: Row(
                      children: [
                        Icon(
                          t == ProjectType.recurring
                              ? Icons.repeat
                              : Icons.trending_up,
                          size: 18,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Text(t.displayName),
                        if (_typeFilter == t) ...[
                          const Spacer(),
                          Icon(
                            Icons.check,
                            size: 18,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
      body: projectListAsync.when(
        data: (projects) => _buildCategoryGrid(projects, isAdmin: isAdmin),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.error_outline,
                  size: 48,
                  color: AppTheme.errorColor,
                ),
                const SizedBox(height: 16),
                Text(
                  ErrorUtils.friendlyMessage(e),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => ref.invalidate(projectListProvider),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              onPressed: () => context.push(AppRoutes.projectAdd),
              icon: const Icon(Icons.add),
              label: const Text('Add Project'),
            )
          : null,
    );
  }

  Widget _buildCategoryGrid(List<Project> projects, {required bool isAdmin}) {
    if (projects.isEmpty) {
      final primary = Theme.of(context).colorScheme.primary;
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppTheme.radiusXLarge),
              ),
              child: Icon(Icons.event_note_outlined, size: 44, color: primary),
            ),
            const SizedBox(height: 24),
            Text(
              'No projects yet',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              isAdmin
                  ? 'Create your first project or drive to get started'
                  : 'No events have been scheduled yet',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(projectListProvider),
      child: ListView.builder(
        padding: const EdgeInsets.only(top: 12, bottom: 88, left: 16, right: 16),
        itemCount: projects.length,
        itemBuilder: (context, index) {
          return _CategoryFolderCard(
            project: projects[index],
            colorIndex: index,
            isAdmin: isAdmin,
            onTap: () => context.push('/projects/${projects[index].id}/events'),
          );
        },
      ),
    );
  }

  IconData _statusIcon(ProjectStatus status) {
    switch (status) {
      case ProjectStatus.active:
        return Icons.play_circle_outline;
      case ProjectStatus.completed:
        return Icons.check_circle_outline;
      case ProjectStatus.paused:
        return Icons.pause_circle_outline;
    }
  }

  Color _statusColor(ProjectStatus status) {
    switch (status) {
      case ProjectStatus.active:
        return AppTheme.successColor;
      case ProjectStatus.completed:
        return AppTheme.primaryColor;
      case ProjectStatus.paused:
        return AppTheme.warningColor;
    }
  }
}

/// Rich color palette for category cards — curated jewel tones.
const _categoryColors = [
  Color(0xFF8B1A1A),
  AppTheme.primaryColor,
  AppTheme.tertiaryColor,
  AppTheme.secondaryDark,
  Color(0xFF4A3B8C),
  AppTheme.infoAccent,
  Color(0xFFC62828),
  AppTheme.primaryDark,
  Color(0xFF5C4033),
  Color(0xFF1A5C6B),
];

class _CategoryFolderCard extends StatelessWidget {
  final Project project;
  final int colorIndex;
  final bool isAdmin;
  final VoidCallback onTap;

  const _CategoryFolderCard({
    required this.project,
    required this.colorIndex,
    required this.isAdmin,
    required this.onTap,
  });

  Color get _cardColor => _categoryColors[colorIndex % _categoryColors.length];

  @override
  Widget build(BuildContext context) {
    return ScaleTapWrapper(
      onTap: onTap,
      pressedScale: 0.98,
      enableHaptics: false,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                _cardColor,
                _cardColor.withValues(alpha: 0.85),
              ],
            ),
            boxShadow: AppTheme.adaptiveCardShadow(context),
          ),
          child: Stack(
            children: [
              Positioned(
                right: -20,
                bottom: -15,
                child: Icon(
                  Icons.folder_open,
                  size: 120,
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusMedium),
                          ),
                          child: Icon(
                            project.isRecurring ? Icons.repeat : Icons.event,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            project.name,
                            style: GoogleFonts.inter(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusSmall),
                          ),
                          child: const Icon(
                            Icons.arrow_forward_ios,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        if (isAdmin) ...[
                          _buildBadge(
                            project.status.displayName,
                            icon: _statusIcon(project.status),
                          ),
                          if (project.status != ProjectStatus.completed ||
                              project.isRecurring) ...[
                            const SizedBox(width: 8),
                            _buildBadge(
                              project.isRecurring
                                  ? (project.recurrenceSummary.isNotEmpty
                                      ? project.recurrenceSummary
                                      : 'Recurring')
                                  : project.type.displayName,
                              icon: project.isRecurring
                                  ? Icons.repeat
                                  : project.type == ProjectType.upcoming
                                      ? Icons.schedule
                                      : Icons.trending_up,
                            ),
                          ],
                        ] else if (project.eventCount != null) ...[
                          _buildBadge(
                            '${project.eventCount} event${project.eventCount == 1 ? '' : 's'}',
                            icon: Icons.event_outlined,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBadge(String label, {IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: Colors.white.withValues(alpha: 0.95)),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  IconData _statusIcon(ProjectStatus status) {
    switch (status) {
      case ProjectStatus.active:
        return Icons.circle;
      case ProjectStatus.completed:
        return Icons.check_circle;
      case ProjectStatus.paused:
        return Icons.pause_circle;
    }
  }
}
