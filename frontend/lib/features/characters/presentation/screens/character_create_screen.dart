/// Character Creator screen — wizard step for defining characters.
///
/// Works as both a wizard step (from New Story Setup) and standalone
/// (from Cast Library). Supports creating 1-4 characters per story
/// with full visual, voice, and personality profiles.
///
/// See docs/Dramatix/screens.md#screen-7-character-creator.
library;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:dramatix/core/domain/entities/character.dart';
import 'package:dramatix/core/network/api_client.dart';
import 'package:dramatix/core/theme/app_colors.dart';
import 'package:dramatix/features/characters/data/repositories/character_repository.dart';

// ---------------------------------------------------------------------------
// Personality trait options
// ---------------------------------------------------------------------------

/// Available personality trait chips.
const List<String> kPersonalityTraits = [
  'Confident',
  'Anxious',
  'Sarcastic',
  'Nurturing',
  'Cold',
  'Witty',
  'Stoic',
  'Impulsive',
  'Cunning',
  'Naive',
  'Charismatic',
  'Brooding',
  'Optimistic',
  'Pessimistic',
  'Rebellious',
];

/// Available voice tones.
const List<String> kVoiceTones = [
  'Warm',
  'Sharp',
  'Soft',
  'Booming',
  'Raspy',
  'Melodic',
  'Monotone',
  'Gruff',
  'Breathy',
  'Authoritative',
];

/// Accent options.
const List<String> kAccents = [
  'None',
  'American',
  'British',
  'Australian',
  'Irish',
  'Scottish',
  'French',
  'German',
  'Italian',
  'Spanish',
  'Russian',
  'Indian',
  'Japanese',
  'Korean',
];

/// Role descriptors.
const List<String> kRoles = [
  'Protagonist',
  'Antagonist',
  'Supporting',
  'Mentor',
  'Comic Relief',
  'Love Interest',
  'Villain',
];

/// WP limit for characters per story.
const int kMaxCharactersPerStory = 4;

// ---------------------------------------------------------------------------
// Screen
// ---------------------------------------------------------------------------

/// The Character Creator screen.
class CharacterCreateScreen extends StatefulWidget {
  /// If provided, characters are scoped to this story.
  final String? storyId;

  /// Whether this is being shown as a wizard step (shows progress indicator).
  final bool isWizardStep;

  /// Callback when the user taps "Plan Scenes →" in wizard mode.
  final VoidCallback? onProceedToScenes;

  const CharacterCreateScreen({
    super.key,
    this.storyId,
    this.isWizardStep = false,
    this.onProceedToScenes,
  });

  @override
  State<CharacterCreateScreen> createState() => _CharacterCreateScreenState();
}

class _CharacterCreateScreenState extends State<CharacterCreateScreen> {
  List<Character> _characters = [];
  int? _selectedIndex;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _error;

  // Form controllers for the currently selected character
  final _nameController = TextEditingController();
  final _visualDescController = TextEditingController();
  final _relationshipController = TextEditingController();
  String? _selectedRole;
  String? _selectedTone;
  String? _selectedAccent;
  double _pitch = 0.5; // -0.5 to 0.5 → mapped to display
  double _pace = 0.5; // 0.0 to 1.0
  Set<String> _selectedTraits = {};
  bool _saveToCastLibrary = false;

  /// Whether AI character generation is in progress.
  bool _isGenerating = false;
  String? _generateError;

  /// Counter for generating temporary local IDs for unsaved drafts.
  int _localIdCounter = 0;

  /// Character IDs that exist only locally (not yet persisted to backend).
  final Set<String> _draftIds = {};

  @override
  void initState() {
    super.initState();
    _loadCharacters();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _visualDescController.dispose();
    _relationshipController.dispose();
    super.dispose();
  }

  // -----------------------------------------------------------------------
  // Data loading
  // -----------------------------------------------------------------------

  Future<void> _loadCharacters() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final service = context.read<CharacterRepository>();

