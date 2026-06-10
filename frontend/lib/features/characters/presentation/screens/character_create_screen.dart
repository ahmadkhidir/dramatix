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
import 'package:image_picker/image_picker.dart';

import 'package:dramatix/core/domain/entities/character.dart';
import 'package:dramatix/core/theme/app_colors.dart';
import 'package:dramatix/core/widgets/character_card.dart';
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

  /// If provided, the screen loads this single character for editing.
  final String? characterId;

  /// Whether this is being shown as a wizard step (shows progress indicator).
  final bool isWizardStep;

  /// Callback when the user taps "Plan Scenes →" in wizard mode.
  final VoidCallback? onProceedToScenes;

  const CharacterCreateScreen({
    super.key,
    this.storyId,
    this.characterId,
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
  final _voiceDescController = TextEditingController();
  final _relDescCtrl = TextEditingController();
  String? _relCharId;
  String? _selectedRole;
  Set<String> _selectedTraits = {};
  List<Map<String, dynamic>> _relationships = [];
  bool _saveToCastLibrary = false;

  /// Whether AI character generation is in progress.
  bool _isGenerating = false;
  String? _generateError;

  /// Whether a reference image upload is in progress.
  bool _isRefUploading = false;

  /// Whether a reference image is being auto-generated.
  bool _isRefGenerating = false;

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
    _voiceDescController.dispose();
    _relDescCtrl.dispose();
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
      if (widget.characterId != null) {
        // Edit mode — load single character for editing.
        final character = await service.getCharacter(widget.characterId!);
        if (character == null) {
          setState(() {
            _error = 'Character not found.';
            _isLoading = false;
          });
          return;
        }
        characters = [character];
      } else if (widget.storyId != null) {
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
    _selectedTraits = Set<String>.from(c.personalityTraits);
    _visualDescController.text = c.visualDescription ?? '';
    _voiceDescController.text = c.voiceDescription ?? '';
    _relationships = List<Map<String, dynamic>>.from(c.relationships);
    _saveToCastLibrary = c.isCastMember;
  }

  /// Persist the current form state into the selected character object.
  void _saveCurrentToCharacter() {
    if (_selectedIndex == null || _selectedIndex! >= _characters.length) {
      return;
    }
    _characters[_selectedIndex!] = _characters[_selectedIndex!].copyWith(
      name: _nameController.text.trim(),
      role: _selectedRole,
      visualDescription: _visualDescController.text.trim().isEmpty
          ? null
          : _visualDescController.text.trim(),
      voiceDescription: _voiceDescController.text.trim().isEmpty
          ? null
          : _voiceDescController.text.trim(),
      personalityTraits: _selectedTraits.toList(),
      relationships: List<Map<String, dynamic>>.from(_relationships),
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

  /// Show a bottom sheet offering three ways to add a character:
  /// - Pick from Cast Library (duplicate an existing character)
  /// - AI Generate (auto-generate from story premise, wizard mode only)
  /// - Create from Scratch (blank character form)
  void _showAddCharacterSheet() {
    if (_characters.length >= kMaxCharactersPerStory) return;

    final canGenerate =
        widget.isWizardStep && widget.storyId != null && !_isGenerating;

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  'Add a Character',
                  style: Theme.of(ctx).textTheme.titleMedium,
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.people_outline),
                title: const Text('From Cast Library'),
                subtitle: const Text('Duplicate an existing character'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickFromCastLibrary();
                },
              ),
              if (canGenerate)
                ListTile(
                  leading: const Icon(Icons.auto_awesome,
                      color: AppColors.stageGold,),
                  title: const Text('AI Generate'),
                  subtitle:
                      const Text('Generate a character from the story premise'),
                  onTap: () {
                    Navigator.pop(ctx);
                    _handleGenerateCharacters();
                  },
                ),
              ListTile(
                leading: const Icon(Icons.edit_note),
                title: const Text('From Scratch'),
                subtitle: const Text('Create a blank character profile'),
                onTap: () {
                  Navigator.pop(ctx);
                  _createBlankDraft();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Show a full-screen picker listing the user's cast library characters.
  /// Duplicates the selected character into the current story.
  Future<void> _pickFromCastLibrary() async {
    if (!mounted) return;

    final service = context.read<CharacterRepository>();

    // Load cast library characters
    final result = await showDialog<Character?>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => _CastLibraryPickerDialog(
        repository: service,
      ),
    );

    if (result == null || !mounted) return;

    // Duplicate the selected character for this story
    await _duplicateCharacter(result);
  }

  /// Duplicate a cast library character into the current story.
  Future<void> _duplicateCharacter(Character source) async {
    _saveCurrentToCharacter();

    setState(() => _isSaving = true);
    try {
      final service = context.read<CharacterRepository>();
      final duplicated = await service.createCharacter(
        name: source.name,
        storyId: widget.storyId,
        role: source.role,
        visualDescription: source.visualDescription,
        voiceDescription: source.voiceDescription,
        personalityTraits: List<String>.from(source.personalityTraits),
        relationships: List<Map<String, dynamic>>.from(source.relationships),
        isCastMember: false,
      );

      setState(() {
        _characters.add(duplicated);
        _isSaving = false;
        _selectedIndex = _characters.length - 1;
        _populateForm(duplicated);
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('"${source.name}" added to the story.'),
            duration: const Duration(seconds: 1),
          ),
        );
      }
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isSaving = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to duplicate character: $e')),
        );
      }
    }
  }

  /// Create a blank draft character (the old _addNewCharacter behavior).
  void _createBlankDraft() {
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
          visualDescription: character.visualDescription,
          voiceDescription: character.voiceDescription,
          personalityTraits: character.personalityTraits,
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
          visualDescription: character.visualDescription,
          voiceDescription: character.voiceDescription,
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
    _voiceDescController.clear();
    _selectedRole = null;
    _selectedTraits = {};
    _relationships = [];
    _relCharId = null;
    _relDescCtrl.clear();
    _saveToCastLibrary = false;
    _draftIds.clear();
    _localIdCounter = 0;
  }

  // -----------------------------------------------------------------------
  // Reference Image Upload & Generation
  // -----------------------------------------------------------------------

  /// Pick an image from the device gallery or camera and upload it
  /// as a character reference image.
  Future<void> _handleUploadRefImage() async {
    if (_selectedIndex == null || _isRefUploading) return;
    if (!_ensureSavedBeforeRefOp()) return;

    // Ensure the character is saved before uploading a ref image.
    final character = _characters[_selectedIndex!];
    if (_draftIds.contains(character.characterId)) {
      await _saveCurrentCharacter();
    }

    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 90,
      maxWidth: 2048,
    );
    if (picked == null || !mounted) return;

    setState(() => _isRefUploading = true);

    try {
      final repo = context.read<CharacterRepository>();
      final ref = await repo.uploadReferenceImage(
        characterId: _characters[_selectedIndex!].characterId,
        filePath: picked.path,
        imageType: 'portrait',
      );

      if (!mounted) return;

      // Update the local character with the new ref image
      setState(() {
        _isRefUploading = false;
        final updated = _characters[_selectedIndex!].copyWith(
          referenceImages: [..._characters[_selectedIndex!].referenceImages, ref],
        );
        _characters[_selectedIndex!] = updated;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Reference image uploaded')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isRefUploading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Upload failed: $e'),
          backgroundColor: AppColors.errorRed,
        ),
      );
    }
  }

  /// Auto-generate a reference image using AI.
  Future<void> _handleGenerateRefImage() async {
    if (_selectedIndex == null || _isRefGenerating) return;

    // Ensure the character is saved first (needed for the backend to have
    // the visual attributes to build the generation prompt).
    final character = _characters[_selectedIndex!];
    if (_draftIds.contains(character.characterId)) {
      await _saveCurrentCharacter();
    }

    setState(() => _isRefGenerating = true);

    try {
      if (!mounted) return;
      final repo = context.read<CharacterRepository>();
      final ref = await repo.generateReferenceImage(
        characterId: _characters[_selectedIndex!].characterId,
        imageType: 'portrait',
      );

      if (!mounted) return;

      // Update the local character with the new ref image
      setState(() {
        _isRefGenerating = false;
        final updated = _characters[_selectedIndex!].copyWith(
          referenceImages: [..._characters[_selectedIndex!].referenceImages, ref],
        );
        _characters[_selectedIndex!] = updated;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Reference image generated!')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isRefGenerating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Generation failed: $e'),
          backgroundColor: AppColors.errorRed,
        ),
      );
    }
  }

  /// Ensure the selected character is saved to the backend before
  /// performing a reference image operation. Returns true if the
  /// character is persisted.
  bool _ensureSavedBeforeRefOp() {
    if (_selectedIndex == null || _selectedIndex! >= _characters.length) {
      return false;
    }
    return !_draftIds.contains(_characters[_selectedIndex!].characterId);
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
      ),);
    }
    // Show custom role as a selected chip if present
    if (_selectedRole != null && !kRoles.contains(_selectedRole!)) {
      chips.add(ChoiceChip(
        label: Text(_selectedRole!),
        selected: true,
        onSelected: (_) {
          setState(() => _selectedRole = null);
        },
      ),);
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
      ),);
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
        ),);
      }
    }
    return chips;
  }

  /// Build the list of existing relationship entries with delete buttons.
  /// Each entry shows the related character (with inline picker if the ID
  /// doesn't match any current character) and the relationship description.
  List<Widget> _buildRelationshipList() {
    if (_relationships.isEmpty) return [];

    // Build character picker options once (exclude current character)
    final currentId = _selectedIndex != null &&
            _selectedIndex! < _characters.length
        ? _characters[_selectedIndex!].characterId
        : null;
    final pickerOptions = _characters
        .where((c) => c.characterId != currentId)
        .map((c) => DropdownMenuItem(
              value: c.characterId,
              child: Text(c.name, style: const TextStyle(fontSize: 13)),
            ))
        .toList();

    return _relationships.asMap().entries.map((entry) {
      final i = entry.key;
      final rel = entry.value;
      final charId = rel['character_id'] as String? ?? '';
      final desc = rel['description'] as String? ?? '';

      // Try to find the character by ID first, then by name as fallback
      var relatedChar = _characters.cast<Character?>().firstWhere(
            (c) => c?.characterId == charId,
            orElse: () => null,
          );
      var charName = relatedChar?.name;
      final idIsValid = charName != null;

      // If ID lookup failed, try to find by name match
      if (!idIsValid && charId.isNotEmpty) {
        relatedChar = _characters.cast<Character?>().firstWhere(
              (c) => c?.name == charId,
              orElse: () => null,
            );
        charName = relatedChar?.name;
      }

      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.backstageBlack.withValues(alpha: 0.03),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: idIsValid
                        ? AppColors.sceneGray.withValues(alpha: 0.3)
                        : AppColors.warningAmber.withValues(alpha: 0.5),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Character picker or name display
                    if (idIsValid)
                      Text(
                        charName!,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      )
                    else ...[
                      // Show the unmatched character name so the user
                      // knows which character this relationship is for
                      Text(
                        charId.isNotEmpty ? charId : '(unknown)',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: AppColors.warningAmber,
                        ),
                      ),
                      const SizedBox(height: 4),
                      DropdownButtonFormField<String>(
                        initialValue: null,
                        decoration: const InputDecoration(
                          labelText: 'Select character',
                          border: OutlineInputBorder(),
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          isDense: true,
                        ),
                        isExpanded: true,
                        items: pickerOptions,
                        onChanged: (v) async {
                          if (v != null) {
                            setState(() {
                              _relationships[i] = {
                                'character_id': v,
                                'description': desc,
                              };
                            });
                            // Persist immediately — _saveCurrentCharacter
                            // calls _saveCurrentToCharacter internally
                            await _saveCurrentCharacter();
                          }
                        },
                      ),
                    ],
                    if (desc.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        desc,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.sceneGray,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(width: 4),
            IconButton(
              icon: const Icon(Icons.close, size: 18),
              color: AppColors.errorRed,
              onPressed: () {
                setState(() => _relationships.removeAt(i));
              },
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      );
    }).toList();
  }

  /// Build the add-relationship form with character picker and description.
  Widget _buildAddRelationshipForm(ThemeData theme) {
    // Filter out the currently selected character from the picker list
    final currentId = _selectedIndex != null &&
            _selectedIndex! < _characters.length
        ? _characters[_selectedIndex!].characterId
        : null;
    final availableChars = <Character>[];
    final alreadyRelatedIds =
        _relationships.map((r) => r['character_id'] as String?).toSet();

    for (var i = 0; i < _characters.length; i++) {
      final c = _characters[i];
      if (c.characterId != currentId &&
          !alreadyRelatedIds.contains(c.characterId)) {
        availableChars.add(c);
      }
    }

    // If no characters available to relate to, show a message
    if (availableChars.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
          _characters.length <= 1
              ? 'Add another character to create relationships.'
              : 'All characters are already related.',
          style: TextStyle(
            fontSize: 12,
            color: AppColors.sceneGray,
            fontStyle: FontStyle.italic,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Character picker row
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _relCharId,
                decoration: const InputDecoration(
                  labelText: 'Related Character',
                  border: OutlineInputBorder(),
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  isDense: true,
                ),
                items: availableChars.map((c) {
                  return DropdownMenuItem(
                    value: c.characterId,
                    child: Text(
                      c.name,
                      style: const TextStyle(fontSize: 14),
                    ),
                  );
                }).toList(),
                onChanged: (v) => setState(() => _relCharId = v),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonalIcon(
              onPressed: _relCharId != null &&
                      _relDescCtrl.text.trim().isNotEmpty
                  ? () {
                      setState(() {
                        _relationships.add({
                          'character_id': _relCharId,
                          'description': _relDescCtrl.text.trim(),
                        });
                      });
                      _relDescCtrl.clear();
                      setState(() => _relCharId = null);
                    }
                  : null,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        // Description field
        TextField(
          controller: _relDescCtrl,
          decoration: const InputDecoration(
            hintText:
                'How they relate (e.g. "old rival", "secret ally")...',
            border: OutlineInputBorder(),
            contentPadding: EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 8,
            ),
            isDense: true,
          ),
          maxLines: 1,
        ),
      ],
    );
  }

  // -----------------------------------------------------------------------
  // Build
  // -----------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.isWizardStep || widget.storyId != null
              ? 'Cast Characters'
              : 'Character Creator',
        ),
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
            const Icon(Icons.error_outline, size: 48, color: AppColors.errorRed),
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
            const Icon(Icons.people_outline, size: 64, color: AppColors.sceneGray),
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
              onPressed: _isSaving ? null : _showAddCharacterSheet,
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
                    _isGenerating ? 'Generating...' : 'Generate Characters',),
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
                    _isGenerating ? 'Generating...' : 'Generate Characters',),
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
                  onTap: atLimit || _isSaving ? null : _showAddCharacterSheet,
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

          // ── Voice Description ─────────────────────────────
          Text('Voice Description', style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          TextField(
            controller: _voiceDescController,
            decoration: const InputDecoration(
              hintText:
                  'Describe tone, accent, pitch, speaking pace, emotional range...',
              border: OutlineInputBorder(),
            ),
            maxLines: 3,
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
          Text('Relationships', style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),

          // Existing relationships
          ..._buildRelationshipList(),
          const SizedBox(height: 8),

          // Add relationship form
          _buildAddRelationshipForm(theme),
          const SizedBox(height: 20),

          // ── Cast Library toggle ────────────────────────────
          SwitchListTile(
            title: const Text('Save to Cast Library'),
            subtitle: const Text(
              'Reuse this character in other stories',
            ),
            value: _saveToCastLibrary,
            onChanged: (v) => setState(() => _saveToCastLibrary = v),
            activeThumbColor: AppColors.dramaticCrimson,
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

  /// Reference image grid — 1 slot with upload and auto-generate buttons.
  Widget _buildRefImageGrid(ThemeData theme) {
    final character =
        _selectedIndex != null && _selectedIndex! < _characters.length
            ? _characters[_selectedIndex!]
            : null;
    final refs = character?.referenceImages ?? [];
    const totalSlots = 1; // MAX_REFS_PER_CHARACTER (MVP)
    final hasRef = refs.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Reference Image ${hasRef ? "(1/$totalSlots)" : "(0/$totalSlots)"}',
            style: theme.textTheme.bodySmall,),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: AspectRatio(
                  aspectRatio: 3 / 4,
                  child: _buildRefSlot(
                    theme: theme,
                    hasImage: hasRef,
                    imageUrl: hasRef ? refs.first.imageUrl : null,
                    isLoading: _isRefUploading || _isRefGenerating,
                    onTap: hasRef
                        ? () => _handleRemoveRefImage()
                        : _handleUploadRefImage,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        // Upload / Generate action buttons
        if (hasRef)
          OutlinedButton.icon(
            onPressed:
                (_isRefUploading || _isRefGenerating) ? null : _handleRemoveRefImage,
            icon: const Icon(Icons.delete_outline, size: 18),
            label: const Text('Remove Image'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.errorRed,
            ),
          )
        else ...[
          OutlinedButton.icon(
            onPressed: (_isRefUploading || _isRefGenerating) ? null : _handleUploadRefImage,
            icon: _isRefUploading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.add_a_photo, size: 18),
            label: Text(_isRefUploading ? 'Uploading...' : 'Upload from Device'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.sceneGray,
            ),
          ),
          const SizedBox(height: 6),
          OutlinedButton.icon(
            onPressed: (_isRefUploading || _isRefGenerating) ? null : _handleGenerateRefImage,
            icon: _isRefGenerating
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.auto_awesome, size: 18),
            label: Text(_isRefGenerating ? 'Generating...' : 'Generate with AI'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.stageGold,
            ),
          ),
        ],
      ],
    );
  }

  /// Build a single reference image slot.
  Widget _buildRefSlot({
    required ThemeData theme,
    required bool hasImage,
    String? imageUrl,
    required bool isLoading,
    required VoidCallback onTap,
  }) {
    if (isLoading) {
      return Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: AppColors.stageGold.withValues(alpha: 0.3),
            width: 1.5,
            strokeAlign: BorderSide.strokeAlignInside,
          ),
        ),
        child: const Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (hasImage && imageUrl != null) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            image: DecorationImage(
              image: NetworkImage(imageUrl),
              fit: BoxFit.cover,
            ),
          ),
        ),
      );
    }

    // Empty slot
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: AppColors.sceneGray.withValues(alpha: 0.3),
            width: 1.5,
            strokeAlign: BorderSide.strokeAlignInside,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.add_a_photo,
              color: AppColors.sceneGray,
              size: 32,
            ),
            const SizedBox(height: 4),
            Text(
              'Tap to add',
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.sceneGray,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Remove the current character's reference image.
  Future<void> _handleRemoveRefImage() async {
    if (_selectedIndex == null) return;
    final character = _characters[_selectedIndex!];
    final refs = character.referenceImages;
    if (refs.isEmpty) return;

    final ref = refs.first;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Reference Image'),
        content: const Text(
          'Remove this reference image? You can upload or generate a new one.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.errorRed),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      final repo = context.read<CharacterRepository>();
      await repo.removeReferenceImage(
        characterId: character.characterId,
        refId: ref.refId,
      );

      if (!mounted) return;
      setState(() {
        final updated = character.copyWith(referenceImages: []);
        _characters[_selectedIndex!] = updated;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to remove: $e')),
      );
    }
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

// ---------------------------------------------------------------------------
// Cast Library Picker Dialog
// ---------------------------------------------------------------------------

/// A full-screen dialog that lists the user's cast library characters
/// and returns the selected [Character] via [Navigator.pop].
class _CastLibraryPickerDialog extends StatefulWidget {
  final CharacterRepository repository;

  const _CastLibraryPickerDialog({required this.repository});

  @override
  State<_CastLibraryPickerDialog> createState() =>
      _CastLibraryPickerDialogState();
}

class _CastLibraryPickerDialogState extends State<_CastLibraryPickerDialog> {
  final _searchController = TextEditingController();
  List<Character> _characters = [];
  bool _isLoading = true;
  String? _error;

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
      final result = await widget.repository.listCastLibrary(
        search:
            _searchController.text.isNotEmpty ? _searchController.text : null,
      );
      if (!mounted) return;
      setState(() {
        _characters = result.characters;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.75,
        width: double.maxFinite,
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Pick a Character',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // Search
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Search cast library...',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  isDense: true,
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            _load();
                          },
                        )
                      : null,
                ),
                onSubmitted: (_) => _load(),
                textInputAction: TextInputAction.search,
              ),
            ),

            // List
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(_error!, textAlign: TextAlign.center),
                              const SizedBox(height: 12),
                              ElevatedButton(
                                onPressed: _load,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        )
                      : _characters.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.people_outline,
                                      size: 48, color: AppColors.sceneGray,),
                                  const SizedBox(height: 12),
                                  Text(
                                    _searchController.text.isNotEmpty
                                        ? 'No characters match your search.'
                                        : 'Your cast library is empty.',
                                    style: theme.textTheme.bodyMedium
                                        ?.copyWith(color: AppColors.sceneGray),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              itemCount: _characters.length,
                              itemBuilder: (context, index) {
                                final c = _characters[index];
                                return CharacterCard(
                                  character: c,
                                  onTap: () => Navigator.pop(context, c),
                                );
                              },
                            ),
            ),
          ],
        ),
      ),
    );
  }
}
