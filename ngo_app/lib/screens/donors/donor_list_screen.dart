import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/theme.dart';
import '../../config/router.dart';
import '../../models/donor.dart';
import '../../models/enums.dart';
import '../../services/donor_service.dart';
import '../../services/auth_service.dart';
import '../../widgets/shimmer_widgets.dart';
import '../../utils/export_utils.dart';
import '../../widgets/scale_tap_wrapper.dart';
import '../../utils/error_utils.dart';

/// Donor list screen with search, filter by type, and rich donor cards.
class DonorListScreen extends ConsumerStatefulWidget {
  const DonorListScreen({super.key});

  @override
  ConsumerState<DonorListScreen> createState() => _DonorListScreenState();
}

class _DonorListScreenState extends ConsumerState<DonorListScreen> {
  final _searchController = TextEditingController();
  DonorType? _typeFilter;
  bool _showSearch = false;
  String _searchQuery = '';

  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  DonorListParams get _currentParams => DonorListParams(
        searchQuery: _searchQuery.isEmpty ? null : _searchQuery,
        typeFilter: _typeFilter,
      );

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      setState(() => _searchQuery = value);
      ref.invalidate(donorListProvider);
    });
  }

  void _toggleSearch() {
    setState(() {
      _showSearch = !_showSearch;
      if (!_showSearch) {
        _searchController.clear();
        _searchQuery = '';
        ref.invalidate(donorListProvider);
      }
    });
  }

  void _setTypeFilter(DonorType? type) {
    setState(() => _typeFilter = type);
    ref.invalidate(donorListProvider);
  }

  @override
  Widget build(BuildContext context) {
    final donorListAsync = ref.watch(donorListProvider(_currentParams));
    final isAdmin = ref.watch(isAdminProvider).valueOrNull ?? false;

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
                  hintText: 'Search donors...',
                  hintStyle: GoogleFonts.inter(color: AppTheme.dynamicTextHint(context)),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  fillColor: Colors.transparent,
                  filled: true,
                ),
              )
            : const Text('Donors'),
        actions: [
          IconButton(
            icon: Icon(_showSearch ? Icons.close : Icons.search),
            onPressed: _toggleSearch,
            tooltip: _showSearch ? 'Close search' : 'Search',
          ),
          IconButton(
            icon: const Icon(Icons.download_outlined),
            tooltip: 'Export CSV',
            onPressed: () async {
              final donors = donorListAsync.valueOrNull ?? [];
              if (donors.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('No donors available to export')),
                );
                return;
              }
              final exported = await ExportUtils.exportDonorsToCsv(donors);
              if (!exported && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('CSV export is only supported on mobile devices'),
                  ),
                );
              }
            },
          ),
          PopupMenuButton<DonorType?>(
            icon: Icon(
              Icons.filter_list,
              color: _typeFilter != null ? AppTheme.secondaryColor : null,
            ),
            tooltip: 'Filter by type',
            onSelected: _setTypeFilter,
            itemBuilder: (context) => [
              const PopupMenuItem<DonorType?>(
                value: null,
                child: Text('All Types'),
              ),
              ...DonorType.values.map((type) => PopupMenuItem<DonorType?>(
                    value: type,
                    child: Row(
                      children: [
                        Icon(
                          type == DonorType.recurring
                              ? Icons.repeat
                              : Icons.looks_one_outlined,
                          size: 18,
                          color: AppTheme.secondaryColor,
                        ),
                        const SizedBox(width: 8),
                        Text(type.displayName),
                        if (_typeFilter == type) ...[
                          const Spacer(),
                          Icon(Icons.check, size: 18, color: Theme.of(context).colorScheme.primary),
                        ],
                      ],
                    ),
                  )),
            ],
          ),
        ],
      ),
      body: donorListAsync.when(
        data: (donors) => _buildDonorList(donors),
        loading: () => _buildLoadingState(),
        error: (error, _) => _buildErrorState(error),
      ),
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              onPressed: () => context.push(AppRoutes.donorAdd),
              icon: const Icon(Icons.person_add),
              label: const Text('Add Donor'),
            )
          : null,
    );
  }

  Widget _buildDonorList(List<Donor> donors) {
    if (donors.isEmpty) return _buildEmptyState();

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(donorListProvider),
      child: ListView.builder(
        padding: const EdgeInsets.only(top: 8, bottom: 88),
        itemCount: donors.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) return _buildCountHeader(donors.length);
          final donor = donors[index - 1];
          return _DonorCard(
            donor: donor,
            onTap: () => context.push('/donors/${donor.id}'),
          );
        },
      ),
    );
  }

  Widget _buildCountHeader(int count) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.dynamicSecondary(context).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
            ),
            child: Text(
              '$count donor${count == 1 ? '' : 's'}',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppTheme.dynamicSecondary(context),
              ),
            ),
          ),
          if (_typeFilter != null) ...[
            const SizedBox(width: 8),
            Chip(
              label: Text(_typeFilter!.displayName),
              onDeleted: () => _setTypeFilter(null),
              deleteIcon: const Icon(Icons.close, size: 14),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return const ShimmerLoadingList();
  }

  Widget _buildErrorState(Object error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 48, color: AppTheme.errorColor),
            const SizedBox(height: 16),
            Text('Something went wrong',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(ErrorUtils.friendlyMessage(error),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () => ref.invalidate(donorListProvider),
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final hasFilter = _searchQuery.isNotEmpty || _typeFilter != null;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppTheme.dynamicSecondary(context).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppTheme.radiusXLarge),
              ),
              child: Icon(
                hasFilter ? Icons.search_off : Icons.volunteer_activism_outlined,
                size: 40,
                color: AppTheme.dynamicSecondary(context),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              hasFilter ? 'No donors found' : 'No donors yet',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              hasFilter
                  ? 'Try adjusting your search or filter'
                  : 'Tap the button below to add your first donor',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Donor Card Widget ──────────────────────────────────────────

class _DonorCard extends StatelessWidget {
  final Donor donor;
  final VoidCallback onTap;

  const _DonorCard({required this.donor, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ScaleTapWrapper(
      onTap: onTap,
      pressedScale: 0.98,
      enableHaptics: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: AppTheme.adaptiveCardDecoration(
            context,
            radius: AppTheme.radiusLarge,
          ),
          child: Row(
            children: [
              // Avatar
              CircleAvatar(
                radius: 24,
                backgroundColor: AppTheme.dynamicSecondary(context).withValues(alpha: 0.12),
                child: Text(
                  donor.initials,
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.dynamicSecondary(context),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              // Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            donor.name,
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        _buildTypeBadge(context),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.phone_outlined,
                          size: 14,
                          color: AppTheme.dynamicTextHint(context),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          donor.mobile,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                fontSize: 13,
                              ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Quick actions (haptic safe)
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildQuickAction(
                    icon: Icons.call_outlined,
                    color: AppTheme.successColor,
                    onTap: () => _launch('tel:${donor.mobile}'),
                  ),
                  const SizedBox(height: 6),
                  _buildQuickAction(
                    icon: Icons.chat_outlined,
                    color: const Color(0xFF25D366),
                    onTap: () => _launch(
                      'https://wa.me/${donor.mobile.replaceAll(RegExp(r'[^0-9]'), '')}',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTypeBadge(BuildContext context) {
    final isRecurring = donor.donorType == DonorType.recurring;
    final badgeColor = isRecurring ? AppTheme.dynamicSecondary(context) : AppTheme.dynamicTextSecondary(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: (isRecurring ? AppTheme.dynamicSecondary(context) : AppTheme.dynamicBorder(context)).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isRecurring ? Icons.repeat : Icons.looks_one_outlined,
            size: 12,
            color: badgeColor,
          ),
          const SizedBox(width: 4),
          Text(
            donor.donorType.displayName,
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: badgeColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickAction({
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return ScaleTapWrapper(
      onTap: onTap,
      pressedScale: 0.92,
      enableHaptics: false,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
        ),
        child: Icon(icon, size: 16, color: color),
      ),
    );
  }

  Future<void> _launch(String urlString) async {
    final uri = Uri.parse(urlString);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}