      List<Character> characters;
      if (widget.storyId != null) {
        characters = await service.listByStory(widget.storyId!);
      } else {
        final result = await service.listCastLibrary();
        characters = result.characters;
      }

      setState(() {
        _characters = characters;
        _isLoading = false;
        if (_characters.isNotEmpty && _selectedIndex == null) {
          _selectedIndex = 0;
          _populateForm(_characters[0]);
        }
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  // -----------------------------------------------------------------------
  // Character selection
  // -----------------------------------------------------------------------

  void _selectCharacter(int index) {
    // Save current form data before switching
    _saveCurrentToCharacter();

    setState(() {
      _selectedIndex = index;
      _populateForm(_characters[index]);
    });
  }

  void _populateForm(Character c) {
    _nameController.text = c.name;
    _selectedRole = c.role;
    _selectedTone = c.voiceAttributes['tone'] as String?;
    _selectedAccent = c.voiceAttributes['accent'] as String?;
    _pitch = _parsePitch(c.voiceAttributes['pitch']);
    _pace = _parsePace(c.voiceAttributes['pace']);
    _selectedTraits = Set<String>.from(c.personalityTraits);
    _visualDescController.text =
        c.visualAttributes['description'] as String? ?? '';
    _relationshipController.text = c.relationships.isNotEmpty
        ? c.relationships.first['note'] as String? ?? ''
        : '';
    _saveToCastLibrary = c.isCastMember;
  }

  double _parsePitch(dynamic value) {
    if (value is num) return (value.toDouble() + 1) / 2; // map -1..1 → 0..1
    return 0.5;
  }

  double _parsePace(dynamic value) {
    if (value is num) return value.toDouble();
    return 0.5;
  }

  /// Persist the current form state into the selected character object.
  void _saveCurrentToCharacter() {
    if (_selectedIndex == null || _selectedIndex! >= _characters.length) {
      return;
    }
    _characters[_selectedIndex!] = _characters[_selectedIndex!].copyWith(
      name: _nameController.text.trim(),
      role: _selectedRole,
      visualAttributes: {
        'description': _visualDescController.text.trim(),
      },
      voiceAttributes: {
        if (_selectedTone != null) 'tone': _selectedTone,
        if (_selectedAccent != null) 'accent': _selectedAccent,
        'pitch': (_pitch * 2) - 1, // map 0..1 → -1..1
        'pace': _pace,
      },
      personalityTraits: _selectedTraits.toList(),
      relationships: _relationshipController.text.trim().isNotEmpty
          ? [
              {'note': _relationshipController.text.trim()}
            ]
          : [],
      isCastMember: _saveToCastLibrary,
    );
  }

  // -----------------------------------------------------------------------
  // Character CRUD
  // -----------------------------------------------------------------------

  /// AI-generate characters from the story premise.
  ///
  /// Calls the backend auto-generate endpoint, which uses an LLM to
  /// create full character profiles. Generated characters are persisted
  /// immediately and loaded into the local list.
  Future<void> _handleGenerateCharacters() async {
    if (_isGenerating || _isSaving) return;
    if (widget.storyId == null) return;

    final available = kMaxCharactersPerStory - _characters.length;
    if (available <= 0) return;

    setState(() {
      _isGenerating = true;
      _generateError = null;
    });

    try {
      final repo = context.read<CharacterRepository>();
      final generated = await repo.generateCharacters(
        storyId: widget.storyId!,
        count: available,
      );

      if (!mounted) return;

      setState(() {
        _characters.addAll(generated);
        _isGenerating = false;
        // Auto-select the first generated character
        if (_selectedIndex == null && _characters.isNotEmpty) {
          _selectedIndex = _characters.length - generated.length;
          _populateForm(_characters[_selectedIndex!]);
        }
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Generated ${generated.length} character(s)!'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isGenerating = false;
        _generateError = 'Character generation failed. Please try again.';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Generation failed: $e'),
          backgroundColor: AppColors.errorRed,
        ),
      );
    }
  }

  void _addNewCharacter() {
    if (_characters.length >= kMaxCharactersPerStory) return;

    // Save current form state before switching to the new character
    _saveCurrentToCharacter();

    // Create a local draft — no API call until explicit save
    _localIdCounter++;
    final localId = 'draft_$_localIdCounter';
    final draft = Character(
      characterId: localId,
      userId: '',
      storyId: widget.storyId,
      name: 'New Character',
      isCastMember: _saveToCastLibrary,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    setState(() {
      _characters.add(draft);
      _draftIds.add(localId);
      _selectedIndex = _characters.length - 1;
      _populateForm(draft);
    });
  }

  Future<void> _deleteCharacter(int index) async {
    final character = _characters[index];
    final isLocal = _draftIds.contains(character.characterId);

    // Confirm deletion
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Character'),
        content: Text('Remove "${character.name}" from this story? '
            'This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.errorRed,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    _saveCurrentToCharacter();

    // If it's a local draft, just remove from the list — no API call.
    if (isLocal) {
      setState(() {
        _draftIds.remove(character.characterId);
        _characters.removeAt(index);
        _updateSelectionAfterDelete(index);
      });
      return;
    }

    // Persisted character — delete via API.
    setState(() => _isSaving = true);
    try {
      final service = context.read<CharacterRepository>();
      await service.deleteCharacter(character.characterId);

      setState(() {
        _characters.removeAt(index);
        _isSaving = false;
        _updateSelectionAfterDelete(index);
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isSaving = false;
      });
    }
  }

  /// Update the selected index after a character is removed.
  void _updateSelectionAfterDelete(int removedIndex) {
    if (_characters.isEmpty) {
      _selectedIndex = null;
      _clearForm();
    } else if (_selectedIndex != null &&
        _selectedIndex! >= _characters.length) {
      _selectedIndex = _characters.length - 1;
      if (_selectedIndex != null) {
        _populateForm(_characters[_selectedIndex!]);
      }
    } else if (_selectedIndex == removedIndex) {
      _selectedIndex = removedIndex < _characters.length ? removedIndex : null;
      if (_selectedIndex != null) {
        _populateForm(_characters[_selectedIndex!]);
      }
    }
  }

  Future<bool> _saveCurrentCharacter() async {
    if (_selectedIndex == null || _selectedIndex! >= _characters.length) {
      return false;
    }
    _saveCurrentToCharacter();
    final character = _characters[_selectedIndex!];
    final isLocal = _draftIds.contains(character.characterId);

    // Skip save if the character has no meaningful data yet
    if (character.name.isEmpty || character.name == 'New Character') {
      return false;
    }

    setState(() => _isSaving = true);
    try {
      final service = context.read<CharacterRepository>();

      Character saved;
      if (isLocal) {
        // Draft → create via POST
        saved = await service.createCharacter(
          name: character.name,
          storyId: character.storyId,
          role: character.role,
          visualAttributes: character.visualAttributes,
          voiceAttributes: character.voiceAttributes,
          personalityTraits: character.personalityTraits,
          speechPatterns: character.speechPatterns,
          relationships: character.relationships,
          isCastMember: character.isCastMember,
        );
        // Replace the local draft with the persisted character
        _draftIds.remove(character.characterId);
      } else {
        // Persisted → update via PATCH
        saved = await service.updateCharacter(
          character.characterId,
          name: character.name,
          role: character.role,
          visualAttributes: character.visualAttributes,
          voiceAttributes: character.voiceAttributes,
          personalityTraits: character.personalityTraits,
          relationships: character.relationships,
          isCastMember: character.isCastMember,
        );
      }

      setState(() {
        _characters[_selectedIndex!] = saved;
        _isSaving = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isLocal ? 'Character created' : 'Character saved'),
            duration: const Duration(seconds: 1),
          ),
        );
      }
      return true;
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isSaving = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Save failed: $e')),
        );
      }
      return false;
    }
  }

