/// CharacterPicker — bottom sheet grid of available characters.
///
/// Used for multi-select character assignment on Scene Planner and
/// Dialogue Editor screens.
/// See docs/Dramatix/screens.md#shared-components.
library;

import 'package:flutter/material.dart';

import 'package:dramatix/core/domain/entities/character.dart';
import 'package:dramatix/core/theme/app_colors.dart';

/// A bottom sheet that displays a grid of character avatars with
/// checkmarks for multi-select. Returns the selected characters via
/// [onSelectionConfirmed].
class CharacterPicker extends StatefulWidget {
  final List<Character> characters;
  final List<String>? initiallySelected;
  final String title;
  final ValueChanged<List<Character>> onSelectionConfirmed;
  final bool allowEmpty;

  const CharacterPicker({
    super.key,
    required this.characters,
    this.initiallySelected,
    this.title = 'Select Characters',
    required this.onSelectionConfirmed,
    this.allowEmpty = false,
  });

  /// Show the CharacterPicker as a modal bottom sheet.
  ///
  /// Returns the list of selected characters, or null if dismissed.
  static Future<List<Character>?> show(
    BuildContext context, {
    required List<Character> characters,
    List<String>? initiallySelected,
    String title = 'Select Characters',
    bool allowEmpty = false,
  }) {
    return showModalBottomSheet<List<Character>>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _PickerSheet(
        characters: characters,
        initiallySelected: initiallySelected,
        title: title,
        allowEmpty: allowEmpty,
      ),
    );
  }

  @override
  State<CharacterPicker> createState() => _CharacterPickerState();
}

class _CharacterPickerState extends State<CharacterPicker> {
  late final Set<String> _selectedIds;

  @override
  void initState() {
    super.initState();
    _selectedIds = Set<String>.from(widget.initiallySelected ?? []);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.sceneGray.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.title,
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                TextButton(
                  onPressed: widget.allowEmpty ||
                          _selectedIds.isNotEmpty
                      ? _confirm
                      : null,
                  child: const Text('Done'),
                ),
              ],
            ),
          ),

          // Character list
          if (widget.characters.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Text(
                'No characters available.',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: AppColors.sceneGray),
              ),
            )
          else
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: widget.characters.length,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemBuilder: (context, index) {
                  final character = widget.characters[index];
                  final isSelected =
                      _selectedIds.contains(character.characterId);

                  return CheckboxListTile(
                    value: isSelected,
                    onChanged: (_) => _toggle(character.characterId),
                    title: Text(character.name),
                    subtitle: character.role != null
                        ? Text(character.role!)
                        : null,
                    secondary: CircleAvatar(
                      radius: 20,
                      backgroundColor: AppColors.dramaticCrimson
                          .withValues(alpha: 0.12),
                      child: Text(
                        character.name.isNotEmpty
                            ? character.name[0].toUpperCase()
                            : '?',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: AppColors.dramaticCrimson,
                        ),
                      ),
                    ),
                    activeColor: AppColors.dramaticCrimson,
                  );
                },
              ),
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  void _toggle(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _confirm() {
    final selected = widget.characters
        .where((c) => _selectedIds.contains(c.characterId))
        .toList();
    widget.onSelectionConfirmed(selected);
    Navigator.of(context).pop(selected);
  }
}

/// Internal wrapper used by the static [CharacterPicker.show] method.
class _PickerSheet extends StatelessWidget {
  final List<Character> characters;
  final List<String>? initiallySelected;
  final String title;
  final bool allowEmpty;

  const _PickerSheet({
    required this.characters,
    this.initiallySelected,
    required this.title,
    required this.allowEmpty,
  });

  @override
  Widget build(BuildContext context) {
    return CharacterPicker(
      characters: characters,
      initiallySelected: initiallySelected,
      title: title,
      allowEmpty: allowEmpty,
      onSelectionConfirmed: (selected) {
        Navigator.of(context).pop(selected);
      },
    );
  }
}
