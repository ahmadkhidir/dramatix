/// Cast Library screen — browse and manage saved character profiles.
///
/// Two-column grid of CharacterCards with search, sort/filter, and
/// create new / import to story actions.
/// See docs/Dramatix/screens.md#screen-16-cast-library.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:dramatix/core/domain/entities/character.dart';
import 'package:dramatix/core/network/api_client.dart';
import 'package:dramatix/core/theme/app_colors.dart';
import 'package:dramatix/features/characters/data/repositories/character_repository.dart';
import 'package:dramatix/core/widgets/character_card.dart';

/// Browse and manage the user's saved cast library characters.
class CastLibraryScreen extends StatefulWidget {
  const CastLibraryScreen({super.key});

  @override
  State<CastLibraryScreen> createState() => _CastLibraryScreenState();
}

class _CastLibraryScreenState extends State<CastLibraryScreen> {
  final _searchController = TextEditingController();
  List<Character> _characters = [];
  bool _isLoading = true;
  String? _error;
  String _sortBy = 'updated_at';
  bool _sortDesc = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final service = context.read<CharacterRepository>();
      final result = await service.listCastLibrary(
        search: _searchController.text.isNotEmpty
            ? _searchController.text
            : null,
        sortBy: _sortBy,
        sortDesc: _sortDesc,
      );
      setState(() {
        _characters = result.characters;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cast Library'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Create New Character',
            onPressed: () => _navigateToCreator(),
          ),
        ],
      ),
      body: Column(
        children: [
          // ── Search bar ──────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search by name or trait...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          _load();
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              ),
              onSubmitted: (_) => _load(),
            ),
          ),

          // ── Sort / Filter chips ─────────────────────────
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _sortChip('Recent', 'updated_at', true),
                _sortChip('Name', 'name', false),
              ],
            ),
          ),
          const Divider(height: 1),

          // ── Content ──────────────────────────────────────
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? _buildError(theme)
                    : _characters.isEmpty
                        ? _buildEmpty(theme)
                        : _buildGrid(theme),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _navigateToCreator(),
        tooltip: 'Create New Character',
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildError(ThemeData theme) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.error_outline, size: 48, color: AppColors.errorRed),
          const SizedBox(height: 16),
          Text(_error!, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          ElevatedButton(onPressed: _load, child: const Text('Retry')),
        ],
      ),
    );
  }

  Widget _buildEmpty(ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.people_outline, size: 64, color: AppColors.sceneGray),
            const SizedBox(height: 16),
            Text('No characters yet', style: theme.textTheme.headlineMedium),
            const SizedBox(height: 8),
            Text(
              'Save characters during story creation to reuse them across '
              'your stories.',
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: AppColors.sceneGray),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () => _navigateToCreator(),
              icon: const Icon(Icons.add),
              label: const Text('Create First Character'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGrid(ThemeData theme) {
    return RefreshIndicator(
      onRefresh: _load,
      child: GridView.builder(
        padding: const EdgeInsets.all(12),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          childAspectRatio: 0.75,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
        ),
        itemCount: _characters.length,
        itemBuilder: (context, index) {
          final character = _characters[index];
          return CharacterCard(
            character: character,
            showRole: true,
            showStoryCount: false,
            onTap: () => _navigateToDetail(character.characterId),
            onLongPress: () => _showContextMenu(character),
          );
        },
      ),
    );
  }

  Widget _sortChip(String label, String field, bool desc) {
    final isActive = _sortBy == field && _sortDesc == desc;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: isActive,
        onSelected: (selected) {
          if (selected) {
            setState(() {
              _sortBy = field;
              _sortDesc = desc;
            });
            _load();
          }
        },
      ),
    );
  }

  void _navigateToCreator() {
    context.pushNamed('characterNew').then((_) => _load());
  }

  void _navigateToDetail(String characterId) {
    context.pushNamed('characterDetail', pathParameters: {'id': characterId})
        .then((_) => _load());
  }

  void _showContextMenu(Character character) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Edit'),
              onTap: () {
                Navigator.pop(ctx);
                context.pushNamed(
                  'characterEdit',
                  pathParameters: {'id': character.characterId},
                ).then((_) => _load());
              },
            ),
            ListTile(
              leading: const Icon(Icons.content_copy),
              title: const Text('Duplicate'),
              onTap: () {
                Navigator.pop(ctx);
                // TODO: Implement duplicate on backend, then wire here.
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Duplicate coming in a future slice'),
                  ),
                );
              },
            ),
            ListTile(
              leading: Icon(Icons.add_to_photos,
                  color: AppColors.dramaticCrimson),
              title: const Text('Import to Story'),
              onTap: () {
                Navigator.pop(ctx);
                // TODO: Show story picker bottom sheet (Slice 1.5+).
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Import to Story coming in a future slice'),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete, color: AppColors.errorRed),
              title: const Text('Delete',
                  style: TextStyle(color: AppColors.errorRed)),
              onTap: () async {
                Navigator.pop(ctx);
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Delete Character'),
                    content: Text(
                        'Permanently delete "${character.name}"?'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Cancel'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        style: TextButton.styleFrom(
                            foregroundColor: AppColors.errorRed),
                        child: const Text('Delete'),
                      ),
                    ],
                  ),
                );
                if (confirmed == true && mounted) {
                  try {
                    await context.read<CharacterRepository>()
                        .deleteCharacter(character.characterId);
                    _load();
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Error: $e')),
                      );
                    }
                  }
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