  void _clearForm() {
    _nameController.clear();
    _visualDescController.clear();
    _relationshipController.clear();
    _selectedRole = null;
    _selectedTone = null;
    _selectedAccent = null;
    _pitch = 0.5;
    _pace = 0.5;
    _selectedTraits = {};
    _saveToCastLibrary = false;
    _draftIds.clear();
    _localIdCounter = 0;
  }

  // -----------------------------------------------------------------------
  // "Other" custom value dialog
  // -----------------------------------------------------------------------

  /// Show a dialog allowing the user to type a custom value
  /// that isn't in the predefined options list.
  Future<String?> _showOtherDialog({
    required String title,
    required String label,
    String hint = 'Type your own...',
    String? initialValue,
  }) {
    final controller = TextEditingController(text: initialValue ?? '');
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
            border: const OutlineInputBorder(),
          ),
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          onSubmitted: (value) {
            if (value.trim().isNotEmpty) {
              Navigator.pop(ctx, value.trim());
            }
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              final value = controller.text.trim();
              if (value.isNotEmpty) {
                Navigator.pop(ctx, value);
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  /// Build a small outlined "Other..." chip that triggers the custom input dialog.
  Widget _buildOtherChip({
    required String label,
    required Future<void> Function() onTap,
  }) {
    return ActionChip(
      avatar: const Icon(Icons.add, size: 16),
      label: Text(label),
      onPressed: onTap,
      side: BorderSide(
        color: AppColors.sceneGray.withValues(alpha: 0.5),
      ),
      backgroundColor: Colors.transparent,
    );
  }

  /// Build the role chips including any custom value.
  List<Widget> _buildRoleChips() {
    final chips = <Widget>[];
    for (final role in kRoles) {
      final isSelected = _selectedRole == role;
      chips.add(ChoiceChip(
        label: Text(role),
        selected: isSelected,
        onSelected: (selected) {
          setState(() => _selectedRole = selected ? role : null);
        },
      ));
    }
    // Show custom role as a selected chip if present
    if (_selectedRole != null && !kRoles.contains(_selectedRole!)) {
      chips.add(ChoiceChip(
        label: Text(_selectedRole!),
        selected: true,
        onSelected: (_) {
          setState(() => _selectedRole = null);
        },
      ));
    }
    return chips;
  }

  /// Build the voice tone chips including any custom value.
  List<Widget> _buildToneChips() {
    final chips = <Widget>[];
    for (final tone in kVoiceTones) {
      final isSelected = _selectedTone == tone;
      chips.add(ChoiceChip(
        label: Text(tone),
        selected: isSelected,
        onSelected: (selected) {
          setState(() => _selectedTone = selected ? tone : null);
        },
      ));
    }
    // Show custom tone as a selected chip if present
    if (_selectedTone != null && !kVoiceTones.contains(_selectedTone!)) {
      chips.add(ChoiceChip(
        label: Text(_selectedTone!),
        selected: true,
        onSelected: (_) {
          setState(() => _selectedTone = null);
        },
      ));
    }
    return chips;
  }

  /// Build the personality trait chips including any custom values.
  List<Widget> _buildTraitChips() {
    final chips = <Widget>[];
    // Predefined traits
    for (final trait in kPersonalityTraits) {
      final isSelected = _selectedTraits.contains(trait);
      chips.add(FilterChip(
        label: Text(trait),
        selected: isSelected,
        onSelected: (selected) {
          setState(() {
            if (selected) {
              _selectedTraits.add(trait);
            } else {
              _selectedTraits.remove(trait);
            }
          });
        },
      ));
    }
    // Custom traits
    for (final trait in _selectedTraits) {
      if (!kPersonalityTraits.contains(trait)) {
        chips.add(FilterChip(
          label: Text(trait),
          selected: true,
          onSelected: (_) {
            setState(() => _selectedTraits.remove(trait));
          },
        ));
      }
    }
    return chips;
  }

  // -----------------------------------------------------------------------
  // Build
  // -----------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title:
            Text(widget.isWizardStep ? 'Cast Characters' : 'Character Creator'),
        actions: [
          if (!widget.isWizardStep && _selectedIndex != null)
            TextButton.icon(
              onPressed: _isSaving ? null : _saveCurrentCharacter,
              icon: const Icon(Icons.check, size: 20),
              label: const Text('Save'),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _buildErrorState(theme)
              : _characters.isEmpty
                  ? _buildEmptyState(theme)
                  : _buildContent(theme),
      bottomNavigationBar: widget.isWizardStep && _characters.isNotEmpty
          ? _buildWizardFooter(theme)
          : null,
    );
  }

  Widget _buildErrorState(ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 48, color: AppColors.errorRed),
            const SizedBox(height: 16),
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadCharacters,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.people_outline, size: 64, color: AppColors.sceneGray),
            const SizedBox(height: 16),
            Text(
              'No characters yet',
              style: theme.textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Every story needs a cast. Create your first character.',
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: AppColors.sceneGray),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _isSaving ? null : _addNewCharacter,
              icon: const Icon(Icons.add),
              label: const Text('Add First Character'),
            ),
            if (widget.isWizardStep && widget.storyId != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _isGenerating || _isSaving
                    ? null
                    : _handleGenerateCharacters,
                icon: _isGenerating
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.auto_awesome),
                label: Text(
                    _isGenerating ? 'Generating...' : 'Generate Characters'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.stageGold,
                ),
              ),
              if (_generateError != null) ...[
                const SizedBox(height: 8),
                Text(
                  _generateError!,
                  style: const TextStyle(
                    color: AppColors.errorRed,
                    fontSize: 12,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildContent(ThemeData theme) {
    return Column(
      children: [
        // ── Character avatar row ────────────────────────────
        _buildCharacterRow(theme),

        // AI Generate button for wizard mode
        if (widget.isWizardStep &&
            widget.storyId != null &&
            _characters.length < kMaxCharactersPerStory)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _isGenerating || _isSaving
                    ? null
                    : _handleGenerateCharacters,
                icon: _isGenerating
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.auto_awesome, size: 18),
                label: Text(
                    _isGenerating ? 'Generating...' : 'Generate Characters'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.stageGold,
                ),
              ),
            ),
          ),

        const Divider(height: 1),

        // ── Character form ──────────────────────────────────
        Expanded(
          child: _selectedIndex != null
              ? _buildCharacterForm(theme)
              : Center(
                  child: Text(
                    'Select a character to edit',
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: AppColors.sceneGray),
                  ),
                ),
        ),
      ],
    );
  }

  /// Horizontal scrollable row of character avatar chips.
  Widget _buildCharacterRow(ThemeData theme) {
    return Container(
      height: 100,
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: _characters.length + 1, // +1 for add button
        itemBuilder: (context, index) {
          if (index == _characters.length) {
            // Add button
            final atLimit = _characters.length >= kMaxCharactersPerStory;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Tooltip(
                message: atLimit
                    ? 'Free tier supports up to $kMaxCharactersPerStory characters.'
                    : 'Add character',
                child: InkWell(
                  onTap: atLimit || _isSaving ? null : _addNewCharacter,
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    width: 72,
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: atLimit
                            ? AppColors.sceneGray
                            : AppColors.dramaticCrimson,
                        width: 1.5,
                        strokeAlign: BorderSide.strokeAlignInside,
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      Icons.add,
                      color: atLimit
                          ? AppColors.sceneGray
                          : AppColors.dramaticCrimson,
                    ),
                  ),
                ),
              ),
            );
          }

          final character = _characters[index];
          final isSelected = index == _selectedIndex;
          final avatarUrl = character.referenceImages.isNotEmpty
              ? character.referenceImages.first.imageUrl
              : null;

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: InkWell(
              onTap: () => _selectCharacter(index),
              onLongPress: () => _deleteCharacter(index),
              borderRadius: BorderRadius.circular(16),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 72,
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.dramaticCrimson.withValues(alpha: 0.1)
                      : null,
                  border: Border.all(
                    color: isSelected
                        ? AppColors.dramaticCrimson
                        : AppColors.sceneGray.withValues(alpha: 0.3),
                    width: isSelected ? 2 : 1,
                    strokeAlign: BorderSide.strokeAlignInside,
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor:
                          AppColors.dramaticCrimson.withValues(alpha: 0.12),
                      backgroundImage:
                          avatarUrl != null ? NetworkImage(avatarUrl) : null,
                      child: avatarUrl == null
                          ? Text(
                              character.name.isNotEmpty
                                  ? character.name[0].toUpperCase()
                                  : '?',
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: AppColors.dramaticCrimson,
                                fontSize: 14,
                              ),
                            )
                          : null,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      character.name,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 10,
                        fontWeight:
                            isSelected ? FontWeight.w600 : FontWeight.w400,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// Full character editing form for the selected character.
  Widget _buildCharacterForm(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Name ───────────────────────────────────────────
          Text('Name', style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(
              hintText: 'Character name',
              border: OutlineInputBorder(),
            ),
            textCapitalization: TextCapitalization.words,
          ),
          const SizedBox(height: 20),

          // ── Role ───────────────────────────────────────────
          Text('Role', style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ..._buildRoleChips(),
              _buildOtherChip(
                label: 'Other...',
                onTap: () async {
                  final custom = await _showOtherDialog(
                    title: 'Custom Role',
                    label: 'Role',
                    hint: 'e.g. Anti-Hero, Narrator...',
                    initialValue:
                        _selectedRole != null && !kRoles.contains(_selectedRole)
                            ? _selectedRole
                            : null,
                  );
                  if (custom != null && mounted) {
                    setState(() => _selectedRole = custom);
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 20),

          // ── Visual Attributes ──────────────────────────────
          Text('Visual Description', style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          TextField(
            controller: _visualDescController,
            decoration: const InputDecoration(
              hintText: 'Describe appearance, age, style, clothing...',
              border: OutlineInputBorder(),
            ),
            maxLines: 3,
          ),
          const SizedBox(height: 12),

          // Reference image slots
          _buildRefImageGrid(theme),
          const SizedBox(height: 20),

          // ── Voice Attributes ───────────────────────────────
          Text('Voice', style: theme.textTheme.labelLarge),
          const SizedBox(height: 12),

          // Tone
          Text('Tone', style: theme.textTheme.bodySmall),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ..._buildToneChips(),
              _buildOtherChip(
                label: 'Other...',
                onTap: () async {
                  final custom = await _showOtherDialog(
                    title: 'Custom Voice Tone',
                    label: 'Tone',
                    hint: 'e.g. Whispery, Nasal, Hoarse...',
                    initialValue: _selectedTone != null &&
                            !kVoiceTones.contains(_selectedTone)
                        ? _selectedTone
                        : null,
                  );
                  if (custom != null && mounted) {
                    setState(() => _selectedTone = custom);
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Accent dropdown
          DropdownButtonFormField<String>(
            value: _selectedAccent,
            decoration: const InputDecoration(
              labelText: 'Accent',
              border: OutlineInputBorder(),
              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            items: kAccents
                .map((a) => DropdownMenuItem(value: a, child: Text(a)))
                .toList(),
            onChanged: (v) => setState(() => _selectedAccent = v),
          ),
          const SizedBox(height: 12),

          // Pitch slider (-1 to 1 mapped to 0..1)
          Row(
            children: [
              const Text('Lower'),
              Expanded(
                child: Slider(
                  value: _pitch,
                  onChanged: (v) => setState(() => _pitch = v),
                ),
              ),
              const Text('Higher'),
            ],
          ),
          Row(
            children: [
              const Text('Slower'),
              Expanded(
                child: Slider(
                  value: _pace,
                  onChanged: (v) => setState(() => _pace = v),
                ),
              ),
              const Text('Faster'),
            ],
          ),
          const SizedBox(height: 20),

          // ── Personality Traits ─────────────────────────────
          Text('Personality', style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ..._buildTraitChips(),
              _buildOtherChip(
                label: 'Other...',
                onTap: () async {
                  final custom = await _showOtherDialog(
                    title: 'Custom Personality Trait',
                    label: 'Trait',
                    hint: 'e.g. Quirky, Melancholic, Fearless...',
                  );
                  if (custom != null && mounted) {
                    setState(() => _selectedTraits.add(custom));
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 20),

          // ── Relationships ──────────────────────────────────
          Text('Relationship Note', style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          TextField(
            controller: _relationshipController,
            decoration: const InputDecoration(
              hintText: 'How this character relates to others...',
              border: OutlineInputBorder(),
            ),
            maxLines: 2,
          ),
          const SizedBox(height: 20),

          // ── Cast Library toggle ────────────────────────────
          SwitchListTile(
            title: const Text('Save to Cast Library'),
            subtitle: const Text(
              'Reuse this character in other stories',
            ),
            value: _saveToCastLibrary,
            onChanged: (v) => setState(() => _saveToCastLibrary = v),
            activeColor: AppColors.dramaticCrimson,
            contentPadding: EdgeInsets.zero,
          ),
          const SizedBox(height: 12),

          // ── Delete button ──────────────────────────────────
          OutlinedButton.icon(
            onPressed: _selectedIndex != null
                ? () => _deleteCharacter(_selectedIndex!)
                : null,
            icon: const Icon(Icons.delete_outline),
            label: const Text('Remove Character'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.errorRed,
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  /// Reference image grid — up to 3 slots (placeholder for MVP).
  Widget _buildRefImageGrid(ThemeData theme) {
    final character =
        _selectedIndex != null && _selectedIndex! < _characters.length
            ? _characters[_selectedIndex!]
            : null;
    final refs = character?.referenceImages ?? [];
    final totalSlots = 3;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Reference Images (${refs.length}/$totalSlots)',
            style: theme.textTheme.bodySmall),
        const SizedBox(height: 8),
        Row(
          children: List.generate(totalSlots, (index) {
            if (index < refs.length) {
              // Existing reference image
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: AspectRatio(
                    aspectRatio: 3 / 4,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        image: DecorationImage(
                          image: NetworkImage(refs[index].imageUrl),
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            } else {
              // Empty slot
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: AspectRatio(
                    aspectRatio: 3 / 4,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppColors.sceneGray.withValues(alpha: 0.3),
                          width: 1.5,
                          strokeAlign: BorderSide.strokeAlignInside,
                        ),
                      ),
                      child: InkWell(
                        onTap: () {
                          // TODO: Implement image picker / upload
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Image upload coming in a future slice',
                              ),
                            ),
                          );
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              index == 0 ? Icons.add_a_photo : Icons.add,
                              color: AppColors.sceneGray,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              index == 0 ? 'Portrait' : 'Add',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: AppColors.sceneGray,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }
          }),
        ),
        const SizedBox(height: 8),
        // Auto-generate button (stub)
        OutlinedButton.icon(
          onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Auto-generate reference images coming in a future slice',
                ),
              ),
            );
          },
          icon: const Icon(Icons.auto_awesome, size: 18),
          label: const Text('Generate Reference Image'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.stageGold,
          ),
        ),
      ],
    );
  }

  /// Bottom bar for wizard mode — save & proceed.
  Widget _buildWizardFooter(ThemeData theme) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: ElevatedButton.icon(
          onPressed: _isSaving
              ? null
              : () async {
                  // Save all drafts before proceeding
                  final ok = await _saveCurrentCharacter();
                  if (ok && mounted && widget.onProceedToScenes != null) {
                    widget.onProceedToScenes!();
                  }
                },
          icon: _isSaving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.arrow_forward),
          label: Text(
            _isSaving ? 'Saving...' : 'Plan Scenes',
          ),
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(double.infinity, 52),
          ),
        ),
      ),
    );
  }
}
