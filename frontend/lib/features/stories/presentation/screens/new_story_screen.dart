/// New Story Setup — Wizard Step 1 for creating a story project.
///
/// Form fields:
/// - Title (required)
/// - Premise (multi-line)
/// - Genre selector (chip row)
/// - Audience selector (chip row)
/// - Dialogue style selector (chip row)
/// - ModelChip display (Spotlight for MVP)
/// - Aspect ratio segmented control (9:16, 16:9, 1:1 — free tier: only 9:16)
/// - Language dropdown
///
/// On submit: POST /api/v1/stories → navigate to Character Creator (Wizard Step 2).
///
/// See docs/Dramatix/screens.md#6-new-story-setup.

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:dramatix/core/network/api_client.dart';
import 'package:dramatix/core/theme/app_colors.dart';
import 'package:dramatix/features/stories/data/repositories/story_repository.dart';
import 'package:dramatix/core/widgets/model_chip.dart';

class NewStoryScreen extends StatefulWidget {
  const NewStoryScreen({super.key});

  @override
  State<NewStoryScreen> createState() => _NewStoryScreenState();
}

class _NewStoryScreenState extends State<NewStoryScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _premiseController = TextEditingController();

  String _genre = '';
  String _audience = 'General';
  String _dialogueStyle = '';
  final String _modelSelection = 'Spotlight';
  String _aspectRatio = '9:16';
  String _language = 'en';

  bool _submitting = false;
  String? _error;

  static const _genres = [
    'Drama',
    'Comedy',
    'Adventure',
    'Romance',
    'Mystery',
    'Thriller',
    'Sci-Fi',
    'Fantasy',
    'Historical',
  ];

  static const _audiences = ['General', 'Kids', 'Teens', 'Adults'];

  static const _dialogueStyles = [
    'casual_banter',
    'dramatic',
    'comedic',
    'formal',
    'tense',
    'heartfelt',
    'educational',
  ];

  static const _dialogueStyleLabels = {
    'casual_banter': 'Casual Banter',
    'dramatic': 'Dramatic',
    'comedic': 'Comedic',
    'formal': 'Formal',
    'tense': 'Tense',
    'heartfelt': 'Heartfelt',
    'educational': 'Educational',
  };

  static const _languages = {
    'en': 'English',
    'es': 'Spanish',
    'fr': 'French',
    'de': 'German',
    'pt': 'Portuguese',
    'ja': 'Japanese',
    'ko': 'Korean',
    'zh': 'Chinese',
  };

  @override
  void dispose() {
    _titleController.dispose();
    _premiseController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    final title = _titleController.text.trim();
    if (title.isEmpty) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final story = await context.read<StoryRepository>().createStory(
            title: title,
            premise: _premiseController.text.trim(),
            genre: _genre.isNotEmpty ? _genre : null,
            audience: _audience != 'General' ? _audience : null,
            dialogueStyle: _dialogueStyle.isNotEmpty ? _dialogueStyle : null,
            modelSelection: _modelSelection,
            aspectRatio: _aspectRatio,
            language: _language,
          );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('"$title" created!')),
        );
        // Navigate to Character Creator (Wizard Step 2)
        context.goNamed('characterCreate',
            pathParameters: {'storyId': story.storyId});
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = 'Could not create story. Please try again.';
        });
      }
    }
  }

  void _confirmBack() {
    final hasContent =
        _titleController.text.isNotEmpty || _premiseController.text.isNotEmpty;
    if (!hasContent) {
      context.pop();
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Discard story?'),
        content: const Text(
          'You have unsaved content. Are you sure you want to go back?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Keep Editing'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              context.pop();
            },
            style: TextButton.styleFrom(foregroundColor: AppColors.errorRed),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmBack();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('New Story'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _confirmBack,
          ),
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Title
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Title',
                  hintText: 'Give your story a name',
                ),
                textInputAction: TextInputAction.next,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Title is required'
                    : null,
              ),
              const SizedBox(height: 16),

              // Premise
              TextFormField(
                controller: _premiseController,
                decoration: const InputDecoration(
                  labelText: 'Premise',
                  hintText: 'What\'s your story about?',
                  alignLabelWithHint: true,
                ),
                maxLines: 3,
                textInputAction: TextInputAction.newline,
              ),
              const SizedBox(height: 20),

              // Genre
              Text('Genre', style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _genres.map((g) {
                  final selected = _genre == g;
                  return ChoiceChip(
                    label: Text(g),
                    selected: selected,
                    onSelected: (_) => setState(() {
                      _genre = selected ? '' : g;
                    }),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),

              // Audience
              Text('Audience', style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: _audiences.map((a) {
                  final selected = _audience == a;
                  return ChoiceChip(
                    label: Text(a),
                    selected: selected,
                    onSelected: (_) => setState(() => _audience = a),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),

              // Dialogue style
              Text('Dialogue Style', style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _dialogueStyles.map((ds) {
                  final selected = _dialogueStyle == ds;
                  final label = _dialogueStyleLabels[ds] ?? ds;
                  return ChoiceChip(
                    label: Text(label),
                    selected: selected,
                    onSelected: (_) => setState(() {
                      _dialogueStyle = selected ? '' : ds;
                    }),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),

              // Model selection
              Text('AI Model', style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              ModelChip(modelName: _modelSelection),
              const SizedBox(height: 20),

              // Aspect ratio
              Text('Aspect Ratio', style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                      value: '9:16',
                      label: Text('9:16'),
                      icon: Icon(Icons.stay_current_portrait, size: 16)),
                  ButtonSegment(
                      value: '16:9',
                      label: Text('16:9'),
                      icon: Icon(Icons.stay_current_landscape, size: 16)),
                  ButtonSegment(
                      value: '1:1',
                      label: Text('1:1'),
                      icon: Icon(Icons.crop_square, size: 16)),
                ],
                selected: {_aspectRatio},
                onSelectionChanged: (selected) {
                  final value = selected.first;
                  // Free tier: only 9:16. Show upgrade prompt for others.
                  if (value != '9:16') {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                            'Upgrade to Creator to unlock all aspect ratios.'),
                      ),
                    );
                    return;
                  }
                  setState(() => _aspectRatio = value);
                },
              ),
              const SizedBox(height: 20),

              // Language
              Text('Language', style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _language,
                items: _languages.entries.map((e) {
                  return DropdownMenuItem(value: e.key, child: Text(e.value));
                }).toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _language = v);
                },
              ),
              const SizedBox(height: 32),

              // Error
              if (_error != null) ...[
                Text(
                  _error!,
                  style: const TextStyle(color: AppColors.errorRed),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
              ],

              // Submit
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _submitting ? null : _handleSubmit,
                  icon: _submitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.arrow_forward),
                  label: Text(_submitting ? 'Creating...' : 'Create Story'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
