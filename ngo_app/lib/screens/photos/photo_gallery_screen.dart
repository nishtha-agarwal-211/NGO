import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shimmer/shimmer.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/constants.dart';
import '../../config/theme.dart';
import '../../models/photo.dart';
import '../../services/auth_service.dart';
import '../../services/event_service.dart';
import '../../services/photo_service.dart';
import '../../utils/error_utils.dart';
import '../../utils/media_utils.dart';
import '../../widgets/shimmer_widgets.dart';

/// Full-screen event media gallery (PRD v2.0 F04).
///
/// - Admins can capture/upload compressed photos to private Cloudflare R2,
///   attach Google Drive video/folder links with optional titles, edit titles,
///   and batch-delete items.
/// - Signed-in viewers can browse photos (via temporary R2 links) and open
///   attached Google Drive video links.
class PhotoGalleryScreen extends ConsumerStatefulWidget {
  final String eventId;

  const PhotoGalleryScreen({super.key, required this.eventId});

  @override
  ConsumerState<PhotoGalleryScreen> createState() => _PhotoGalleryScreenState();
}

class _PhotoGalleryScreenState extends ConsumerState<PhotoGalleryScreen> {
  bool _isUploading = false;
  double _uploadProgress = 0;
  String? _uploadStatusText;

  bool _isSelectionMode = false;
  final Set<String> _selectedPhotoIds = {};

  void _toggleSelection(String photoId) {
    HapticFeedback.mediumImpact();
    setState(() {
      if (_selectedPhotoIds.contains(photoId)) {
        _selectedPhotoIds.remove(photoId);
      } else {
        _selectedPhotoIds.add(photoId);
      }
      if (_selectedPhotoIds.isEmpty) {
        _isSelectionMode = false;
      }
    });
  }

  void _selectAll(List<Photo> photos) {
    HapticFeedback.mediumImpact();
    setState(() {
      _selectedPhotoIds.addAll(photos.map((p) => p.id));
    });
  }

  void _clearSelection() {
    setState(() {
      _selectedPhotoIds.clear();
      _isSelectionMode = false;
    });
  }

