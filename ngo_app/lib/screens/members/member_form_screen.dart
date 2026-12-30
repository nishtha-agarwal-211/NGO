import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'dart:io' as io;
import 'package:flutter/foundation.dart';

import '../../config/constants.dart';
import '../../config/theme.dart';
import '../../models/member.dart';
import '../../models/enums.dart';
import '../../services/auth_service.dart';
import '../../services/member_service.dart';
import '../../utils/error_utils.dart';
import '../../widgets/form_section_header.dart';

/// Create/edit member form with photo picker, date pickers, role selector,
/// tags input, and validation.
class MemberFormScreen extends ConsumerStatefulWidget {
  final String? memberId;

  const MemberFormScreen({super.key, this.memberId});

  bool get isEditing => memberId != null;

  @override
  ConsumerState<MemberFormScreen> createState() => _MemberFormScreenState();
}

class _MemberFormScreenState extends ConsumerState<MemberFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _mobileController = TextEditingController();
  final _emailController = TextEditingController();
  final _notesController = TextEditingController();

  MemberRole _role = MemberRole.member;
  DateTime _joinDate = DateTime.now();
  DateTime? _dateOfBirth;
  DateTime? _weddingAnniversary;
  bool _isActive = true;
  XFile? _selectedPhoto;
  String? _existingPhotoUrl;
  bool _isSaving = false;
  bool _isLoaded = false;

  @override
  void dispose() {
    _nameController.dispose();
    _mobileController.dispose();
    _emailController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _loadMember(Member member) {
    if (_isLoaded) return;
    _isLoaded = true;
    _nameController.text = member.name;
    _mobileController.text = member.mobile;
    _emailController.text = member.email ?? '';
    _notesController.text = member.notes ?? '';
    _role = member.role;
    _joinDate = member.joinDate;
    _dateOfBirth = member.dateOfBirth;
    _weddingAnniversary = member.weddingAnniversary;
    _isActive = member.isActive;
    _existingPhotoUrl = member.photoUrl;
  }

  @override
  Widget build(BuildContext context) {
    // If editing, load member data
    if (widget.isEditing) {
      final memberAsync = ref.watch(memberDetailProvider(widget.memberId!));
      return memberAsync.when(
        data: (member) {
          if (member == null) {
            return Scaffold(
              appBar: AppBar(title: const Text('Edit Member')),
              body: const Center(child: Text('Member not found')),
            );
          }
          _loadMember(member);
          return _buildForm(context, member);
        },
        loading: () => Scaffold(
          appBar: AppBar(title: const Text('Edit Member')),
          body: const Center(child: CircularProgressIndicator()),
        ),
        error: (e, _) => Scaffold(
          appBar: AppBar(title: const Text('Edit Member')),
          body: Center(child: Text(ErrorUtils.friendlyMessage(e))),
        ),
      );
    }

    return _buildForm(context, null);
  }

  Widget _buildForm(BuildContext context, Member? existing) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? 'Edit Member' : 'Add Member'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // Photo picker
            _buildPhotoPicker(),
            const SizedBox(height: 28),

            // Name
            _buildTextField(
              controller: _nameController,
              label: 'Full Name',
              icon: Icons.person_outlined,
              required: true,
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 16),

            // Mobile
            _buildTextField(
              controller: _mobileController,
              label: 'Mobile Number',
              icon: Icons.phone_outlined,
              required: true,
              keyboardType: TextInputType.phone,
              validator: _validateMobile,
            ),
            const SizedBox(height: 16),

            // Email
            _buildTextField(
              controller: _emailController,
              label: 'Email (optional)',
              icon: Icons.email_outlined,
              keyboardType: TextInputType.emailAddress,
              validator: _validateEmail,
            ),
            const SizedBox(height: 24),

            // Role selector
            const FormSectionHeader(
              title: 'Role',
              icon: Icons.badge_outlined,
              padding: EdgeInsets.zero,
            ),
            const SizedBox(height: 8),
            _buildRoleSelector(),
            const SizedBox(height: 24),

            // Joining Date Info
            const FormSectionHeader(
              title: 'Joining Details',
              icon: Icons.calendar_today_outlined,
              padding: EdgeInsets.zero,
            ),
            const SizedBox(height: 12),
            _buildMonthYearField(
              label: 'Join Month & Year',
              icon: Icons.calendar_today_outlined,
              value: _joinDate,
              onChanged: (d) => setState(() => _joinDate = d),
            ),
            const SizedBox(height: 24),

            // Personal Dates (Birthday & Anniversary)
            const FormSectionHeader(
              title: 'Personal Dates',
              subtitle: 'Optional — used for birthday & anniversary reminders',
              icon: Icons.cake_outlined,
              padding: EdgeInsets.zero,
            ),
            const SizedBox(height: 12),
            _buildDatePickerField(
              label: 'Date of Birth (Birthday)',
              icon: Icons.cake_outlined,
              value: _dateOfBirth,
              onChanged: (d) => setState(() => _dateOfBirth = d),
              lastDate: DateTime.now(),
            ),
            const SizedBox(height: 12),
            _buildDatePickerField(
              label: 'Wedding Anniversary',
              icon: Icons.favorite_outline,
              value: _weddingAnniversary,
              onChanged: (d) => setState(() => _weddingAnniversary = d),
              lastDate: DateTime.now(),
            ),
            const SizedBox(height: 24),

            // Notes
            _buildTextField(
              controller: _notesController,
              label: 'Notes (optional)',
              icon: Icons.notes_outlined,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 24),

            // Active toggle
            if (widget.isEditing) ...[
              _buildActiveToggle(),
              const SizedBox(height: 24),
            ],

          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              onPressed: _isSaving ? null : () => _saveMember(existing),
              icon: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check),
              label: Text(widget.isEditing ? 'Update Member' : 'Add Member'),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPhotoPicker() {
    return Center(
      child: GestureDetector(
        onTap: _pickPhoto,
        child: Stack(
          children: [
            Container(
              width: 104,
              height: 104,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.primaryColor.withValues(alpha: 0.1),
              ),
              child: _selectedPhoto == null && _existingPhotoUrl == null
                  ? _buildAvatarFallback()
                  : _buildAvatarPreview(),
            ),
            Positioned(
              bottom: 0,
              right: 0,
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: AppTheme.secondaryColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: const Icon(Icons.camera_alt, size: 16, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Preview avatar at badge resolution so a 12 MP selfie never sits in RAM
  /// at full size while the form is open.
  Widget _buildAvatarPreview() {
    // 104px at 3x DPR = 312 physical pixels, so 512 covers every density.
    const cacheSize = AppConstants.avatarMaxSize;

    final selected = _selectedPhoto;
    if (selected != null) {
      if (kIsWeb) {
        return Image.network(
          selected.path,
          fit: BoxFit.cover,
          cacheWidth: cacheSize,
          errorBuilder: (_, __, ___) => _buildAvatarFallback(),
        );
      }
      return Image.file(
        io.File(selected.path),
        fit: BoxFit.cover,
        cacheWidth: cacheSize,
        errorBuilder: (_, __, ___) => _buildAvatarFallback(),
      );
    }

    final existing = _existingPhotoUrl;
    if (existing != null && existing.isNotEmpty) {
      return CachedNetworkImage(
        imageUrl: existing,
        fit: BoxFit.cover,
        memCacheWidth: cacheSize,
        memCacheHeight: cacheSize,
        placeholder: (_, __) => const Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
        errorWidget: (_, __, ___) => _buildAvatarFallback(),
      );
    }

    return _buildAvatarFallback();
  }

  Widget _buildAvatarFallback() {
    return Icon(
      Icons.person,
      size: 44,
      color: AppTheme.primaryColor.withValues(alpha: 0.4),
    );
  }

  Future<void> _pickPhoto() async {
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
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.dynamicTextHint(context),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              Text('Select Photo', style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w600)),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined, color: AppTheme.primaryColor),
                title: const Text('Take Photo'),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined, color: AppTheme.primaryColor),
                title: const Text('Choose from Gallery'),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );

    if (source == null) return;

    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
      source: source,
      maxWidth: AppConstants.avatarMaxSize.toDouble(),
      maxHeight: AppConstants.avatarMaxSize.toDouble(),
      imageQuality: 100,
    );

    if (pickedFile != null) {
      setState(() => _selectedPhoto = pickedFile);
    }
  }

  String? _validateMobile(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Mobile Number is required';
    }
    final clean = value.trim().replaceAll(RegExp(r'[\s\-\+]'), '');
    if (!RegExp(r'^[0-9]{10,12}$').hasMatch(clean)) {
      return 'Enter a valid 10-digit mobile number';
    }
    return null;
  }

  String? _validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
    if (!emailRegex.hasMatch(value.trim())) {
      return 'Enter a valid email address';
    }
    return null;
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool required = false,
    TextInputType? keyboardType,
    int maxLines = 1,
    TextCapitalization textCapitalization = TextCapitalization.none,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      textCapitalization: textCapitalization,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
      ),
      validator: validator ??
          (required
              ? (value) {
                  if (value == null || value.trim().isEmpty) {
                    return '$label is required';
                  }
                  return null;
                }
              : null),
    );
  }


  Widget _buildRoleSelector() {
    final primary = Theme.of(context).colorScheme.primary;
    return Row(
      children: MemberRole.values.map((role) {
        final isSelected = _role == role;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: role != MemberRole.values.last ? 8 : 0),
            child: InkWell(
              onTap: () => setState(() => _role = role),
              borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: isSelected
                      ? primary
                      : primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                  border: Border.all(
                    color: isSelected
                        ? primary
                        : AppTheme.dynamicBorder(context),
                  ),
                ),
                child: Column(
                  children: [
                    Icon(
                      _roleIcon(role),
                      size: 20,
                      color: isSelected ? Colors.white : AppTheme.dynamicTextSecondary(context),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      role.displayName,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isSelected ? Colors.white : AppTheme.dynamicTextSecondary(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildDatePickerField({
    required String label,
    required IconData icon,
    required DateTime? value,
    required ValueChanged<DateTime?> onChanged,
    DateTime? firstDate,
    DateTime? lastDate,
  }) {
    return InkWell(
      onTap: () async {
        final now = DateTime.now();
        final picked = await showDatePicker(
          context: context,
          initialDate: value ?? DateTime(now.year - 25, 1, 1),
          firstDate: firstDate ?? DateTime(1930),
          lastDate: lastDate ?? now,
        );
        if (picked != null) {
          onChanged(picked);
        }
      },
      borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
          suffixIcon: value != null
              ? IconButton(
                  icon: const Icon(Icons.clear, size: 18),
                  onPressed: () => onChanged(null),
                )
              : const Icon(Icons.calendar_today_outlined, size: 18),
        ),
        child: Text(
          value != null
              ? DateFormat('MMMM d, yyyy').format(value)
              : 'Not set',
          style: TextStyle(
            fontSize: 14,
            color: value != null
                ? AppTheme.dynamicTextPrimary(context)
                : AppTheme.dynamicTextHint(context),
          ),
        ),
      ),
    );
  }

  Widget _buildMonthYearField({
    required String label,
    required IconData icon,
    required DateTime value,
    required ValueChanged<DateTime> onChanged,
  }) {
    return InkWell(
      onTap: () => _pickMonthYear(value, onChanged),
      borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
          suffixIcon: const Icon(Icons.arrow_drop_down),
        ),
        child: Text(
          DateFormat('MMMM yyyy').format(value),
          style: TextStyle(
            fontSize: 14,
            color: AppTheme.dynamicTextPrimary(context),
          ),
        ),
      ),
    );
  }

  Future<void> _pickMonthYear(DateTime initial, ValueChanged<DateTime> onChanged) async {
    int selectedYear = initial.year;
    int selectedMonth = initial.month;

    final List<String> months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];

    final picked = await showDialog<DateTime>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: const Text('Select Month & Year'),
              content: SizedBox(
                width: 300,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.arrow_left),
                          onPressed: () {
                            setStateDialog(() => selectedYear--);
                          },
                        ),
                        Text(
                          '$selectedYear',
                          style: GoogleFonts.inter(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.arrow_right),
                          onPressed: () {
                            setStateDialog(() => selectedYear++);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: List.generate(12, (index) {
                        final isSelected = selectedMonth == index + 1;
                        final isDark = Theme.of(context).brightness == Brightness.dark;
                        return ChoiceChip(
                          label: SizedBox(
                            width: 60,
                            child: Center(
                              child: Text(
                                months[index].substring(0, 3),
                                style: GoogleFonts.inter(
                                  color: isSelected
                                      ? Colors.white
                                      : AppTheme.dynamicTextPrimary(context),
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                ),
                              ),
                            ),
                          ),
                          selected: isSelected,
                          selectedColor: isDark
                              ? AppTheme.primaryLight
                              : AppTheme.primaryColor,
                          checkmarkColor: Colors.white,
                          onSelected: (selected) {
                            if (selected) {
                              setStateDialog(() => selectedMonth = index + 1);
                            }
                          },
                        );
                      }),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop(DateTime(selectedYear, selectedMonth, 1));
                  },
                  child: const Text('OK'),
                ),
              ],
            );
          },
        );
      },
    );

    if (picked != null) {
      onChanged(picked);
    }
  }


  Widget _buildActiveToggle() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _isActive
            ? AppTheme.successColor.withValues(alpha: 0.05)
            : AppTheme.errorColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        border: Border.all(
          color: _isActive
              ? AppTheme.successColor.withValues(alpha: 0.2)
              : AppTheme.errorColor.withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        children: [
          Icon(
            _isActive ? Icons.check_circle_outline : Icons.cancel_outlined,
            color: _isActive ? AppTheme.successColor : AppTheme.errorColor,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Active Status',
                  style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                Text(
                  _isActive ? 'Member is active' : 'Member is inactive',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppTheme.dynamicTextSecondary(context),
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: _isActive,
            onChanged: (v) => setState(() => _isActive = v),
            activeColor: AppTheme.successColor,
          ),
        ],
      ),
    );
  }

  Future<void> _saveMember(Member? existing) async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final service = ref.read(memberServiceProvider);

      // Check for duplicate mobile
      final isTaken = await service.isMobileNumberTaken(
        _mobileController.text.trim(),
        excludeMemberId: widget.memberId,
      );

      if (isTaken && mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('This mobile number is already registered'),
            backgroundColor: AppTheme.errorColor,
          ),
        );
        return;
      }

      String? photoPath = existing?.photo;

      // Upload photo if editing an existing member
      if (_selectedPhoto != null && widget.isEditing && existing != null) {
        photoPath = await service.uploadProfilePhoto(
          existing.id,
          _selectedPhoto!,
        );
      }

      final now = DateTime.now();
      final member = Member(
        id: existing?.id ?? '',
        name: _nameController.text.trim(),
        mobile: _mobileController.text.trim(),
        email: _emailController.text.trim().isEmpty ? null : _emailController.text.trim(),
        photo: photoPath,
        role: _role,
        joinDate: _joinDate,
        dateOfBirth: _dateOfBirth,
        weddingAnniversary: _weddingAnniversary,
        notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
        isActive: _isActive,
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
      );

      if (widget.isEditing) {
        await service.updateMember(member);
      } else {
        final created = await service.createMember(member);
        // Upload photo for newly created member
        if (_selectedPhoto != null) {
          try {
            final newPhotoPath = await service.uploadProfilePhoto(
              created.id,
              _selectedPhoto!,
            );
            await service.updateMember(created.copyWith(photo: newPhotoPath));
          } catch (_) {
            // Roll back the created member so retrying does not hit duplicate mobile.
            try {
              await service.deleteMember(created.id);
            } catch (_) {}
            rethrow;
          }
        }
      }

      ref.invalidate(memberListProvider);
      ref.invalidate(memberDetailProvider);
      ref.invalidate(upcomingBirthdaysProvider);
      ref.invalidate(upcomingAnniversariesProvider);
      ref.invalidate(userProfileProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.isEditing ? 'Member updated' : 'Member added'),
          ),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        // Catch Postgres 23505 unique-violation as fallback for race condition
        final msg = e.toString();
        if (msg.contains('23505') || msg.contains('duplicate key')) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('This mobile number is already registered'),
              backgroundColor: AppTheme.errorColor,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(ErrorUtils.friendlyMessage(e)),
              backgroundColor: AppTheme.errorColor,
              action: SnackBarAction(
                label: 'Retry',
                textColor: Colors.white,
                onPressed: () => _saveMember(existing),
              ),
            ),
          );
        }
      }
    }
  }

  IconData _roleIcon(MemberRole role) {
    switch (role) {
      case MemberRole.admin:
        return Icons.admin_panel_settings;
      case MemberRole.volunteer:
        return Icons.volunteer_activism;
      case MemberRole.member:
        return Icons.person;
    }
  }
}
