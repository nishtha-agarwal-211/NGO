import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../config/theme.dart';
import '../../models/event.dart';
import '../../models/project.dart';
import '../../services/event_service.dart';
import '../../services/project_service.dart';
import '../../utils/error_utils.dart';

/// Create/edit event form matching `public.event` (PRD v2.0).
/// Requires project and date; preserves form state on save failure and offers Retry.
class EventFormScreen extends ConsumerStatefulWidget {
  final String? eventId;
  final String? projectId;

  const EventFormScreen({super.key, this.eventId, this.projectId});

  bool get isEditing => eventId != null;

  @override
  ConsumerState<EventFormScreen> createState() => _EventFormScreenState();
}

class _EventFormScreenState extends ConsumerState<EventFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _locationController = TextEditingController();
  final _beneficiaryCountController = TextEditingController();
  final _notesController = TextEditingController();

  String? _selectedProjectId;
  bool _isOneDay = true;
  DateTime _eventDate = Event.todayIst;
  DateTime _endDate = Event.todayIst;

  bool _isSaving = false;
  bool _isLoaded = false;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    _selectedProjectId = widget.projectId;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _locationController.dispose();
    _beneficiaryCountController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _loadEvent(Event event) {
    if (_isLoaded) return;
    _isLoaded = true;
    _nameController.text = event.name ?? '';
    _locationController.text = event.location ?? '';
    _beneficiaryCountController.text =
        event.beneficiaryCount > 0 ? event.beneficiaryCount.toString() : '';
    _notesController.text = event.notes ?? '';
    _selectedProjectId = event.projectId;
    _isOneDay = event.isOneDay;
    _eventDate = event.eventDate;
    _endDate = event.endDate ?? event.eventDate;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isEditing) {
      final eventAsync = ref.watch(eventDetailProvider(widget.eventId!));
      return eventAsync.when(
        data: (event) {
          if (event == null) {
            return Scaffold(
              appBar: AppBar(title: const Text('Edit Event')),
              body: const Center(child: Text('Event not found')),
            );
          }
          _loadEvent(event);
          return _buildForm(context, event);
        },
        loading: () => Scaffold(
          appBar: AppBar(title: const Text('Edit Event')),
          body: const Center(child: CircularProgressIndicator()),
        ),
        error: (e, _) => Scaffold(
          appBar: AppBar(title: const Text('Edit Event')),
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(ErrorUtils.friendlyMessage(e)),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: () =>
                      ref.invalidate(eventDetailProvider(widget.eventId!)),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return _buildForm(context, null);
  }

  Widget _buildForm(BuildContext context, Event? existing) {
    final projectsAsync = ref.watch(
      projectListProvider(const ProjectListParams()),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? 'Edit Event' : 'New Event'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (_saveError != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: AppTheme.errorColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                  border: Border.all(
                    color: AppTheme.errorColor.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: AppTheme.errorColor),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _saveError!,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          color: AppTheme.errorColor,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _isSaving ? null : () => _save(existing),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ],

            // ─── Project selector ──────────────────────────────
            _buildSectionHeader('Project *'),
            const SizedBox(height: 8),
            projectsAsync.when(
              data: (projects) => _buildProjectDropdown(projects),
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Row(
                children: [
                  Expanded(
                    child: Text(
                      ErrorUtils.friendlyMessage(e),
                      style: const TextStyle(color: AppTheme.errorColor),
                    ),
                  ),
                  TextButton(
                    onPressed: () => ref.invalidate(projectListProvider),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // ─── Event Name (optional) ─────────────────────────
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Event Name (optional)',
                hintText: 'e.g., 4th Annual, 3rd Annual',
                prefixIcon: Icon(Icons.event_note_outlined),
              ),
            ),
            const SizedBox(height: 16),

            // ─── One Day Event? & Date(s) ──────────────────────
            _buildSectionHeader('One Day Event?'),
            const SizedBox(height: 8),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment<bool>(
                  value: true,
                  label: Text('Yes'),
                  icon: Icon(Icons.today_outlined),
                ),
                ButtonSegment<bool>(
                  value: false,
                  label: Text('No'),
                  icon: Icon(Icons.date_range_outlined),
                ),
              ],
              selected: {_isOneDay},
              onSelectionChanged: (selection) {
                final oneDay = selection.first;
                setState(() {
                  _isOneDay = oneDay;
                  if (!oneDay && _endDate.isBefore(_eventDate)) {
                    _endDate = _eventDate;
                  }
                });
              },
            ),
            const SizedBox(height: 16),

            // ─── Date / Start Date ─────────────────────────────
            _buildDatePickerField(
              label: _isOneDay ? 'Event Date *' : 'Start Date *',
              date: _eventDate,
              onTap: _pickEventDate,
            ),
            if (!_isOneDay) ...[
              const SizedBox(height: 16),
              _buildDatePickerField(
                label: 'End Date *',
                date: _endDate,
                onTap: _pickEndDate,
              ),
            ],
            const SizedBox(height: 16),

            // ─── Location ──────────────────────────────────────
            TextFormField(
              controller: _locationController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Location (optional)',
                prefixIcon: Icon(Icons.location_on_outlined),
              ),
            ),
            const SizedBox(height: 16),

            // ─── Beneficiaries ─────────────────────────────────
            TextFormField(
              controller: _beneficiaryCountController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Beneficiary Count',
                prefixIcon: Icon(Icons.groups_outlined),
                hintText: '0',
              ),
              validator: (v) {
                if (v != null && v.trim().isNotEmpty) {
                  final parsed = int.tryParse(v.trim());
                  if (parsed == null || parsed < 0) {
                    return 'Enter a valid non-negative number';
                  }
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            // ─── Notes ─────────────────────────────────────────
            TextFormField(
              controller: _notesController,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Internal Notes (admin-only, optional)',
                prefixIcon: Icon(Icons.notes_outlined),
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 32),

            // ─── Save Button ───────────────────────────────────
            SizedBox(
              height: 52,
              child: ElevatedButton.icon(
                onPressed: _isSaving ? null : () => _save(existing),
                icon: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(
                  _isSaving
                      ? 'Saving...'
                      : (widget.isEditing ? 'Update Event' : 'Create Event'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProjectDropdown(List<Project> projects) {
    final validSelection = projects.any((p) => p.id == _selectedProjectId)
        ? _selectedProjectId
        : null;

    return DropdownButtonFormField<String>(
      value: validSelection,
      decoration: const InputDecoration(
        prefixIcon: Icon(Icons.folder_outlined),
        hintText: 'Select a project',
      ),
      items: projects
          .map(
            (p) => DropdownMenuItem(
              value: p.id,
              child: Text(p.name),
            ),
          )
          .toList(),
      onChanged: (value) => setState(() => _selectedProjectId = value),
      validator: (v) =>
          v == null || v.isEmpty ? 'Please select a project' : null,
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
    );
  }

  Widget _buildDatePickerField({
    required String label,
    required DateTime date,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.calendar_today),
        ),
        child: Text(
          DateFormat('EEE, MMM d, yyyy').format(date),
          style: GoogleFonts.inter(
            color: AppTheme.dynamicTextPrimary(context),
          ),
        ),
      ),
    );
  }

  Future<void> _pickEventDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _eventDate,
      firstDate: DateTime(2015),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() {
        _eventDate = picked;
        if (_endDate.isBefore(picked)) {
          _endDate = picked;
        }
      });
    }
  }

  Future<void> _pickEndDate() async {
    final initial = _endDate.isBefore(_eventDate) ? _eventDate : _endDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: _eventDate,
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() => _endDate = picked);
    }
  }

  Future<void> _save(Event? existing) async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedProjectId == null || _selectedProjectId!.isEmpty) {
      setState(() => _saveError = 'Please select a project');
      return;
    }
    if (!_isOneDay && _endDate.isBefore(_eventDate)) {
      setState(() => _saveError = 'End date cannot be before start date');
      return;
    }

    setState(() {
      _isSaving = true;
      _saveError = null;
    });

    try {
      final service = ref.read(eventServiceProvider);
      final now = DateTime.now();
      final count =
          int.tryParse(_beneficiaryCountController.text.trim()) ?? 0;

      final event = Event(
        id: existing?.id ?? '',
        projectId: _selectedProjectId!,
        name: _nameController.text.trim().isEmpty
            ? null
            : _nameController.text.trim(),
        eventDate: _eventDate,
        endDate: _isOneDay ? null : _endDate,
        location: _locationController.text.trim().isEmpty
            ? null
            : _locationController.text.trim(),
        beneficiaryCount: count,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
      );

      final saved = widget.isEditing
          ? await service.updateEvent(event)
          : await service.createEvent(event);

      ref.invalidate(eventListProvider);
      ref.invalidate(upcomingEventsProvider);
      ref.invalidate(projectEventsProvider(saved.projectId));
      ref.invalidate(eventDetailProvider(saved.id));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.isEditing ? 'Event updated' : 'Event created',
            ),
          ),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saveError = ErrorUtils.friendlyMessage(e));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}
