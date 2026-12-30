import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../config/theme.dart';
import '../services/member_service.dart';

/// Volunteer picker widget — lets admin select a member from the directory
/// and record their volunteer hours and optional role for an event (PRD v2.0).
class VolunteerPicker extends ConsumerStatefulWidget {
  /// Callback when a member is selected with hours and optional role.
  final void Function(String memberId, String memberName, double hours, String? role)
      onMemberSelected;

  /// Member IDs to exclude from the picker (already assigned).
  final Set<String> excludeMemberIds;

  const VolunteerPicker({
    super.key,
    required this.onMemberSelected,
    this.excludeMemberIds = const {},
  });

  @override
  ConsumerState<VolunteerPicker> createState() => _VolunteerPickerState();
}

class _VolunteerPickerState extends ConsumerState<VolunteerPicker> {
  final _searchController = TextEditingController();
  final _hoursController = TextEditingController(text: '2');
  final _roleController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    _hoursController.dispose();
    _roleController.dispose();
    super.dispose();
  }

  double get _parsedHours {
    final val = double.tryParse(_hoursController.text.trim());
    if (val == null || val < 0) return 0;
    return val;
  }

  String? get _parsedRole {
    final text = _roleController.text.trim();
    return text.isEmpty ? null : text;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Add Volunteer',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 10),

        // Hours & Role inputs
        Row(
          children: [
            SizedBox(
              width: 110,
              child: TextFormField(
                controller: _hoursController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Hours',
                  prefixIcon: Icon(Icons.schedule, size: 18),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextFormField(
                controller: _roleController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Role (optional)',
                  hintText: 'e.g., Coordinator',
                  isDense: true,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Member search
        TextFormField(
          controller: _searchController,
          style: TextStyle(color: AppTheme.dynamicTextPrimary(context)),
          decoration: InputDecoration(
            hintText: 'Search active members...',
            hintStyle: TextStyle(color: AppTheme.dynamicTextHint(context)),
            prefixIcon: Icon(
              Icons.search,
              size: 20,
              color: AppTheme.dynamicTextHint(context),
            ),
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
                    icon: Icon(
                      Icons.clear,
                      size: 18,
                      color: AppTheme.dynamicTextHint(context),
                    ),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                  )
                : null,
          ),
          onChanged: (v) => setState(() => _searchQuery = v),
        ),
        const SizedBox(height: 8),
        _buildMemberList(),
      ],
    );
  }

  Widget _buildMemberList() {
    final membersAsync = ref.watch(
      memberListProvider(
        MemberListParams(
          searchQuery: _searchQuery.isEmpty ? null : _searchQuery,
          isActive: true,
        ),
      ),
    );

    return membersAsync.when(
      data: (members) {
        final available = members
            .where((m) => !widget.excludeMemberIds.contains(m.id))
            .toList();

        if (available.isEmpty) {
          return Container(
            padding: const EdgeInsets.symmetric(vertical: 20),
            alignment: Alignment.center,
            child: Text(
              _searchQuery.isNotEmpty
                  ? 'No matching members found'
                  : 'All active members are already added',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          );
        }

        final primary = Theme.of(context).colorScheme.primary;

        return ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 200),
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: available.length,
            separatorBuilder: (_, __) =>
                Divider(height: 1, color: AppTheme.dynamicBorder(context)),
            itemBuilder: (context, index) {
              final member = available[index];
              return ListTile(
                dense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
                leading: CircleAvatar(
                  radius: 18,
                  backgroundColor: primary.withValues(alpha: 0.12),
                  child: Text(
                    member.name.isNotEmpty
                        ? member.name[0].toUpperCase()
                        : '?',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w700,
                      color: primary,
                      fontSize: 14,
                    ),
                  ),
                ),
                title: Text(
                  member.name,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                subtitle: Text(
                  member.role.displayName,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                trailing: IconButton(
                  icon: const Icon(
                    Icons.add_circle,
                    color: AppTheme.infoAccent,
                    size: 24,
                  ),
                  onPressed: () => widget.onMemberSelected(
                    member.id,
                    member.name,
                    _parsedHours,
                    _parsedRole,
                  ),
                ),
                onTap: () => widget.onMemberSelected(
                  member.id,
                  member.name,
                  _parsedHours,
                  _parsedRole,
                ),
              );
            },
          ),
        );
      },
      loading: () => const Padding(
        padding: EdgeInsets.all(20),
        child: Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      ),
      error: (e, _) => Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          'Error loading members: $e',
          style: GoogleFonts.inter(
            fontSize: 13,
            color: AppTheme.errorColor,
          ),
        ),
      ),
    );
  }
}