  Future<void> _deleteSelectedPhotos(List<Photo> photos) async {
    final selectedPhotos =
        photos.where((p) => _selectedPhotoIds.contains(p.id)).toList();
    if (selectedPhotos.isEmpty) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
        ),
        title: Text('Delete ${selectedPhotos.length} item(s)?'),
        content: Text(
          'Are you sure you want to delete ${selectedPhotos.length} selected item(s)? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.errorColor,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    HapticFeedback.mediumImpact();
    setState(() {
      _isUploading = true;
      _uploadProgress = 0.5;
      _uploadStatusText = 'Deleting ${selectedPhotos.length} item(s)...';
    });

    try {
      await ref.read(photoServiceProvider).deleteMultiplePhotos(selectedPhotos);
      ref.invalidate(eventPhotosProvider(widget.eventId));

      if (mounted) {
        _clearSelection();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${selectedPhotos.length} item(s) deleted'),
            backgroundColor: AppTheme.successColor,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Delete failed: ${ErrorUtils.friendlyMessage(e)}'),
            backgroundColor: AppTheme.errorColor,
            action: SnackBarAction(
              label: 'Retry',
              textColor: Colors.white,
              onPressed: () => _deleteSelectedPhotos(photos),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUploading = false;
          _uploadProgress = 0;
          _uploadStatusText = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final photosAsync = ref.watch(eventPhotosProvider(widget.eventId));
    final eventAsync = ref.watch(eventDetailProvider(widget.eventId));
    final isAdmin = ref.watch(isAdminProvider).value ?? false;
    final allPhotos = photosAsync.value ?? [];

    return Scaffold(
      appBar: _isSelectionMode
          ? AppBar(
              leading: IconButton(
                icon: const Icon(Icons.close),
                onPressed: _clearSelection,
              ),
              title: Text('${_selectedPhotoIds.length} selected'),
              actions: [
                IconButton(
                  icon: Icon(
                    _selectedPhotoIds.length == allPhotos.length &&
                            allPhotos.isNotEmpty
                        ? Icons.deselect
                        : Icons.select_all,
                  ),
                  tooltip: _selectedPhotoIds.length == allPhotos.length &&
                          allPhotos.isNotEmpty
                      ? 'Deselect All'
                      : 'Select All',
                  onPressed: () {
                    if (_selectedPhotoIds.length == allPhotos.length) {
                      setState(() => _selectedPhotoIds.clear());
                    } else {
                      _selectAll(allPhotos);
                    }
                  },
                ),
                if (isAdmin && _selectedPhotoIds.isNotEmpty)
                  IconButton(
                    icon: const Icon(
                      Icons.delete_outline,
                      color: AppTheme.errorColor,
                    ),
                    tooltip: 'Delete Selected',
                    onPressed: () => _deleteSelectedPhotos(allPhotos),
                  ),
              ],
            )
          : AppBar(
              title: eventAsync.when(
                data: (event) => Text(event?.displayTitle ?? 'Media Gallery'),
                loading: () => const Text('Media Gallery'),
                error: (_, __) => const Text('Media Gallery'),
              ),
              actions: [
                if (isAdmin && allPhotos.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.checklist_outlined),
                    tooltip: 'Select Items',
                    onPressed: () {
                      HapticFeedback.mediumImpact();
                      setState(() => _isSelectionMode = true);
                    },
                  ),
                if (isAdmin)
                  PopupMenuButton<String>(
                    enabled: !_isUploading,
                    icon: const Icon(Icons.add_a_photo_outlined),
                    onSelected: _handleUploadOption,
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                        value: 'camera',
                        child: ListTile(
                          leading: Icon(Icons.camera_alt_outlined),
                          title: Text('Take Photo'),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      PopupMenuItem(
                        value: 'gallery',
                        child: ListTile(
                          leading: Icon(Icons.photo_library_outlined),
                          title: Text('Photo from Gallery'),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      PopupMenuItem(
                        value: 'multi',
                        child: ListTile(
                          leading: Icon(Icons.photo_library),
                          title: Text('Multiple Photos'),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      PopupMenuItem(
                        value: 'google_drive_link',
                        child: ListTile(
                          leading: Icon(Icons.add_to_drive_outlined),
                          title: Text('Add Google Drive Video'),
                          subtitle: Text('Video file or folder link'),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
      body: Column(
        children: [
          if (_isUploading)
            Container(
              padding: const EdgeInsets.all(AppTheme.spacingMD),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withValues(alpha: 0.05),
                border: Border(
                  bottom: BorderSide(
                    color: AppTheme.primaryColor.withValues(alpha: 0.1),
                  ),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _uploadStatusText ?? 'Uploading...',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: _uploadProgress,
                      backgroundColor: AppTheme.dividerColor,
                      valueColor:
                          const AlwaysStoppedAnimation(AppTheme.primaryColor),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: photosAsync.when(
              data: (photos) => photos.isEmpty
                  ? _buildEmptyState(isAdmin)
                  : _buildPhotoGrid(photos, isAdmin),
              loading: () => _buildLoadingGrid(),
              error: (error, _) => Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 48,
                      color: AppTheme.errorColor.withValues(alpha: 0.5),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Failed to load media',
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      ErrorUtils.friendlyMessage(error),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () =>
                          ref.invalidate(eventPhotosProvider(widget.eventId)),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(bool isAdmin) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withValues(alpha: 0.05),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.photo_library_outlined,
              size: 64,
              color: AppTheme.primaryColor.withValues(alpha: 0.3),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'No Media Yet',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: AppTheme.textSecondary,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            isAdmin
                ? 'Tap the camera icon above to add photos or Google Drive video links'
                : 'No photos or videos have been added for this event yet',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppTheme.textHint,
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingGrid() {
    return GridView.builder(
      padding: const EdgeInsets.all(AppTheme.spacingSM),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
      ),
      itemCount: 12,
      itemBuilder: (context, index) => const ShimmerGridTile(),
    );
  }

  Widget _buildPhotoGrid(List<Photo> photos, bool isAdmin) {
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(eventPhotosProvider(widget.eventId));
      },
      child: GridView.builder(
        padding: const EdgeInsets.all(AppTheme.spacingSM),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 4,
          mainAxisSpacing: 4,
        ),
        itemCount: photos.length,
        itemBuilder: (context, index) {
          final photo = photos[index];
          final isSelected = _selectedPhotoIds.contains(photo.id);
          return _PhotoGridTile(
            photo: photo,
            isSelectionMode: _isSelectionMode,
            isSelected: isSelected,
            onTap: () {
              if (_isSelectionMode) {
                _toggleSelection(photo.id);
              } else {
                _openPhotoViewer(photos, index);
              }
            },
            onLongPress: isAdmin
                ? () {
                    if (!_isSelectionMode) {
                      setState(() {
                        _isSelectionMode = true;
                        _toggleSelection(photo.id);
                      });
                    } else {
                      _toggleSelection(photo.id);
                    }
                  }
                : null,
          );
        },
      ),
    );
  }

  void _openPhotoViewer(List<Photo> photos, int initialIndex) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => _PhotoViewerScreen(
          photos: photos,
          initialIndex: initialIndex,
          eventId: widget.eventId,
          onDelete: (photo) => _deletePhoto(photo),
          onUpdateTitle: (photo, title) => _updateTitle(photo, title),
        ),
      ),
    );
  }

  Future<void> _handleUploadOption(String option) async {
    if (_isUploading) return;
    final photoService = ref.read(photoServiceProvider);
    final event = ref.read(eventDetailProvider(widget.eventId)).value;
    if (event == null) return;

    try {
      switch (option) {
        case 'camera':
          final xFile = await photoService.pickImage(source: ImageSource.camera);
          if (xFile != null) {
            await _uploadSinglePhoto(xFile, event.projectId);
          }
          break;
        case 'gallery':
          final xFile =
              await photoService.pickImage(source: ImageSource.gallery);
          if (xFile != null) {
            await _uploadSinglePhoto(xFile, event.projectId);
          }
          break;
        case 'multi':
          final xFiles = await photoService.pickMultipleImages();
          if (xFiles.isNotEmpty) {
            await _uploadMultiplePhotos(xFiles, event.projectId);
          }
          break;
        case 'google_drive_link':
          await _addGoogleDriveVideoLink();
          break;
      }
    } catch (e) {
      debugPrint('[PhotoGalleryScreen] Media pick/upload error: $e');
      if (mounted) {
        ErrorUtils.showErrorSnackBar(context, e);
      }
    }
  }

  /// Attach a Google Drive video or folder link with an optional title/label.
  /// Preserves dialog inputs if saving fails so the admin can retry cleanly.
  Future<void> _addGoogleDriveVideoLink({
    String initialUrl = '',
    String initialTitle = '',
  }) async {
    final urlController = TextEditingController(text: initialUrl);
    final titleController = TextEditingController(text: initialTitle);
    String? validationError;

    final result = await showDialog<({String url, String title})>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
          ),
          title: const Text('Add Google Drive Video'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Paste a Google Drive video file or folder link. Ensure Drive '
                'sharing permissions allow signed-in members to view.',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: urlController,
                autofocus: true,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Google Drive URL *',
                  hintText: 'https://drive.google.com/file/d/...',
                  prefixIcon: const Icon(Icons.add_to_drive_outlined),
                  errorText: validationError,
                ),
                onChanged: (_) {
                  if (validationError != null) {
                    setDialogState(() => validationError = null);
                  }
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: titleController,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: 'Title / Label (optional)',
                  hintText: 'e.g., Food Drive Highlights',
                  prefixIcon: Icon(Icons.title),
                ),
                onSubmitted: (_) {
                  final normalized =
                      MediaUtils.normalizeGoogleDriveLink(urlController.text);
                  if (normalized == null) {
                    setDialogState(() {
                      validationError =
                          'Enter a valid Google Drive file or folder link';
                    });
                    return;
                  }
                  Navigator.pop(
                    ctx,
                    (url: normalized, title: titleController.text.trim()),
                  );
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final normalized =
                    MediaUtils.normalizeGoogleDriveLink(urlController.text);
                if (normalized == null) {
                  setDialogState(() {
                    validationError =
                        'Enter a valid Google Drive file or folder link';
                  });
                  return;
                }
                Navigator.pop(
                  ctx,
                  (url: normalized, title: titleController.text.trim()),
                );
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );

    urlController.dispose();
    titleController.dispose();

    if (result == null) return;

    setState(() {
      _isUploading = true;
      _uploadProgress = 0.5;
      _uploadStatusText = 'Saving Google Drive link...';
    });

    try {
      await ref.read(photoServiceProvider).addGoogleDriveVideoLink(
            eventId: widget.eventId,
            link: result.url,
            title: result.title,
          );
      ref.invalidate(eventPhotosProvider(widget.eventId));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Google Drive video link added'),
            backgroundColor: AppTheme.successColor,
          ),
        );
      }
    } on MediaValidationException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message),
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save link: ${ErrorUtils.friendlyMessage(e)}'),
            backgroundColor: AppTheme.errorColor,
            action: SnackBarAction(
              label: 'Retry',
              textColor: Colors.white,
              onPressed: () => _addGoogleDriveVideoLink(
                initialUrl: result.url,
                initialTitle: result.title,
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUploading = false;
          _uploadProgress = 0;
          _uploadStatusText = null;
        });
      }
    }
  }

  Future<void> _uploadSinglePhoto(XFile file, String projectId) async {
    setState(() {
      _isUploading = true;
      _uploadProgress = 0.4;
      _uploadStatusText = 'Compressing & uploading photo...';
    });

    try {
      await ref.read(photoServiceProvider).uploadPhoto(
            eventId: widget.eventId,
            projectId: projectId,
            file: file,
          );

      ref.invalidate(eventPhotosProvider(widget.eventId));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Photo uploaded successfully'),
            backgroundColor: AppTheme.successColor,
          ),
        );
      }
    } on MediaValidationException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message),
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Upload failed: ${ErrorUtils.friendlyMessage(e)}'),
            backgroundColor: AppTheme.errorColor,
            action: SnackBarAction(
              label: 'Retry',
              textColor: Colors.white,
              onPressed: () => _uploadSinglePhoto(file, projectId),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUploading = false;
          _uploadProgress = 0;
          _uploadStatusText = null;
        });
      }
    }
  }

  Future<void> _uploadMultiplePhotos(List<XFile> files, String projectId) async {
    setState(() {
      _isUploading = true;
      _uploadProgress = 0;
      _uploadStatusText = 'Uploading 0/${files.length}...';
    });

    final photoService = ref.read(photoServiceProvider);
    int uploaded = 0;
    int failed = 0;
    List<XFile> failedFiles = const [];
    int lastRefreshedAt = 0;
    String? lastError;

    try {
      await for (final progress in photoService.uploadMultiplePhotos(
        eventId: widget.eventId,
        projectId: projectId,
        files: files,
      )) {
        uploaded = progress.uploadedCount;
        failed = progress.failedCount;
        failedFiles = progress.failedFiles;
        if (progress.errorMessage != null) {
          lastError = progress.errorMessage;
        }

        if (mounted) {
          setState(() {
            _uploadProgress = progress.progress;
            _uploadStatusText = failed > 0
                ? 'Uploading ${progress.current}/${files.length} ($failed failed)...'
                : 'Uploading ${progress.current}/${files.length}...';
          });
        }

        if (uploaded - lastRefreshedAt >= 10) {
          lastRefreshedAt = uploaded;
          ref.invalidate(eventPhotosProvider(widget.eventId));
        }
      }
    } finally {
      ref.invalidate(eventPhotosProvider(widget.eventId));

      if (mounted) {
        setState(() {
          _isUploading = false;
          _uploadProgress = 0;
          _uploadStatusText = null;
        });

        final String message;
        if (failed == 0) {
          message = '$uploaded/${files.length} photos uploaded';
        } else if (uploaded > 0) {
          message = '$uploaded/${files.length} photos uploaded ($failed failed)';
        } else {
          message = lastError ?? 'Failed to upload photos';
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor:
                failed == 0 ? AppTheme.successColor : AppTheme.errorColor,
            action: failedFiles.isNotEmpty
                ? SnackBarAction(
                    label: 'Retry Failed',
                    textColor: Colors.white,
                    onPressed: () =>
                        _uploadMultiplePhotos(failedFiles, projectId),
                  )
                : null,
          ),
        );
      }
    }
  }

  Future<void> _deletePhoto(Photo photo) async {
    try {
      await ref.read(photoServiceProvider).deletePhoto(photo);
      ref.invalidate(eventPhotosProvider(widget.eventId));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(photo.isVideo ? 'Video link deleted' : 'Photo deleted'),
            backgroundColor: AppTheme.successColor,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ErrorUtils.showErrorSnackBar(context, e);
      }
    }
  }

  Future<void> _updateTitle(Photo photo, String? title) async {
    try {
      await ref.read(photoServiceProvider).updateTitle(photo.id, title);
      ref.invalidate(eventPhotosProvider(widget.eventId));
    } catch (e) {
      if (mounted) {
        ErrorUtils.showErrorSnackBar(context, e);
      }
    }
  }
}

