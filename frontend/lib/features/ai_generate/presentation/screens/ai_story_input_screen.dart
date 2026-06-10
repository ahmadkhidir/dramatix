/// AI Story Input screen — free-form text input for AI batch story generation.
///
/// User describes their story idea in natural language. The AI parses it
/// into structured data (story, characters, relationships, scenes, dialogue).
/// No media is generated — the user reviews and edits before triggering
/// media generation per scene.
///
/// See docs/Dramatix/screens.md#7-ai-story-input.
library;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:dramatix/core/network/api_client.dart';
import 'package:dramatix/core/theme/app_colors.dart';
import 'package:dramatix/features/stories/data/repositories/story_repository.dart';

class AiStoryInputScreen extends StatefulWidget {
  const AiStoryInputScreen({super.key});

  @override
  State<AiStoryInputScreen> createState() => _AiStoryInputScreenState();
}

class _AiStoryInputScreenState extends State<AiStoryInputScreen> {
  final _textController = TextEditingController();
  bool _generating = false;
  String? _error;
  bool _tipExpanded = true;

  bool get _canGenerate =>
      _textController.text.trim().length >= 10 && !_generating;

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    final text = _textController.text.trim();
    if (text.length < 10) return;

    setState(() {
      _generating = true;
      _error = null;
    });

    try {
      final repo = context.read<StoryRepository>();
      final result = await repo.aiGenerate(text);

      if (!mounted) return;

      // Navigate to the review screen with the generated data
      context.pushReplacementNamed(
        'aiStoryReview',
        extra: result,
      );
    } on ApiException catch (e) {
      setState(() {
        _error = e.message;
        _generating = false;
      });
    } catch (e) {
      setState(() {
        _error = 'An unexpected error occurred. Please try again.';
        _generating = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final charCount = _textController.text.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tell Us Your Story Idea'),
      ),
      body: Stack(
        children: [
          // Main content
          SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Text(
                  'Describe your story however you like — '
                  'we\'ll shape it into characters, scenes, and dialogue.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: AppColors.sceneGray,
                  ),
                ),
                const SizedBox(height: 16),

                // Text area
                TextField(
                  controller: _textController,
                  maxLines: 10,
                  maxLength: 50000,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText:
                        'Your story idea...\n\n'
                        'Example: "A retired detective runs a small bookshop in Paris. '
                        'One day, a mysterious package arrives that draws them back '
                        'into their old world..."',
                    hintMaxLines: 5,
                    border: const OutlineInputBorder(),
                    filled: true,
                    fillColor:
                        AppColors.backstageBlack.withValues(alpha: 0.02),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 8),

                // Character count warning
                if (charCount > 0 && charCount < 50)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Icon(Icons.info_outline,
                            size: 14, color: AppColors.warningAmber),
                        const SizedBox(width: 4),
                        Text(
                          'For best results, add more detail about your '
                          'characters and plot.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColors.warningAmber,
                          ),
                        ),
                      ],
                    ),
                  ),

                // Error message
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Card(
                      color: AppColors.dramaticCrimson.withValues(alpha: 0.08),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                _error!,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: AppColors.dramaticCrimson,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                const SizedBox(height: 16),

                // Tip card
                Card(
                  child: ExpansionTile(
                    title: const Text('Tips for best results'),
                    initiallyExpanded: _tipExpanded,
                    onExpansionChanged: (v) => _tipExpanded = v,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _tipItem('Who are the characters?',
                                'Names, personalities, how they look and sound'),
                            const SizedBox(height: 8),
                            _tipItem('Where does it take place?',
                                'Settings, time period, atmosphere'),
                            const SizedBox(height: 8),
                            _tipItem('What happens?',
                                'Plot points, conflicts, key moments'),
                            const SizedBox(height: 8),
                            _tipItem('How do characters relate?',
                                'Dynamics, history, emotions toward each other'),
                            const SizedBox(height: 8),
                            _tipItem('Any key dialogue?',
                                'Memorable lines or conversations'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 100), // Space for button
              ],
            ),
          ),

          // Generate button (fixed at bottom)
          Positioned(
            left: 16,
            right: 16,
            bottom: 24,
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                onPressed: _canGenerate ? _generate : null,
                icon: _generating
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.auto_awesome),
                label: Text(_generating ? 'Generating...' : 'Generate Story'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tipItem(String title, String detail) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('• ', style: TextStyle(fontWeight: FontWeight.bold)),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: DefaultTextStyle.of(context).style,
              children: [
                TextSpan(
                  text: '$title ',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                TextSpan(text: detail),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
