/// Relationship Mapper screen — define directional dynamics between characters.
///
/// Shows characters as nodes and relationships as directed edges with
/// descriptions. Supports add, delete, and AI auto-generation.
///
/// See docs/Dramatix/screens.md#10-relationship-mapper.
library;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:dramatix/core/domain/entities/character.dart';
import 'package:dramatix/core/domain/entities/character_relationship.dart';
import 'package:dramatix/core/network/api_client.dart';
import 'package:dramatix/core/theme/app_colors.dart';
import 'package:dramatix/features/characters/data/repositories/character_repository.dart';
import 'package:dramatix/features/relationships/data/repositories/character_relationship_repository.dart';

class RelationshipMapperScreen extends StatefulWidget {
  final String storyId;

  const RelationshipMapperScreen({super.key, required this.storyId});

  @override
  State<RelationshipMapperScreen> createState() =>
      _RelationshipMapperScreenState();
}

class _RelationshipMapperScreenState extends State<RelationshipMapperScreen> {
  // State
  bool _loading = true;
  String? _error;

  List<CharacterRelationship> _relationships = [];
  List<Character> _characters = [];
  bool _generating = false;

  CharacterRelationshipRepository get _relRepo =>
      context.read<CharacterRelationshipRepository>();
  CharacterRepository get _charRepo =>
      context.read<CharacterRepository>();

