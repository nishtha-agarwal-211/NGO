import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/constants.dart';
import '../../config/theme.dart';
import '../../models/event.dart';
import '../../models/event_volunteer.dart';
import '../../models/donation.dart';
import '../../models/donor.dart';
import '../../models/enums.dart';
import '../../models/news_item.dart';
import '../../services/event_service.dart';
import '../../services/news_service.dart';
import '../../services/project_service.dart';
import '../../services/auth_service.dart';
import '../../services/donor_service.dart';
import '../../utils/error_utils.dart';
import '../../widgets/volunteer_picker.dart';

/// Full event detail screen (PRD v2.0 F03):
/// - Viewers see only project name, event date, location, beneficiary count, and photos/videos link.
/// - Admin sees volunteers & hours, donations (with inline donor create/link), expenses,
///   admin-only Google Sheet links (`event_sheet`), and internal notes.
class EventDetailScreen extends ConsumerWidget {
  final String eventId;

  const EventDetailScreen({super.key, required this.eventId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eventAsync = ref.watch(eventDetailProvider(eventId));
    final isAdminAsync = ref.watch(isAdminProvider);

    return eventAsync.when(
      data: (event) {
        if (event == null) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(
              child: Text(
                'Event not found',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
          );
        }
        return _EventDetailBody(
          event: event,
          isAdmin: isAdminAsync.value ?? false,
        );
      },
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: Center(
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
                  onPressed: () => ref.invalidate(eventDetailProvider(eventId)),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EventDetailBody extends ConsumerStatefulWidget {
  final Event event;
  final bool isAdmin;

  const _EventDetailBody({required this.event, required this.isAdmin});

  @override
  ConsumerState<_EventDetailBody> createState() => _EventDetailBodyState();
}

class _EventDetailBodyState extends ConsumerState<_EventDetailBody> {
  final _dateFormat = DateFormat('EEEE, MMM d, yyyy');

  @override
  Widget build(BuildContext context) {
    final volunteersAsync = widget.isAdmin
        ? ref.watch(eventVolunteersProvider(widget.event.id))
        : const AsyncData(<EventVolunteer>[]);
    final donationsAsync = widget.isAdmin
        ? ref.watch(eventDonationsProvider(widget.event.id))
        : const AsyncData(<Donation>[]);
    final expensesAsync = widget.isAdmin
        ? ref.watch(eventExpensesProvider(widget.event.id))
        : const AsyncData(<EventExpense>[]);
    final sheetsAsync = widget.isAdmin
        ? ref.watch(eventSheetsProvider(widget.event.id))
        : const AsyncData(<EventSheet>[]);
    final eventNewsAsync = ref.watch(eventNewsProvider(widget.event.id));

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // ─── App Bar ──────────────────────────────────────────
          SliverAppBar(
            expandedHeight: 170,
            pinned: true,
            foregroundColor: Colors.white,
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsetsDirectional.only(
                start: 20,
                end: 20,
                bottom: 16,
              ),
              title: Text(
                widget.event.name != null && widget.event.name!.trim().isNotEmpty
                    ? widget.event.name!.trim()
                    : (widget.event.projectName ?? widget.event.displayTitle),
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              background: Container(
                decoration: const BoxDecoration(
                  gradient: AppTheme.primaryGradient,
                ),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(height: 16),
                        Icon(
                          widget.event.isUpcoming
                              ? Icons.schedule
                              : Icons.check_circle_outline,
                          size: 38,
                          color: Colors.white.withValues(alpha: 0.95),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusMedium),
                          ),
                          child: Text(
                            widget.event.formatDateRange(_dateFormat),
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            actions: widget.isAdmin
                ? [
                    IconButton(
                      icon: const Icon(Icons.edit_outlined),
                      tooltip: 'Edit Event',
                      onPressed: () =>
                          context.push('/events/${widget.event.id}/edit'),
                    ),
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.more_vert),
                      onSelected: _handleMenuAction,
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(Icons.delete_outline,
                                  color: AppTheme.errorColor, size: 20),
                              SizedBox(width: 8),
                              Text(
                                'Delete Event',
                                style: TextStyle(color: AppTheme.errorColor),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ]
                : null,
          ),

          // ─── Content ──────────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Event Summary Card (Permitted for both Admin and Viewer)
                  _buildInfoCard(context),
                  const SizedBox(height: 20),

                  // Photos & Videos button (Permitted for both Admin and Viewer)
                  _buildSectionButton(
                    context,
                    icon: Icons.photo_library_outlined,
                    label: 'View Event Photos & Videos',
                    color: AppTheme.secondaryColor,
                    onTap: () =>
                        context.push('/events/${widget.event.id}/photos'),
                  ),

                  // News & Press Coverage (Permitted for both Admin and Viewer)
                  eventNewsAsync.when(
                    data: (newsItems) {
                      if (newsItems.isEmpty) return const SizedBox.shrink();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 20),
                          _buildSectionHeader(
                            context,
                            'News & Press Coverage',
                            Icons.newspaper_outlined,
                          ),
                          const SizedBox(height: 8),
                          _buildEventNewsList(context, newsItems),
                        ],
                      );
                    },
                    loading: () => const SizedBox.shrink(),
                    error: (_, __) => const SizedBox.shrink(),
                  ),

                  // Approved public donor names (Permitted for both Admin and Viewer — names only, never amounts)
                  if (widget.event.publicDonorNames.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _buildSectionHeader(
                      context,
                      'Donors',
                      Icons.volunteer_activism_outlined,
                    ),
                    const SizedBox(height: 8),
                    _buildPublicDonorsCard(context),
                  ],

                  // Admin-only sections below
                  if (widget.isAdmin) ...[
                    const SizedBox(height: 20),
                    _buildAdminStatsRow(
                      context,
                      volunteersAsync,
                      donationsAsync,
                      expensesAsync,
                    ),
                    const SizedBox(height: 24),

                    // Donor Spreadsheet Links (F03 admin-only)
                    _buildSectionHeader(
                      context,
                      'Donor Spreadsheet Links',
                      Icons.table_chart_outlined,
                      trailing: TextButton.icon(
                        onPressed: _showAddSheetDialog,
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Add Link'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    sheetsAsync.when(
                      data: (sheets) => _buildSheetsList(context, sheets),
                      loading: () => const Center(
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      error: (e, _) => Text(ErrorUtils.friendlyMessage(e)),
                    ),
                    const SizedBox(height: 24),

                    // Volunteers Section
                    _buildSectionHeader(
                      context,
                      'Volunteers & Hours',
                      Icons.people_outline,
                      trailing: TextButton.icon(
                        onPressed: () => _showAddVolunteerSheet(
                          volunteersAsync.value ?? [],
                        ),
                        icon: const Icon(Icons.person_add_alt_1, size: 18),
                        label: const Text('Add'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    volunteersAsync.when(
                      data: (volunteers) =>
                          _buildVolunteersList(context, volunteers),
                      loading: () => const Center(
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      error: (e, _) => Text(ErrorUtils.friendlyMessage(e)),
                    ),
                    const SizedBox(height: 24),

                    // Donations Section
                    _buildSectionHeader(
                      context,
                      'Donations',
                      Icons.volunteer_activism_outlined,
                      trailing: TextButton.icon(
                        onPressed: _showLogDonationSheet,
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Log'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    donationsAsync.when(
                      data: (donations) =>
                          _buildDonationsList(context, donations),
                      loading: () => const Center(
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      error: (e, _) => Text(ErrorUtils.friendlyMessage(e)),
                    ),
                    const SizedBox(height: 24),

                    // Expenses Section
                    _buildSectionHeader(
                      context,
                      'Expenses',
                      Icons.receipt_long_outlined,
                      trailing: TextButton.icon(
                        onPressed: _showAddExpenseDialog,
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Add'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    expensesAsync.when(
                      data: (expenses) =>
                          _buildExpensesList(context, expenses),
                      loading: () => const Center(
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      error: (e, _) => Text(ErrorUtils.friendlyMessage(e)),
                    ),
                    const SizedBox(height: 24),

                    // Internal Notes
                    if (widget.event.notes != null &&
                        widget.event.notes!.isNotEmpty) ...[
                      _buildSectionHeader(
                        context,
                        'Internal Notes',
                        Icons.notes_outlined,
                      ),
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: AppTheme.adaptiveCardDecoration(
                          context,
                          radius: AppTheme.radiusMedium,
                        ),
                        child: Text(
                          widget.event.notes!,
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(height: 1.5),
                        ),
                      ),
                    ],
                  ],

                  const SizedBox(height: 80),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.adaptiveCardDecoration(
        context,
        radius: AppTheme.radiusLarge,
      ),
      child: Column(
        children: [
          if (widget.event.name != null && widget.event.name!.trim().isNotEmpty)
            _infoRow(
              Icons.event_note_outlined,
              'Event Name',
              widget.event.name!.trim(),
            ),
          if (widget.event.projectName != null)
            _infoRow(
              Icons.folder_outlined,
              'Project',
              widget.event.projectName!,
            ),
          _infoRow(
            Icons.calendar_today_outlined,
            widget.event.isOneDay ? 'Date' : 'Dates',
            widget.event.formatDateRange(_dateFormat),
          ),
          if (widget.event.location != null &&
              widget.event.location!.isNotEmpty)
            _infoRow(
              Icons.location_on_outlined,
              'Location',
              widget.event.location!,
            ),
          _infoRow(
            Icons.groups_outlined,
            'Beneficiaries Served',
            '${widget.event.beneficiaryCount}',
          ),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 18, color: AppTheme.dynamicPrimary(context)),
          ),
          const SizedBox(width: 12),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppTheme.dynamicTextSecondary(context),
                ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAdminStatsRow(
    BuildContext context,
    AsyncValue<List<EventVolunteer>> volunteersAsync,
    AsyncValue<List<Donation>> donationsAsync,
    AsyncValue<List<EventExpense>> expensesAsync,
  ) {
    final volunteers = volunteersAsync.value ?? [];
    final totalHours = volunteers.fold<double>(0, (sum, v) => sum + v.hours);
    final totalDonations = (donationsAsync.value ?? [])
        .where((d) => d.donationType == DonationType.cash && d.amount != null)
        .fold<double>(0, (sum, d) => sum + d.amount!);
    final totalExpenses = (expensesAsync.value ?? [])
        .fold<double>(0, (sum, e) => sum + e.amount);

    return Row(
      children: [
        Expanded(
          child: _statTile(
            context,
            'Volunteers',
            '${volunteers.length} (${totalHours.toStringAsFixed(totalHours == totalHours.roundToDouble() ? 0 : 1)}h)',
            AppTheme.dynamicInfoAccent(context),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _statTile(
            context,
            'Donations',
            '₹${totalDonations.toStringAsFixed(0)}',
            AppTheme.dynamicTertiary(context),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _statTile(
            context,
            'Expenses',
            '₹${totalExpenses.toStringAsFixed(0)}',
            AppTheme.dynamicWarning(context),
          ),
        ),
      ],
    );
  }

  Widget _statTile(
    BuildContext context,
    String label,
    String value,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: AppTheme.adaptiveCardDecoration(
        context,
        radius: AppTheme.radiusMedium,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: GoogleFonts.inter(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: color,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildSectionButton(
    BuildContext context, {
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton.icon(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
          ),
        ),
        icon: Icon(icon),
        label: Text(label),
      ),
    );
  }

  Widget _buildSectionHeader(
    BuildContext context,
    String title,
    IconData icon, {
    Widget? trailing,
  }) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppTheme.dynamicPrimary(context)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
        ),
        if (trailing != null) trailing,
      ],
    );
  }

  Widget _buildSheetsList(BuildContext context, List<EventSheet> sheets) {
    if (sheets.isEmpty) {
      return _emptyCard(context, 'No donor spreadsheet links saved');
    }
    return Column(
      children: sheets.map((sheet) {
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: const Icon(Icons.table_chart, color: AppTheme.successColor),
            title: Text(sheet.displayTitle),
            subtitle: Text(
              sheet.sheetUrl,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.open_in_new),
                  tooltip: 'Open Sheet',
                  onPressed: () => _openUrl(sheet.sheetUrl),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: AppTheme.errorColor),
                  tooltip: 'Remove',
                  onPressed: () async {
                    await ref
                        .read(eventServiceProvider)
                        .deleteEventSheet(sheet.id);
                    ref.invalidate(eventSheetsProvider(widget.event.id));
                  },
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildVolunteersList(
    BuildContext context,
    List<EventVolunteer> volunteers,
  ) {
    if (volunteers.isEmpty) {
      return _emptyCard(context, 'No volunteers recorded yet');
    }
    return Column(
      children: volunteers.map((v) {
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: AppTheme.infoAccent.withValues(alpha: 0.15),
              child: Text(
                v.displayName.isNotEmpty
                    ? v.displayName[0].toUpperCase()
                    : '?',
                style: const TextStyle(
                  color: AppTheme.infoAccent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            title: Text(v.displayName),
            subtitle: Text(
              [
                v.displayHours,
                if (v.role != null && v.role!.isNotEmpty) v.role!,
              ].join(' · '),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  onPressed: () => _showEditVolunteerDialog(v),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 20,
                    color: AppTheme.errorColor,
                  ),
                  onPressed: () async {
                    await ref
                        .read(eventServiceProvider)
                        .removeVolunteer(v.id);
                    ref.invalidate(eventVolunteersProvider(widget.event.id));
                  },
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildEventNewsList(BuildContext context, List<NewsItem> newsItems) {
    final shortDate = DateFormat('MMM d, yyyy');

    return Column(
      children: newsItems.map((item) {
        final thumbUrl = item.clippingImageUrl ?? item.youtubeThumbnailUrl;
        final Color typeColor = switch (item.type) {
          NewsType.video => AppTheme.videoIndicatorColor,
          NewsType.clipping => AppTheme.secondaryDark,
          NewsType.article => AppTheme.dynamicInfoAccent(context),
        };
        final IconData typeIcon = switch (item.type) {
          NewsType.video => Icons.play_circle_outline,
          NewsType.clipping => Icons.newspaper_outlined,
          NewsType.article => Icons.article_outlined,
        };

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: AppTheme.adaptiveCardDecoration(
            context,
            radius: AppTheme.radiusMedium,
          ),
          child: ListTile(
            onTap: () => context.push('/news/${item.id}'),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 6,
            ),
            leading: ClipRRect(
              borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
              child: Container(
                width: 52,
                height: 52,
                color: typeColor.withValues(alpha: 0.12),
                child: thumbUrl != null && thumbUrl.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: thumbUrl,
                        fit: BoxFit.cover,
                        memCacheWidth: AppConstants.avatarCachePx,
                        memCacheHeight: AppConstants.avatarCachePx,
                        placeholder: (_, __) => Icon(typeIcon, color: typeColor),
                        errorWidget: (_, __, ___) =>
                            Icon(typeIcon, color: typeColor),
                      )
                    : Icon(typeIcon, color: typeColor),
              ),
            ),
            title: Text(
              item.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                '${item.type.displayName} · ${item.source} · ${shortDate.format(item.publishedDate)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.dynamicTextSecondary(context),
                ),
              ),
            ),
            trailing: Icon(
              Icons.chevron_right,
              color: AppTheme.dynamicTextSecondary(context),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildPublicDonorsCard(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: AppTheme.adaptiveCardDecoration(
        context,
        radius: AppTheme.radiusMedium,
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: widget.event.publicDonorNames.map((name) {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppTheme.successColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.volunteer_activism,
                  size: 14,
                  color: AppTheme.successColor,
                ),
                const SizedBox(width: 6),
                Text(
                  name,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.dynamicTextPrimary(context),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildDonationsList(BuildContext context, List<Donation> donations) {
    if (donations.isEmpty) {
      return _emptyCard(context, 'No donations logged for this event');
    }
    return Column(
      children: donations.map((d) {
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: const Icon(
              Icons.volunteer_activism,
              color: AppTheme.successColor,
            ),
            title: Text(d.donorName ?? 'Donor'),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${d.donationType.displayName} · ${d.displayValue}'),
                const SizedBox(height: 2),
                Text(
                  d.showDonorPublicly
                      ? 'Name visible publicly'
                      : 'Name hidden from viewers',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: d.showDonorPublicly
                        ? AppTheme.successColor
                        : AppTheme.dynamicTextHint(context),
                  ),
                ),
              ],
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: Icon(
                    d.showDonorPublicly
                        ? Icons.visibility
                        : Icons.visibility_off_outlined,
                    color: d.showDonorPublicly
                        ? AppTheme.successColor
                        : AppTheme.dynamicTextHint(context),
                  ),
                  tooltip: d.showDonorPublicly
                      ? 'Hide donor name from viewers'
                      : 'Approve donor name for public view',
                  onPressed: () async {
                    try {
                      await ref
                          .read(eventServiceProvider)
                          .setDonationPublicVisibility(
                            d.id,
                            !d.showDonorPublicly,
                          );
                      ref.invalidate(eventDonationsProvider(widget.event.id));
                      ref.invalidate(eventDetailProvider(widget.event.id));
                      ref.invalidate(upcomingEventsProvider);
                    } catch (e) {
                      if (context.mounted) {
                        ErrorUtils.showErrorSnackBar(context, e);
                      }
                    }
                  },
                ),
                IconButton(
                  icon: const Icon(
                    Icons.delete_outline,
                    color: AppTheme.errorColor,
                  ),
                  onPressed: () async {
                    await ref.read(eventServiceProvider).deleteDonation(d.id);
                    ref.invalidate(eventDonationsProvider(widget.event.id));
                    ref.invalidate(eventDetailProvider(widget.event.id));
                    ref.invalidate(upcomingEventsProvider);
                  },
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildExpensesList(
    BuildContext context,
    List<EventExpense> expenses,
  ) {
    if (expenses.isEmpty) {
      return _emptyCard(context, 'No expenses recorded yet');
    }
    return Column(
      children: expenses.map((e) {
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: const Icon(
              Icons.receipt_long,
              color: AppTheme.warningColor,
            ),
            title: Text(e.description),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  e.displayAmount,
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w700,
                    color: AppTheme.warningColor,
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.delete_outline,
                    color: AppTheme.errorColor,
                  ),
                  onPressed: () async {
                    await ref.read(eventServiceProvider).deleteExpense(e.id);
                    ref.invalidate(eventExpensesProvider(widget.event.id));
                  },
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _emptyCard(BuildContext context, String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.adaptiveCardDecoration(
        context,
        radius: AppTheme.radiusMedium,
      ),
      child: Text(
        message,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: AppTheme.dynamicTextSecondary(context),
            ),
      ),
    );
  }

  // ─── Actions & Dialogs ────────────────────────────────────────

  Future<void> _openUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || !(uri.isScheme('http') || uri.isScheme('https'))) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Invalid spreadsheet URL')),
        );
      }
      return;
    }
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open spreadsheet link')),
      );
    }
  }

  Future<void> _handleMenuAction(String value) async {
    if (value != 'delete') return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Event?'),
        content: const Text(
          'Are you sure you want to delete this event?',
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
    if (confirmed == true && mounted) {
      try {
        await ref.read(eventServiceProvider).deleteEvent(widget.event.id);
        ref.invalidate(projectEventsProvider(widget.event.projectId));
        ref.invalidate(upcomingEventsProvider);
        if (mounted) context.pop();
      } catch (e) {
        if (mounted) ErrorUtils.showErrorSnackBar(context, e);
      }
    }
  }

  Future<void> _showAddSheetDialog() async {
    final urlController = TextEditingController();
    final titleController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Donor Spreadsheet Link'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: titleController,
                decoration: const InputDecoration(
                  labelText: 'Title (optional)',
                  hintText: 'e.g., Wednesday Drive Donor Sheet',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: urlController,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'Google Sheet URL *',
                  hintText: 'https://docs.google.com/spreadsheets/...',
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'URL is required';
                  }
                  final uri = Uri.tryParse(v.trim());
                  if (uri == null ||
                      !(uri.isScheme('http') || uri.isScheme('https'))) {
                    return 'Enter a valid http/https URL';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              try {
                final now = DateTime.now();
                await ref.read(eventServiceProvider).addEventSheet(
                      EventSheet(
                        id: '',
                        eventId: widget.event.id,
                        sheetUrl: urlController.text.trim(),
                        title: titleController.text.trim().isEmpty
                            ? null
                            : titleController.text.trim(),
                        createdAt: now,
                        updatedAt: now,
                      ),
                    );
                ref.invalidate(eventSheetsProvider(widget.event.id));
                if (ctx.mounted) Navigator.pop(ctx);
              } catch (e) {
                if (mounted) ErrorUtils.showErrorSnackBar(context, e);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddVolunteerSheet(List<EventVolunteer> existing) async {
    final excludeIds = existing.map((v) => v.memberId).toSet();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: VolunteerPicker(
          excludeMemberIds: excludeIds,
          onMemberSelected: (memberId, memberName, hours, role) async {
            try {
              await ref.read(eventServiceProvider).addMemberVolunteer(
                    widget.event.id,
                    memberId,
                    hours: hours,
                    role: role,
                  );
              ref.invalidate(eventVolunteersProvider(widget.event.id));
              if (ctx.mounted) Navigator.pop(ctx);
            } catch (e) {
              if (mounted) ErrorUtils.showErrorSnackBar(context, e);
            }
          },
        ),
      ),
    );
  }

  Future<void> _showEditVolunteerDialog(EventVolunteer volunteer) async {
    final hoursController =
        TextEditingController(text: volunteer.hours.toString());
    final roleController = TextEditingController(text: volunteer.role ?? '');

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Edit ${volunteer.displayName}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: hoursController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Hours'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: roleController,
              decoration: const InputDecoration(labelText: 'Role (optional)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final hours =
                  double.tryParse(hoursController.text.trim()) ?? 0;
              try {
                await ref.read(eventServiceProvider).updateVolunteer(
                      volunteer.id,
                      hours: hours < 0 ? 0 : hours,
                      role: roleController.text.trim().isEmpty
                          ? null
                          : roleController.text.trim(),
                    );
                ref.invalidate(eventVolunteersProvider(widget.event.id));
                if (ctx.mounted) Navigator.pop(ctx);
              } catch (e) {
                if (mounted) ErrorUtils.showErrorSnackBar(context, e);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddExpenseDialog() async {
    final descController = TextEditingController();
    final amountController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Expense'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: descController,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Description *'),
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Description is required'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: amountController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Amount (₹) *',
                ),
                validator: (v) {
                  final amt = double.tryParse(v?.trim() ?? '');
                  if (amt == null || amt < 0) return 'Enter valid amount';
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              try {
                final now = DateTime.now();
                await ref.read(eventServiceProvider).addExpense(
                      EventExpense(
                        id: '',
                        eventId: widget.event.id,
                        description: descController.text.trim(),
                        amount: double.parse(amountController.text.trim()),
                        createdAt: now,
                        updatedAt: now,
                      ),
                    );
                ref.invalidate(eventExpensesProvider(widget.event.id));
                if (ctx.mounted) Navigator.pop(ctx);
              } catch (e) {
                if (mounted) ErrorUtils.showErrorSnackBar(context, e);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _showLogDonationSheet() async {
    final donors = await ref
        .read(donorServiceProvider)
        .getDonors();
    if (!mounted) return;

    String? selectedDonorId = donors.isNotEmpty ? donors.first.id : null;
    bool createNewDonor = donors.isEmpty;
    final newDonorNameController = TextEditingController();
    final newDonorMobileController = TextEditingController();
    final amountController = TextEditingController();
    final descController = TextEditingController();
    DonationType type = DonationType.cash;
    bool showDonorPublicly = false;
    final formKey = GlobalKey<FormState>();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Log Event Donation',
                          style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => setSheetState(
                          () => createNewDonor = !createNewDonor,
                        ),
                        child: Text(
                          createNewDonor ? 'Select Existing' : '+ New Donor',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (createNewDonor) ...[
                    TextFormField(
                      controller: newDonorNameController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Donor Name *',
                      ),
                      validator: (v) => createNewDonor &&
                              (v == null || v.trim().isEmpty)
                          ? 'Donor name is required'
                          : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: newDonorMobileController,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Donor Mobile *',
                      ),
                      validator: (v) => createNewDonor &&
                              (v == null || v.trim().isEmpty)
                          ? 'Mobile is required'
                          : null,
                    ),
                  ] else ...[
                    DropdownButtonFormField<String>(
                      value: selectedDonorId,
                      decoration: const InputDecoration(labelText: 'Donor *'),
                      items: donors
                          .map(
                            (d) => DropdownMenuItem(
                              value: d.id,
                              child: Text('${d.name} (${d.mobile})'),
                            ),
                          )
                          .toList(),
                      onChanged: (v) =>
                          setSheetState(() => selectedDonorId = v),
                      validator: (v) =>
                          !createNewDonor && (v == null || v.isEmpty)
                              ? 'Select a donor'
                              : null,
                    ),
                  ],
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: DonationType.values.map((t) {
                      return ChoiceChip(
                        label: Text(t.displayName),
                        selected: type == t,
                        onSelected: (_) => setSheetState(() => type = t),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  if (type == DonationType.cash)
                    TextFormField(
                      controller: amountController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Amount (₹) *',
                      ),
                      validator: (v) {
                        if (type != DonationType.cash) return null;
                        final amt = double.tryParse(v?.trim() ?? '');
                        if (amt == null || amt <= 0) {
                          return 'Enter valid amount';
                        }
                        return null;
                      },
                    )
                  else
                    TextFormField(
                      controller: descController,
                      decoration: const InputDecoration(
                        labelText: 'Description *',
                      ),
                      validator: (v) => type != DonationType.cash &&
                              (v == null || v.trim().isEmpty)
                          ? 'Description is required'
                          : null,
                    ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Show donor name publicly'),
                    subtitle: const Text(
                      'Only the donor name will be visible to everyone (amount stays private)',
                    ),
                    value: showDonorPublicly,
                    onChanged: (val) =>
                        setSheetState(() => showDonorPublicly = val),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () async {
                        if (!formKey.currentState!.validate()) return;
                        try {
                          String donorId = selectedDonorId ?? '';
                          if (createNewDonor) {
                            final mobile =
                                newDonorMobileController.text.trim();
                            final donorService =
                                ref.read(donorServiceProvider);
                            final existing =
                                await donorService.findByMobile(mobile);
                            if (existing != null) {
                              if (ctx.mounted) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'A donor with mobile $mobile already exists (${existing.name}). Linked to existing donor.',
                                    ),
                                  ),
                                );
                              }
                              donorId = existing.id;
                            } else {
                              final now = DateTime.now();
                              final created = await donorService.createDonor(
                                Donor(
                                  id: '',
                                  name: newDonorNameController.text.trim(),
                                  mobile: mobile,
                                  createdAt: now,
                                  updatedAt: now,
                                ),
                              );
                              donorId = created.id;
                              ref.invalidate(donorListProvider);
                            }
                          }

                          final now = DateTime.now();
                          await ref
                              .read(eventServiceProvider)
                              .logEventDonation(
                                Donation(
                                  id: '',
                                  donorId: donorId,
                                  donationDate: widget.event.eventDate,
                                  donationType: type,
                                  amount: type == DonationType.cash
                                      ? double.parse(
                                          amountController.text.trim(),
                                        )
                                      : null,
                                  itemDescription: type != DonationType.cash
                                      ? descController.text.trim()
                                      : null,
                                  projectId: widget.event.projectId,
                                  eventId: widget.event.id,
                                  showDonorPublicly: showDonorPublicly,
                                  createdAt: now,
                                  updatedAt: now,
                                ),
                              );

                          ref.invalidate(
                            eventDonationsProvider(widget.event.id),
                          );
                          ref.invalidate(eventDetailProvider(widget.event.id));
                          ref.invalidate(upcomingEventsProvider);
                          if (ctx.mounted) Navigator.pop(ctx);
                        } catch (e) {
                          if (mounted) ErrorUtils.showErrorSnackBar(context, e);
                        }
                      },
                      child: const Text('Save Donation'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
