import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shimmer/shimmer.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/constants.dart';
import '../../config/theme.dart';
import '../../models/enums.dart';
import '../../models/news_item.dart';
import '../../services/auth_service.dart';
import '../../services/news_service.dart';
import '../../utils/error_utils.dart';

/// News detail screen — shows full press item with YouTube/Vimeo link,
/// private R2 clipping image, article link, and admin edit/delete.
class NewsDetailScreen extends ConsumerWidget {
  final String newsId;

  const NewsDetailScreen({super.key, required this.newsId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final newsAsync = ref.watch(newsDetailProvider(newsId));
    final isAdmin = ref.watch(isAdminProvider).value ?? false;

    return newsAsync.when(
      data: (newsItem) {
        if (newsItem == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('Press item not found')),
          );
        }
        return _NewsDetailContent(
          newsItem: newsItem,
          isAdmin: isAdmin,
        );
      },
      loading: () => Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppTheme.spacingLG),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.error_outline,
                    size: 48, color: AppTheme.errorColor),
                const SizedBox(height: 12),
                Text(
                  ErrorUtils.friendlyMessage(error),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => ref.invalidate(newsDetailProvider(newsId)),
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NewsDetailContent extends ConsumerWidget {
  final NewsItem newsItem;
  final bool isAdmin;

  const _NewsDetailContent({
    required this.newsItem,
    required this.isAdmin,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dateFormat = DateFormat('MMMM d, yyyy');

    final Color badgeColor = switch (newsItem.type) {
      NewsType.video => AppTheme.videoIndicatorColor,
      NewsType.clipping => AppTheme.secondaryDark,
      NewsType.article => AppTheme.infoAccent,
    };

    final IconData typeIcon = switch (newsItem.type) {
      NewsType.video => Icons.play_circle_outline,
      NewsType.clipping => Icons.newspaper_outlined,
      NewsType.article => Icons.article_outlined,
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('Press Detail'),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined),
            onPressed: () => _shareNews(context),
            tooltip: 'Share',
          ),
          if (isAdmin)
            PopupMenuButton<String>(
              onSelected: (value) => _handleMenuAction(context, ref, value),
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'edit',
                  child: ListTile(
                    leading: Icon(Icons.edit_outlined),
                    title: Text('Edit'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                    leading:
                        Icon(Icons.delete_outline, color: AppTheme.errorColor),
                    title: Text('Delete',
                        style: TextStyle(color: AppTheme.errorColor)),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // YouTube thumbnail / Vimeo banner / R2 Clipping image
            if (newsItem.isVideo && newsItem.youtubeThumbnailUrl != null)
              _buildYoutubeThumbnail(context)
            else if (newsItem.isVideo && newsItem.isVimeoUrl)
              _buildVimeoBanner(context)
            else if (newsItem.clippingImageUrl != null &&
                newsItem.clippingImageUrl!.isNotEmpty)
              _buildClippingImage(context),

            Padding(
              padding: const EdgeInsets.all(AppTheme.spacingMD),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Type badge + date
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(typeIcon, size: 16, color: badgeColor),
                            const SizedBox(width: 4),
                            Text(
                              newsItem.type.displayName,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: badgeColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      Text(
                        dateFormat.format(newsItem.publishedDate),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppTheme.dynamicTextHint(context),
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Title
                  Text(
                    newsItem.title,
                    style:
                        Theme.of(context).textTheme.headlineMedium?.copyWith(
                              fontSize: 22,
                            ),
                  ),
                  const SizedBox(height: 12),

                  // Source row
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: AppTheme.adaptiveCardDecoration(
                      context,
                      radius: AppTheme.radiusMedium,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.source_outlined,
                          size: 18,
                          color: AppTheme.dynamicTextSecondary(context),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            newsItem.source,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w500),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Linked project
                  if (newsItem.projectName != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.infoAccent.withValues(alpha: 0.08),
                        borderRadius:
                            BorderRadius.circular(AppTheme.radiusMedium),
                        border: Border.all(
                          color: AppTheme.infoAccent.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.folder_outlined,
                              size: 18, color: AppTheme.infoAccent),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Project: ${newsItem.projectName}',
                              style: const TextStyle(
                                color: AppTheme.infoAccent,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Action buttons
                  if (newsItem.link != null && newsItem.link!.isNotEmpty) ...[
                    if (newsItem.isVideo)
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () => _openUrl(newsItem.link!),
                          icon: const Icon(Icons.play_circle_filled, size: 18),
                          label: Text(newsItem.isVimeoUrl
                              ? 'Watch on Vimeo'
                              : newsItem.isYoutubeUrl
                                  ? 'Watch on YouTube'
                                  : 'Watch Video'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.videoIndicatorColor,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      )
                    else
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () => _openUrl(newsItem.link!),
                          icon: const Icon(Icons.open_in_new, size: 18),
                          label: const Text('Read Full Article'),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildYoutubeThumbnail(BuildContext context) {
    return GestureDetector(
      onTap: () {
        if (newsItem.link != null) _openUrl(newsItem.link!);
      },
      child: Stack(
        children: [
          SizedBox(
            width: double.infinity,
            height: 220,
            child: CachedNetworkImage(
              imageUrl: newsItem.youtubeThumbnailUrl!,
              fit: BoxFit.cover,
              memCacheWidth: AppConstants.detailImageCachePx,
              maxWidthDiskCache: AppConstants.detailImageCachePx,
              placeholder: (_, __) => Shimmer.fromColors(
                baseColor: AppTheme.shimmerBase(context),
                highlightColor: AppTheme.shimmerHighlight(context),
                child: Container(color: Colors.white),
              ),
              errorWidget: (_, __, ___) => Container(
                color: AppTheme.shimmerBase(context),
                child: Icon(Icons.video_library,
                    size: 48, color: AppTheme.dynamicTextHint(context)),
              ),
            ),
          ),
          Positioned.fill(
            child: Container(
              color: Colors.black.withValues(alpha: 0.3),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.videoIndicatorColor.withValues(alpha: 0.9),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.play_arrow,
                    color: Colors.white,
                    size: 40,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVimeoBanner(BuildContext context) {
    return GestureDetector(
      onTap: () {
        if (newsItem.link != null) _openUrl(newsItem.link!);
      },
      child: Container(
        width: double.infinity,
        height: 180,
        color: AppTheme.videoIndicatorColor.withValues(alpha: 0.12),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.videoIndicatorColor.withValues(alpha: 0.9),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.play_arrow,
                  color: Colors.white,
                  size: 36,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Tap to watch on Vimeo',
                style: TextStyle(
                  color: AppTheme.videoIndicatorColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildClippingImage(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: CachedNetworkImage(
        imageUrl: newsItem.clippingImageUrl!,
        cacheKey: newsItem.filePath,
        fit: BoxFit.contain,
        memCacheWidth: AppConstants.detailImageCachePx,
        maxWidthDiskCache: AppConstants.detailImageCachePx,
        placeholder: (_, __) => Shimmer.fromColors(
          baseColor: AppTheme.shimmerBase(context),
          highlightColor: AppTheme.shimmerHighlight(context),
          child: Container(height: 200, color: Colors.white),
        ),
        errorWidget: (_, __, ___) => Container(
          height: 200,
          color: AppTheme.shimmerBase(context),
          child: Icon(Icons.image,
              size: 48, color: AppTheme.dynamicTextHint(context)),
        ),
      ),
    );
  }

  Future<void> _shareNews(BuildContext context) async {
    final text = StringBuffer('${newsItem.title}\n');
    text.write('Source: ${newsItem.source}\n');
    if (newsItem.link != null && newsItem.link!.isNotEmpty) {
      text.write('\n${newsItem.link}');
    }
    await Share.share(text.toString());
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _handleMenuAction(
      BuildContext context, WidgetRef ref, String action) async {
    switch (action) {
      case 'edit':
        context.push('/news/${newsItem.id}/edit');
        break;
      case 'delete':
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Delete Press Item'),
            content: const Text(
                'This will remove this press item from the archive. Continue?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                style:
                    TextButton.styleFrom(foregroundColor: AppTheme.errorColor),
                child: const Text('Delete'),
              ),
            ],
          ),
        );

        if (confirmed == true && context.mounted) {
          try {
            await ref.read(newsServiceProvider).deleteNewsItem(newsItem.id);
            ref.invalidate(newsListProvider);
            ref.invalidate(recentNewsProvider);
            ref.invalidate(newsAvailableYearsProvider);
            ref.invalidate(newsDetailProvider(newsItem.id));
            if (context.mounted) {
              context.pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Press item deleted'),
                  backgroundColor: AppTheme.successColor,
                ),
              );
            }
          } catch (e) {
            if (context.mounted) {
              ErrorUtils.showErrorSnackBar(context, e);
            }
          }
        }
        break;
    }
  }
}