// ─── Photo / Video Grid Tile ────────────────────────────────────────────

class _PhotoGridTile extends StatelessWidget {
  final Photo photo;
  final bool isSelectionMode;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const _PhotoGridTile({
    required this.photo,
    this.isSelectionMode = false,
    this.isSelected = false,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final cacheKey = photo.thumbnailPath ?? photo.filePath ?? photo.id;

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Hero(
        tag: isSelectionMode ? 'photo_select_${photo.id}' : 'photo_${photo.id}',
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (photo.isPhoto && photo.displayUrl.isNotEmpty)
                CachedNetworkImage(
                  imageUrl: photo.displayUrl,
                  cacheKey: cacheKey,
                  fit: BoxFit.cover,
                  memCacheWidth: AppConstants.gridThumbnailCachePx,
                  memCacheHeight: AppConstants.gridThumbnailCachePx,
                  maxWidthDiskCache: AppConstants.gridThumbnailCachePx,
                  maxHeightDiskCache: AppConstants.gridThumbnailCachePx,
                  placeholder: (context, url) => Shimmer.fromColors(
                    baseColor: AppTheme.shimmerBase(context),
                    highlightColor: AppTheme.shimmerHighlight(context),
                    child: Container(color: Colors.white),
                  ),
                  errorWidget: (context, url, error) => Container(
                    color: AppTheme.shimmerBase(context),
                    child: const Icon(
                      Icons.broken_image,
                      color: Colors.white70,
                      size: 32,
                    ),
                  ),
                )
              else
                Container(
                  color: AppTheme.primaryColor.withValues(alpha: 0.12),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        photo.isDriveFolder
                            ? Icons.folder_outlined
                            : Icons.play_circle_fill,
                        color: AppTheme.primaryColor,
                        size: 38,
                      ),
                      if (photo.title != null && photo.title!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Text(
                            photo.title!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

              // Google Drive badge on video tiles
              if (photo.isVideo)
                Positioned(
                  bottom: 4,
                  left: 4,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.72),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          photo.isDriveFolder
                              ? Icons.folder
                              : Icons.add_to_drive,
                          size: 11,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          photo.isDriveFolder ? 'Folder' : 'Drive',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // Selection mode dimming overlay & check badge
              if (isSelectionMode) ...[
                AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  color: isSelected
                      ? AppTheme.primaryColor.withValues(alpha: 0.35)
                      : Colors.black.withValues(alpha: 0.15),
                ),
                Positioned(
                  top: 6,
                  right: 6,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isSelected
                          ? AppTheme.primaryColor
                          : Colors.black.withValues(alpha: 0.4),
                      border: Border.all(
                        color: Colors.white,
                        width: 1.5,
                      ),
                    ),
                    child: isSelected
                        ? const Icon(
                            Icons.check,
                            size: 14,
                            color: Colors.white,
                          )
                        : null,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Full-Screen Photo & Video Viewer ───────────────────────────────────

class _PhotoViewerScreen extends ConsumerStatefulWidget {
  final List<Photo> photos;
  final int initialIndex;
  final String eventId;
  final Future<void> Function(Photo) onDelete;
  final Future<void> Function(Photo, String?) onUpdateTitle;

  const _PhotoViewerScreen({
    required this.photos,
    required this.initialIndex,
    required this.eventId,
    required this.onDelete,
    required this.onUpdateTitle,
  });

  @override
  ConsumerState<_PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends ConsumerState<_PhotoViewerScreen> {
  late PageController _pageController;
  late int _currentIndex;
  late List<Photo> _items;

  @override
  void initState() {
    super.initState();
    _items = List<Photo>.from(widget.photos);
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Photo get _currentPhoto => _items[_currentIndex];

  Future<void> _launchVideo(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open Google Drive link')),
      );
    }
  }

  Future<void> _editTitle() async {
    final controller = TextEditingController(text: _currentPhoto.title ?? '');
    final newTitle = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Title / Label'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Enter an optional title or label',
          ),
          onSubmitted: (val) => Navigator.pop(ctx, val),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (newTitle == null) return;
    final trimmed = newTitle.trim();
    await widget.onUpdateTitle(_currentPhoto, trimmed.isEmpty ? null : trimmed);
    if (mounted) {
      setState(() {
        _items[_currentIndex] = _currentPhoto.copyWith(
          title: trimmed.isEmpty ? null : trimmed,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = ref.watch(isAdminProvider).value ?? false;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black.withValues(alpha: 0.8),
        foregroundColor: Colors.white,
        title: Text(
          '${_currentIndex + 1} / ${_items.length}',
          style: const TextStyle(color: Colors.white),
        ),
        actions: [
          if (_currentPhoto.isVideo)
            IconButton(
              icon: const Icon(Icons.open_in_new, color: Colors.white),
              onPressed: () => _launchVideo(_currentPhoto.effectiveVideoUrl),
              tooltip: 'Open in Google Drive',
            ),
          if (isAdmin) ...[
            IconButton(
              icon: const Icon(Icons.edit_outlined, color: Colors.white),
              onPressed: _editTitle,
              tooltip: 'Edit title',
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.white),
              onPressed: _confirmDelete,
              tooltip: _currentPhoto.isVideo ? 'Delete video link' : 'Delete photo',
            ),
          ],
        ],
      ),
      body: Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            itemCount: _items.length,
            onPageChanged: (index) {
              setState(() => _currentIndex = index);
            },
            itemBuilder: (context, index) {
              final photo = _items[index];

              if (photo.isVideo) {
                return _buildGoogleDriveVideo(photo);
              }

              final cacheWidth = (MediaQuery.sizeOf(context).width *
                      MediaQuery.devicePixelRatioOf(context))
                  .round()
                  .clamp(
                    AppConstants.gridThumbnailCachePx,
                    AppConstants.detailImageCachePx,
                  );

              return InteractiveViewer(
                child: Hero(
                  tag: 'photo_${photo.id}',
                  child: Center(
                    child: CachedNetworkImage(
                      imageUrl: photo.url ?? '',
                      cacheKey: photo.filePath ?? photo.id,
                      fit: BoxFit.contain,
                      memCacheWidth: cacheWidth,
                      placeholder: (context, url) =>
                          const CircularProgressIndicator(color: Colors.white),
                      errorWidget: (context, url, error) => const Icon(
                        Icons.broken_image,
                        color: Colors.white54,
                        size: 64,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          if (_currentPhoto.title != null && _currentPhoto.title!.isNotEmpty)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.all(AppTheme.spacingMD),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.7),
                    ],
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Text(
                    _currentPhoto.title!,
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildGoogleDriveVideo(Photo photo) {
    final defaultTitle = photo.isDriveFolder
        ? 'Google Drive Video Folder'
        : 'Google Drive Video';
    final displayTitle = (photo.title != null && photo.title!.isNotEmpty)
        ? photo.title!
        : defaultTitle;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            GestureDetector(
              onTap: () => _launchVideo(photo.effectiveVideoUrl),
              child: Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor.withValues(alpha: 0.9),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.5),
                      blurRadius: 16,
                    ),
                  ],
                ),
                child: Icon(
                  photo.isDriveFolder
                      ? Icons.folder_open_rounded
                      : Icons.play_arrow_rounded,
                  size: 54,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              displayTitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.95),
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Opens in Google Drive',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.65),
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () => _launchVideo(photo.effectiveVideoUrl),
              icon: const Icon(Icons.open_in_new),
              label: Text(
                photo.isDriveFolder ? 'Open Drive Folder' : 'Watch in Google Drive',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_currentPhoto.isVideo ? 'Delete Video Link' : 'Delete Photo'),
        content: Text(
          _currentPhoto.isVideo
              ? 'This Google Drive video link will be removed from the event. Continue?'
              : 'This photo will be permanently deleted. Continue?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.errorColor),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await widget.onDelete(_currentPhoto);
      if (mounted) Navigator.pop(context);
    }
  }
}
