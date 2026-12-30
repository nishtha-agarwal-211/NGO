import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../config/constants.dart';
import '../../config/router.dart';
import '../../config/theme.dart';
import '../../models/enums.dart';
import '../../models/event.dart';
import '../../models/member.dart';
import '../../services/auth_service.dart';
import '../../services/dashboard_service.dart';
import '../../services/event_service.dart';
import '../../services/member_service.dart';
import '../../services/news_service.dart';
import '../../widgets/scale_tap_wrapper.dart';
import '../../widgets/shimmer_widgets.dart';

/// Dashboard screen (PRD v2.0 F06) — shows live summary metrics,
/// upcoming events, 7-day celebrations (admin-only), and recent press coverage.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(isAdminProvider).value ?? false;
    final profilePhotoUrl = ref.watch(userProfileProvider).value?.photoUrl;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppTheme.secondaryColor.withValues(alpha: 0.5),
                  width: 1.5,
                ),
              ),
              child: ClipOval(
                child: Image.asset(
                  'assets/images/logo.jpg',
                  width: 36,
                  height: 36,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'श्री श्याम सेवा समिति',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                ),
                Text(
                  _greeting(),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppTheme.dynamicTextSecondary(context),
                        fontSize: 11,
                      ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_month_outlined),
            onPressed: () => context.push(AppRoutes.calendar),
            tooltip: 'Calendar',
          ),
          IconButton(
            icon: _buildProfileActionIcon(context, profilePhotoUrl),
            onPressed: () => context.push(AppRoutes.profile),
            tooltip: 'My Profile',
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(userProfileProvider);
          ref.invalidate(dashboardStatsProvider);
          ref.invalidate(upcomingEventsProvider);
          ref.invalidate(recentNewsProvider);
          ref.invalidate(upcomingBirthdaysProvider);
          ref.invalidate(upcomingAnniversariesProvider);
        },
        child: ListView(
          padding: const EdgeInsets.only(bottom: AppTheme.spacingXXL),
          children: [
            const SizedBox(height: AppTheme.spacingSM),

            // Command Center Stats grid
            _StatsGrid(isAdmin: isAdmin),
            const SizedBox(height: AppTheme.spacingLG),

            // Upcoming Events
            _SectionHeader(
              title: 'Upcoming Events',
              icon: Icons.event,
              actionLabel: 'Calendar',
              onAction: () => context.push(AppRoutes.calendar),
            ),
            _UpcomingEventsSection(),
            const SizedBox(height: AppTheme.spacingLG),

            // 7-Day Celebrations (visible to all signed-in users)
            _SectionHeader(
              title: '7-Day Celebrations',
              icon: Icons.celebration_outlined,
              actionLabel: 'All Members',
              onAction: () => context.go(AppRoutes.members),
            ),
            _UpcomingCelebrationsSection(),
            const SizedBox(height: AppTheme.spacingLG),

            // Recent Press
            _SectionHeader(
              title: 'Recent Press',
              icon: Icons.newspaper_outlined,
              actionLabel: 'All Press',
              onAction: () => context.go(AppRoutes.news),
            ),
            _RecentNewsSection(),
          ],
        ),
      ),
    );
  }

  static Widget _buildProfileActionIcon(BuildContext context, String? photoUrl) {
    if (photoUrl == null || photoUrl.isEmpty) {
      return const Icon(Icons.account_circle_outlined);
    }

    return CachedNetworkImage(
      imageUrl: photoUrl,
      memCacheWidth: AppConstants.avatarCachePx,
      memCacheHeight: AppConstants.avatarCachePx,
      imageBuilder: (context, imageProvider) => CircleAvatar(
        radius: 14,
        backgroundImage: imageProvider,
        backgroundColor:
            AppTheme.dynamicPrimary(context).withValues(alpha: 0.12),
      ),
      placeholder: (_, __) => const Icon(Icons.account_circle_outlined),
      errorWidget: (_, __, ___) => const Icon(Icons.account_circle_outlined),
    );
  }

  static String _greeting() {
    final hour = DateTime.now().hour;
    final date = DateFormat('EEE, MMM d').format(DateTime.now());
    if (hour < 12) return '☀️ Good Morning · $date';
    if (hour < 17) return '☀️ Good Afternoon · $date';
    return '🌙 Good Evening · $date';
  }
}

