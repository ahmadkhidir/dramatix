/// Prompt preview panel widget.
///
/// Displays the assembled prompt text, optional negative prompt tokens,
/// and a structured breakdown of prompt components. Supports toggling
/// between the full assembled text and a component-by-component view.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:dramatix/core/theme/app_colors.dart';
import 'package:google_fonts/google_fonts.dart';

/// A scrollable panel that displays assembled prompt content.
///
/// Shows the final prompt string, negative prompt tokens, and
/// a collapsible breakdown of prompt components. Includes a
/// copy-to-clipboard action for the assembled text.
class PromptPreviewPanel extends StatefulWidget {
  const PromptPreviewPanel({
    super.key,
    required this.promptText,
    this.negativePrompt,
    this.parameters,
    this.dialogueDirections,
    this.showCopyButton = true,
  });

  /// The final assembled prompt text.
  final String promptText;

  /// Negative prompt tokens (things the model should avoid).
  final String? negativePrompt;

  /// Structured breakdown of prompt components.
  final Map<String, dynamic>? parameters;

  /// Per-line performance directions (Stage 2 only).
  final List<dynamic>? dialogueDirections;

  /// Whether to show the copy button.
  final bool showCopyButton;

  @override
  State<PromptPreviewPanel> createState() => _PromptPreviewPanelState();
}

class _PromptPreviewPanelState extends State<PromptPreviewPanel> {
  bool _showBreakdown = false;
  bool _copied = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.backstageBlack,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Header bar ─────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 4),
            child: Row(
              children: [
                const Icon(
                  Icons.auto_awesome,
                  size: 16,
                  color: AppColors.stageGold,
                ),
                const SizedBox(width: 8),
                Text(
                  'Assembled Prompt',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: AppColors.scriptWhite,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                if (widget.showCopyButton)
                  _CopyButton(
                    copied: _copied,
                    onCopy: _copyPrompt,
                  ),
                IconButton(
                  onPressed: () =>
                      setState(() => _showBreakdown = !_showBreakdown),
                  icon: Icon(
                    _showBreakdown
                        ? Icons.unfold_less
                        : Icons.unfold_more,
                    size: 18,
                    color: AppColors.sceneGray,
                  ),
                  tooltip: _showBreakdown
                      ? 'Hide breakdown'
                      : 'Show breakdown',
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ),

          const Divider(
            color: AppColors.sceneGray,
            height: 1,
            indent: 16,
            endIndent: 16,
          ),

          // ── Prompt text body ───────────────────────────────────
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.promptText,
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      height: 1.5,
                      color: AppColors.scriptWhite.withValues(alpha: 0.85),
                    ),
                  ),

                  // Negative prompt
                  if (widget.negativePrompt != null &&
                      widget.negativePrompt!.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.dramaticCrimson.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppColors.dramaticCrimson.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Negative Prompt',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: AppColors.dramaticCrimson,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            widget.negativePrompt!,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              height: 1.4,
                              color: AppColors.dramaticCrimson
                                  .withValues(alpha: 0.8),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // ── Component breakdown ────────────────────────
                  if (_showBreakdown && widget.parameters != null) ...[
                    const SizedBox(height: 16),
                    _BreakdownSection(parameters: widget.parameters!),
                  ],

                  // ── Dialogue directions ────────────────────────
                  if (_showBreakdown &&
                      widget.dialogueDirections != null &&
                      widget.dialogueDirections!.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _DialogueDirectionsSection(
                      directions: widget.dialogueDirections!,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _copyPrompt() {
    Clipboard.setData(ClipboardData(text: widget.promptText));
    setState(() => _copied = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }
}

/// Copy-to-clipboard button with copied feedback.
class _CopyButton extends StatelessWidget {
  const _CopyButton({required this.copied, required this.onCopy});

  final bool copied;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 32,
      child: TextButton.icon(
        onPressed: onCopy,
        icon: Icon(
          copied ? Icons.check : Icons.content_copy,
          size: 16,
          color: copied ? AppColors.stageGold : AppColors.sceneGray,
        ),
        label: Text(
          copied ? 'Copied' : 'Copy',
          style: TextStyle(
            fontSize: 12,
            color: copied ? AppColors.stageGold : AppColors.sceneGray,
          ),
        ),
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          visualDensity: VisualDensity.compact,
        ),
      ),
    );
  }
}

/// Collapsible breakdown of prompt components.
class _BreakdownSection extends StatelessWidget {
  const _BreakdownSection({required this.parameters});

  final Map<String, dynamic> parameters;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entries = parameters.entries
        .where((e) =>
            e.value != null &&
            e.value.toString().isNotEmpty &&
            e.key != 'core',)
        .toList();

    if (entries.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Components',
            style: theme.textTheme.labelSmall?.copyWith(
              color: AppColors.stageGold,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          ...entries.map((entry) {
            final value = _formatValue(entry.value);
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 80,
                    child: Text(
                      _labelForKey(entry.key),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.sceneGray,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      value,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: AppColors.scriptWhite.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  static String _labelForKey(String key) {
    const labels = {
      'scene_title': 'Scene',
      'setting': 'Setting',
      'mood': 'Mood',
      'genre': 'Genre',
      'audience': 'Audience',
      'template_id': 'Template',
      'intensity': 'Intensity',
    };
    return labels[key] ?? key.replaceAll('_', ' ');
  }

  static String _formatValue(dynamic value) {
    if (value is List) {
      return value.map((e) => e.toString()).join(', ');
    }
    return value.toString();
  }
}

/// Per-line dialogue performance directions (Stage 2).
class _DialogueDirectionsSection extends StatelessWidget {
  const _DialogueDirectionsSection({required this.directions});

  final List<dynamic> directions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.stageGold.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Performance Directions',
            style: theme.textTheme.labelSmall?.copyWith(
              color: AppColors.stageGold,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          ...directions.map((d) {
            final direction = d as Map<String, dynamic>;
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: _emotionColor(
                        direction['emotion'] as String? ?? 'neutral',
                      ).withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'L${(direction['line_index'] as int) + 1}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      direction['direction'] as String? ?? '',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        height: 1.4,
                        color: AppColors.scriptWhite.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  static Color _emotionColor(String emotion) {
    switch (emotion) {
      case 'angry':
        return AppColors.dramaticCrimson;
      case 'joyful':
        return AppColors.stageGold;
      case 'sad':
        return const Color(0xFF6B8FDE);
      case 'sarcastic':
        return const Color(0xFF9B59B6);
      default:
        return AppColors.sceneGray;
    }
  }
}
