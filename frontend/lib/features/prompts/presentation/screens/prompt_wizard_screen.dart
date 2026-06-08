/// Prompt Wizard screen — guided prompt preview for non-technical users.
///
/// Allows users to select a prompt template, toggle between Stage 1
/// (scene image) and Stage 2 (video) previews, and review the assembled
/// prompt before generation. Provides a structured view of prompt components
/// and per-line performance directions.
///
/// Accessible from the Scene Planner or Story Review screen as an overlay.
library;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:dramatix/core/theme/app_colors.dart';
import 'package:dramatix/features/prompts/data/repositories/prompt_repository.dart';
import 'package:dramatix/features/prompts/presentation/widgets/prompt_preview_panel.dart';
import 'package:dramatix/features/prompts/presentation/widgets/prompt_template_selector.dart';
import 'package:google_fonts/google_fonts.dart';

/// Screen state for the Prompt Wizard.
enum PromptWizardStatus { initial, loading, loaded, error }

/// The Prompt Wizard screen.
///
/// Shows a guided prompt assembly preview with:
/// - Stage selector (Stage 1 image / Stage 2 video toggle)
/// - Prompt template selector (Balanced, Visual Focus, etc.)
/// - Assembled prompt preview panel with breakdown
///
/// [storyId] and [sceneId] are required to fetch scene and character
/// data for prompt assembly from the backend API.
class PromptWizardScreen extends StatefulWidget {
  const PromptWizardScreen({
    super.key,
    required this.storyId,
    required this.sceneId,
    this.initialStage = 'stage1',
    this.modelLabel = 'Spotlight',
    this.provider = 'gemini',
    this.onPromptReady,
  });

  /// The story UUID.
  final String storyId;

  /// The scene UUID to preview a prompt for.
  final String sceneId;

  /// Which stage to show initially ('stage1' or 'stage2').
  final String initialStage;

  /// Selected model tier label.
  final String modelLabel;

  /// AI provider name.
  final String provider;

  /// Optional callback when a prompt is loaded successfully.
  final VoidCallback? onPromptReady;

  @override
  State<PromptWizardScreen> createState() => _PromptWizardScreenState();
}

class _PromptWizardScreenState extends State<PromptWizardScreen> {
  // State
  late String _selectedStage;
  String _selectedTemplateId = 'balanced';
  PromptWizardStatus _status = PromptWizardStatus.initial;

  // Loaded data
  List<PromptTemplate> _templates = [];
  Map<String, dynamic>? _stage1Data;
  Map<String, dynamic>? _stage2Data;
  String? _errorMessage;

  // ---------------------------------------------------------------------------
  // Lifecycle
  // ---------------------------------------------------------------------------

  @override
  void initState() {
    super.initState();
    _selectedStage = widget.initialStage;
    _loadTemplates();
    _loadPrompt();
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: Text(
          'Prompt Wizard',
          style: GoogleFonts.playfairDisplay(
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: false,
        actions: [
          // Provider / model info chip
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ActionChip(
              avatar: const Icon(Icons.memory, size: 16),
              label: Text(
                '${widget.modelLabel} · ${widget.provider}',
                style: theme.textTheme.labelSmall,
              ),
              visualDensity: VisualDensity.compact,
              onPressed: null,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // ── Stage selector ─────────────────────────────────────
          _StageSelector(
            selectedStage: _selectedStage,
            onStageChanged: _onStageChanged,
          ),

          // ── Template selector ──────────────────────────────────
          if (_templates.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: PromptTemplateSelector(
                templates: _templates,
                selectedId: _selectedTemplateId,
                onSelected: _onTemplateChanged,
              ),
            ),

          // ── Content area ───────────────────────────────────────
          Expanded(
            child: _buildContent(),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    switch (_status) {
      case PromptWizardStatus.initial:
        return const Center(
          child: CircularProgressIndicator(color: AppColors.dramaticCrimson),
        );

      case PromptWizardStatus.loading:
        return _buildLoading();

      case PromptWizardStatus.loaded:
        return _buildLoaded();

      case PromptWizardStatus.error:
        return _buildError();
    }
  }

  /// Loading state — skeleton preview panel.
  Widget _buildLoading() {
    return const Padding(
      padding: EdgeInsets.all(16),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.dramaticCrimson),
            SizedBox(height: 16),
            Text('Assembling prompt...'),
          ],
        ),
      ),
    );
  }

  /// Loaded state — the prompt preview.
  Widget _buildLoaded() {
    final data =
        _selectedStage == 'stage1' ? _stage1Data : _stage2Data;

    if (data == null) {
      return _buildError();
    }

    return Padding(
      padding: const EdgeInsets.all(16),
      child: PromptPreviewPanel(
        promptText: data['prompt_text'] as String? ?? '',
        negativePrompt: data['negative_prompt'] as String?,
        parameters: data['parameters'] as Map<String, dynamic>?,
        dialogueDirections: data['dialogue_direction'] as List<dynamic>?,
      ),
    );
  }

  /// Error state with retry button.
  Widget _buildError() {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline,
              size: 48,
              color: AppColors.dramaticCrimson.withValues(alpha: 0.6),
            ),
            const SizedBox(height: 16),
            Text(
              _errorMessage ?? 'Failed to assemble prompt.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                color: AppColors.sceneGray,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _loadPrompt,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Actions
  // ---------------------------------------------------------------------------

  void _onStageChanged(String stage) {
    setState(() {
      _selectedStage = stage;
    });
    // Load prompt for the new stage if it hasn't been loaded yet
    final data = stage == 'stage1' ? _stage1Data : _stage2Data;
    if (data == null) {
      _loadPrompt();
    }
  }

  void _onTemplateChanged(String templateId) {
    setState(() {
      _selectedTemplateId = templateId;
      // Clear cached prompts so they reload with the new template
      _stage1Data = null;
      _stage2Data = null;
    });
    _loadPrompt();
  }

  Future<void> _loadTemplates() async {
    try {
      final repo = context.read<PromptRepository>();
      final templates = await repo.listTemplates();
      if (mounted) {
        setState(() {
          _templates = templates
              .map((t) => PromptTemplate.fromJson(t))
              .toList();
        });
      }
    } catch (_) {
      // Templates failing to load is non-fatal — use defaults.
      if (mounted) {
        setState(() {
          _templates = _defaultTemplates();
        });
      }
    }
  }

  Future<void> _loadPrompt() async {
    setState(() {
      _status = PromptWizardStatus.loading;
      _errorMessage = null;
    });

    try {
      final repo = context.read<PromptRepository>();

      if (_selectedStage == 'stage1') {
        _stage1Data = await repo.previewStage1(
          storyId: widget.storyId,
          sceneId: widget.sceneId,
          modelLabel: widget.modelLabel,
          provider: widget.provider,
          templateId: _selectedTemplateId,
        );
      } else {
        _stage2Data = await repo.previewStage2(
          storyId: widget.storyId,
          sceneId: widget.sceneId,
          modelLabel: widget.modelLabel,
          provider: widget.provider,
          templateId: _selectedTemplateId,
        );
      }

      if (mounted) {
        setState(() => _status = PromptWizardStatus.loaded);
        widget.onPromptReady?.call();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _status = PromptWizardStatus.error;
          _errorMessage = e.toString();
        });
      }
    }
  }

