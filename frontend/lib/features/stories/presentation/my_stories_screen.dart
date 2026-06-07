/// My Stories — browse, search, filter, and manage all stories.
///
/// Features:
/// - Grid/List view toggle
/// - Status filter chips (All, Drafts, Generating, Ready, Failed)
/// - Sort dropdown (Newest, Oldest, Title A-Z)
/// - Search bar
/// - StoryCards with long-press context menu (Duplicate, Delete)
/// - Pull-to-refresh
/// - Empty states per docs/Dramatix/screens.md#14-my-stories.
///
/// The bottom navigation bar is handled by the parent AppShell widget
/// via StatefulShellRoute.indexedStack — this screen does not own a nav bar.

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:dramatix/core/domain/entities/story.dart';
import 'package:dramatix/core/di/services_provider.dart';
import 'package:dramatix/core/network/api_client.dart';
import 'package:dramatix/core/theme/app_colors.dart';
import 'package:dramatix/core/widgets/empty_state.dart';
import 'package:dramatix/core/widgets/story_card.dart';

class MyStoriesScreen extends StatefulWidget {
  const MyStoriesScreen({super.key});

  @override
  State<MyStoriesScreen> createState() => _MyStoriesScreenState();
}

class _MyStoriesScreenState extends State<MyStoriesScreen> {
  bool _loading = true;
  String? _error;
  List<Story> _stories = [];

  // Filters
  bool _gridView = true;
  String? _statusFilter;
  String _sortBy = 'updated_at';
  bool _sortDesc = true;
  String _search = '';

  final _searchController = TextEditingController();

  static const _statusFilters = <String?>[
    null, // All
    'draft',
    'generating',
    'completed',
    'failed',
  ];

  static const _statusLabels = <String>[
    'All',
    'Drafts',
    'Generating',
    'Ready',
    'Failed',
  ];

  @override
  void initState() {
    super.initState();
    _fetchStories();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchStories() async {
    setState(() {
      _loading = _stories.isEmpty;
      _error = null;
    });

    try {
      final services = context.read<ServicesProvider>();
      final result = await services.storyService.listStories(
        status: _statusFilter,
        search: _search.isNotEmpty ? _search : null,
        sortBy: _sortBy,
        sortDesc: _sortDesc,
      );
      if (mounted) {
        setState(() {
          _stories = result.stories;
          _loading = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.message;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not load stories.';
        });
      }
    }
  }

  Future<void> _deleteStory(Story story) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Story'),
        content: Text('Delete "${story.title}"? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.errorRed),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        final services = context.read<ServicesProvider>();
        await services.storyService.deleteStory(story.storyId);
        _fetchStories();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Failed to delete story')),
          );
        }
      }
    }
  }

  Future<void> _duplicateStory(Story story) async {
    try {
      final services = context.read<ServicesProvider>();
      await services.storyService.duplicateStory(story.storyId);
      _fetchStories();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('"${story.title}" duplicated')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to duplicate story')),
        );
      }
    }
  }

  void _showSortMenu() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Sort by',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            ListTile(
              leading: const Icon(Icons.access_time),
              title: const Text('Newest first'),
              selected: _sortBy == 'updated_at' && _sortDesc,
              onTap: () {
                setState(() {
                  _sortBy = 'updated_at';
                  _sortDesc = true;
                });
                Navigator.pop(ctx);
                _fetchStories();
              },
            ),
            ListTile(
              leading: const Icon(Icons.access_time),
              title: const Text('Oldest first'),
              selected: _sortBy == 'updated_at' && !_sortDesc,
              onTap: () {
                setState(() {
                  _sortBy = 'updated_at';
                  _sortDesc = false;
                });
                Navigator.pop(ctx);
                _fetchStories();
              },
            ),
            ListTile(
              leading: const Icon(Icons.sort_by_alpha),
              title: const Text('Title A-Z'),
              selected: _sortBy == 'title' && !_sortDesc,
              onTap: () {
                setState(() {
                  _sortBy = 'title';
                  _sortDesc = false;
                });
                Navigator.pop(ctx);
                _fetchStories();
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Stories'),
        actions: [
          IconButton(
            icon: Icon(_gridView ? Icons.view_list : Icons.grid_view),
            onPressed: () => setState(() => _gridView = !_gridView),
            tooltip: _gridView ? 'List view' : 'Grid view',
          ),
          IconButton(
            icon: const Icon(Icons.sort),
            onPressed: _showSortMenu,
            tooltip: 'Sort',
          ),
        ],
      ),
      body: Column(
        children: [
          // Search bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search stories...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _search.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _search = '');
                          _fetchStories();
                        },
                      )
                    : null,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
              onChanged: (value) {
                setState(() => _search = value);
              },
              onSubmitted: (_) => _fetchStories(),
            ),
          ),

          // Status filter chips
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: List.generate(_statusFilters.length, (i) {
                final isSelected = _statusFilter == _statusFilters[i];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FilterChip(
                    label: Text(_statusLabels[i]),
                    selected: isSelected,
                    onSelected: (_) {
                      setState(() {
                        _statusFilter =
                            isSelected ? null : _statusFilters[i];
                      });
                      _fetchStories();
                    },
                  ),
                );
              }),
            ),
          ),

          const Divider(height: 1),

          // Content
          Expanded(
            child: RefreshIndicator(
              onRefresh: _fetchStories,
              child: _buildContent(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    if (_loading) {
      return _gridView
          ? GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 0.75,
              ),
              itemCount: 6,
              itemBuilder: (_, __) => Container(
                decoration: BoxDecoration(
                  color: AppColors.sceneGray.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: 6,
              itemBuilder: (_, __) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Container(
                  height: 80,
                  decoration: BoxDecoration(
                    color: AppColors.sceneGray.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            );
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, style: const TextStyle(color: AppColors.errorRed)),
            const SizedBox(height: 12),
            TextButton(onPressed: _fetchStories, child: const Text('Retry')),
          ],
        ),
      );
    }

    if (_stories.isEmpty) {
      final hasFilter = _statusFilter != null || _search.isNotEmpty;
      return EmptyState(
        icon: Icons.movie_creation_outlined,
        message: hasFilter
            ? 'No stories match this filter.'
            : 'No stories yet. Ready to direct your first scene?',
        subtitle:
            hasFilter ? 'Try clearing filters or searching differently.' : null,
        ctaLabel: hasFilter ? 'Clear Filters' : 'New Story',
        onCta: hasFilter
            ? () {
                setState(() {
                  _statusFilter = null;
                  _search = '';
                  _searchController.clear();
                });
                _fetchStories();
              }
            : () => context.push('/story/new'),
      );
    }

    // Populated
    if (_gridView) {
      return GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 0.72,
        ),
        itemCount: _stories.length,
        itemBuilder: (context, index) {
          final story = _stories[index];
          return StoryCard(
            story: story,
            onTap: () => context.push('/story/${story.storyId}'),
            onLongPress: () => _showContextMenu(story),
          );
        },
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _stories.length,
      itemBuilder: (context, index) {
        final story = _stories[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: StoryCard(
            story: story,
            onTap: () => context.push('/story/${story.storyId}'),
            onLongPress: () => _showContextMenu(story),
          ),
        );
      },
    );
  }

  void _showContextMenu(Story story) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                story.title,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.copy),
              title: const Text('Duplicate'),
              onTap: () {
                Navigator.pop(ctx);
                _duplicateStory(story);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete, color: AppColors.errorRed),
              title: const Text(
                'Delete',
                style: TextStyle(color: AppColors.errorRed),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _deleteStory(story);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
