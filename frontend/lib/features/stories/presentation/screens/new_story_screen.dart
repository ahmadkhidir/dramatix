/// New Story Setup — Wizard Step 1 for creating a story project.
///
/// Form fields:
/// - Title (required)
/// - Premise (multi-line)
/// - Cover image (upload from gallery/camera or auto-generate)
/// - Genre selector (chip row)
/// - Audience selector (chip row)
/// - ModelChip display (Spotlight for MVP)
/// - Aspect ratio segmented control (9:16, 16:9, 1:1 — free tier: only 9:16)
/// - Language dropdown
///
/// On submit: POST /api/v1/stories → optionally upload/generate cover →
/// navigate to Character Creator (Wizard Step 2).
///
/// See docs/Dramatix/screens.md#6-new-story-setup.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import 'package:dramatix/core/domain/entities/story.dart';
import 'package:dramatix/core/theme/app_colors.dart';
import 'package:dramatix/features/stories/data/repositories/story_repository.dart';
import 'package:dramatix/core/widgets/model_chip.dart';

class NewStoryScreen extends StatefulWidget {
  const NewStoryScreen({super.key});

  @override
  State<NewStoryScreen> createState() => _NewStoryScreenState();
}

/// A large tappable card for choosing a story creation path.
class _PathCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onTap;

  const _PathCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: AppColors.stageGold.withValues(alpha: 0.3),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.stageGold.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 32, color: AppColors.stageGold),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.sceneGray,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: AppColors.sceneGray),
            ],
          ),
        ),
      ),
    );
  }
}

