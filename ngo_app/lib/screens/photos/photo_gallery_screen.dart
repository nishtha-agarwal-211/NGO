import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shimmer/shimmer.dart';


import 'package:url_launcher/url_launcher.dart';

import '../../config/constants.dart';
import '../../config/theme.dart';
import '../../models/photo.dart';
import '../../services/photo_service.dart';
import '../../services/event_service.dart';
import '../../services/auth_service.dart';
import '../../utils/error_utils.dart';
import '../../utils/media_utils.dart';
import '../../widgets/media_video_player.dart';
import '../../widgets/shimmer_widgets.dart';

/// Full-screen photo/video gallery for an event.
/// Supports upload from camera/gallery for photos and videos,
/// grid/full-screen view, caption editing, featured toggle, and deletion.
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
    final selectedPhotos = photos.where((p) => _selectedPhotoIds.contains(p.id)).toList();
    if (selectedPhotos.isEmpty) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusLarge)),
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
      _uploadProgress = 0;
      _uploadStatusText = 'Deleting 0/${selectedPhotos.length}...';
    });

    int deletedCount = 0;
    final photoService = ref.read(photoServiceProvider);

    for (final photo in selectedPhotos) {
      try {
        await photoService.deletePhoto(photo);
        deletedCount++;
        if (mounted) {
          setState(() {
            _uploadProgress = deletedCount / selectedPhotos.length;
            _uploadStatusText = 'Deleting $deletedCount/${selectedPhotos.length}...';
          });
        }
      } catch (e) {
        // Continue deleting remaining items
      }
    }

    ref.invalidate(eventPhotosProvider(widget.eventId));

    if (mounted) {
      _clearSelection();
      setState(() {
        _isUploading = false;
        _uploadProgress = 0;
        _uploadStatusText = null;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$deletedCount item(s) deleted'),
          backgroundColor: AppTheme.successColor,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final photosAsync = ref.watch(eventPhotosProvider(widget.eventId));
    final eventAsync = ref.watch(eventDetailProvider(widget.eventId));
    final isAdminAsync = ref.watch(isAdminProvider);
    final allPhotos = photosAsync.valueOrNull ?? [];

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
                    _selectedPhotoIds.length == allPhotos.length && allPhotos.isNotEmpty
                        ? Icons.deselect
                        : Icons.select_all,
                  ),
                  tooltip: _selectedPhotoIds.length == allPhotos.length && allPhotos.isNotEmpty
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
                if (isAdminAsync.valueOrNull == true && _selectedPhotoIds.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.delete_outline, color: AppTheme.errorColor),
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
                if (allPhotos.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.checklist_outlined),
                    tooltip: 'Select Items',
                    onPressed: () {
                      HapticFeedback.mediumImpact();
                      setState(() => _isSelectionMode = true);
                    },
                  ),
                if (isAdminAsync.valueOrNull == true)
                  PopupMenuButton<String>(
                    enabled: !_isUploading,
                    icon: const Icon(Icons.add_a_photo_outlined),
                    onSelected: _handleUploadOption,
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: 'camera',
                        child: ListTile(
                          leading: Icon(Icons.camera_alt_outlined),
                          title: Text('Take Photo'),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'record_video',
                        child: ListTile(
                          leading: Icon(Icons.videocam_outlined),
                          title: Text('Record Video'),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'gallery',
                        child: ListTile(
                          leading: Icon(Icons.photo_library_outlined),
                          title: Text('Photo from Gallery'),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'video_gallery',
                        child: ListTile(
                          leading: Icon(Icons.video_library_outlined),
                          title: Text('Video from Gallery'),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'multi',
                        child: ListTile(
                          leading: Icon(Icons.photo_library),
                          title: Text('Multiple Photos'),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'video_link',
                        child: ListTile(
                          leading: Icon(Icons.link),
                          title: Text('Add Video Link'),
                          subtitle: Text('YouTube / Vimeo'),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
      body: Column(
        children: [
          // Upload progress indicator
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
                      valueColor: const AlwaysStoppedAnimation(AppTheme.primaryColor),
                    ),
                  ),
                ],
              ),
            ),

          // Photo grid
          Expanded(
            child: photosAsync.when(
              data: (photos) => photos.isEmpty
                  ? _buildEmptyState()
                  : _buildPhotoGrid(photos),
              loading: () => _buildLoadingGrid(),
              error: (error, _) => Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.error_outline,
                        size: 48, color: AppTheme.errorColor.withValues(alpha: 0.5)),
                    const SizedBox(height: 12),
                    Text('Failed to load photos',
                        style: Theme.of(context).textTheme.bodyLarge),
                    const SizedBox(height: 4),
                    Text(ErrorUtils.friendlyMessage(error),
                        style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () => ref.invalidate(eventPhotosProvider(widget.eventId)),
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

  Widget _buildEmptyState() {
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
            'No Photos Yet',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: AppTheme.textSecondary,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            'Tap the camera icon above to add photos',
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
      itemBuilder: (context, index) {
        return const ShimmerGridTile();
      },
    );
  }

  Widget _buildPhotoGrid(List<Photo> photos) {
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
            onLongPress: () {
              if (!_isSelectionMode) {
                setState(() {
                  _isSelectionMode = true;
                  _toggleSelection(photo.id);
                });
              } else {
                _toggleSelection(photo.id);
              }
            },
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
          onToggleFeatured: (photo) => _toggleFeatured(photo),
        ),
      ),
    );
  }

  Future<void> _handleUploadOption(String option) async {
    if (_isUploading) return;
    final photoService = ref.read(photoServiceProvider);
    final event = ref.read(eventDetailProvider(widget.eventId)).valueOrNull;
    if (event == null) return;

    try {
      switch (option) {
        case 'camera':
          final xFile = await photoService.pickImage(source: ImageSource.camera);
          if (xFile != null) {
            await _uploadSinglePhoto(xFile, event.projectId);
          }
          break;
        case 'record_video':
          final xFile = await photoService.pickVideo(source: ImageSource.camera);
          if (xFile != null) {
            await _uploadVideo(xFile, event.projectId);
          }
          break;
        case 'gallery':
          final xFile = await photoService.pickImage(source: ImageSource.gallery);
          if (xFile != null) {
            await _uploadSinglePhoto(xFile, event.projectId);
          }
          break;
        case 'video_gallery':
          final xFile = await photoService.pickVideo(source: ImageSource.gallery);
          if (xFile != null) {
            await _uploadVideo(xFile, event.projectId);
          }
          break;
        case 'multi':
          final xFiles = await photoService.pickMultipleImages();
          if (xFiles.isNotEmpty) {
            await _uploadMultiplePhotos(
              xFiles,
              event.projectId,
            );
          }
          break;
        case 'video_link':
          await _addVideoLink();
          break;
      }
    } catch (e) {
      debugPrint('[PhotoGalleryScreen] Media pick/upload error: $e');
      if (mounted) {
        ErrorUtils.showErrorSnackBar(context, e);
      }
    }
  }

  /// Attach a YouTube/Vimeo link — no upload, no storage cost.
  Future<void> _addVideoLink() async {
    final controller = TextEditingController();
    final input = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
        ),
        title: const Text('Add Video Link'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Paste a YouTube or Vimeo link. Linked videos use no storage or '
              'bandwidth from your Supabase project.',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                hintText: 'https://www.youtube.com/watch?v=…',
                prefixIcon: Icon(Icons.link),
              ),
              onSubmitted: (value) => Navigator.pop(ctx, value),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (input == null || input.trim().isEmpty) return;

    final normalized = MediaUtils.normalizeVideoLink(input);
    if (normalized == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Enter a valid YouTube or Vimeo video link'),
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
      return;
    }

    setState(() {
      _isUploading = true;
      _uploadProgress = 0.5;
      _uploadStatusText = 'Saving video link...';
    });

    try {
      await ref.read(photoServiceProvider).addExternalVideoLink(
            eventId: widget.eventId,
            link: normalized,
          );
      ref.invalidate(eventPhotosProvider(widget.eventId));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Video link added'),
            backgroundColor: AppTheme.successColor,
          ),
        );
      }
    } on MediaValidationException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AppTheme.errorColor),
        );
      }
    } catch (e) {
      if (mounted) {
        ErrorUtils.showErrorSnackBar(context, e);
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

  Future<void> _uploadVideo(XFile videoFile, String projectId) async {
    setState(() {
      _isUploading = true;
      _uploadProgress = 0.5;
      _uploadStatusText = 'Uploading video...';
    });

    try {
      await ref.read(photoServiceProvider).uploadVideo(
            eventId: widget.eventId,
            projectId: projectId,
            videoFile: videoFile,
          );

      ref.invalidate(eventPhotosProvider(widget.eventId));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Video uploaded successfully'),
            backgroundColor: AppTheme.successColor,
          ),
        );
      }
    } on MediaValidationException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AppTheme.errorColor),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Video upload failed: ${ErrorUtils.friendlyMessage(e)}'),
            backgroundColor: AppTheme.errorColor,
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
      _uploadProgress = 0;
      _uploadStatusText = 'Uploading photo...';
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
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Upload failed: $e'),
            backgroundColor: AppTheme.errorColor,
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

        // Refresh the gallery periodically during large batches so photos appear incrementally.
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
            backgroundColor: uploaded > 0 ? AppTheme.successColor : AppTheme.errorColor,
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
          const SnackBar(
            content: Text('Photo deleted'),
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

  Future<void> _toggleFeatured(Photo photo) async {
    try {
      await ref.read(photoServiceProvider).toggleFeatured(photo.id, !photo.isFeatured);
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
              if (photo.thumbnailUrl != null || photo.isPhoto)
                CachedNetworkImage(
                  imageUrl: photo.displayUrl,
                  fit: BoxFit.cover,
                  // Decode at tile size (3-column grid) instead of full res.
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
                    child: Icon(
                      photo.isVideo ? Icons.videocam : Icons.broken_image,
                      color: Colors.white70,
                      size: 32,
                    ),
                  ),
                )
              else
                Container(
                  color: AppTheme.shimmerBase(context),
                  child: const Center(
                    child: Icon(
                      Icons.play_circle_fill,
                      color: Colors.white70,
                      size: 40,
                    ),
                  ),
                ),

              // Video overlay & play icon
              if (photo.isVideo) ...[
                Container(
                  color: Colors.black.withValues(alpha: 0.25),
                ),
                const Center(
                  child: Icon(
                    Icons.play_circle_fill,
                    size: 36,
                    color: Colors.white,
                  ),
                ),
                Positioned(
                  bottom: 4,
                  left: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.videocam, size: 12, color: Colors.white),
                        if (photo.formattedDuration.isNotEmpty) ...[
                          const SizedBox(width: 3),
                          Text(
                            photo.formattedDuration,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],

              // Featured star indicator
              if (photo.isFeatured && !isSelectionMode)
                Positioned(
                  top: 4,
                  right: 4,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppTheme.secondaryColor,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.star,
                      size: 14,
                      color: Colors.white,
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
                      color: isSelected ? AppTheme.primaryColor : Colors.black.withValues(alpha: 0.4),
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
  final Function(Photo) onDelete;
  final Function(Photo) onToggleFeatured;

  const _PhotoViewerScreen({
    required this.photos,
    required this.initialIndex,
    required this.eventId,
    required this.onDelete,
    required this.onToggleFeatured,
  });

  @override
  ConsumerState<_PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends ConsumerState<_PhotoViewerScreen> {
  late PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Photo get _currentPhoto => widget.photos[_currentIndex];

  Future<void> _launchVideo(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open video player')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = ref.watch(isAdminProvider).valueOrNull ?? false;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black.withValues(alpha: 0.8),
        foregroundColor: Colors.white,
        title: Text(
          '${_currentIndex + 1} / ${widget.photos.length}',
          style: const TextStyle(color: Colors.white),
        ),
        actions: [
          if (_currentPhoto.isVideo)
            IconButton(
              icon: const Icon(Icons.open_in_new, color: Colors.white),
              onPressed: () => _launchVideo(_currentPhoto.url),
              tooltip: 'Play in video player',
            ),
          if (isAdmin) ...[
            IconButton(
              icon: Icon(
                _currentPhoto.isFeatured ? Icons.star : Icons.star_border,
                color: _currentPhoto.isFeatured
                    ? AppTheme.secondaryColor
                    : Colors.white,
              ),
              onPressed: () {
                widget.onToggleFeatured(_currentPhoto);
                setState(() {});
              },
              tooltip: 'Toggle featured',
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.white),
              onPressed: () => _confirmDelete(),
              tooltip: _currentPhoto.isVideo ? 'Delete video' : 'Delete photo',
            ),
          ],
        ],
      ),
      body: Stack(
        children: [
          // Swipeable media items
          PageView.builder(
            controller: _pageController,
            itemCount: widget.photos.length,
            onPageChanged: (index) {
              setState(() => _currentIndex = index);
            },
            itemBuilder: (context, index) {
              final photo = widget.photos[index];

              if (photo.isVideo) {
                if (photo.isExternalVideo) {
                  return _buildExternalVideo(photo);
                }
                // Only the visible page owns a controller: swiping to another
                // item pauses and disposes the previous player.
                return MediaVideoPlayer(
                  url: photo.url,
                  posterUrl: photo.thumbnailUrl,
                  isActive: index == _currentIndex,
                );
              }

              // Decode at most at the on-screen physical width so full-res
              // images never inflate the image cache.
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
                      imageUrl: photo.url,
                      fit: BoxFit.contain,
                      memCacheWidth: cacheWidth,
                      placeholder: (context, url) =>
                          const CircularProgressIndicator(color: Colors.white),
                      errorWidget: (context, url, error) =>
                          const Icon(Icons.broken_image, color: Colors.white54, size: 64),
                    ),
                  ),
                ),
              );
            },
          ),

          // Caption overlay
          if (_currentPhoto.caption != null)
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
                    _currentPhoto.caption!,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Poster + launch button for YouTube/Vimeo links (nothing is streamed
  /// in-app, so there is zero storage or bandwidth cost).
  Widget _buildExternalVideo(Photo photo) {
    final poster = photo.thumbnailUrl;
    final host = photo.url.toLowerCase().contains('vimeo') ? 'Vimeo' : 'YouTube';

    return Stack(
      fit: StackFit.expand,
      children: [
        if (poster != null && poster.isNotEmpty)
          CachedNetworkImage(
            imageUrl: poster,
            fit: BoxFit.cover,
            memCacheWidth: AppConstants.detailImageCachePx,
            maxWidthDiskCache: AppConstants.detailImageCachePx,
            placeholder: (_, __) => const ColoredBox(color: Colors.black),
            errorWidget: (_, __, ___) => const ColoredBox(color: Colors.black),
          )
        else
          const ColoredBox(color: Colors.black),
        ColoredBox(color: Colors.black.withValues(alpha: 0.3)),
        Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              GestureDetector(
                onTap: () => _launchVideo(photo.url),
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
                  child: const Icon(
                    Icons.play_arrow_rounded,
                    size: 60,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Linked $host Video',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.9),
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Opens in $host — no data used from app storage',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.6),
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => _launchVideo(photo.url),
                icon: const Icon(Icons.play_circle_fill),
                label: const Text('Watch Video'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Photo'),
        content: const Text('This photo will be permanently deleted. Continue?'),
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
      widget.onDelete(_currentPhoto);
      Navigator.pop(context);
    }
  }
}
