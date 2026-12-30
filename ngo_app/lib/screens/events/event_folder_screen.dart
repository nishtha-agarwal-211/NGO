import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../config/theme.dart';
import '../../models/project.dart';
import '../../models/event.dart';
import '../../models/enums.dart';
import '../../services/project_service.dart';
import '../../services/event_service.dart';
import '../../services/auth_service.dart';
import '../../utils/error_utils.dart';
import '../../widgets/scale_tap_wrapper.dart';

/// Event folder screen — shows all events for a project as date-wise folder cards.
/// Viewers see project name, event date, location, and beneficiary count (F03).
class EventFolderScreen extends ConsumerWidget {
  final String projectId;

  const EventFolderScreen({super.key, required this.projectId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projectAsync = ref.watch(projectDetailProvider(projectId));
    final eventsAsync = ref.watch(projectEventsProvider(projectId));
    final isAdmin = ref.watch(isAdminProvider).value ?? false;

    return projectAsync.when(
      data: (project) {
        if (project == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Events')),
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.folder_off_outlined,
                    size: 64,
                    color: AppTheme.dynamicTextHint(context),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Project not found',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: () => context.pop(),
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('Go Back'),
                  ),
                ],
              ),
            ),
          );
        }

        return _EventFolderBody(
          project: project,
          eventsAsync: eventsAsync,
          isAdmin: isAdmin,
          onDeleteProject: () => _deleteProject(context, ref, project),
          onGenerateEvents: () => _generateEvents(context, ref, project),
          onRetryEvents: () => ref.invalidate(projectEventsProvider(projectId)),
        );
      },
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Events')),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Scaffold(
        appBar: AppBar(title: const Text('Events')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(ErrorUtils.friendlyMessage(e)),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: () => ref.invalidate(projectDetailProvider(projectId)),
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _generateEvents(
    BuildContext context,
    WidgetRef ref,
    Project project,
  ) async {
    try {
      final count = await ref
          .read(eventServiceProvider)
          .generateRecurringEvents(project.id, weeksAhead: 4);
      ref.invalidate(projectEventsProvider(project.id));
      ref.invalidate(upcomingEventsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              count > 0
                  ? 'Generated $count upcoming event(s)'
                  : 'Upcoming events already exist',
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) ErrorUtils.showErrorSnackBar(context, e);
    }
  }

  Future<void> _deleteProject(
    BuildContext context,
    WidgetRef ref,
    Project project,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
        ),
        title: const Text('Delete Project?'),
        content: Text(
          'Are you sure you want to delete "${project.name}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.errorColor),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      try {
        await ref.read(projectServiceProvider).deleteProject(project.id);
        ref.invalidate(projectListProvider);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('"${project.name}" deleted')),
          );
          context.pop();
        }
      } catch (e) {
        if (context.mounted) {
          ErrorUtils.showErrorSnackBar(context, e);
        }
      }
    }
  }
}

class _EventFolderBody extends StatelessWidget {
  final Project project;
  final AsyncValue<List<Event>> eventsAsync;
  final bool isAdmin;
  final VoidCallback onDeleteProject;
  final VoidCallback onGenerateEvents;
  final VoidCallback onRetryEvents;

