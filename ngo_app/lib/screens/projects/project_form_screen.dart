import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../config/theme.dart';
import '../../models/project.dart';
import '../../models/enums.dart';
import '../../services/project_service.dart';
import '../../services/event_service.dart';
import '../../utils/error_utils.dart';

/// Create/edit project form matching `public.project` (PRD v2.0).
/// Preserves form state on save failure and offers Retry.
class ProjectFormScreen extends ConsumerStatefulWidget {
  final String? projectId;

  const ProjectFormScreen({super.key, this.projectId});

  bool get isEditing => projectId != null;

  @override
  ConsumerState<ProjectFormScreen> createState() => _ProjectFormScreenState();
}

class _ProjectFormScreenState extends ConsumerState<ProjectFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _recurrenceRuleController = TextEditingController();

  ProjectType _type = ProjectType.ongoing;
  ProjectStatus _status = ProjectStatus.active;

  bool _isSaving = false;
  bool _isLoaded = false;
  bool _generateUpcoming = true;
  String? _saveError;

  static const _quickDays = [
    'Sunday',
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _recurrenceRuleController.dispose();
    super.dispose();
  }

  void _loadProject(Project project) {
    if (_isLoaded) return;
    _isLoaded = true;
    _nameController.text = project.name;
    _type = project.type;
    _status = project.status;
    _recurrenceRuleController.text = project.recurrenceRule ?? '';
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isEditing) {
      final projectAsync = ref.watch(projectDetailProvider(widget.projectId!));
      return projectAsync.when(
        data: (project) {
          if (project == null) {
            return Scaffold(
              appBar: AppBar(title: const Text('Edit Project')),
              body: const Center(child: Text('Project not found')),
            );
          }
          _loadProject(project);
          return _buildForm(context, project);
        },
        loading: () => Scaffold(
          appBar: AppBar(title: const Text('Edit Project')),
          body: const Center(child: CircularProgressIndicator()),
        ),
        error: (e, _) => Scaffold(
          appBar: AppBar(title: const Text('Edit Project')),
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(ErrorUtils.friendlyMessage(e)),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: () =>
                      ref.invalidate(projectDetailProvider(widget.projectId!)),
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

  Widget _buildForm(BuildContext context, Project? existing) {
    final primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? 'Edit Project' : 'New Project'),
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

            // ─── Name ──────────────────────────────────────────
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Project Name *',
                prefixIcon: Icon(Icons.folder_outlined),
                hintText: 'e.g., Wednesday Food Drive',
              ),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Name is required' : null,
            ),
            const SizedBox(height: 24),

            // ─── Project Type ──────────────────────────────────
            _buildSectionHeader('Project Type'),
            const SizedBox(height: 8),
            Row(
              children: ProjectType.values.map((type) {
                final isSelected = _type == type;
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: type != ProjectType.values.last ? 12 : 0,
                    ),
                    child: InkWell(
                      onTap: () => setState(() => _type = type),
                      borderRadius:
                          BorderRadius.circular(AppTheme.radiusMedium),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? primary
                              : primary.withValues(alpha: 0.08),
                          borderRadius:
                              BorderRadius.circular(AppTheme.radiusMedium),
                          border: Border.all(
                            color: isSelected
                                ? primary
                                : AppTheme.dynamicBorder(context),
                          ),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              type == ProjectType.recurring
                                  ? Icons.repeat
                                  : type == ProjectType.upcoming
                                      ? Icons.schedule
                                      : Icons.trending_up,
                              color: isSelected ? Colors.white : primary,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              type.displayName,
                              style: GoogleFonts.inter(
                                fontWeight: FontWeight.w600,
                                color: isSelected ? Colors.white : primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 24),

            // ─── Recurrence Rule (if recurring) ────────────────
            if (_type == ProjectType.recurring) ...[
              _buildSectionHeader('Recurrence Schedule'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _quickDays.map((day) {
                  final rule = 'Every $day';
                  final isSelected = _recurrenceRuleController.text
                      .toLowerCase()
                      .contains(day.toLowerCase());
                  return ChoiceChip(
                    label: Text(day.substring(0, 3)),
                    selected: isSelected,
                    onSelected: (_) {
                      setState(() {
                        _recurrenceRuleController.text = rule;
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _recurrenceRuleController,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Recurrence Rule',
                  prefixIcon: Icon(Icons.repeat),
                  hintText: 'e.g., Every Wednesday at 11:00 AM',
                ),
                validator: (v) {
                  if (_type == ProjectType.recurring &&
                      (v == null || v.trim().isEmpty)) {
                    return 'Recurrence rule is required for recurring projects';
                  }
                  return null;
                },
              ),
              if (!widget.isEditing) ...[
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Generate next 4 weekly events'),
                  subtitle: const Text(
                    'Automatically create upcoming event dates if a weekday is specified',
                  ),
                  value: _generateUpcoming,
                  onChanged: (v) => setState(() => _generateUpcoming = v),
                ),
              ],
              const SizedBox(height: 24),
            ],

            // ─── Status ────────────────────────────────────────
            _buildSectionHeader('Status'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: ProjectStatus.values.map((s) {
                final isSelected = _status == s;
                return ChoiceChip(
                  label: Text(s.displayName),
                  selected: isSelected,
                  onSelected: (_) => setState(() => _status = s),
                );
              }).toList(),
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
                      : (widget.isEditing ? 'Update Project' : 'Create Project'),
                ),
              ),
            ),
          ],
        ),
      ),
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

  Future<void> _save(Project? existing) async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _saveError = null;
    });

    try {
      final service = ref.read(projectServiceProvider);
      final now = DateTime.now();
      final project = Project(
        id: existing?.id ?? '',
        name: _nameController.text.trim(),
        type: _type,
        status: _status,
        recurrenceRule: _type == ProjectType.recurring &&
                _recurrenceRuleController.text.trim().isNotEmpty
            ? _recurrenceRuleController.text.trim()
            : null,
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
      );

      final saved = widget.isEditing
          ? await service.updateProject(project)
          : await service.createProject(project);

      if (!widget.isEditing &&
          _type == ProjectType.recurring &&
          _generateUpcoming &&
          saved.recurrenceDayOfWeek != null) {
        await ref
            .read(eventServiceProvider)
            .generateRecurringEvents(saved.id, weeksAhead: 4);
      }

      ref.invalidate(projectListProvider);
      ref.invalidate(projectDetailProvider(saved.id));
      ref.invalidate(projectEventsProvider(saved.id));
      ref.invalidate(upcomingEventsProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.isEditing
                  ? 'Project updated'
                  : 'Project "${saved.name}" created',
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
