/// Scene Form Modal — bottom sheet for creating or editing a scene.
///
/// Displayed when the user taps "Add Scene" or the edit button on a
/// scene row in the [SceneStudioDrawer]. Contains fields for title,
/// location, time, mood, character selection, transitions, and
/// direction notes.
///
/// See docs/Dramatix/screens.md#9-scene-studio--per-scene-builder for spec.
library;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:dramatix/core/domain/entities/character.dart';
import 'package:dramatix/core/domain/entities/scene.dart' as scene_model;
import 'package:dramatix/core/theme/app_colors.dart';
import 'package:dramatix/features/scenes/data/repositories/scene_repository.dart';

/// Bottom modal for creating a new scene or editing an existing one.
class SceneFormModal extends StatefulWidget {
  const SceneFormModal({
    super.key,
    required this.storyId,
    this.scene,
    required this.characters,
    required this.onSaved,
  });

  final String storyId;
  final scene_model.Scene? scene;
  final List<Character> characters;
  final VoidCallback onSaved;

  bool get isEditing => scene != null;

  @override
  State<SceneFormModal> createState() => _SceneFormModalState();
}

class _SceneFormModalState extends State<SceneFormModal> {
  final _titleCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _timeCtrl = TextEditingController();
  final _moodCtrl = TextEditingController();
  final _transInCtrl = TextEditingController();
  final _transOutCtrl = TextEditingController();
  final _actionsCtrl = TextEditingController();

  List<String> _selectedCharIds = [];
  var _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final s = widget.scene;
    if (s != null) {
      _titleCtrl.text = s.title ?? '';
      _locationCtrl.text = (s.setting['location'] as String?) ?? '';
      _timeCtrl.text = (s.setting['time'] as String?) ?? '';
      _moodCtrl.text = s.mood ?? '';
      _transInCtrl.text = s.transitionIn ?? '';
      _transOutCtrl.text = s.transitionOut ?? '';
      _selectedCharIds = List<String>.from(s.charactersPresent);
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _locationCtrl.dispose();
    _timeCtrl.dispose();
    _moodCtrl.dispose();
    _transInCtrl.dispose();
    _transOutCtrl.dispose();
    _actionsCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'Title is required.');
      return;
    }

    final setting = <String, String>{};
    final loc = _locationCtrl.text.trim();
    final time = _timeCtrl.text.trim();
    if (loc.isNotEmpty) setting['location'] = loc;
    if (time.isNotEmpty) setting['time'] = time;

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final repo = context.read<SceneRepository>();

      if (widget.isEditing) {
        await repo.updateScene(
          widget.scene!.sceneId,
          title: title,
          setting: setting.isNotEmpty ? setting : null,
          mood: _moodCtrl.text.trim().isNotEmpty ? _moodCtrl.text.trim() : null,
          charactersPresent: _selectedCharIds,
          transitionIn: _transInCtrl.text.trim().isNotEmpty
              ? _transInCtrl.text.trim()
              : null,
          transitionOut: _transOutCtrl.text.trim().isNotEmpty
              ? _transOutCtrl.text.trim()
              : null,
          actions: _actionsCtrl.text.trim().isNotEmpty
              ? [_actionsCtrl.text.trim()]
              : null,
        );
      } else {
        await repo.createScene(
          storyId: widget.storyId,
          title: title,
          setting: setting.isNotEmpty ? setting : null,
          mood: _moodCtrl.text.trim().isNotEmpty ? _moodCtrl.text.trim() : null,
          charactersPresent:
              _selectedCharIds.isNotEmpty ? _selectedCharIds : null,
          transitionIn: _transInCtrl.text.trim().isNotEmpty
              ? _transInCtrl.text.trim()
              : null,
          transitionOut: _transOutCtrl.text.trim().isNotEmpty
              ? _transOutCtrl.text.trim()
              : null,
          actions: _actionsCtrl.text.trim().isNotEmpty
              ? [_actionsCtrl.text.trim()]
              : null,
        );
      }

      widget.onSaved();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      setState(() {
        _saving = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = widget.isEditing ? 'Edit Scene' : 'Add Scene';

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 8, bottom: 4),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.sceneGray.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  Text(label,
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w600)),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  TextFormField(
                    controller: _titleCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Scene Title',
                      hintText: 'e.g. The Confrontation',
                      border: OutlineInputBorder(),
                    ),
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _locationCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Location',
                      hintText: 'e.g. A dimly lit café',
                      border: OutlineInputBorder(),
                    ),
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _timeCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Time of Day',
                      hintText: 'e.g. Late evening',
                      border: OutlineInputBorder(),
                    ),
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _moodCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Mood',
                      hintText: 'e.g. Tense, Romantic',
                      border: OutlineInputBorder(),
                    ),
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 16),
                  Text('Characters Present', style: theme.textTheme.labelLarge),
                  const SizedBox(height: 8),
                  if (widget.characters.isEmpty)
                    Text('No characters in this story yet.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.sceneGray,
                          fontStyle: FontStyle.italic,
                        ))
                  else
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: widget.characters.map((ch) {
                        final selected =
                            _selectedCharIds.contains(ch.characterId);
                        return FilterChip(
                          label: Text(ch.name),
                          selected: selected,
                          onSelected: (v) {
                            setState(() {
                              if (v) {
                                _selectedCharIds.add(ch.characterId);
                              } else {
                                _selectedCharIds.remove(ch.characterId);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _transInCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Transition In',
                      hintText: 'e.g. Cut, Fade from black',
                      border: OutlineInputBorder(),
                    ),
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _transOutCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Transition Out',
                      hintText: 'e.g. Fade to black',
                      border: OutlineInputBorder(),
                    ),
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _actionsCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Direction Notes',
                      hintText: 'e.g. Marcus enters, slams door',
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 2,
                    textInputAction: TextInputAction.newline,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!,
                        style: const TextStyle(
                            color: AppColors.errorRed, fontSize: 13),
                        textAlign: TextAlign.center),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton.icon(
                      onPressed: _saving ? null : _save,
                      icon: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.check, size: 18),
                      label: Text(_saving
                          ? 'Saving...'
                          : widget.isEditing
                              ? 'Save Changes'
                              : 'Add Scene'),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
