/// Dashboard — home screen and primary launch point.
///
/// Fetches aggregated data from `GET /api/v1/dashboard` and displays:
/// - Welcome message with user's display name
/// - Credit balance badge
/// - Primary "New Story" CTA
/// - Recent stories horizontal scroll (or empty state)
/// - Quick Start template grid
/// - Cast Library shortcut
///
/// States: loading skeleton, populated, empty (new user).
/// See docs/Dramatix/screens.md#4-dashboard.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:dramatix/core/domain/entities/dashboard.dart' as dash;
import 'package:dramatix/core/domain/entities/story.dart' as story_model;
import 'package:dramatix/core/network/api_client.dart';
import 'package:dramatix/core/theme/app_colors.dart';
import 'package:dramatix/features/stories/data/repositories/story_repository.dart';
import 'package:dramatix/core/widgets/credit_badge.dart';
import 'package:dramatix/core/widgets/empty_state.dart';
import 'package:dramatix/core/widgets/story_card.dart';
import 'package:dramatix/core/widgets/template_card.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  dash.DashboardData? _data;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchDashboard();
  }

  Future<void> _fetchDashboard() async {
    setState(() {
      _loading = _data == null; // Only show loader on first fetch
      _error = null;
    });

    try {
      final data = await context.read<StoryRepository>().getDashboard();
      if (mounted) {
        setState(() {
          _data = data;
          _loading = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = '${e.statusCode}: ${e.message}';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not load dashboard: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _data != null ? 'Welcome back, ${_data!.displayName}' : 'Dramatix',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: CreditBadge(
              balance: _data?.creditBalance ?? 0,
              onTap: () => context.push('/credits'),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _fetchDashboard,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Primary CTA
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => context.push('/story/new'),
                icon: const Icon(Icons.add),
                label: const Text('New Story'),
              ),
            ),
            const SizedBox(height: 24),

            if (_loading) ..._buildSkeletons(),
            if (!_loading && _error != null)
              _ErrorBanner(message: _error!, onRetry: _fetchDashboard),
            if (!_loading && _data != null) ..._buildContent(context),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Content builders
  // -------------------------------------------------------------------------

  List<Widget> _buildContent(BuildContext context) {
    final data = _data!;
    return [
      // Recent Stories section
      _SectionHeader(
        title: 'Recent Stories',
        action: data.storyCount > 0 ? 'View All' : null,
        onAction: () => context.go('/stories'),
      ),
      const SizedBox(height: 8),
      if (data.recentStories.isNotEmpty)
        SizedBox(
          height: 180,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: data.recentStories.map((rs) {
              return StoryCardCompact(
                story: _recentToStory(rs),
                onTap: () => context.push('/story/${rs.storyId}'),
              );
            }).toList(),
          ),
        )
      else
        EmptyState(
          icon: Icons.movie_creation_outlined,
          message: 'Cast your first characters',
          ctaLabel: 'New Story',
          onCta: () => context.push('/story/new'),
        ),

      const SizedBox(height: 24),

      // Quick Start templates
      const _SectionHeader(title: 'Quick Start'),
      const SizedBox(height: 8),
      if (data.templates.isNotEmpty)
        SizedBox(
          height: 150,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: data.templates.map((t) {
              return TemplateCardWidget(
                template: t,
                onTap: () => context.push('/story/new'),
              );
            }).toList(),
          ),
        ),

      const SizedBox(height: 24),

      // Your Cast shortcut
      _SectionHeader(
        title: 'Your Cast',
        action: 'View All',
        onAction: () => context.push('/cast-library'),
      ),
      const SizedBox(height: 8),
      const EmptyState(
        icon: Icons.people_outline,
        message: 'No characters in your cast library yet',
      ),
    ];
  }

  List<Widget> _buildSkeletons() {
    return [
      const _SkeletonBlock(height: 180),
      const SizedBox(height: 24),
      const _SkeletonBlock(height: 150),
    ];
  }

  /// Map a RecentStory API response to a Story for the card widget.
  story_model.Story _recentToStory(dash.RecentStory rs) {
    return story_model.Story(
      storyId: rs.storyId,
      userId: '',
      title: rs.title,
      status: rs.status,
      coverImageUrl: rs.coverImageUrl,
      createdAt: rs.updatedAt,
      updatedAt: rs.updatedAt,
    );
  }
}

// ---------------------------------------------------------------------------
// Private sub-widgets
// ---------------------------------------------------------------------------

class _SectionHeader extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;

  const _SectionHeader({
    required this.title,
    this.action,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        if (action != null)
          TextButton(onPressed: onAction, child: Text(action!)),
      ],
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorBanner({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.errorRed.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(message, style: const TextStyle(color: AppColors.errorRed)),
          const SizedBox(height: 8),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

class _SkeletonBlock extends StatelessWidget {
  final double height;
  const _SkeletonBlock({required this.height});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: AppColors.sceneGray.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
    );
  }
}