  @override
  void initState() {
    super.initState();
    // Use post-frame callback to access context after build
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadData());
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final chars = await _charRepo.listByStory(widget.storyId);
      final rels = await _relRepo.listByStory(widget.storyId);
      setState(() {
        _characters = chars;
        _relationships = rels;
        _loading = false;
      });
    } on ApiException catch (e) {
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _autoGenerate() async {
    setState(() => _generating = true);
    try {
      final rels = await _relRepo.autoGenerate(widget.storyId);
      setState(() {
        _relationships = rels;
        _generating = false;
      });
    } on ApiException catch (e) {
      setState(() {
        _error = e.message;
        _generating = false;
      });
    }
  }

  Future<void> _addRelationship({
    required String fromId,
    required String toId,
    required String description,
  }) async {
    try {
      final rel = await _relRepo.create(
        storyId: widget.storyId,
        fromCharacterId: fromId,
        toCharacterId: toId,
        description: description,
      );
      setState(() => _relationships.add(rel));
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }

  Future<void> _deleteRelationship(String relId) async {
    try {
      await _relRepo.delete(
        storyId: widget.storyId,
        relationshipId: relId,
      );
      setState(() =>
          _relationships.removeWhere((r) => r.relationshipId == relId));
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }

  String _characterName(String charId) {
    return _characters
            .where((c) => c.characterId == charId)
            .firstOrNull
            ?.name ??
        charId;
  }

  void _showAddSheet({String? preSelectedFromId}) {
    String? selectedFrom = preSelectedFromId;
    String? selectedTo;
    final descController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 24,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Add Relationship',
                      style: Theme.of(ctx).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 16),
                    // Source character
                    DropdownButtonFormField<String>(
                      value: selectedFrom,
                      decoration: const InputDecoration(
                        labelText: 'Source character',
                        border: OutlineInputBorder(),
                      ),
                      items: _characters
                          .where((c) => c.characterId != selectedTo)
                          .map(
                            (c) => DropdownMenuItem(
                              value: c.characterId,
                              child: Text(c.name),
                            ),
                          )
                          .toList(),
                      onChanged: (v) =>
                          setSheetState(() => selectedFrom = v),
                      validator: (v) =>
                          v == null ? 'Select a source character' : null,
                    ),
                    const SizedBox(height: 12),
                    // Target character
                    DropdownButtonFormField<String>(
                      value: selectedTo,
                      decoration: const InputDecoration(
                        labelText: 'Target character',
                        border: OutlineInputBorder(),
                      ),
                      items: _characters
                          .where((c) => c.characterId != selectedFrom)
                          .map(
                            (c) => DropdownMenuItem(
                              value: c.characterId,
                              child: Text(c.name),
                            ),
                          )
                          .toList(),
                      onChanged: (v) =>
                          setSheetState(() => selectedTo = v),
                      validator: (v) =>
                          v == null ? 'Select a target character' : null,
                    ),
                    const SizedBox(height: 12),
                    // Description
                    TextFormField(
                      controller: descController,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        hintText: 'e.g., mentors, secretly admires, rival',
                        border: OutlineInputBorder(),
                      ),
                      maxLength: 500,
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Enter a description'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () {
                          if (formKey.currentState?.validate() ?? false) {
                            _addRelationship(
                              fromId: selectedFrom!,
                              toId: selectedTo!,
                              description: descController.text.trim(),
                            );
                            Navigator.of(ctx).pop();
                          }
                        },
                        child: const Text('Add Relationship'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Character Relationships'),
        actions: [
          if (_loading)
            const Center(child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )),
          // Generate relationships
          if (!_loading && _characters.length >= 2)
            IconButton(
              icon: _generating
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.auto_awesome),
              tooltip: 'Generate relationships',
              onPressed: _generating ? null : _autoGenerate,
            ),
        ],
      ),
      body: _buildBody(theme),
      floatingActionButton: _characters.length >= 2
          ? FloatingActionButton(
              onPressed: () => _showAddSheet(),
              child: const Icon(Icons.add),
            )
          : null,
    );
  }

  Widget _buildBody(ThemeData theme) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 48, color: AppColors.dramaticCrimson),
              const SizedBox(height: 16),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _loadData,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (_characters.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.people_outline, size: 48, color: AppColors.sceneGray),
              const SizedBox(height: 16),
              Text(
                'No characters yet. Cast characters first, then map their relationships.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => context.pop(),
                icon: const Icon(Icons.arrow_back),
                label: const Text('Back to Story'),
              ),
            ],
          ),
        ),
      );
    }

    if (_characters.length == 1) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Add more characters to define relationships between them.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge,
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Character chips row
          _buildCharacterChips(theme),
          const SizedBox(height: 8),

          // Relationship graph summary
          Text(
            '${_relationships.length} relationship${_relationships.length == 1 ? '' : 's'} defined',
            style: theme.textTheme.titleSmall?.copyWith(
              color: AppColors.sceneGray,
            ),
          ),
          const SizedBox(height: 4),

          // Empty state for no relationships
          if (_relationships.isEmpty)
            _buildEmptyRelationships(theme),

          // Relationship list
          ..._relationships.map(
            (rel) => _RelationshipCard(
              relationship: rel,
              fromName: _characterName(rel.fromCharacterId),
              toName: _characterName(rel.toCharacterId),
              onDelete: () => _deleteRelationship(rel.relationshipId),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCharacterChips(ThemeData theme) {
    return SizedBox(
      height: 60,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _characters.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final char = _characters[index];
          return ActionChip(
            avatar: CircleAvatar(
              radius: 14,
              backgroundColor:
                  AppColors.dramaticCrimson.withValues(alpha: 0.12),
              child: Text(
                char.name.isNotEmpty ? char.name[0].toUpperCase() : '?',
                style: const TextStyle(fontSize: 12),
              ),
            ),
            label: Text(char.name),
            onPressed: () => _showAddSheet(
              preSelectedFromId: char.characterId,
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmptyRelationships(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          Icon(Icons.alt_route, size: 48, color: AppColors.sceneGray),
          const SizedBox(height: 16),
          Text(
            'No relationships yet. Tap a character or the + button to define how they relate to each other.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: AppColors.sceneGray,
            ),
          ),
          const SizedBox(height: 16),
          if (_characters.length >= 2)
            OutlinedButton.icon(
              onPressed: _autoGenerate,
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Generate Relationships'),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Relationship card widget
// ---------------------------------------------------------------------------

class _RelationshipCard extends StatelessWidget {
  final CharacterRelationship relationship;
  final String fromName;
  final String toName;
  final VoidCallback onDelete;

  const _RelationshipCard({
    required this.relationship,
    required this.fromName,
    required this.toName,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            // From → To direction
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        fromName,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        child: Icon(Icons.arrow_forward, size: 16),
                      ),
                      Text(
                        toName,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    relationship.description,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppColors.sceneGray,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ),
            ),
            // Delete button
            IconButton(
              icon: Icon(Icons.delete_outline,
                  color: AppColors.dramaticCrimson),
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Delete Relationship'),
                    content: Text(
                      'Remove the relationship "$fromName → $toName"?',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text('Cancel'),
                      ),
                      TextButton(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          onDelete();
                        },
                        child: const Text('Delete',
                            style: TextStyle(color: AppColors.dramaticCrimson)),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
