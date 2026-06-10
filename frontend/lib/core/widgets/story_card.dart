/// StoryCard — compact card showing story thumbnail, title, status, and metadata.
///
/// Used on the Dashboard recent-stories row and the My Stories grid/list.
library;

import 'dart:convert';
import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:dramatix/core/domain/entities/story.dart';
import 'package:dramatix/core/theme/app_colors.dart';
import 'model_chip.dart';
import 'status_badge.dart';

/// Returns a genre-based placeholder icon and color for stories without a
/// cover image. Maps genre strings to thematic icons for visual distinction.
({IconData icon, Color color}) _genrePlaceholder(String? genre) {
  switch (genre?.toLowerCase()) {
    case 'drama':
      return (
        icon: Icons.theater_comedy,
        color: AppColors.dramaticCrimson,
      );
    case 'comedy':
      return (
        icon: Icons.emoji_emotions,
        color: const Color(0xFFF59E0B),
      );
    case 'adventure':
      return (
        icon: Icons.explore,
        color: const Color(0xFF10B981),
      );
    case 'romance':
      return (
        icon: Icons.favorite,
        color: const Color(0xFFEC4899),
      );
    case 'mystery':
      return (
        icon: Icons.search,
        color: const Color(0xFF6366F1),
      );
    case 'thriller':
      return (
        icon: Icons.warning_amber,
        color: const Color(0xFFEF4444),
      );
    case 'sci-fi':
      return (
        icon: Icons.rocket_launch,
        color: const Color(0xFF3B82F6),
      );
    case 'fantasy':
      return (
        icon: Icons.auto_stories,
        color: const Color(0xFFA855F7),
      );
    case 'historical':
      return (
        icon: Icons.menu_book,
        color: const Color(0xFF78716C),
      );
    default:
      return (
        icon: Icons.movie_creation_outlined,
        color: AppColors.dramaticCrimson.withValues(alpha: 0.4),
      );
  }
}

/// Builds a thumbnail widget for a story — handles network URLs, data URIs,
/// and null/empty with a genre-based placeholder icon.
///
/// [coverImageUrl] may be:
/// - An HTTP(S) URL from R2/MinIO — rendered via [Image.network].
/// - A `data:image/...;base64,...` URI — decoded and rendered via [Image.memory].
/// - `null` or empty — shows the genre-based placeholder.
Widget buildStoryThumbnail({
  required String? coverImageUrl,
  required String? genre,
  required double height,
  double iconSize = 32,
}) {
  // Log cover URL availability for debugging
  if (coverImageUrl == null || coverImageUrl.isEmpty) {
    developer.log(
      'buildStoryThumbnail: no coverImageUrl — showing genre placeholder '
      '(genre=$genre)',
      name: 'StoryCard',
    );
  }

  return Container(
    height: height,
    decoration: BoxDecoration(
      color: _genrePlaceholder(genre).color.withValues(alpha: 0.08),
    ),
    child: _CoverImage(
      url: coverImageUrl,
      height: height,
      errorBuilder: () => _buildPlaceholderIcon(genre, iconSize),
      loadingBuilder: () => _buildLoadingIndicator(height),
      networkErrorBuilder: () => _buildNetworkErrorIcon(genre, iconSize),
    ),
  );
}

/// Shows an error icon with a subtle exclamation badge when a network image
/// fails to load — visually distinct from the normal "no cover" placeholder.
Widget _buildNetworkErrorIcon(String? genre, double size) {
  final placeholder = _genrePlaceholder(genre);
  return Stack(
    alignment: Alignment.center,
    children: [
      Icon(
        placeholder.icon,
        color: placeholder.color.withValues(alpha: 0.3),
        size: size,
      ),
      Positioned(
        top: 0,
        right: 0,
        child: Icon(
          Icons.error_outline,
          color: AppColors.errorRed.withValues(alpha: 0.7),
          size: size * 0.4,
        ),
      ),
    ],
  );
}

/// Handles all cover image URL types: network, data URI, null/empty.
///
/// Uses [Image.network] for HTTP URLs and [Image.memory] for data URIs.
/// Falls back to [networkErrorBuilder] when a network image fails to load
/// (distinct from [errorBuilder] which handles null/empty URLs).
class _CoverImage extends StatelessWidget {
  final String? url;
  final double height;
  final Widget Function() errorBuilder;
  final Widget Function() loadingBuilder;
  final Widget Function() networkErrorBuilder;

