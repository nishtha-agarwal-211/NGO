import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../config/constants.dart';
import '../../config/router.dart';
import '../../config/theme.dart';
import '../../models/enums.dart';
import '../../models/profile.dart';
import '../../services/auth_service.dart';
import '../../services/member_service.dart';
import '../../utils/error_utils.dart';
import '../../widgets/shimmer_widgets.dart';

/// Profile Screen — displays current user details, role, F07 own-profile editing,
/// linked member personal-field editing, and admin-only user-to-member linking.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Widget _buildInitials(String initials) {
    return Center(
      child: Text(
        initials,
        style: const TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userProfileAsync = ref.watch(userProfileProvider);
    final primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Profile'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh Profile',
            onPressed: () {
              ref.invalidate(userProfileProvider);
              ref.invalidate(currentUserRoleProvider);
              ref.invalidate(isAdminProvider);
            },
          ),
        ],
      ),
      body: userProfileAsync.when(
        data: (profileData) {
          if (profileData == null) {
            return _buildNotLoggedIn(context);
          }

          final user = profileData.user;
          final profile = profileData.profile;
          final role = profileData.role;
          final member = profileData.member;
          final displayName = profileData.displayName;
          final initials = profileData.initials;
          final photoUrl = profileData.photoUrl;

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(userProfileProvider);
              ref.invalidate(currentUserRoleProvider);
              ref.invalidate(isAdminProvider);
            },
            child: ListView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTheme.spacingMD,
                vertical: AppTheme.spacingMD,
              ),
              children: [
                // ── Hero Header Card ──
                Container(
                  padding: const EdgeInsets.all(AppTheme.spacingLG),
                  decoration: BoxDecoration(
                    gradient: AppTheme.primaryGradient,
                    borderRadius: BorderRadius.circular(AppTheme.radiusXLarge),
                    boxShadow: [
                      BoxShadow(
                        color: primary.withValues(alpha: 0.3),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Stack(
                        alignment: Alignment.bottomRight,
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 3),
                              boxShadow: const [
                                BoxShadow(
                                  color: Colors.black26,
                                  blurRadius: 10,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Container(
                              width: 92,
                              height: 92,
                              clipBehavior: Clip.antiAlias,
                              decoration: const BoxDecoration(
                                color: Colors.white24,
                                shape: BoxShape.circle,
                              ),
                              child: photoUrl != null && photoUrl.isNotEmpty
                                  ? CachedNetworkImage(
                                      imageUrl: photoUrl,
                                      fit: BoxFit.cover,
                                      memCacheWidth: AppConstants.avatarMaxSize,
                                      memCacheHeight: AppConstants.avatarMaxSize,
                                      placeholder: (_, __) => const Center(
                                        child: SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                      errorWidget: (_, __, ___) =>
                                          _buildInitials(initials),
                                    )
                                  : _buildInitials(initials),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: const BoxDecoration(
                              color: AppTheme.secondaryColor,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              role == AppRole.admin
                                  ? Icons.security
                                  : Icons.verified_user,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppTheme.spacingMD),
                      Text(
                        displayName,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: -0.5,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        user.email ?? (member?.email ?? 'No email associated'),
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.white.withValues(alpha: 0.85),
                          fontWeight: FontWeight.w400,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppTheme.spacingMD),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(100),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  role == AppRole.admin
                                      ? Icons.admin_panel_settings
                                      : Icons.person_outline,
                                  color: Colors.white,
                                  size: 14,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  role.displayName,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (member != null) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.tertiaryColor
                                    .withValues(alpha: 0.25),
                                borderRadius: BorderRadius.circular(100),
                                border: Border.all(
                                  color: AppTheme.tertiaryColor
                                      .withValues(alpha: 0.5),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    member.isActive
                                        ? Icons.check_circle
                                        : Icons.pause_circle_outline,
                                    color: AppTheme.tertiaryColor,
                                    size: 14,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    member.isActive
                                        ? 'Linked: ${member.role}'
                                        : 'Inactive Member',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppTheme.spacingLG),

                // ── Quick Info Grid ──
                Row(
                  children: [
                    Expanded(
                      child: _InfoTile(
                        icon: Icons.calendar_today,
                        iconColor: AppTheme.primaryColor,
                        label: member != null ? 'Member Since' : 'Joined',
                        value: member != null
                            ? DateFormat('MMM yyyy').format(member.joinDate)
                            : DateFormat('MMM yyyy')
                                .format(DateTime.parse(user.createdAt)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _InfoTile(
                        icon: Icons.badge_outlined,
                        iconColor: AppTheme.secondaryColor,
                        label: 'Account Role',
                        value: role.displayName,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: AppTheme.spacingLG),

                // ── F07: Own Account Profile Section ──
                _SectionHeader(
                  title: 'My Account Profile',
                  icon: Icons.manage_accounts_outlined,
                ),
                const SizedBox(height: 8),
                Container(
                  decoration: AppTheme.adaptiveCardDecoration(
                    context,
                    radius: AppTheme.radiusLarge,
                  ),
                  child: Column(
                    children: [
                      _DetailRow(
                        icon: Icons.person_outline,
                        title: 'Display Name',
                        value: profile?.name?.isNotEmpty == true
                            ? profile!.name!
                            : displayName,
                      ),
                      const Divider(height: 1, indent: 56),
                      _DetailRow(
                        icon: Icons.phone_outlined,
                        title: 'Mobile Number',
                        value: profileData.mobile?.isNotEmpty == true
                            ? profileData.mobile!
                            : 'Not provided',
                      ),
                      const Divider(height: 1, indent: 56),
                      _DetailRow(
                        icon: Icons.email_outlined,
                        title: 'Email Address',
                        value: user.email ?? 'No email',
                      ),
                      const Divider(height: 1, indent: 56),
                      _DetailRow(
                        icon: Icons.verified_outlined,
                        title: 'Auth Provider',
                        value: user.appMetadata['provider']
                                ?.toString()
                                .toUpperCase() ??
                            'SUPABASE',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppTheme.spacingSM),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _openEditOwnProfileSheet(
                      context,
                      ref,
                      profile: profile,
                      member: member,
                      fallbackName: displayName,
                      fallbackMobile: profileData.mobile ?? '',
                      fallbackPhotoUrl: profileData.photoUrl,
                    ),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Edit My Profile'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),

                const SizedBox(height: AppTheme.spacingLG),

                // ── F07: Linked Member Details Section ──
                if (member != null) ...[
                  _SectionHeader(
                    title: 'Linked Member Details',
                    icon: Icons.person_pin_outlined,
                  ),
                  const SizedBox(height: 8),
                  Container(
                    decoration: AppTheme.adaptiveCardDecoration(
                      context,
                      radius: AppTheme.radiusLarge,
                    ),
                    child: Column(
                      children: [
                        _DetailRow(
                          icon: Icons.badge_outlined,
                          title: 'NGO Role (Admin-managed)',
                          value: member.role,
                        ),
                        const Divider(height: 1, indent: 56),
                        _DetailRow(
                          icon: Icons.phone_outlined,
                          title: 'Member Mobile',
                          value: member.mobile.isNotEmpty
                              ? member.mobile
                              : 'Not provided',
                        ),
                        const Divider(height: 1, indent: 56),
                        _DetailRow(
                          icon: Icons.email_outlined,
                          title: 'Member Email',
                          value: member.email?.isNotEmpty == true
                              ? member.email!
                              : 'Not provided',
                        ),
                        const Divider(height: 1, indent: 56),
                        _DetailRow(
                          icon: Icons.cake_outlined,
                          title: 'Date of Birth',
                          value: member.dateOfBirth != null
                              ? DateFormat('MMMM d, yyyy')
                                  .format(member.dateOfBirth!)
                              : 'Not specified',
                          subtitle: member.daysUntilBirthday >= 0
                              ? (member.daysUntilBirthday == 0
                                  ? 'Birthday Today!'
                                  : 'Birthday in ${member.daysUntilBirthday} days')
                              : null,
                        ),
                        const Divider(height: 1, indent: 56),
                        _DetailRow(
                          icon: Icons.favorite_outline,
                          title: 'Wedding Anniversary',
                          value: member.weddingAnniversary != null
                              ? DateFormat('MMMM d, yyyy')
                                  .format(member.weddingAnniversary!)
                              : 'Not specified',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppTheme.spacingSM),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _openEditLinkedMemberSheet(
                        context,
                        ref,
                        member: member,
                        fallbackPhoto: profile?.photo,
                        fallbackPhotoUrl: profileData.photoUrl,
                      ),
                      icon: const Icon(Icons.edit_note_outlined, size: 18),
                      label: const Text('Edit My Member Details'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppTheme.spacingLG),
                ],

                // ── Admin-Only: Role & Member Linking ──
                if (role == AppRole.admin) ...[
                  _SectionHeader(
                    title: 'Admin Controls',
                    icon: Icons.admin_panel_settings_outlined,
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => _openAdminUserLinksSheet(
                        context,
                        ref,
                        currentUserId: user.id,
                      ),
                      icon: const Icon(Icons.link, size: 18),
                      label: const Text('Manage User Links & Roles'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppTheme.spacingLG),
                ],

                // ── NGO App Info Card ──
                Container(
                  padding: const EdgeInsets.all(AppTheme.spacingMD),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
                    border: Border.all(
                      color: AppTheme.primaryColor.withValues(alpha: 0.15),
                    ),
                  ),
                  child: Row(
                    children: [
                      ClipOval(
                        child: Image.asset(
                          'assets/images/logo.jpg',
                          width: 44,
                          height: 44,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'श्री श्याम सेवा समिति',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'नर सेवा, नारायण सेवा · v${AppConstants.appVersion}',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color:
                                        AppTheme.dynamicTextSecondary(context),
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppTheme.spacingXL),

                // ── Logout Section ──
                Material(
                  color: AppTheme.errorColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
                  child: InkWell(
                    onTap: () => _confirmSignOut(context, ref),
                    borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      decoration: BoxDecoration(
                        borderRadius:
                            BorderRadius.circular(AppTheme.radiusLarge),
                        border: Border.all(
                          color: AppTheme.errorColor.withValues(alpha: 0.3),
                        ),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.logout_rounded,
                            color: AppTheme.errorColor,
                            size: 22,
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Log Out',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.errorColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: AppTheme.spacingXXL),
              ],
            ),
          );
        },
        loading: () => const _ProfileShimmer(),
        error: (err, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(AppTheme.spacingLG),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.error_outline,
                  size: 48,
                  color: AppTheme.errorColor,
                ),
                const SizedBox(height: 12),
                Text(
                  'Failed to load profile details',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: () => ref.invalidate(userProfileProvider),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openEditOwnProfileSheet(
    BuildContext context,
    WidgetRef ref, {
    required UserProfile? profile,
    required LinkedMember? member,
    required String fallbackName,
    required String fallbackMobile,
    required String? fallbackPhotoUrl,
  }) async {
    final initialPhoto = (profile?.photo?.isNotEmpty == true)
        ? profile!.photo
        : member?.photo;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _EditOwnProfileSheet(
        initialName:
            profile?.name?.isNotEmpty == true ? profile!.name! : fallbackName,
        initialMobile: profile?.mobile?.isNotEmpty == true
            ? profile!.mobile!
            : fallbackMobile,
        initialPhoto: initialPhoto,
        initialPhotoUrl: profile?.photoUrl ?? fallbackPhotoUrl,
        linkedMember: member,
      ),
    );

    if (saved == true && context.mounted) {
      ref.invalidate(userProfileProvider);
      if (member != null) {
        ref.invalidate(memberListProvider);
        ref.invalidate(memberDetailProvider(member.id));
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated successfully')),
      );
    }
  }

  Future<void> _openEditLinkedMemberSheet(
    BuildContext context,
    WidgetRef ref, {
    required LinkedMember member,
    String? fallbackPhoto,
    String? fallbackPhotoUrl,
  }) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _EditLinkedMemberSheet(
        member: member,
        fallbackPhoto: fallbackPhoto,
        fallbackPhotoUrl: fallbackPhotoUrl,
      ),
    );

    if (saved == true && context.mounted) {
      ref.invalidate(userProfileProvider);
      ref.invalidate(memberListProvider);
      ref.invalidate(memberDetailProvider(member.id));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Member details updated successfully')),
      );
    }
  }

  Future<void> _openAdminUserLinksSheet(
    BuildContext context,
    WidgetRef ref, {
    required String currentUserId,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _AdminUserLinksSheet(currentUserId: currentUserId),
    );
    if (context.mounted) {
      ref.invalidate(userProfileProvider);
      ref.invalidate(currentUserRoleProvider);
      ref.invalidate(isAdminProvider);
    }
  }

  Widget _buildNotLoggedIn(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spacingLG),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.account_circle_outlined,
              size: 64,
              color: AppTheme.dynamicTextHint(context),
            ),
            const SizedBox(height: 16),
            const Text(
              'Not Logged In',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Please sign in to view your profile.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.dynamicTextHint(context)),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () => context.go(AppRoutes.login),
              icon: const Icon(Icons.login),
              label: const Text('Go to Login'),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmSignOut(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.logout, color: AppTheme.errorColor),
            SizedBox(width: 10),
            Text('Log Out'),
          ],
        ),
        content: const Text(
          'Are you sure you want to log out of your account?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.errorColor,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.of(dialogContext).pop();
              await ref.read(authServiceProvider).signOut();
              if (context.mounted) {
                context.go(AppRoutes.login);
              }
            },
            child: const Text('Log Out'),
          ),
        ],
      ),
    );
  }
}

// ─── F07: Edit Own Profile Sheet ─────────────────────────────────────────────

class _EditOwnProfileSheet extends ConsumerStatefulWidget {
  final String initialName;
  final String initialMobile;
  final String? initialPhoto;
  final String? initialPhotoUrl;
  final LinkedMember? linkedMember;

  const _EditOwnProfileSheet({
    required this.initialName,
    required this.initialMobile,
    this.initialPhoto,
    this.initialPhotoUrl,
    this.linkedMember,
  });

  @override
  ConsumerState<_EditOwnProfileSheet> createState() =>
      _EditOwnProfileSheetState();
}

class _EditOwnProfileSheetState extends ConsumerState<_EditOwnProfileSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _mobileController;
  XFile? _selectedPhoto;
  bool _removedPhoto = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _mobileController = TextEditingController(text: widget.initialMobile);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _mobileController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final authService = ref.read(authServiceProvider);
      String? photo = _removedPhoto ? null : widget.initialPhoto;
      if (_selectedPhoto != null) {
        photo = await authService.uploadOwnProfilePhoto(_selectedPhoto!);
      }

      await authService.updateOwnProfile(
        name: _nameController.text,
        mobile: _mobileController.text,
        photo: photo,
        linkedMember: widget.linkedMember,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = ErrorUtils.friendlyMessage(e);
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: AppTheme.spacingMD,
        right: AppTheme.spacingMD,
        top: AppTheme.spacingMD,
        bottom: MediaQuery.of(context).viewInsets.bottom + AppTheme.spacingMD,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Edit My Profile',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                'Account role and member link are managed by the admin.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppTheme.dynamicTextSecondary(context),
                    ),
              ),
              const SizedBox(height: AppTheme.spacingMD),
              if (_error != null) ...[
                _ErrorBanner(message: _error!),
                const SizedBox(height: AppTheme.spacingSM),
              ],
              _ProfilePhotoPicker(
                selectedPhoto: _selectedPhoto,
                existingPhotoUrl: widget.initialPhotoUrl,
                removed: _removedPhoto,
                onPicked: (file) => setState(() {
                  _selectedPhoto = file;
                  _removedPhoto = false;
                }),
                onRemoved: () => setState(() {
                  _selectedPhoto = null;
                  _removedPhoto = true;
                }),
              ),
              const SizedBox(height: AppTheme.spacingMD),
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                textInputAction: TextInputAction.next,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Name is required';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppTheme.spacingSM),
              TextFormField(
                controller: _mobileController,
                decoration: const InputDecoration(
                  labelText: 'Mobile Number',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: AppTheme.spacingLG),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed:
                          _saving ? null : () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _saving ? null : _save,
                      child: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(_error != null ? 'Retry' : 'Save'),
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
}

// ─── F07: Edit Linked Member Personal Details Sheet ───────────────────────────

class _EditLinkedMemberSheet extends ConsumerStatefulWidget {
  final LinkedMember member;
  final String? fallbackPhoto;
  final String? fallbackPhotoUrl;

  const _EditLinkedMemberSheet({
    required this.member,
    this.fallbackPhoto,
    this.fallbackPhotoUrl,
  });

  @override
  ConsumerState<_EditLinkedMemberSheet> createState() =>
      _EditLinkedMemberSheetState();
}

class _EditLinkedMemberSheetState
    extends ConsumerState<_EditLinkedMemberSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _mobileController;
  late final TextEditingController _emailController;
  XFile? _selectedPhoto;
  bool _removedPhoto = false;
  DateTime? _dob;
  DateTime? _anniversary;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.member.name);
    _mobileController = TextEditingController(text: widget.member.mobile);
    _emailController = TextEditingController(text: widget.member.email ?? '');
    _dob = widget.member.dateOfBirth;
    _anniversary = widget.member.weddingAnniversary;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _mobileController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _pickDate({
    required DateTime? initial,
    required ValueChanged<DateTime?> onSelected,
  }) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial ?? DateTime(now.year - 25, now.month, now.day),
      firstDate: DateTime(1920),
      lastDate: now,
    );
    if (picked != null) {
      onSelected(picked);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final authService = ref.read(authServiceProvider);
      final existingPhoto = widget.member.photo?.isNotEmpty == true
          ? widget.member.photo
          : widget.fallbackPhoto;
      String? photo = _removedPhoto ? null : existingPhoto;
      if (_selectedPhoto != null) {
        photo = await authService.uploadLinkedMemberPhoto(
          widget.member.id,
          _selectedPhoto!,
        );
      }

      await authService.updateLinkedMember(
        memberId: widget.member.id,
        name: _nameController.text,
        mobile: _mobileController.text,
        email: _emailController.text,
        photo: photo,
        dateOfBirth: _dob,
        weddingAnniversary: _anniversary,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = ErrorUtils.friendlyMessage(e);
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: AppTheme.spacingMD,
        right: AppTheme.spacingMD,
        top: AppTheme.spacingMD,
        bottom: MediaQuery.of(context).viewInsets.bottom + AppTheme.spacingMD,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Edit My Member Details',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                'NGO role (${widget.member.role}), active status, join date, and notes are managed by the admin.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppTheme.dynamicTextSecondary(context),
                    ),
              ),
              const SizedBox(height: AppTheme.spacingMD),
              if (_error != null) ...[
                _ErrorBanner(message: _error!),
                const SizedBox(height: AppTheme.spacingSM),
              ],
              _ProfilePhotoPicker(
                selectedPhoto: _selectedPhoto,
                existingPhotoUrl:
                    widget.member.photoUrl ?? widget.fallbackPhotoUrl,
                removed: _removedPhoto,
                onPicked: (file) => setState(() {
                  _selectedPhoto = file;
                  _removedPhoto = false;
                }),
                onRemoved: () => setState(() {
                  _selectedPhoto = null;
                  _removedPhoto = true;
                }),
              ),
              const SizedBox(height: AppTheme.spacingMD),
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Full Name *',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Name is required' : null,
              ),
              const SizedBox(height: AppTheme.spacingSM),
              TextFormField(
                controller: _mobileController,
                decoration: const InputDecoration(
                  labelText: 'Mobile Number *',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
                keyboardType: TextInputType.phone,
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Mobile number is required'
                    : null,
              ),
              const SizedBox(height: AppTheme.spacingSM),
              TextFormField(
                controller: _emailController,
                decoration: const InputDecoration(
                  labelText: 'Email (optional)',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: AppTheme.spacingSM),
              _DatePickerRow(
                label: 'Date of Birth',
                icon: Icons.cake_outlined,
                date: _dob,
                onPick: () => _pickDate(
                  initial: _dob,
                  onSelected: (d) => setState(() => _dob = d),
                ),
                onClear: () => setState(() => _dob = null),
              ),
              const SizedBox(height: AppTheme.spacingSM),
              _DatePickerRow(
                label: 'Wedding Anniversary',
                icon: Icons.favorite_outline,
                date: _anniversary,
                onPick: () => _pickDate(
                  initial: _anniversary,
                  onSelected: (d) => setState(() => _anniversary = d),
                ),
                onClear: () => setState(() => _anniversary = null),
              ),
              const SizedBox(height: AppTheme.spacingLG),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed:
                          _saving ? null : () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _saving ? null : _save,
                      child: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(_error != null ? 'Retry' : 'Save'),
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
}

// ─── Admin-Only: Manage User Links & Roles Sheet ────────────────────────────

class _AdminUserLinksSheet extends ConsumerStatefulWidget {
  final String currentUserId;

  const _AdminUserLinksSheet({required this.currentUserId});

  @override
  ConsumerState<_AdminUserLinksSheet> createState() =>
      _AdminUserLinksSheetState();
}

class _AdminUserLinksSheetState extends ConsumerState<_AdminUserLinksSheet> {
  bool _loading = true;
  String? _error;
  List<UserProfile> _profiles = [];
  List<LinkedMember> _members = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final auth = ref.read(authServiceProvider);
      final results = await Future.wait([
        auth.listProfilesForAdmin(),
        auth.listMembersForAdminLinking(),
      ]);
      if (mounted) {
        setState(() {
          _profiles = results[0] as List<UserProfile>;
          _members = results[1] as List<LinkedMember>;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = ErrorUtils.friendlyMessage(e);
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _editUserLink(UserProfile profile) async {
    var selectedRole = profile.role;
    String? selectedMemberId = profile.memberId;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(profile.name ?? 'User Account'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<AppRole>(
                value: selectedRole,
                decoration: const InputDecoration(labelText: 'Account Role'),
                items: AppRole.values
                    .map(
                      (r) => DropdownMenuItem(
                        value: r,
                        child: Text(r.displayName),
                      ),
                    )
                    .toList(),
                onChanged: profile.id == widget.currentUserId
                    ? null
                    : (val) {
                        if (val != null) {
                          setDialogState(() => selectedRole = val);
                        }
                      },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                value: selectedMemberId,
                decoration: const InputDecoration(labelText: 'Linked Member'),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Not linked'),
                  ),
                  ..._members.map(
                    (m) => DropdownMenuItem<String?>(
                      value: m.id,
                      child: Text('${m.name} (${m.mobile})'),
                    ),
                  ),
                ],
                onChanged: (val) =>
                    setDialogState(() => selectedMemberId = val),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true) return;

    try {
      await ref.read(authServiceProvider).adminUpdateProfileLinkAndRole(
            profileId: profile.id,
            role: selectedRole,
            memberId: selectedMemberId,
          );
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('User link and role updated')),
        );
      }
    } catch (e) {
      if (mounted) {
        ErrorUtils.showErrorSnackBar(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.72,
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spacingMD),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Manage User Links & Roles',
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh),
                  tooltip: 'Refresh',
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(_error!, textAlign: TextAlign.center),
                              const SizedBox(height: 12),
                              ElevatedButton(
                                onPressed: _load,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        )
                      : _profiles.isEmpty
                          ? const Center(child: Text('No user profiles found.'))
                          : ListView.separated(
                              itemCount: _profiles.length,
                              separatorBuilder: (_, __) =>
                                  const Divider(height: 1),
                              itemBuilder: (context, index) {
                                final p = _profiles[index];
                                final linked = _members
                                    .where((m) => m.id == p.memberId)
                                    .firstOrNull;
                                return ListTile(
                                  leading: Icon(
                                    p.role == AppRole.admin
                                        ? Icons.admin_panel_settings
                                        : Icons.person_outline,
                                  ),
                                  title: Text(
                                    p.name?.isNotEmpty == true
                                        ? p.name!
                                        : 'User ${p.id.substring(0, 8)}',
                                  ),
                                  subtitle: Text(
                                    '${p.role.displayName} · ${linked != null ? 'Linked: ${linked.name}' : 'Not linked'}',
                                  ),
                                  trailing: TextButton(
                                    onPressed: () => _editUserLink(p),
                                    child: const Text('Edit'),
                                  ),
                                );
                              },
                            ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Shared UI Helpers ──────────────────────────────────────────────────────

class _ErrorBanner extends StatelessWidget {
  final String message;

  const _ErrorBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppTheme.errorColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        border: Border.all(color: AppTheme.errorColor.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, size: 18, color: AppTheme.errorColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 13,
                color: AppTheme.errorColor,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DatePickerRow extends StatelessWidget {
  final String label;
  final IconData icon;
  final DateTime? date;
  final VoidCallback onPick;
  final VoidCallback onClear;

  const _DatePickerRow({
    required this.label,
    required this.icon,
    required this.date,
    required this.onPick,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPick,
      borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
          suffixIcon: date != null
              ? IconButton(
                  icon: const Icon(Icons.clear, size: 18),
                  onPressed: onClear,
                )
              : const Icon(Icons.calendar_today, size: 18),
        ),
        child: Text(
          date != null
              ? DateFormat('MMMM d, yyyy').format(date!)
              : 'Tap to select',
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;

  const _SectionHeader({required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 8),
        Text(
          title,
          style: Theme.of(context)
              .textTheme
              .titleSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

class _InfoTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;

  const _InfoTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppTheme.spacingMD),
      decoration: AppTheme.adaptiveCardDecoration(
        context,
        radius: AppTheme.radiusLarge,
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppTheme.dynamicTextSecondary(context),
                        fontSize: 11,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final String? subtitle;

  const _DetailRow({
    required this.icon,
    required this.title,
    required this.value,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(
        icon,
        size: 20,
        color: AppTheme.dynamicTextSecondary(context),
      ),
      title: Text(
        title,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: AppTheme.dynamicTextSecondary(context),
              fontSize: 12,
            ),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 2),
          Text(
            value,
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              style: const TextStyle(
                fontSize: 11,
                color: AppTheme.secondaryDark,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ProfileShimmer extends StatelessWidget {
  const _ProfileShimmer();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppTheme.spacingMD),
      children: const [
        ShimmerCard(height: 220),
        SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: ShimmerCard(height: 70)),
            SizedBox(width: 10),
            Expanded(child: ShimmerCard(height: 70)),
          ],
        ),
        SizedBox(height: 16),
        ShimmerCard(height: 180),
        SizedBox(height: 16),
        ShimmerCard(height: 120),
      ],
    );
  }
}

class _ProfilePhotoPicker extends StatelessWidget {
  final XFile? selectedPhoto;
  final String? existingPhotoUrl;
  final bool removed;
  final ValueChanged<XFile> onPicked;
  final VoidCallback onRemoved;

  const _ProfilePhotoPicker({
    required this.selectedPhoto,
    required this.existingPhotoUrl,
    required this.removed,
    required this.onPicked,
    required this.onRemoved,
  });

  bool get _hasPhoto =>
      selectedPhoto != null ||
      (!removed && existingPhotoUrl != null && existingPhotoUrl!.isNotEmpty);

  Future<void> _pick(BuildContext context) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Select Profile Photo',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined,
                    color: AppTheme.primaryColor),
                title: const Text('Take Photo'),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined,
                    color: AppTheme.primaryColor),
                title: const Text('Choose from Gallery'),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );

    if (source == null) return;
    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: AppConstants.avatarMaxSize.toDouble(),
      maxHeight: AppConstants.avatarMaxSize.toDouble(),
      imageQuality: 100,
    );
    if (picked != null) {
      onPicked(picked);
    }
  }

  Widget _buildPreview(BuildContext context) {
    const size = 96.0;
    const cachePx = AppConstants.avatarMaxSize;

    if (selectedPhoto != null) {
      if (kIsWeb) {
        return Image.network(
          selectedPhoto!.path,
          fit: BoxFit.cover,
          width: size,
          height: size,
          errorBuilder: (_, __, ___) => _fallback(context),
        );
      }
      return Image.file(
        File(selectedPhoto!.path),
        fit: BoxFit.cover,
        width: size,
        height: size,
        cacheWidth: cachePx,
        cacheHeight: cachePx,
        errorBuilder: (_, __, ___) => _fallback(context),
      );
    }

    if (!removed && existingPhotoUrl != null && existingPhotoUrl!.isNotEmpty) {
      return CachedNetworkImage(
        imageUrl: existingPhotoUrl!,
        fit: BoxFit.cover,
        width: size,
        height: size,
        memCacheWidth: cachePx,
        memCacheHeight: cachePx,
        placeholder: (_, __) => const Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
        errorWidget: (_, __, ___) => _fallback(context),
      );
    }

    return _fallback(context);
  }

  Widget _fallback(BuildContext context) {
    return Icon(
      Icons.person_outline,
      size: 40,
      color: AppTheme.primaryColor.withValues(alpha: 0.6),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        children: [
          GestureDetector(
            onTap: () => _pick(context),
            child: Stack(
              children: [
                Container(
                  width: 96,
                  height: 96,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppTheme.primaryColor.withValues(alpha: 0.1),
                    border: Border.all(
                      color: AppTheme.primaryColor.withValues(alpha: 0.35),
                      width: 2,
                    ),
                  ),
                  child: _buildPreview(context),
                ),
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.all(7),
                    decoration: const BoxDecoration(
                      color: AppTheme.primaryColor,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.camera_alt_outlined,
                      color: Colors.white,
                      size: 16,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton.icon(
                onPressed: () => _pick(context),
                icon: const Icon(Icons.add_a_photo_outlined, size: 16),
                label: Text(_hasPhoto ? 'Change Photo' : 'Add Photo'),
              ),
              if (_hasPhoto)
                TextButton.icon(
                  onPressed: onRemoved,
                  icon: const Icon(Icons.delete_outline,
                      size: 16, color: AppTheme.errorColor),
                  label: const Text(
                    'Remove',
                    style: TextStyle(color: AppTheme.errorColor),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
