/// Dashboard aggregation model — maps to `GET /api/v1/dashboard` response.
library;

import 'story.dart';

/// A quick-start template card shown on the dashboard.
class TemplateCard {
  final String id;
  final String title;
  final String genre;
  final int castCount;
  final int sceneCount;
  final int estimatedCredits;
  final String coverEmoji;

  const TemplateCard({
    required this.id,
    required this.title,
    required this.genre,
    required this.castCount,
    required this.sceneCount,
    required this.estimatedCredits,
    required this.coverEmoji,
  });

  factory TemplateCard.fromJson(Map<String, dynamic> json) {
    return TemplateCard(
      id: json['id'] as String,
      title: json['title'] as String,
      genre: json['genre'] as String,
      castCount: json['cast_count'] as int,
      sceneCount: json['scene_count'] as int,
      estimatedCredits: json['estimated_credits'] as int,
      coverEmoji: json['cover_emoji'] as String,
    );
  }
}

/// Lightweight story summary for the dashboard recent-stories row.
class RecentStory {
  final String storyId;
  final String title;
  final StoryStatus status;
  final DateTime updatedAt;
  final String? coverImageUrl;

  const RecentStory({
    required this.storyId,
    required this.title,
    required this.status,
    required this.updatedAt,
    this.coverImageUrl,
  });

  factory RecentStory.fromJson(Map<String, dynamic> json) {
    return RecentStory(
      storyId: json['story_id'] as String,
      title: json['title'] as String,
      status: StoryStatus.fromString(json['status'] as String? ?? 'draft'),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      coverImageUrl: json['cover_image_url'] as String?,
    );
  }
}

/// Aggregated dashboard data from the API.
class DashboardData {
  final String displayName;
  final int creditBalance;
  final int storyCount;
  final List<RecentStory> recentStories;
  final List<TemplateCard> templates;

  const DashboardData({
    required this.displayName,
    required this.creditBalance,
    required this.storyCount,
    required this.recentStories,
    required this.templates,
  });

  factory DashboardData.fromJson(Map<String, dynamic> json) {
    return DashboardData(
      displayName: json['display_name'] as String? ?? 'Director',
      creditBalance: json['credit_balance'] as int? ?? 0,
      storyCount: json['story_count'] as int? ?? 0,
      recentStories: (json['recent_stories'] as List<dynamic>?)
              ?.map((s) => RecentStory.fromJson(s as Map<String, dynamic>))
              .toList() ??
          [],
      templates: (json['templates'] as List<dynamic>?)
              ?.map((t) => TemplateCard.fromJson(t as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }
}
