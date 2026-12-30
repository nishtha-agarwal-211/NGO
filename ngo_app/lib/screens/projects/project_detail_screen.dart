import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../config/theme.dart';
import '../../models/project.dart';
import '../../models/event.dart';
import '../../models/enums.dart';
import '../../services/auth_service.dart';
import '../../services/project_service.dart';
import '../../services/event_service.dart';
import '../../utils/error_utils.dart';

/// Project detail screen with events list and recurrence info.
class ProjectDetailScreen extends ConsumerWidget {
  final String projectId;

  const ProjectDetailScreen({super.key, required this.projectId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projectAsync = ref.watch(projectDetailProvider(projectId));
    final eventsAsync = ref.watch(projectEventsProvider(projectId));
    final isAdmin = ref.watch(isAdminProvider).value ?? false;

    return Scaffold(
      body: projectAsync.when(
        data: (project) {
          if (project == null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.folder_off_outlined,
                    size: 64,
                    color: AppTheme.textHint,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Project not found',
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: () => context.pop(),
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('Go Back'),
                  ),
                ],
              ),
            );
          }
          return _ProjectDetailBody(
            project: project,
            eventsAsync: eventsAsync,
            isAdmin: isAdmin,
            onDelete: () => _deleteProject(context, ref, project),
            onGenerateEvents: () => _generateEvents(context, ref, project),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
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
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/events/add?projectId=$projectId'),
              icon: const Icon(Icons.add),
              label: const Text('Add Event'),
            )
          : null,
    );
  }

  Future<void> _generateEvents(
    BuildContext context,
    WidgetRef ref,
    Project project,
  ) async {
    try {
      final created = await ref
          .read(eventServiceProvider)
          .generateRecurringEvents(project.id, weeksAhead: 4);
      ref.invalidate(projectEventsProvider(project.id));
      ref.invalidate(upcomingEventsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              created > 0
                  ? 'Generated $created upcoming event(s)'
                  : 'All upcoming events already exist',
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ErrorUtils.showErrorSnackBar(context, e);
      }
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete Project?'),
        content: Text(
          'Are you sure you want to delete "${project.name}"? This will hide the project from active lists.',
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

class _ProjectDetailBody extends StatelessWidget {
  final Project project;
  final AsyncValue<List<Event>> eventsAsync;
  final bool isAdmin;
  final VoidCallback onDelete;
  final VoidCallback onGenerateEvents;

  const _ProjectDetailBody({
    required this.project,
    required this.eventsAsync,
    required this.isAdmin,
    required this.onDelete,
    required this.onGenerateEvents,
  });

  Color get _statusColor {
    switch (project.status) {
      case ProjectStatus.active:
        return AppTheme.statusActiveColor;
      case ProjectStatus.completed:
        return AppTheme.primaryColor;
      case ProjectStatus.paused:
        return AppTheme.warningColor;
    }
  }

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        SliverAppBar(
          expandedHeight: 190,
          pinned: true,
          backgroundColor: _statusColor,
          foregroundColor: AppTheme.textOnGradient,
          actions: isAdmin
              ? [
                  IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () =>
                        context.push('/projects/${project.id}/edit'),
                  ),
                  PopupMenuButton<String>(
                    onSelected: (v) {
                      if (v == 'delete') onDelete();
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
                ]
              : null,
          flexibleSpace: FlexibleSpaceBar(
            background: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [_statusColor, _statusColor.withValues(alpha: 0.7)],
                ),
              ),
              child: SafeArea(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(height: 40),
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: AppTheme.textOnGradient.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(
                        project.isRecurring ? Icons.repeat : Icons.trending_up,
                        color: AppTheme.textOnGradient,
                        size: 28,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      project.name,
                      style: GoogleFonts.inter(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textOnGradient,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    if (isAdmin) ...[
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.textOnGradient.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${project.status.displayName} · ${project.type.displayName}',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: AppTheme.textOnGradient,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 20),
                if (isAdmin && project.isRecurring) ...[
                  _buildSectionHeader(context, 'Recurrence'),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: AppTheme.adaptiveCardDecoration(
                      context,
                      radius: AppTheme.radiusLarge,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppTheme.dynamicPrimary(context)
                                .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.repeat,
                            color: AppTheme.dynamicPrimary(context),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            project.recurrenceSummary.isNotEmpty
                                ? project.recurrenceSummary
                                : 'Recurring schedule',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        if (project.recurrenceDayOfWeek != null)
                          TextButton.icon(
                            onPressed: onGenerateEvents,
                            icon: const Icon(Icons.auto_awesome, size: 16),
                            label: const Text('Generate 4w'),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
                _buildSectionHeader(context, 'Events'),
                const SizedBox(height: 12),
                _buildEventsList(context),
                const SizedBox(height: 100),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Text(
      title,
      style: GoogleFonts.inter(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: AppTheme.dynamicTextPrimary(context),
      ),
    );
  }

  Widget _buildEventsList(BuildContext context) {
    return eventsAsync.when(
      data: (events) {
        if (events.isEmpty) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: AppTheme.adaptiveCardDecoration(
              context,
              radius: AppTheme.radiusLarge,
            ),
            child: Column(
              children: [
                Icon(
                  Icons.event_busy_outlined,
                  size: 36,
                  color: AppTheme.dynamicTextHint(context),
                ),
                const SizedBox(height: 8),
                Text(
                  'No events yet',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: AppTheme.dynamicTextSecondary(context),
                  ),
                ),
              ],
            ),
          );
        }

        final dateFormat = DateFormat('EEE, MMM d, yyyy');
        return Column(
          children: events.map((event) {
            final hasName = event.name != null && event.name!.trim().isNotEmpty;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                onTap: () => context.push('/events/${event.id}'),
                borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: AppTheme.adaptiveCardDecoration(
                    context,
                    radius: AppTheme.radiusMedium,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        event.isUpcoming
                            ? Icons.schedule
                            : Icons.check_circle_outline,
                        color: event.isUpcoming
                            ? AppTheme.dynamicPrimary(context)
                            : AppTheme.dynamicTertiary(context),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              hasName
                                  ? event.name!.trim()
                                  : dateFormat.format(event.eventDate),
                              style: GoogleFonts.inter(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                            if (hasName)
                              Text(
                                dateFormat.format(event.eventDate),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            if (event.location != null &&
                                event.location!.isNotEmpty)
                              Text(
                                event.location!,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                      if (event.beneficiaryCount > 0)
                        Text(
                          '${event.beneficiaryCount} served',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.dynamicInfoAccent(context),
                          ),
                        ),
                      const SizedBox(width: 4),
                      const Icon(Icons.chevron_right, size: 18),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Text(ErrorUtils.friendlyMessage(e)),
    );
  }
}