  const _EventFolderBody({
    required this.project,
    required this.eventsAsync,
    required this.isAdmin,
    required this.onDeleteProject,
    required this.onGenerateEvents,
    required this.onRetryEvents,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 180,
            pinned: true,
            backgroundColor: _headerColor,
            foregroundColor: Colors.white,
            actions: [
              if (isAdmin) ...[
                if (project.isRecurring && project.recurrenceDayOfWeek != null)
                  IconButton(
                    icon: const Icon(Icons.auto_awesome),
                    onPressed: onGenerateEvents,
                    tooltip: 'Generate 4 Weeks',
                  ),
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => context.push('/projects/${project.id}/edit'),
                  tooltip: 'Edit Project',
                ),
                PopupMenuButton<String>(
                  onSelected: (v) {
                    if (v == 'delete') onDeleteProject();
                  },
                  itemBuilder: (ctx) => [
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_outline,
                            color: AppTheme.errorColor,
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Delete',
                            style: TextStyle(color: AppTheme.errorColor),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      _headerColor,
                      _headerColor.withValues(alpha: 0.75),
                    ],
                  ),
                ),
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(height: 40),
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusMedium),
                          ),
                          child: Icon(
                            project.isRecurring ? Icons.repeat : Icons.event,
                            color: Colors.white,
                            size: 26,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          project.name,
                          style: GoogleFonts.inter(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (isAdmin) ...[
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _headerBadge(project.status.displayName),
                              if (project.isRecurring &&
                                  project.recurrenceSummary.isNotEmpty) ...[
                                const SizedBox(width: 8),
                                _headerBadge(project.recurrenceSummary),
                              ],
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Section header
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Row(
                children: [
                  Icon(
                    Icons.folder_outlined,
                    size: 20,
                    color: _sectionAccentColor(context),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Events',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const Spacer(),
                  eventsAsync.whenOrNull(
                        data: (events) => Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _sectionAccentColor(context)
                                .withValues(alpha: 0.14),
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusSmall),
                          ),
                          child: Text(
                            '${events.length} event${events.length == 1 ? '' : 's'}',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: _sectionAccentColor(context),
                            ),
                          ),
                        ),
                      ) ??
                      const SizedBox.shrink(),
                ],
              ),
            ),
          ),

          // Events list as date folders
          eventsAsync.when(
            data: (events) {
              if (events.isEmpty) {
                return SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(40),
                      decoration: AppTheme.adaptiveCardDecoration(
                        context,
                        radius: AppTheme.radiusLarge,
                      ),
                      child: Column(
                        children: [
                          Icon(
                            Icons.folder_open_outlined,
                            size: 48,
                            color: AppTheme.dynamicTextHint(context),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'No events yet',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          if (isAdmin) ...[
                            const SizedBox(height: 6),
                            Text(
                              'Tap + to add the first event',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              }

              final groupedEvents = _groupByMonth(events);

              return SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final entry = groupedEvents.entries.elementAt(index);
                    return _MonthSection(
                      monthLabel: entry.key,
                      events: entry.value,
                      headerColor: _headerColor,
                    );
                  },
                  childCount: groupedEvents.length,
                ),
              );
            },
            loading: () => const SliverToBoxAdapter(
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(40),
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
            error: (e, _) => SliverToBoxAdapter(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(40),
                  child: Column(
                    children: [
                      Text(
                        ErrorUtils.friendlyMessage(e),
                        style: const TextStyle(color: AppTheme.errorColor),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: onRetryEvents,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 100)),
        ],
      ),
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/events/add?projectId=${project.id}'),
              icon: const Icon(Icons.add),
              label: const Text('Add Event'),
            )
          : null,
    );
  }

  Widget _headerBadge(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          fontSize: 12,
          color: Colors.white,
          fontWeight: FontWeight.w600,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  Map<String, List<Event>> _groupByMonth(List<Event> events) {
    final map = <String, List<Event>>{};
    for (final event in events) {
      final key = DateFormat('MMMM yyyy').format(event.eventDate);
      map.putIfAbsent(key, () => []).add(event);
    }
    return map;
  }

  Color get _headerColor {
    switch (project.status) {
      case ProjectStatus.active:
        return AppTheme.statusActiveColor;
      case ProjectStatus.completed:
        return AppTheme.primaryColor;
      case ProjectStatus.paused:
        return AppTheme.warningColor;
    }
  }

  Color _sectionAccentColor(BuildContext context) {
    switch (project.status) {
      case ProjectStatus.active:
        return AppTheme.dynamicStatusActive(context);
      case ProjectStatus.completed:
        return AppTheme.dynamicPrimary(context);
      case ProjectStatus.paused:
        return AppTheme.dynamicWarning(context);
    }
  }
}

class _MonthSection extends StatelessWidget {
  final String monthLabel;
  final List<Event> events;
  final Color headerColor;

  const _MonthSection({
    required this.monthLabel,
    required this.events,
    required this.headerColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 8),
            child: Text(
              monthLabel,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
            ),
          ),
          ...events.map(
            (event) => _DateFolderTile(
              event: event,
              accentColor: headerColor,
              onTap: () => context.push('/events/${event.id}'),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _DateFolderTile extends StatelessWidget {
  final Event event;
  final Color accentColor;
  final VoidCallback onTap;

  const _DateFolderTile({
    required this.event,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('EEE, MMM d, yyyy');
    final effectiveStatus = event.effectiveStatus;
    final statusColor = _statusColor(context, effectiveStatus);
    final infoColor = AppTheme.dynamicInfoAccent(context);
    final hasEventName = event.name != null && event.name!.trim().isNotEmpty;

    return ScaleTapWrapper(
      onTap: onTap,
      pressedScale: 0.98,
      enableHaptics: false,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: AppTheme.adaptiveCardDecoration(
            context,
            radius: AppTheme.radiusMedium,
          ),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 56,
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      DateFormat('MMM').format(event.eventDate).toUpperCase(),
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: statusColor,
                        letterSpacing: 0.5,
                      ),
                    ),
                    Text(
                      '${event.eventDate.day}',
                      style: GoogleFonts.inter(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: statusColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasEventName
                          ? event.name!.trim()
                          : dateFormat.format(event.eventDate),
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (hasEventName) ...[
                      const SizedBox(height: 2),
                      Text(
                        dateFormat.format(event.eventDate),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppTheme.dynamicTextSecondary(context),
                            ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        _infoChip(
                          context,
                          effectiveStatus.displayName,
                          color: statusColor,
                          icon: _statusIcon(effectiveStatus),
                        ),
                        if (event.beneficiaryCount > 0) ...[
                          const SizedBox(width: 6),
                          _infoChip(
                            context,
                            '${event.beneficiaryCount} served',
                            color: infoColor,
                            icon: Icons.groups_outlined,
                          ),
                        ],
                        if (event.location != null &&
                            event.location!.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          Flexible(
                            child: _infoChip(
                              context,
                              event.location!,
                              color: AppTheme.dynamicTextSecondary(context),
                              icon: Icons.location_on_outlined,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: AppTheme.dynamicTextHint(context),
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoChip(
    BuildContext context,
    String label, {
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: color,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Color _statusColor(BuildContext context, EventStatus status) {
    switch (status) {
      case EventStatus.upcoming:
        return AppTheme.dynamicPrimary(context);
      case EventStatus.completed:
        return AppTheme.dynamicTertiary(context);
      case EventStatus.cancelled:
        return AppTheme.dynamicError(context);
    }
  }

  IconData _statusIcon(EventStatus status) {
    switch (status) {
      case EventStatus.upcoming:
        return Icons.schedule;
      case EventStatus.completed:
        return Icons.check_circle_outline;
      case EventStatus.cancelled:
        return Icons.cancel_outlined;
    }
  }
}
