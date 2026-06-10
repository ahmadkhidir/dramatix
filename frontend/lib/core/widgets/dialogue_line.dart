/// A single line in the dialogue script editor.
///
/// Each line contains a speaker selector, text input, emotion annotation,
/// and pause controls. This is the core building block of the Dialogue
/// Editor screen.
///
/// See docs/Dramatix/screens.md#shared-components for the component spec.
library;

import 'package:flutter/material.dart';

import 'package:dramatix/core/domain/entities/character.dart';
import 'package:dramatix/core/domain/entities/scene.dart';
import 'package:dramatix/core/theme/app_colors.dart';

/// Available emotions for dialogue delivery annotation.
const List<DialogueEmotion> kDialogueEmotions = DialogueEmotion.values;

/// Map emotion keys to human-readable labels and colors.
const Map<DialogueEmotion, _EmotionMeta> _emotionMeta = {
  DialogueEmotion.neutral: _EmotionMeta('Neutral', Color(0xFF9E9E9E)),
  DialogueEmotion.angry: _EmotionMeta('Angry', Color(0xFFC62828)),
  DialogueEmotion.sad: _EmotionMeta('Sad', Color(0xFF1565C0)),
  DialogueEmotion.joyful: _EmotionMeta('Joyful', Color(0xFFF5A623)),
  DialogueEmotion.scared: _EmotionMeta('Scared', Color(0xFF7B1FA2)),
  DialogueEmotion.sarcastic: _EmotionMeta('Sarcastic', Color(0xFF00838F)),
  DialogueEmotion.surprised: _EmotionMeta('Surprised', Color(0xFFE65100)),
  DialogueEmotion.thoughtful: _EmotionMeta('Thoughtful', Color(0xFF2E7D32)),
  DialogueEmotion.tense: _EmotionMeta('Tense', Color(0xFFFF6D00)),
  DialogueEmotion.playful: _EmotionMeta('Playful', Color(0xFFC2185B)),
  DialogueEmotion.serious: _EmotionMeta('Serious', Color(0xFF37474F)),
  DialogueEmotion.amused: _EmotionMeta('Amused', Color(0xFFF9A825)),
  DialogueEmotion.confused: _EmotionMeta('Confused', Color(0xFF6A1B9A)),
  DialogueEmotion.dismissive: _EmotionMeta('Dismissive', Color(0xFF546E7A)),
  DialogueEmotion.pleading: _EmotionMeta('Pleading', Color(0xFF00ACC1)),
};

/// Metadata for rendering an emotion chip.
class _EmotionMeta {
  const _EmotionMeta(this.label, this.color);
  final String label;
  final Color color;
}

/// A single dialogue line in the script editor.
///
/// Displays speaker selection, text input, emotion tagging, and
/// pause controls. Notifies the parent via callbacks for all changes.
class DialogueLineWidget extends StatefulWidget {
  /// Creates a dialogue line widget.
  const DialogueLineWidget({
    super.key,
    required this.speakerId,
    required this.lineText,
    required this.emotion,
    required this.pauseBeforeMs,
    required this.pauseAfterMs,
    required this.availableCharacters,
    this.intensity = DialogueIntensity.medium,
    this.index = 0,
    this.onSpeakerChanged,
    this.onTextChanged,
    this.onEmotionChanged,
    this.onPauseBeforeChanged,
    this.onPauseAfterChanged,
    this.onDelete,
    this.onPreviewVoice,
    this.isPreviewPlaying = false,
  });

  /// Selected character UUID for this line's speaker.
  final String speakerId;

  /// The dialogue text content.
  final String lineText;

  /// Current emotional annotation.
  final DialogueEmotion emotion;

  /// Pause before this line in milliseconds.
  final int pauseBeforeMs;

  /// Pause after this line in milliseconds.
  final int pauseAfterMs;

  /// Delivery intensity.
  final DialogueIntensity intensity;

  /// Position in the script (0-based).
  final int index;

  /// Characters available as speakers for this scene.
  final List<Character> availableCharacters;

  // ── Callbacks ───────────────────────────────────────────────

  /// Called when the speaker selection changes.
  final ValueChanged<String>? onSpeakerChanged;

  /// Called when the dialogue text changes.
  final ValueChanged<String>? onTextChanged;

  /// Called when the emotion annotation changes.
  final ValueChanged<DialogueEmotion>? onEmotionChanged;

  /// Called when the pause-before duration changes.
  final ValueChanged<int>? onPauseBeforeChanged;

  /// Called when the pause-after duration changes.
  final ValueChanged<int>? onPauseAfterChanged;

  /// Called when the user wants to delete this line.
  final VoidCallback? onDelete;

  /// Called when the user wants to preview this line's voice.
  final VoidCallback? onPreviewVoice;

  /// Whether the voice preview is currently playing for this line.
  final bool isPreviewPlaying;

  @override
  State<DialogueLineWidget> createState() => _DialogueLineWidgetState();
}