class _NewStoryScreenState extends State<NewStoryScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _premiseController = TextEditingController();

  String _genre = '';
  String _audience = 'General';
  final String _modelSelection = ModelTier.spotlight.name;
  String _aspectRatio = '9:16';
  String _language = 'en';

  // Cover image
  String? _coverFilePath; // Local file path from gallery/camera
  String? _coverImageUrl; // Remote URL (after upload or generation)
  bool _generatingCover = false;
  String?
      _createdStoryId; // Set after story is auto-created for cover generation

  bool _submitting = false;
  String? _error;
  String?
      _creationPath; // null = show choice, 'guided' = show form, 'ai' = navigate

  final _imagePicker = ImagePicker();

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
      final repo = context.read<StoryRepository>();
      late final dynamic story;

      // Reuse already-created story if user generated cover first
      if (_createdStoryId != null) {
        story = await repo.getStory(_createdStoryId!);
        if (story == null) {
          throw Exception('Story not found');
        }
      } else {
        story = await repo.createStory(
          title: title,
          premise: _premiseController.text.trim(),
          genre: _genre.isNotEmpty ? _genre : null,
          audience: _audience != 'General' ? _audience : null,
          modelSelection: _modelSelection,
          aspectRatio: _aspectRatio,
          language: _language,
        );
      }

      // Upload cover image if a local file was selected
      if (_coverFilePath != null && mounted) {
        try {
          final updated =
              await context.read<StoryRepository>().uploadCoverImage(
                    story.storyId,
                    _coverFilePath!,
                  );
          _navigateToCharacterCreator(updated);
        } catch (_) {
          // Cover upload failed — proceed with the story anyway
          _navigateToCharacterCreator(story);
        }
      } else {
        _navigateToCharacterCreator(story);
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

  void _navigateToCharacterCreator(dynamic story) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('"${story.title}" created!')),
    );
    context.goNamed(
      'characterCreate',
      pathParameters: {'storyId': story.storyId},
    );
  }

  /// Pick a cover image from the device gallery.
  Future<void> _pickCoverImage() async {
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1200,
        maxHeight: 800,
      );
      if (picked != null && mounted) {
        setState(() {
          _coverFilePath = picked.path;
          _coverImageUrl = null;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not pick image.')),
        );
      }
    }
  }

  /// Take a cover photo with the device camera.
  Future<void> _takeCoverPhoto() async {
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1200,
        maxHeight: 800,
      );
      if (picked != null && mounted) {
        setState(() {
          _coverFilePath = picked.path;
          _coverImageUrl = null;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not take photo.')),
        );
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

  // -------------------------------------------------------------------------
  // Cover image
  // -------------------------------------------------------------------------

  Widget _buildCoverImageField(ThemeData theme) {
    final hasCover = _coverFilePath != null || _coverImageUrl != null;

    return Column(
      children: [
        // Cover preview / placeholder
        GestureDetector(
          onTap: _showCoverSourceSheet,
          child: Container(
            height: 180,
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppColors.sceneGray.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.sceneGray.withValues(alpha: 0.3),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child:
                hasCover ? _buildCoverPreview() : _buildCoverPlaceholder(theme),
          ),
        ),
        const SizedBox(height: 8),
        // Action buttons
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _generatingCover ? null : _showCoverSourceSheet,
                icon: const Icon(Icons.add_a_photo, size: 18),
                label: Text(hasCover ? 'Change Cover' : 'Add Cover'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed:
                    _generatingCover ? null : _generateCoverForCurrentStory,
                icon: _generatingCover
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.auto_awesome, size: 18),
                label: Text(_generatingCover ? 'Generating...' : 'Generate'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.stageGold,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCoverPlaceholder(ThemeData theme) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.add_a_photo_outlined,
            size: 40,
            color: AppColors.sceneGray.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 8),
          Text(
            'Tap to add a cover image',
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.sceneGray,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'or generate one from your premise',
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.sceneGray.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCoverPreview() {
    // Show local file image if available, otherwise show remote URL
    if (_coverFilePath != null) {
      return Image.file(
        File(_coverFilePath!),
        fit: BoxFit.cover,
        width: double.infinity,
        height: 180,
      );
    }
    if (_coverImageUrl != null && _coverImageUrl!.isNotEmpty) {
      return Image.network(
        _coverImageUrl!,
        fit: BoxFit.cover,
        width: double.infinity,
        height: 180,
        errorBuilder: (_, __, ___) => _buildCoverPlaceholder(Theme.of(context)),
      );
    }
    return _buildCoverPlaceholder(Theme.of(context));
  }

  /// Auto-generate a cover image for the story being created.
  ///
  /// If the story hasn't been saved yet, saves it as a draft first,
  /// then calls the cover generation endpoint.
  Future<void> _generateCoverForCurrentStory() async {
    final title = _titleController.text.trim();
    // Require at least a title to generate a meaningful cover
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a title and premise first to generate a cover.'),
        ),
      );
      return;
    }

    setState(() => _generatingCover = true);

    try {
      final repo = context.read<StoryRepository>();

      // Create the story if not already created
      String storyId;
      if (_createdStoryId != null) {
        storyId = _createdStoryId!;
      } else {
        final story = await repo.createStory(
          title: title,
          premise: _premiseController.text.trim(),
          genre: _genre.isNotEmpty ? _genre : null,
          audience: _audience != 'General' ? _audience : null,
          modelSelection: _modelSelection,
          aspectRatio: _aspectRatio,
          language: _language,
        );
        storyId = story.storyId;
        _createdStoryId = storyId;
      }

      // Generate the cover image
      final updated = await repo.generateCoverImage(storyId);
      if (mounted) {
        setState(() {
          _coverImageUrl = updated.coverImageUrl;
          _coverFilePath = null;
          _generatingCover = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _generatingCover = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Cover generation failed: $e'),
          ),
        );
      }
    }
  }

  void _showCoverSourceSheet() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Add Cover Image',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choose from Gallery'),
              onTap: () {
                Navigator.pop(ctx);
                _pickCoverImage();
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Take a Photo'),
              onTap: () {
                Navigator.pop(ctx);
                _takeCoverPhoto();
              },
            ),
            if (_coverFilePath != null || _coverImageUrl != null)
              ListTile(
                leading:
                    const Icon(Icons.delete_outline, color: AppColors.errorRed),
                title: const Text(
                  'Remove Cover',
                  style: TextStyle(color: AppColors.errorRed),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() {
                    _coverFilePath = null;
                    _coverImageUrl = null;
                  });
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _buildPathSelection(ThemeData theme) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 16),
        Text(
          'How would you like to start?',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Choose how to build your story',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: AppColors.sceneGray,
          ),
        ),
        const SizedBox(height: 32),

        // Guided Wizard card
        _PathCard(
          icon: Icons.construction,
          title: 'Build Step by Step',
          description: 'Set up your story step by step — define the premise, '
              'cast characters, and write dialogue.',
          onTap: () => setState(() => _creationPath = 'guided'),
        ),
        const SizedBox(height: 16),

        // AI Generate Story card
        _PathCard(
          icon: Icons.auto_awesome,
          title: 'Generate from Idea',
          description: 'Tell us your story idea in your own words. '
              'AI will shape it into characters, scenes, and dialogue. '
              'You review and refine.',
          onTap: () {
            context.pushNamed('aiStoryInput');
          },
        ),
        const SizedBox(height: 24),

        // Start from template
        Center(
          child: TextButton.icon(
            onPressed: () {
              context.pushNamed('templateGallery');
            },
            icon: const Icon(Icons.auto_stories, size: 18),
            label: const Text('Start from a Template'),
          ),
        ),
      ],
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
          title: Text(_creationPath == 'guided' ? 'New Story' : 'New Story'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _creationPath != null
                ? () => setState(() => _creationPath = null)
                : _confirmBack,
          ),
        ),
        body: _creationPath == null
            ? _buildPathSelection(theme)
            : Form(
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

                    // Cover Image
                    Text('Cover Image', style: theme.textTheme.labelLarge),
                    const SizedBox(height: 4),
                    Text(
                      'A cover helps your story stand out.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.sceneGray,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildCoverImageField(theme),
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
                          icon: Icon(Icons.stay_current_portrait, size: 16),
                        ),
                        ButtonSegment(
                          value: '16:9',
                          label: Text('16:9'),
                          icon: Icon(Icons.stay_current_landscape, size: 16),
                        ),
                        ButtonSegment(
                          value: '1:1',
                          label: Text('1:1'),
                          icon: Icon(Icons.crop_square, size: 16),
                        ),
                      ],
                      selected: {_aspectRatio},
                      onSelectionChanged: (selected) {
                        final value = selected.first;
                        // Free tier: only 9:16. Show upgrade prompt for others.
                        if (value != '9:16') {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Upgrade to Creator to unlock all aspect ratios.',
                              ),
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
                        return DropdownMenuItem(
                            value: e.key, child: Text(e.value));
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
                        label:
                            Text(_submitting ? 'Creating...' : 'Create Story'),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