// ─── Stats Grid ─────────────────────────────────────────────────

class _StatsGrid extends ConsumerWidget {
  final bool isAdmin;

  const _StatsGrid({required this.isAdmin});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(dashboardStatsProvider);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppTheme.spacingMD),
      child: statsAsync.when(
        data: (stats) => Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    title: 'Members',
                    icon: Icons.people_outline,
                    color: AppTheme.dynamicPrimary(context),
                    value: stats.activeMemberCount,
                    onTap: () => context.go(AppRoutes.members),
                    compact: true,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatCard(
                    title: 'Upcoming',
                    subtitle: 'Events',
                    icon: Icons.event_outlined,
                    color: AppTheme.dynamicPrimary(context),
                    value: stats.upcomingEventCount,
                    onTap: () => context.push(AppRoutes.calendar),
                    compact: true,
                  ),
                ),
                if (isAdmin) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatCard(
                      title: 'Donors',
                      icon: Icons.volunteer_activism_outlined,
                      color: AppTheme.dynamicSecondary(context),
                      value: stats.donorCount ?? 0,
                      onTap: () => context.go(AppRoutes.donors),
                      compact: true,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    title: 'Celebrations',
                    subtitle: 'Next 7 Days',
                    icon: Icons.cake_outlined,
                    color: AppTheme.dynamicSecondary(context),
                    value: stats.totalCelebrationsCount,
                    onTap: () => context.go(AppRoutes.members),
                    compact: true,
                  ),
                ),
                if (isAdmin) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: _DonationStatCard(
                      totalDonations: stats.thisMonthDonationTotal ?? 0,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
        loading: () => Column(
          children: [
            Row(
              children: [
                const Expanded(child: ShimmerCard(height: 90)),
                const SizedBox(width: 10),
                const Expanded(child: ShimmerCard(height: 90)),
                if (isAdmin) ...[
                  const SizedBox(width: 10),
                  const Expanded(child: ShimmerCard(height: 90)),
                ],
              ],
            ),
            if (isAdmin) ...[
              const SizedBox(height: 10),
              Row(
                children: const [
                  Expanded(child: ShimmerCard(height: 80)),
                  SizedBox(width: 10),
                  Expanded(flex: 2, child: ShimmerCard(height: 80)),
                ],
              ),
            ],
          ],
        ),
        error: (_, __) => _buildErrorCard(
          context,
          message: 'Could not load dashboard stats',
          onRetry: () => ref.invalidate(dashboardStatsProvider),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData icon;
  final Color color;
  final int value;
  final VoidCallback? onTap;
  final bool compact;

  const _StatCard({
    required this.title,
    this.subtitle,
    required this.icon,
    required this.color,
    required this.value,
    this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return ScaleTapWrapper(
      onTap: onTap,
      pressedScale: 0.96,
      child: Container(
        padding: EdgeInsets.all(compact ? 12 : AppTheme.spacingMD),
        decoration: AppTheme.adaptiveCardDecoration(
          context,
          radius: AppTheme.radiusLarge,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
              ),
              child: Icon(icon, color: color, size: compact ? 16 : 20),
            ),
            SizedBox(height: compact ? 8 : 12),
            Text(
              '$value',
              style: TextStyle(
                fontSize: compact ? 22 : 28,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).brightness == Brightness.dark
                    ? color.withValues(alpha: 0.95)
                    : color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle ?? title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppTheme.dynamicTextSecondary(context),
                    fontWeight: FontWeight.w500,
                    fontSize: compact ? 11 : null,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DonationStatCard extends StatelessWidget {
  final double totalDonations;

  const _DonationStatCard({required this.totalDonations});

  @override
  Widget build(BuildContext context) {
    return ScaleTapWrapper(
      onTap: () => context.go(AppRoutes.donors),
      pressedScale: 0.96,
      child: Container(
        padding: const EdgeInsets.all(AppTheme.spacingMD),
        decoration: BoxDecoration(
          gradient: AppTheme.goldGradient,
          borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
          boxShadow: [
            BoxShadow(
              color: AppTheme.secondaryColor.withValues(alpha: 0.3),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
              ),
              child: const Icon(
                Icons.currency_rupee,
                color: Colors.white,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'This Month Donations',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '₹${_formatAmount(totalDonations)}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
              ),
              child: const Icon(
                Icons.arrow_forward,
                color: Colors.white,
                size: 18,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatAmount(double amount) {
    if (amount >= 10000000) {
      return '${(amount / 10000000).toStringAsFixed(1)}Cr';
    } else if (amount >= 100000) {
      return '${(amount / 100000).toStringAsFixed(1)}L';
    } else if (amount >= 1000) {
      return '${(amount / 1000).toStringAsFixed(1)}K';
    }
    return amount.toStringAsFixed(amount == amount.roundToDouble() ? 0 : 2);
  }
}

// ─── Section Header ─────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _SectionHeader({
    required this.title,
    required this.icon,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spacingMD,
        vertical: AppTheme.spacingSM,
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: primary),
          const SizedBox(width: 8),
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const Spacer(),
          if (actionLabel != null)
            TextButton(
              onPressed: onAction,
              child: Text(
                actionLabel!,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: primary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ─── Upcoming Events Section ────────────────────────────────────

class _UpcomingEventsSection extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eventsAsync = ref.watch(upcomingEventsProvider);

    return eventsAsync.when(
      data: (events) {
        if (events.isEmpty) {
          return _buildEmptyCard(
            context,
            icon: Icons.event_available,
            message: 'No upcoming events',
          );
        }

        return SizedBox(
          height: 140,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppTheme.spacingMD),
            itemCount: events.length.clamp(0, 10),
            itemBuilder: (context, index) {
              final event = events[index];
              return _EventCard(
                event: event,
                onTap: () => context.push('/events/${event.id}'),
              );
            },
          ),
        );
      },
      loading: () => SizedBox(
        height: 140,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppTheme.spacingMD),
          itemCount: 3,
          itemBuilder: (context, index) => const ShimmerCard(),
        ),
      ),
      error: (_, __) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppTheme.spacingMD),
        child: _buildErrorCard(
          context,
          message: 'Could not load upcoming events',
          onRetry: () => ref.invalidate(upcomingEventsProvider),
        ),
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  final Event event;
  final VoidCallback onTap;

  const _EventCard({required this.event, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('MMM d');
    final daysUntil = event.eventDate
        .difference(DateTime(
            DateTime.now().year, DateTime.now().month, DateTime.now().day))
        .inDays;
    final primary = Theme.of(context).colorScheme.primary;

    return ScaleTapWrapper(
      onTap: onTap,
      pressedScale: 0.97,
      child: Container(
        width: 210,
        margin: const EdgeInsets.only(right: 12),
        padding: const EdgeInsets.all(AppTheme.spacingMD),
        decoration: AppTheme.adaptiveCardDecoration(
          context,
          radius: AppTheme.radiusLarge,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: daysUntil <= 0
                        ? AppTheme.secondaryColor.withValues(alpha: 0.15)
                        : primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                  ),
                  child: Text(
                    daysUntil < 0
                        ? 'Ongoing'
                        : daysUntil == 0
                            ? 'Today'
                            : daysUntil == 1
                                ? 'Tomorrow'
                                : event.formatDateRange(dateFormat),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: daysUntil <= 0
                          ? (Theme.of(context).brightness == Brightness.dark
                              ? AppTheme.darkSecondary
                              : AppTheme.secondaryDark)
                          : primary,
                    ),
                  ),
                ),
                const Spacer(),
                if (daysUntil > 1)
                  Text(
                    '${daysUntil}d left',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              event.displayTitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const Spacer(),
            Row(
              children: [
                if (event.projectName != null) ...[
                  Icon(Icons.folder_outlined,
                      size: 14, color: AppTheme.dynamicPrimary(context)),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      event.projectName!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppTheme.dynamicPrimary(context),
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
                if (event.location != null && event.location!.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Icon(Icons.location_on_outlined,
                      size: 14, color: AppTheme.dynamicTextHint(context)),
                  const SizedBox(width: 2),
                  Flexible(
                    child: Text(
                      event.location!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppTheme.dynamicTextHint(context),
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Upcoming Celebrations Section (Admin-Only) ─────────────────

class _UpcomingCelebrationsSection extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final birthdaysAsync = ref.watch(upcomingBirthdaysProvider);
    final anniversariesAsync = ref.watch(upcomingAnniversariesProvider);

    if (birthdaysAsync.isLoading || anniversariesAsync.isLoading) {
      return const ShimmerListColumn(itemCount: 3);
    }

    if (birthdaysAsync.hasError || anniversariesAsync.hasError) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppTheme.spacingMD),
        child: _buildErrorCard(
          context,
          message: 'Could not load 7-day celebrations',
          onRetry: () {
            ref.invalidate(upcomingBirthdaysProvider);
            ref.invalidate(upcomingAnniversariesProvider);
          },
        ),
      );
    }

    final birthdays = birthdaysAsync.value ?? const <Member>[];
    final anniversaries = anniversariesAsync.value ?? const <Member>[];

    final entries = <({Member member, bool isBirthday, int days, DateTime? date})>[
      for (final m in birthdays)
        (
          member: m,
          isBirthday: true,
          days: m.daysUntilBirthday,
          date: m.dateOfBirth,
        ),
      for (final m in anniversaries)
        (
          member: m,
          isBirthday: false,
          days: m.daysUntilAnniversary,
          date: m.weddingAnniversary,
        ),
    ]..sort((a, b) => a.days.compareTo(b.days));

    if (entries.isEmpty) {
      return _buildEmptyCard(
        context,
        icon: Icons.celebration_outlined,
        message: 'No birthdays or anniversaries in the next 7 days',
      );
    }

    final primary = Theme.of(context).colorScheme.primary;

    return Column(
      children: entries.take(5).map((entry) {
        final member = entry.member;
        final days = entry.days;
        return Container(
          margin: const EdgeInsets.symmetric(
            horizontal: AppTheme.spacingMD,
            vertical: 4,
          ),
          decoration: AppTheme.adaptiveCardDecoration(
            context,
            radius: AppTheme.radiusMedium,
          ),
          child: ListTile(
            onTap: () => context.push('/members/${member.id}'),
            leading: _buildCelebrationAvatar(
              context,
              member: member,
              isBirthday: entry.isBirthday,
              days: days,
              primary: primary,
            ),
            title: Text(
              member.name,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            subtitle: Text(
              '${entry.isBirthday ? 'Birthday' : 'Anniversary'}'
              '${entry.date != null ? ' · ${DateFormat('MMM d').format(entry.date!)}' : ''}',
              style: TextStyle(
                color: AppTheme.dynamicTextSecondary(context),
                fontSize: 12,
              ),
            ),
            trailing: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 4,
              ),
              decoration: BoxDecoration(
                color: days == 0
                    ? AppTheme.secondaryColor.withValues(alpha: 0.15)
                    : primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
              ),
              child: Text(
                days == 0
                    ? 'Today! 🎉'
                    : days == 1
                        ? 'Tomorrow'
                        : 'In $days days',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: days == 0
                      ? (Theme.of(context).brightness == Brightness.dark
                          ? AppTheme.darkSecondary
                          : AppTheme.secondaryDark)
                      : primary,
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildCelebrationAvatar(
    BuildContext context, {
    required Member member,
    required bool isBirthday,
    required int days,
    required Color primary,
  }) {
    final fallback = CircleAvatar(
      backgroundColor:
          days == 0 ? AppTheme.secondaryColor : primary.withValues(alpha: 0.12),
      child: days == 0
          ? Text(
              isBirthday ? '🎂' : '💍',
              style: const TextStyle(fontSize: 18),
            )
          : Icon(
              isBirthday ? Icons.cake_outlined : Icons.favorite_outline,
              color: primary,
              size: 20,
            ),
    );

    final photoUrl = member.photoUrl;
    if (photoUrl == null || photoUrl.isEmpty) {
      return fallback;
    }

    return CachedNetworkImage(
      imageUrl: photoUrl,
      memCacheWidth: AppConstants.avatarCachePx,
      memCacheHeight: AppConstants.avatarCachePx,
      imageBuilder: (context, imageProvider) => CircleAvatar(
        backgroundImage: imageProvider,
        backgroundColor: primary.withValues(alpha: 0.12),
      ),
      placeholder: (_, __) => fallback,
      errorWidget: (_, __, ___) => fallback,
    );
  }
}

// ─── Recent News Section ────────────────────────────────────────

class _RecentNewsSection extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final newsAsync = ref.watch(recentNewsProvider);

    return newsAsync.when(
      data: (newsItems) {
        if (newsItems.isEmpty) {
          return _buildEmptyCard(
            context,
            icon: Icons.newspaper_outlined,
            message: 'No recent press coverage',
          );
        }

        return Column(
          children: newsItems.take(3).map((newsItem) {
            final Color iconColor = switch (newsItem.type) {
              NewsType.video => AppTheme.videoIndicatorColor,
              NewsType.clipping => AppTheme.secondaryDark,
              NewsType.article => AppTheme.dynamicInfoAccent(context),
            };
            final IconData iconData = switch (newsItem.type) {
              NewsType.video => Icons.play_circle_outline,
              NewsType.clipping => Icons.newspaper_outlined,
              NewsType.article => Icons.article_outlined,
            };

            return Container(
              margin: const EdgeInsets.symmetric(
                horizontal: AppTheme.spacingMD,
                vertical: 4,
              ),
              decoration: AppTheme.adaptiveCardDecoration(
                context,
                radius: AppTheme.radiusMedium,
              ),
              child: ListTile(
                onTap: () => context.push('/news/${newsItem.id}'),
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: iconColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                  ),
                  child: Icon(iconData, color: iconColor, size: 20),
                ),
                title: Text(
                  newsItem.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                subtitle: Text(
                  '${newsItem.source} · ${DateFormat('MMM d').format(newsItem.publishedDate)}',
                  style: TextStyle(
                    color: AppTheme.dynamicTextSecondary(context),
                    fontSize: 12,
                  ),
                ),
                trailing: Icon(
                  Icons.chevron_right,
                  color: AppTheme.dynamicTextHint(context),
                ),
              ),
            );
          }).toList(),
        );
      },
      loading: () => const ShimmerListColumn(itemCount: 3),
      error: (_, __) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppTheme.spacingMD),
        child: _buildErrorCard(
          context,
          message: 'Could not load recent press items',
          onRetry: () => ref.invalidate(recentNewsProvider),
        ),
      ),
    );
  }
}

// ─── Helpers ────────────────────────────────────────────────────

Widget _buildEmptyCard(
  BuildContext context, {
  required IconData icon,
  required String message,
}) {
  return Container(
    margin: const EdgeInsets.symmetric(horizontal: AppTheme.spacingMD),
    padding: const EdgeInsets.all(AppTheme.spacingLG),
    decoration: AppTheme.adaptiveCardDecoration(
      context,
      radius: AppTheme.radiusMedium,
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 20, color: AppTheme.dynamicTextHint(context)),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            message,
            style: TextStyle(
              color: AppTheme.dynamicTextSecondary(context),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    ),
  );
}

Widget _buildErrorCard(
  BuildContext context, {
  required String message,
  required VoidCallback onRetry,
}) {
  return Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppTheme.spacingMD,
      vertical: AppTheme.spacingSM,
    ),
    decoration: AppTheme.adaptiveCardDecoration(
      context,
      radius: AppTheme.radiusMedium,
    ),
    child: Row(
      children: [
        Icon(Icons.error_outline, size: 20, color: AppTheme.errorColor),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            message,
            style: TextStyle(
              color: AppTheme.dynamicTextSecondary(context),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        TextButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh, size: 16),
          label: const Text('Retry'),
        ),
      ],
    ),
  );
}