class _DialogueLineWidgetState extends State<DialogueLineWidget> {
  late final TextEditingController _textController;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: widget.lineText);
  }

  @override
  void didUpdateWidget(covariant DialogueLineWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Only update text if it changed externally (e.g., from another action).
    if (oldWidget.lineText != widget.lineText &&
        widget.lineText != _textController.text) {
      _textController.text = widget.lineText;
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  // ── Helpers ──────────────────────────────────────────────────

  /// Find a character by its UUID, returning null if not found.
  Character? _findCharacter(String id) {
    try {
      return widget.availableCharacters.firstWhere((c) => c.characterId == id);
    } catch (_) {
      return null;
    }
  }

  Color _emotionColor() {
    return _emotionMeta[widget.emotion]?.color ?? Colors.grey;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: _emotionColor().withValues(alpha: 0.3),
          width: 1.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Header: Speaker + Delete ────────────────────────
            _buildHeader(theme),

            const SizedBox(height: 8),

            // ── Line text input ─────────────────────────────────
            _buildTextInput(theme),

            const SizedBox(height: 8),

            // ── Emotion chips ───────────────────────────────────
            _buildEmotionChips(theme),

            const SizedBox(height: 8),

            // ── Pause controls + voice preview ──────────────────
            _buildPauseControls(theme),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(ThemeData theme) {
    return Row(
      children: [
        // Line number badge
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: AppColors.backstageBlack.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(6),
          ),
          alignment: Alignment.center,
          child: Text(
            '${widget.index + 1}',
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
          ),
        ),
        const SizedBox(width: 8),

        // Speaker dropdown
        Expanded(
          child: DropdownButtonFormField<String>(
            initialValue:
                widget.speakerId.isNotEmpty ? widget.speakerId : null,
            isExpanded: true,
            isDense: true,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              hintText: 'Select speaker',
            ),
            items: widget.availableCharacters.map((ch) {
              return DropdownMenuItem(
                value: ch.characterId,
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 12,
                      backgroundColor:
                          theme.colorScheme.primary.withValues(alpha: 0.1),
                      child: Text(
                        ch.name.isNotEmpty
                            ? ch.name[0].toUpperCase()
                            : '?',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(ch.name, style: theme.textTheme.bodyMedium),
                  ],
                ),
              );
            }).toList(),
            onChanged: (value) {
              if (value != null) widget.onSpeakerChanged?.call(value);
            },
            selectedItemBuilder: (context) {
              return widget.availableCharacters.map((ch) {
                return DropdownMenuItem<String>(
                  value: ch.characterId,
                  child: Text(
                    ch.name,
                    style: theme.textTheme.bodyMedium,
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              }).toList();
            },
          ),
        ),

        // Delete button
        IconButton(
          icon: const Icon(Icons.delete_outline, size: 20),
          tooltip: 'Delete line',
          visualDensity: VisualDensity.compact,
          onPressed: widget.onDelete,
        ),
      ],
    );
  }

  Widget _buildTextInput(ThemeData theme) {
    return TextField(
      controller: _textController,
      maxLines: 3,
      minLines: 1,
      style: const TextStyle(
        fontFamily: 'monospace',
        fontSize: 15,
        height: 1.5,
      ),
      decoration: InputDecoration(
        hintText: 'What does ${_findCharacter(widget.speakerId)?.name ?? "this character"} say?',
        border: const OutlineInputBorder(),
        contentPadding: const EdgeInsets.all(12),
        suffixIcon: widget.isPreviewPlaying
            ? const Padding(
                padding: EdgeInsets.all(10),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            : IconButton(
                icon: const Icon(Icons.volume_up, size: 20),
                tooltip: 'Preview voice',
                visualDensity: VisualDensity.compact,
                onPressed: widget.onPreviewVoice,
              ),
      ),
      onChanged: (value) => widget.onTextChanged?.call(value),
    );
  }

  Widget _buildEmotionChips(ThemeData theme) {
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: kDialogueEmotions.map((emotion) {
        final meta = _emotionMeta[emotion]!;
        final isSelected = widget.emotion == emotion;

        return GestureDetector(
          onTap: () => widget.onEmotionChanged?.call(emotion),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: isSelected
                  ? meta.color.withValues(alpha: 0.15)
                  : meta.color.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isSelected
                    ? meta.color
                    : meta.color.withValues(alpha: 0.2),
                width: isSelected ? 1.5 : 1,
              ),
            ),
            child: Text(
              meta.label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: isSelected ? meta.color : sceneGrayForChip(meta.color),
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                fontSize: 11,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildPauseControls(ThemeData theme) {
    return Row(
      children: [
        Icon(
          Icons.pause,
          size: 16,
          color: AppColors.sceneGray.withValues(alpha: 0.5),
        ),
        const SizedBox(width: 4),
        Text(
          'Before: ${_formatMs(widget.pauseBeforeMs)}',
          style: theme.textTheme.labelSmall?.copyWith(
            color: AppColors.sceneGray,
          ),
        ),
        Expanded(
          child: Slider(
            value: widget.pauseBeforeMs.toDouble().clamp(0, 3000),
            min: 0,
            max: 3000,
            divisions: 12,
            label: _formatMs(widget.pauseBeforeMs),
            onChanged: (v) =>
                widget.onPauseBeforeChanged?.call(v.round()),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          'After: ${_formatMs(widget.pauseAfterMs)}',
          style: theme.textTheme.labelSmall?.copyWith(
            color: AppColors.sceneGray,
          ),
        ),
        Expanded(
          child: Slider(
            value: widget.pauseAfterMs.toDouble().clamp(0, 3000),
            min: 0,
            max: 3000,
            divisions: 12,
            label: _formatMs(widget.pauseAfterMs),
            onChanged: (v) =>
                widget.onPauseAfterChanged?.call(v.round()),
          ),
        ),
      ],
    );
  }

  /// Format milliseconds as a human-readable pause duration.
  static String _formatMs(int ms) {
    if (ms < 1000) return '${ms}ms';
    return '${(ms / 1000).toStringAsFixed(1)}s';
  }

  /// Derive a readable gray from an emotion color for unselected chips.
  static Color sceneGrayForChip(Color source) {
    return AppColors.sceneGray.withValues(alpha: 0.7);
  }
}
