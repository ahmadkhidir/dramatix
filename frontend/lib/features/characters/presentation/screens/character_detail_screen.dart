/// Character Detail screen — full character profile view.
///
/// Displays reference images gallery, voice profile, personality traits,
/// relationships, and stories the character appears in.
/// See docs/Dramatix/screens.md#screen-17-character-detail.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:dramatix/core/domain/entities/character.dart';
import 'package:dramatix/core/network/api_client.dart';
import 'package:dramatix/core/theme/app_colors.dart';
import 'package:dramatix/features/characters/data/repositories/character_repository.dart';

/// Full-profile read-only view of a character with edit/delete actions.
class CharacterDetailScreen extends StatefulWidget {
  final String characterId;

  const CharacterDetailScreen({super.key, required this.characterId});

  @override
  State<CharacterDetailScreen> createState() => _CharacterDetailScreenState();
}

class _CharacterDetailScreenState extends State<CharacterDetailScreen> {
  Character? _character;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final service = context.read<CharacterRepository>();
      _character = await service.getCharacter(widget.characterId);
      setState(() => _isLoading = false);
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
        title: Text(_character?.name ?? 'Character'),
        actions: [
          if (_character != null)
            PopupMenuButton<String>(
              onSelected: _handleAction,
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'edit',
                  child: ListTile(
                    leading: Icon(Icons.edit),
                    title: Text('Edit'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                    leading: Icon(Icons.delete, color: AppColors.errorRed),
                    title: Text('Delete',
                        style: TextStyle(color: AppColors.errorRed)),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _buildError(theme)
              : _character == null
                  ? _buildNotFound(theme)
                  : _buildContent(theme),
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

  Widget _buildNotFound(ThemeData theme) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.person_off, size: 64, color: AppColors.sceneGray),
          const SizedBox(height: 16),
          Text('Character not found', style: theme.textTheme.headlineMedium),
          const SizedBox(height: 8),
          Text(
            'This character may have been deleted.',
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: AppColors.sceneGray),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(ThemeData theme) {
    final c = _character!;
    // AI-generated characters use 'appearance'; manually saved use 'description'.
    final visualDesc = c.visualAttributes['description'] as String? ??
        c.visualAttributes['appearance'] as String?;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header ───────────────────────────────────────────
          Center(
            child: CircleAvatar(
              radius: 48,
              backgroundColor:
                  AppColors.dramaticCrimson.withValues(alpha: 0.12),
              backgroundImage: c.referenceImages.isNotEmpty
                  ? NetworkImage(c.referenceImages.first.imageUrl)
                  : null,
              child: c.referenceImages.isEmpty
                  ? Text(
                      c.name.isNotEmpty ? c.name[0].toUpperCase() : '?',
                      style: theme.textTheme.displayLarge?.copyWith(
                        color: AppColors.dramaticCrimson,
                      ),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(c.name, style: theme.textTheme.headlineMedium),
          ),
          if (c.role != null) ...[
            const SizedBox(height: 4),
            Center(
              child: Text(
                c.role!,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: AppColors.stageGold,
                ),
              ),
            ),
          ],
          if (c.isCastMember)
            Center(
              child: Chip(
                avatar: const Icon(Icons.bookmark, size: 16),
                label: const Text('Cast Library'),
                backgroundColor: AppColors.stageGold.withValues(alpha: 0.15),
              ),
            ),
          const SizedBox(height: 24),

          // ── Reference Images ──────────────────────────────────
          if (c.referenceImages.isNotEmpty) ...[
            Text('Reference Images', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            SizedBox(
              height: 160,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: c.referenceImages.length,
                itemBuilder: (context, index) {
                  final ref = c.referenceImages[index];
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        ref.imageUrl,
                        width: 120,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          width: 120,
                          color: AppColors.sceneGray.withValues(alpha: 0.2),
                          child: const Icon(Icons.broken_image),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ] else ...[
            _buildEmptySection(
              theme,
              icon: Icons.image_outlined,
              text: 'Add reference images to help your character '
                  'stay consistent across stories.',
            ),
          ],
          const SizedBox(height: 24),

          // ── Visual Description ────────────────────────────────
          if (visualDesc != null && visualDesc.isNotEmpty) ...[
            Text('Visual Description', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(visualDesc),
            const SizedBox(height: 24),
          ],

          // ── Voice Profile ─────────────────────────────────────
          Text('Voice Profile', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          _buildVoiceProfile(theme, c),
          const SizedBox(height: 24),

          // ── Personality ───────────────────────────────────────
          if (c.personalityTraits.isNotEmpty) ...[
            Text('Personality', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: c.personalityTraits
                  .map((t) => Chip(
                        label: Text(t),
                        backgroundColor:
                            AppColors.dramaticCrimson.withValues(alpha: 0.1),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 24),
          ],

          // ── Relationships ─────────────────────────────────────
          if (c.relationships.isNotEmpty) ...[
            Text('Relationships', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final rel in c.relationships)
              if (rel is Map)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    rel['note']?.toString() ?? '',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
            const SizedBox(height: 24),
          ],

          // ── Empty state if no data ────────────────────────────
          if (c.personalityTraits.isEmpty &&
              c.relationships.isEmpty &&
              c.voiceAttributes.isEmpty)
            _buildEmptySection(
              theme,
              icon: Icons.edit_note,
              text: 'Edit this character to add personality traits, '
                  'voice settings, and relationship details.',
            ),
        ],
      ),
    );
  }

  /// Safely parse a voice attribute value that may arrive as a
  /// [num] or a [String] from the API.
  double _parseVoiceNum(dynamic value, {double fallback = 0.0}) {
    if (value == null) return fallback;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? fallback;
    return fallback;
  }

  Widget _buildVoiceProfile(ThemeData theme, Character c) {
    final voice = c.voiceAttributes;
    if (voice.isEmpty) {
      return Text(
        'No voice settings configured.',
        style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.sceneGray),
      );
    }

    final items = <Widget>[];
    if (voice['tone'] != null) {
      items.add(_voiceRow('Tone', voice['tone'].toString()));
    }
    if (voice['accent'] != null && voice['accent'] != 'None') {
      items.add(_voiceRow('Accent', voice['accent'].toString()));
    }
    if (voice['pitch'] != null && voice['pitch'] != '') {
      final pitch = _parseVoiceNum(voice['pitch']);
      final label = pitch > 0.3
          ? 'High'
          : pitch < -0.3
              ? 'Low'
              : 'Medium';
      items.add(_voiceRow('Pitch', label));
    }
    if (voice['pace'] != null && voice['pace'] != '') {
      final pace = _parseVoiceNum(voice['pace']);
      final label = pace > 0.66
          ? 'Fast'
          : pace < 0.33
              ? 'Slow'
              : 'Moderate';
      items.add(_voiceRow('Pace', label));
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(children: items),
      ),
    );
  }

  Widget _voiceRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 70,
            child: Text(
              label,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: AppColors.sceneGray),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  Widget _buildEmptySection(
    ThemeData theme, {
    required IconData icon,
    required String text,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(icon, size: 40, color: AppColors.sceneGray),
            const SizedBox(height: 8),
            Text(
              text,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: AppColors.sceneGray),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleAction(String action) async {
    switch (action) {
      case 'edit':
        if (_character != null) {
          final queryParams = <String, dynamic>{};
          if (_character!.storyId != null) {
            queryParams['story_id'] = _character!.storyId!;
          }
          await context.pushNamed(
            'characterEdit',
            pathParameters: {'id': _character!.characterId},
            queryParameters: queryParams,
          );
          _load(); // Reload after edit
        }
      case 'delete':
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Delete Character'),
            content: Text(
                'Permanently delete "${_character?.name}"? This cannot be undone.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                style:
                    TextButton.styleFrom(foregroundColor: AppColors.errorRed),
                child: const Text('Delete'),
              ),
            ],
          ),
        );
        if (confirmed == true && _character != null && mounted) {
          try {
            await context
                .read<CharacterRepository>()
                .deleteCharacter(_character!.characterId);
            if (mounted) {
              Navigator.of(context).pop(true); // Signal deletion
            }
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Error: $e')),
              );
            }
          }
        }
    }
  }
}
