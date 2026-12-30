import 'dart:io' as io;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../config/constants.dart';
import '../../config/theme.dart';
import '../../models/enums.dart';
import '../../models/event.dart';
import '../../models/news_item.dart';
import '../../services/event_service.dart';
import '../../services/news_service.dart';
import '../../services/project_service.dart';
import '../../utils/error_utils.dart';
import '../../utils/media_utils.dart';

/// Press item form screen — admin-only, for creating/editing `public.news_item`.
/// Supports article URLs, newspaper clippings (uploaded to private R2),
/// YouTube/Vimeo video links, and optional project linking.
class NewsFormScreen extends ConsumerStatefulWidget {
  final String? newsId;

  const NewsFormScreen({super.key, this.newsId});

  bool get isEditing => newsId != null;

  @override
  ConsumerState<NewsFormScreen> createState() => _NewsFormScreenState();
}

class _NewsFormScreenState extends ConsumerState<NewsFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _sourceController = TextEditingController();
  final _linkController = TextEditingController();

  NewsType _type = NewsType.article;
  DateTime _publishedDate = DateTime.now();
  String? _projectId;
  String? _eventId;
  String? _originalEventId;
  String? _filePath;
  String? _originalFilePath;
  String? _clippingImageUrl;
  XFile? _pendingClippingFile;
  bool _isSaving = false;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    if (widget.isEditing) {
      _loadExistingItem();
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _sourceController.dispose();
    _linkController.dispose();
    super.dispose();
  }

  Future<void> _loadExistingItem() async {
    setState(() => _isLoading = true);
    try {
      final newsItem =
          await ref.read(newsServiceProvider).getNewsItemById(widget.newsId!);

      if (newsItem != null && mounted) {
        setState(() {
          _titleController.text = newsItem.title;
          _sourceController.text = newsItem.source;
          _linkController.text = newsItem.link ?? '';
          _type = newsItem.type;
          _publishedDate = newsItem.publishedDate;
          _projectId = newsItem.projectId;
          _eventId = newsItem.eventId;
          _originalEventId = newsItem.eventId;
          _filePath = newsItem.filePath;
          _originalFilePath = newsItem.filePath;
          _clippingImageUrl = newsItem.clippingImageUrl;
        });
      }
    } catch (e) {
      if (mounted) {
        ErrorUtils.showErrorSnackBar(context, e);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final projectsAsync = ref.watch(
      projectListProvider(const ProjectListParams()),
    );
    final eventsAsync = ref.watch(
      eventListProvider(const EventListParams()),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? 'Edit Press Item' : 'Add Press Item'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(AppTheme.spacingMD),
                children: [
                  // Press Type selector
                  Text(
                    'Type',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _TypeCard(
                          label: 'Article',
                          icon: Icons.article_outlined,
                          isSelected: _type == NewsType.article,
                          onTap: () =>
                              setState(() => _type = NewsType.article),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _TypeCard(
                          label: 'Clipping',
                          icon: Icons.newspaper_outlined,
                          isSelected: _type == NewsType.clipping,
                          onTap: () =>
                              setState(() => _type = NewsType.clipping),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _TypeCard(
                          label: 'Video',
                          icon: Icons.play_circle_outline,
                          isSelected: _type == NewsType.video,
                          onTap: () => setState(() => _type = NewsType.video),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Title
                  TextFormField(
                    controller: _titleController,
                    decoration: const InputDecoration(
                      labelText: 'Title *',
                      prefixIcon: Icon(Icons.title),
                    ),
                    textCapitalization: TextCapitalization.sentences,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Title is required';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),

                  // Source Name
                  TextFormField(
                    controller: _sourceController,
                    decoration: const InputDecoration(
                      labelText: 'Source *',
                      prefixIcon: Icon(Icons.source_outlined),
                      hintText: 'e.g. Times of India, YouTube, Vimeo',
                    ),
                    textCapitalization: TextCapitalization.words,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Source is required';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),

                  // Published Date
                  GestureDetector(
                    onTap: _pickDate,
                    child: AbsorbPointer(
                      child: TextFormField(
                        decoration: const InputDecoration(
                          labelText: 'Published Date',
                          prefixIcon: Icon(Icons.calendar_today),
                        ),
                        controller: TextEditingController(
                          text: DateFormat('MMM d, yyyy').format(_publishedDate),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Link (required for Video, optional for Article/Clipping if clipping image exists)
                  TextFormField(
                    controller: _linkController,
                    decoration: InputDecoration(
                      labelText: _type == NewsType.video
                          ? 'YouTube or Vimeo URL *'
                          : 'Link (URL)',
                      prefixIcon: Icon(
                        _type == NewsType.video
                            ? Icons.play_circle_outline
                            : Icons.link,
                      ),
                      hintText: _type == NewsType.video
                          ? 'https://youtube.com/watch?v=... or https://vimeo.com/...'
                          : 'https://...',
                    ),
                    keyboardType: TextInputType.url,
                    validator: (value) {
                      final trimmed = value?.trim() ?? '';
                      if (_type == NewsType.video) {
                        if (trimmed.isEmpty) {
                          return 'Please enter a YouTube or Vimeo link';
                        }
                        if (!NewsItem.isValidVideoUrl(trimmed)) {
                          return 'Enter a valid YouTube or Vimeo URL';
                        }
                        return null;
                      }
                      if (trimmed.isNotEmpty) {
                        final uri = Uri.tryParse(trimmed);
                        if (uri == null ||
                            (uri.scheme != 'http' && uri.scheme != 'https')) {
                          return 'Enter a valid http/https URL';
                        }
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),

                  // Linked Project
                  projectsAsync.when(
                    data: (projects) => DropdownButtonFormField<String?>(
                      value: _projectId,
                      decoration: const InputDecoration(
                        labelText: 'Linked Project (optional)',
                        prefixIcon: Icon(Icons.folder_outlined),
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('None'),
                        ),
                        ...projects.map((p) => DropdownMenuItem<String?>(
                              value: p.id,
                              child: Text(p.name),
                            )),
                      ],
                      onChanged: (value) => setState(() {
                        _projectId = value;
                        if (value != null && _eventId != null) {
                          final events = eventsAsync.value ?? const <Event>[];
                          final matchesProject = events.any(
                            (e) => e.id == _eventId && e.projectId == value,
                          );
                          if (!matchesProject) {
                            _eventId = null;
                          }
                        }
                      }),
                    ),
                    loading: () => const LinearProgressIndicator(),
                    error: (_, __) => const SizedBox(),
                  ),
                  const SizedBox(height: 16),

                  // Linked Event (optional)
                  eventsAsync.when(
                    data: (allEvents) {
                      final filteredEvents = _projectId == null
                          ? allEvents
                          : allEvents
                              .where((e) => e.projectId == _projectId)
                              .toList();
                      final validEventId =
                          filteredEvents.any((e) => e.id == _eventId)
                              ? _eventId
                              : null;

                      return DropdownButtonFormField<String?>(
                        value: validEventId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Linked Event (optional)',
                          prefixIcon: Icon(Icons.event_outlined),
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('None'),
                          ),
                          ...filteredEvents.map(
                            (e) => DropdownMenuItem<String?>(
                              value: e.id,
                              child: Text(
                                e.displayTitle,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (value) {
                          setState(() {
                            _eventId = value;
                            if (value != null && _projectId == null) {
                              final selected = filteredEvents
                                  .where((e) => e.id == value)
                                  .firstOrNull;
                              if (selected != null) {
                                _projectId = selected.projectId;
                              }
                            }
                          });
                        },
                      );
                    },
                    loading: () => const LinearProgressIndicator(),
                    error: (_, __) => const SizedBox(),
                  ),
                  const SizedBox(height: 24),

                  // Clipping image (stored in private R2)
                  Text(
                    _type == NewsType.clipping
                        ? 'Clipping Image *'
                        : 'Clipping Image (optional)',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  if (_pendingClippingFile != null ||
                      (_clippingImageUrl != null &&
                          _clippingImageUrl!.isNotEmpty))
                    Stack(
                      children: [
                        _buildClippingPreview(),
                        Positioned(
                          top: 8,
                          right: 8,
                          child: IconButton.filled(
                            onPressed: () {
                              setState(() {
                                _pendingClippingFile = null;
                                _clippingImageUrl = null;
                                _filePath = null;
                              });
                            },
                            icon: const Icon(Icons.close, size: 18),
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.black54,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    )
                  else
                    OutlinedButton.icon(
                      onPressed: _pickClippingImage,
                      icon: const Icon(Icons.add_photo_alternate_outlined),
                      label: const Text('Upload Clipping Image'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 48),
                      ),
                    ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: _isSaving ? null : _saveNewsItem,
              child: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(widget.isEditing ? 'Update' : 'Save'),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildClippingPreview() {
    final pending = _pendingClippingFile;

    final Widget image = pending != null
        ? (kIsWeb
            ? Image.network(
                pending.path,
                height: 150,
                width: double.infinity,
                fit: BoxFit.cover,
              )
            : Image.file(
                io.File(pending.path),
                height: 150,
                width: double.infinity,
                fit: BoxFit.cover,
                cacheWidth: 900,
                errorBuilder: (_, __, ___) => const SizedBox(
                  height: 150,
                  child: Center(child: Icon(Icons.broken_image)),
                ),
              ))
        : CachedNetworkImage(
            imageUrl: _clippingImageUrl!,
            cacheKey: _filePath,
            height: 150,
            width: double.infinity,
            fit: BoxFit.cover,
            memCacheWidth: 900,
            maxWidthDiskCache: 900,
            placeholder: (_, __) => const SizedBox(
              height: 150,
              child: Center(child: CircularProgressIndicator()),
            ),
            errorWidget: (_, __, ___) => const SizedBox(
              height: 150,
              child: Center(child: Icon(Icons.broken_image)),
            ),
          );

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
      child: image,
    );
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _publishedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date != null) {
      setState(() => _publishedDate = date);
    }
  }

  Future<void> _pickClippingImage() async {
    final picker = ImagePicker();
    final xFile = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: AppConstants.imageMaxWidth.toDouble(),
      maxHeight: AppConstants.imageMaxHeight.toDouble(),
      imageQuality: 100,
    );

    if (xFile == null) return;

    try {
      await MediaUtils.validateImageFile(xFile);
      if (mounted) {
        setState(() {
          _pendingClippingFile = xFile;
        });
      }
    } catch (e) {
      if (mounted) {
        ErrorUtils.showErrorSnackBar(context, e);
      }
    }
  }

  Future<void> _saveNewsItem() async {
    if (!_formKey.currentState!.validate()) return;

    final linkText = _linkController.text.trim();
    final hasLink = linkText.isNotEmpty;
    final hasClipping =
        _pendingClippingFile != null || (_filePath != null && _filePath!.isNotEmpty);

    if (!hasLink && !hasClipping) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please provide a link or upload a clipping image.'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final newsService = ref.read(newsServiceProvider);
      final now = DateTime.now();

      final item = NewsItem(
        id: widget.newsId ?? '',
        title: _titleController.text.trim(),
        source: _sourceController.text.trim(),
        publishedDate: _publishedDate,
        type: _type,
        link: hasLink ? linkText : null,
        filePath: _filePath,
        projectId: _projectId,
        eventId: _eventId,
        createdAt: now,
        updatedAt: now,
      );

      if (widget.isEditing) {
        await newsService.updateNewsItem(
          item,
          pendingClippingFile: _pendingClippingFile,
          previousFilePath: _originalFilePath,
        );
      } else {
        await newsService.createNewsItem(
          item,
          pendingClippingFile: _pendingClippingFile,
        );
      }

      ref.invalidate(newsListProvider);
      ref.invalidate(recentNewsProvider);
      ref.invalidate(newsAvailableYearsProvider);
      if (_originalEventId != null) {
        ref.invalidate(eventNewsProvider(_originalEventId!));
      }
      if (_eventId != null) {
        ref.invalidate(eventNewsProvider(_eventId!));
      }
      if (widget.isEditing) {
        ref.invalidate(newsDetailProvider(widget.newsId!));
      }

      if (mounted) {
        context.pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.isEditing ? 'Press item updated' : 'Press item created',
            ),
            backgroundColor: AppTheme.successColor,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ErrorUtils.friendlyMessage(e)),
            backgroundColor: AppTheme.errorColor,
            action: SnackBarAction(
              label: 'Retry',
              textColor: Colors.white,
              onPressed: _saveNewsItem,
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}

// ─── Type Card Widget ───────────────────────────────────────────

class _TypeCard extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _TypeCard({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: AppTheme.adaptiveCardDecoration(
          context,
          radius: AppTheme.radiusMedium,
        ).copyWith(
          color: isSelected ? primary.withValues(alpha: 0.12) : null,
          border: Border.all(
            color: isSelected ? primary : AppTheme.dynamicBorder(context),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 28,
              color: isSelected ? primary : AppTheme.dynamicTextHint(context),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected
                    ? primary
                    : AppTheme.dynamicTextSecondary(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