  /// Fallback default templates if the API is unreachable.
  static List<PromptTemplate> _defaultTemplates() {
    return [
      const PromptTemplate(
        id: 'balanced',
        name: 'Balanced',
        description: 'A balanced mix of visual detail and performance direction.',
        stage1Intensity: 'medium',
        stage2Intensity: 'medium',
      ),
      const PromptTemplate(
        id: 'visual_focus',
        name: 'Visual Focus',
        description: 'Emphasizes rich environmental detail and cinematic visuals.',
        stage1Intensity: 'high',
        stage2Intensity: 'low',
      ),
      const PromptTemplate(
        id: 'performance_focus',
        name: 'Performance Focus',
        description: 'Emphasizes expressive character animation and nuanced acting.',
        stage1Intensity: 'low',
        stage2Intensity: 'high',
      ),
      const PromptTemplate(
        id: 'fast',
        name: 'Quick & Simple',
        description: 'Minimal prompt style for faster generation. Good for drafts.',
        stage1Intensity: 'minimal',
        stage2Intensity: 'minimal',
      ),
      const PromptTemplate(
        id: 'cinematic',
        name: 'Cinematic',
        description: 'Full cinematic direction with rich scene descriptions.',
        stage1Intensity: 'high',
        stage2Intensity: 'high',
      ),
    ];
  }
}

/// Toggle between Stage 1 (Scene Image) and Stage 2 (Video) previews.
class _StageSelector extends StatelessWidget {
  const _StageSelector({
    required this.selectedStage,
    required this.onStageChanged,
  });

  final String selectedStage;
  final ValueChanged<String> onStageChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Row(
        children: [
          Expanded(
            child: _StageTab(
              label: 'Stage 1 — Scene Image',
              subtitle: 'Setting + Characters + Mood',
              icon: Icons.image,
              isSelected: selectedStage == 'stage1',
              onTap: () => onStageChanged('stage1'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _StageTab(
              label: 'Stage 2 — Video',
              subtitle: 'Dialogue + Voice + Emotion',
              icon: Icons.movie,
              isSelected: selectedStage == 'stage2',
              onTap: () => onStageChanged('stage2'),
            ),
          ),
        ],
      ),
    );
  }
}

/// A single stage selection tab.
class _StageTab extends StatelessWidget {
  const _StageTab({
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final String subtitle;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.dramaticCrimson.withValues(alpha: 0.1)
              : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected
                ? AppColors.dramaticCrimson
                : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 20,
              color: isSelected
                  ? AppColors.dramaticCrimson
                  : AppColors.sceneGray,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: isSelected
                    ? AppColors.dramaticCrimson
                    : theme.colorScheme.onSurface,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              subtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 10,
                color: AppColors.sceneGray,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