  const _CoverImage({
    required this.url,
    required this.height,
    required this.errorBuilder,
    required this.loadingBuilder,
    required this.networkErrorBuilder,
  });

  @override
  Widget build(BuildContext context) {
    // Case 1: No URL provided — show empty-state placeholder
    if (url == null || url!.isEmpty) {
      return errorBuilder();
    }

    // Case 2: Data URI (base64-encoded)
    if (_isDataUri(url!)) {
      return _buildMemoryImage();
    }

    // Case 3: Network URL — load via Image.network with logging
    developer.log(
      'Image.network loading: $url',
      name: 'CoverImage',
    );

    return Image.network(
      url!,
      fit: BoxFit.cover,
      width: double.infinity,
      height: height,
      cacheWidth: (height * 2).toInt(), // Scale to double height for retina
      cacheHeight: (height * 2).toInt(),
      loadingBuilder: (_, child, progress) {
        if (progress == null) return child;
        return loadingBuilder();
      },
      errorBuilder: (_, Object error, StackTrace? stackTrace) {
        developer.log(
          'Image.network FAILED for: $url — error: $error',
          name: 'CoverImage',
          level: 800, // WARNING level
        );
        return networkErrorBuilder();
      },
    );
  }

  Widget _buildMemoryImage() {
    try {
      // Extract the base64 portion from "data:image/...;base64,PAYLOAD"
      final idx = url!.indexOf(';base64,');
      final payload = idx >= 0 ? url!.substring(idx + 8) : url!;
      final bytes = base64.decode(payload);
      return Image.memory(
        bytes,
        fit: BoxFit.cover,
        width: double.infinity,
        height: height,
        cacheWidth: (height * 2).toInt(),
        cacheHeight: (height * 2).toInt(),
        errorBuilder: (_, __, ___) => networkErrorBuilder(),
      );
    } catch (e) {
      developer.log(
        'Image.memory decode FAILED — error: $e',
        name: 'CoverImage',
        level: 800,
      );
      return networkErrorBuilder();
    }
  }

  static bool _isDataUri(String url) =>
      url.startsWith('data:image/') && url.contains(';base64,');
}

Widget _buildLoadingIndicator(double height) {
  return Container(
    height: height,
    color: AppColors.sceneGray.withValues(alpha: 0.05),
    child: const Center(
      child: CircularProgressIndicator(strokeWidth: 2),
    ),
  );
}

Widget _buildPlaceholderIcon(String? genre, double size) {
  final placeholder = _genrePlaceholder(genre);
  return Center(
    child: Icon(
      placeholder.icon,
      color: placeholder.color.withValues(alpha: 0.5),
      size: size,
    ),
  );
}

/// A card displaying a story's thumbnail, title, status, and key metadata.
class StoryCard extends StatelessWidget {
  final Story story;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const StoryCard({
    super.key,
    required this.story,
    this.onTap,
    this.onLongPress,
  });

  String get _formattedDate {
    final now = DateTime.now();
    final diff = now.difference(story.updatedAt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return DateFormat('MMM d').format(story.updatedAt);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        decoration: BoxDecoration(
          color: theme.cardTheme.color,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: AppColors.sceneGray.withValues(alpha: 0.15),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Thumbnail area
            buildStoryThumbnail(
              coverImageUrl: story.coverImageUrl,
              genre: story.genre,
              height: 100,
            ),
            // Info section
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          story.title,
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      StatusBadge(status: story.status.name),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _formattedDate,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColors.sceneGray,
                          ),
                        ),
                      ),
                      ModelChip(modelName: story.modelSelection.name),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A compact horizontal story card for the Dashboard recent-stories row.
class StoryCardCompact extends StatelessWidget {
  final Story story;
  final VoidCallback? onTap;

  const StoryCardCompact({super.key, required this.story, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 140,
        margin: const EdgeInsets.only(right: 12),
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: AppColors.sceneGray.withValues(alpha: 0.15),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            buildStoryThumbnail(
              coverImageUrl: story.coverImageUrl,
              genre: story.genre,
              height: 70,
              iconSize: 24,
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    story.title,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  StatusBadge(status: story.status.name),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
