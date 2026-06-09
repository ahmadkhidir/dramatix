/// Scene Studio Drawer — end drawer with scene list, characters, and details.
///
/// Displays a scrollable list of all scenes (draggable for reorder),
/// quick-character casting, and a detailed info card for the active scene.
/// Action buttons for auto-plan and add-new-scene sit at the top.
///
/// See docs/Dramatix/screens.md#9-scene-studio--per-scene-builder for spec.
library;

import 'package:flutter/material.dart';

import 'package:dramatix/core/domain/entities/character.dart';
import 'package:dramatix/core/domain/entities/scene.dart' as scene_model;
import 'package:dramatix/core/theme/app_colors.dart';
import 'package:dramatix/features/scenes/presentation/widgets/dialogue_helpers.dart'
    show LineState, formatDuration;

/// End drawer panel for Scene Studio — scene management, character
/// quick-cast, and active-scene details.
class SceneStudioDrawer extends StatelessWidget {
  const SceneStudioDrawer({
    super.key,
    required this.activeScene,
    required this.scenes,
    required this.currentIndex,
    required this.dialogueStates,
    required this.durationSec,
    required this.lineCount,
    required this.charactersInScene,
    required this.autoPlanning,
    required this.onCloseDrawer,
    required this.onGoToScene,
    required this.onAddScene,
    required this.onEditScene,
    required this.onAutoPlan,
    required this.onSplitScene,
    required this.onMergeScene,
    required this.onDeleteScene,
    required this.onReorderScenes,
    required this.onQuickSelectCharacter,
  });

  // ── Data ────────────────────────────────────────────────────────

  final scene_model.Scene activeScene;
  final List<scene_model.Scene> scenes;
  final int currentIndex;
  final Map<String, List<LineState>> dialogueStates;
  final int durationSec;
  final int lineCount;
  final List<Character> charactersInScene;
  final bool autoPlanning;

  // ── Callbacks ────────────────────────────────────────────────────

  final VoidCallback onCloseDrawer;
  final void Function(int index) onGoToScene;
  final VoidCallback onAddScene;
  final void Function(scene_model.Scene scene) onEditScene;
  final VoidCallback onAutoPlan;
  final void Function(scene_model.Scene scene) onSplitScene;
  final void Function(scene_model.Scene scene) onMergeScene;
  final void Function(scene_model.Scene scene) onDeleteScene;
  final void Function(int oldIndex, int newIndex) onReorderScenes;
  final void Function(String characterId) onQuickSelectCharacter;

  // ── Build ────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Drawer(
      width: MediaQuery.of(context).size.width * 0.82,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Header ──────────────────────────────────────────
            _drawerHeader(theme),

            // ── Action buttons ──────────────────────────────────
            _buildDrawerActions(theme),

            const Divider(height: 1),

            // ── Draggable scene list ────────────────────────────
            Expanded(
              child: scenes.isEmpty
                  ? _buildDrawerEmptyScenes(theme)
                  : ReorderableListView.builder(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      itemCount: scenes.length,
                      onReorderItem: onReorderScenes,
                      buildDefaultDragHandles: false,
                      proxyDecorator: (child, index, animation) {
                        return Material(
                          elevation: 4,
                          borderRadius: BorderRadius.circular(10),
                          child: child,
                        );
                      },
                      itemBuilder: (context, i) {
                        final sc = scenes[i];
                        final isActive = i == currentIndex;
                        final hasDialogue =
                            (dialogueStates[sc.sceneId]?.isNotEmpty ?? false);
                        return _drawerSceneRow(
                          key: ValueKey(sc.sceneId),
                          theme: theme,
                          scene: sc,
                          index: i,
                          isActive: isActive,
                          hasDialogue: hasDialogue,
                        );
                      },
                    ),
            ),

            const Divider(height: 1),

            // ── Characters + Details below ──────────────────────
            _buildDrawerBottomSheet(theme),
          ],
        ),
      ),
    );
  }

  // ── Drawer Header ────────────────────────────────────────────────

  Widget _drawerHeader(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 8, 12),
      decoration: BoxDecoration(
        color: AppColors.dramaticCrimson.withValues(alpha: 0.04),
        border: Border(
          bottom: BorderSide(color: theme.dividerColor, width: 1),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.dramaticCrimson.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            alignment: Alignment.center,
            child: Text(
              '${activeScene.index + 1}',
              style: theme.textTheme.titleMedium?.copyWith(
                color: AppColors.dramaticCrimson,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  activeScene.title ?? 'Scene ${activeScene.index + 1}',
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  'All Scenes & Info',
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: AppColors.sceneGray),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 20),
            visualDensity: VisualDensity.compact,
            onPressed: onCloseDrawer,
          ),
        ],
      ),
    );
  }

  // ── Drawer Actions ───────────────────────────────────────────────

  Widget _buildDrawerActions(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          // Auto-Plan
          Expanded(
            child: OutlinedButton.icon(
              onPressed: autoPlanning ? null : onAutoPlan,
              icon: autoPlanning
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.auto_awesome, size: 16),
              label: Text(autoPlanning ? 'Planning...' : 'Auto-Plan'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.stageGold,
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
            ),
          ),
          const SizedBox(width: 8),
          // Add Scene
          Expanded(
            child: FilledButton.tonalIcon(
              onPressed: onAddScene,
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Add Scene'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Empty Scenes ─────────────────────────────────────────────────

  Widget _buildDrawerEmptyScenes(ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.list_alt,
                size: 40, color: AppColors.sceneGray.withValues(alpha: 0.3)),
            const SizedBox(height: 8),
            Text('No scenes yet',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: AppColors.sceneGray)),
            const SizedBox(height: 4),
            Text('Use Auto-Plan or Add Scene above.',
                style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.sceneGray, fontStyle: FontStyle.italic)),
          ],
        ),
      ),
    );
  }

  // ── Bottom Sheet (Characters + Details) ──────────────────────────

  Widget _buildDrawerBottomSheet(ThemeData theme) {
    final chars = charactersInScene;

    return SizedBox(
      height: 280,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── Characters ───────────────────────────────────────
          _drawerSectionLabel(theme, 'Characters', Icons.people_outline,
              '${chars.length} in scene'),
          const SizedBox(height: 6),
          if (chars.isEmpty)
            Text(
              'Establishing shot — no characters in this scene.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.sceneGray,
                fontStyle: FontStyle.italic,
              ),
            )
          else
            ...chars.map((ch) => _drawerCharRow(theme, ch)),

          const Divider(height: 20),

          // ── Scene Details ────────────────────────────────────
          _buildSceneDetailsCard(theme),
        ],
      ),
    );
  }

  // ── Scene Details Card ───────────────────────────────────────────

  Widget _buildSceneDetailsCard(ThemeData theme) {
    final active = activeScene;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: theme.colorScheme.outline.withValues(alpha: 0.08),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Section label ───────────────────────────────────
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: AppColors.dramaticCrimson.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(7),
                ),
                alignment: Alignment.center,
                child: const Icon(Icons.info_outline,
                    size: 14, color: AppColors.dramaticCrimson),
              ),
              const SizedBox(width: 8),
              Text(
                'Scene Details',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // ── Setting ─────────────────────────────────────────
          _detailTile(
            theme: theme,
            icon: Icons.place_outlined,
            iconColor: AppColors.stageGold,
            title: 'Setting',
            body: active.settingSummary.isNotEmpty
                ? active.settingSummary
                : 'No setting defined.',
            muted: active.settingSummary.isEmpty,
          ),
          const SizedBox(height: 10),

          // ── Mood ────────────────────────────────────────────
          Row(
            children: [
              const SizedBox(width: 2),
              Icon(Icons.mood, size: 15, color: _moodColor(active.mood)),
              const SizedBox(width: 8),
              Text('Mood',
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: AppColors.sceneGray)),
              const Spacer(),
              if (active.mood != null && active.mood!.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: _moodColor(active.mood).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _moodColor(active.mood).withValues(alpha: 0.25),
                    ),
                  ),
                  child: Text(
                    active.mood!,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: _moodColor(active.mood),
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                    ),
                  ),
                )
              else
                Text('None',
                    style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.sceneGray,
                        fontStyle: FontStyle.italic)),
            ],
          ),
          const SizedBox(height: 10),

          // ── Transitions ─────────────────────────────────────
          if ((active.transitionIn != null &&
                  active.transitionIn!.isNotEmpty) ||
              (active.transitionOut != null &&
                  active.transitionOut!.isNotEmpty)) ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.sceneGray.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.play_arrow,
                                size: 13, color: AppColors.sceneGray),
                            const SizedBox(width: 4),
                            Text('In',
                                style: theme.textTheme.labelSmall?.copyWith(
                                    color: AppColors.sceneGray, fontSize: 10)),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          active.transitionIn ?? '—',
                          style: theme.textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Icon(Icons.arrow_forward,
                        size: 14,
                        color: AppColors.sceneGray.withValues(alpha: 0.3)),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.stop,
                                size: 13, color: AppColors.sceneGray),
                            const SizedBox(width: 4),
                            Text('Out',
                                style: theme.textTheme.labelSmall?.copyWith(
                                    color: AppColors.sceneGray, fontSize: 10)),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          active.transitionOut ?? '—',
                          style: theme.textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // ── Metrics: Duration + Lines ───────────────────────
          Row(
            children: [
              Expanded(
                child: _metricCard(theme, Icons.timer_outlined,
                    formatDuration(durationSec), 'Duration'),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _metricCard(theme, Icons.menu_book,
                    '$lineCount ${lineCount == 1 ? "line" : "lines"}', 'Lines'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // Reusable helpers
  // ═══════════════════════════════════════════════════════════════════

  Widget _drawerSectionLabel(ThemeData theme, String label, IconData icon,
      [String? subtitle]) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.sceneGray),
        const SizedBox(width: 6),
        Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: AppColors.sceneGray,
            letterSpacing: 0.5,
          ),
        ),
        if (subtitle != null) ...[
          const Spacer(),
          Text(
            subtitle,
            style: theme.textTheme.labelSmall
                ?.copyWith(color: AppColors.sceneGray),
          ),
        ],
      ],
    );
  }

  Widget _metricCard(
      ThemeData theme, IconData icon, String value, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: theme.colorScheme.outline.withValues(alpha: 0.08),
        ),
      ),
      child: Column(
        children: [
          Icon(icon,
              size: 16, color: AppColors.stageGold.withValues(alpha: 0.7)),
          const SizedBox(height: 2),
          Text(
            value,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: AppColors.sceneGray,
              fontSize: 9,
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailTile({
    required ThemeData theme,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String body,
    bool muted = false,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(width: 2),
        Icon(icon, size: 15, color: iconColor),
        const SizedBox(width: 8),
        Text(title,
            style: theme.textTheme.labelSmall
                ?.copyWith(color: AppColors.sceneGray)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            body,
            style: (muted
                    ? theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.sceneGray,
                        fontStyle: FontStyle.italic,
                      )
                    : theme.textTheme.labelSmall)
                ?.copyWith(fontWeight: muted ? null : FontWeight.w500),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // Scene row
  // ═══════════════════════════════════════════════════════════════════

  /// A draggable, tappable scene row with edit button and popup menu.
  Widget _drawerSceneRow({
    Key? key,
    required ThemeData theme,
    required scene_model.Scene scene,
    required int index,
    required bool isActive,
    required bool hasDialogue,
  }) {
    return Padding(
      key: key,
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: isActive
            ? AppColors.dramaticCrimson.withValues(alpha: 0.06)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () {
            onCloseDrawer();
            onGoToScene(index);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: Row(
              children: [
                // Drag handle
                ReorderableDragStartListener(
                  index: index,
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(Icons.drag_handle,
                        size: 18, color: AppColors.sceneGray),
                  ),
                ),

                // Scene number badge
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: isActive
                        ? AppColors.dramaticCrimson
                        : AppColors.sceneGray.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '${scene.index + 1}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: isActive ? Colors.white : AppColors.sceneGray,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 8),

                // Title + setting
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        scene.title ?? 'Scene ${scene.index + 1}',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight:
                              isActive ? FontWeight.w700 : FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (scene.settingSummary.isNotEmpty)
                        Text(
                          scene.settingSummary,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: AppColors.sceneGray,
                            fontSize: 10,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),

                // Dialogue indicator
                if (hasDialogue)
                  const Padding(
                    padding: EdgeInsets.only(right: 2),
                    child: Icon(Icons.menu_book,
                        size: 12, color: AppColors.stageGold),
                  ),

                // Edit button
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 28, minHeight: 28),
                  tooltip: 'Edit scene',
                  onPressed: () {
                    onCloseDrawer();
                    onEditScene(scene);
                  },
                ),

                // Popup menu (split/merge/delete)
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert, size: 16),
                  color: AppColors.sceneGray,
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 28, minHeight: 28),
                  tooltip: 'Scene actions',
                  onSelected: (v) {
                    switch (v) {
                      case 'split':
                        onSplitScene(scene);
                      case 'merge':
                        onMergeScene(scene);
                      case 'delete':
                        onDeleteScene(scene);
                    }
                  },
                  itemBuilder: (ctx) => [
                    const PopupMenuItem(
                      value: 'split',
                      child: Row(children: [
                        Icon(Icons.call_split,
                            size: 18, color: AppColors.sceneGray),
                        SizedBox(width: 8),
                        Text('Split Scene'),
                      ]),
                    ),
                    if (index < scenes.length - 1)
                      const PopupMenuItem(
                        value: 'merge',
                        child: Row(children: [
                          Icon(Icons.merge,
                              size: 18, color: AppColors.sceneGray),
                          SizedBox(width: 8),
                          Text('Merge with Next'),
                        ]),
                      ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(children: [
                        Icon(Icons.delete_outline,
                            size: 18, color: AppColors.errorRed),
                        SizedBox(width: 8),
                        Text('Delete Scene',
                            style: TextStyle(color: AppColors.errorRed)),
                      ]),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // Character row
  // ═══════════════════════════════════════════════════════════════════

  /// A character row in the drawer with quick-select.
  Widget _drawerCharRow(ThemeData theme, Character ch) {
    final avatarUrl = ch.referenceImages.isNotEmpty
        ? ch.referenceImages.first.imageUrl
        : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () {
            onCloseDrawer();
            onQuickSelectCharacter(ch.characterId);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor:
                      AppColors.dramaticCrimson.withValues(alpha: 0.12),
                  backgroundImage:
                      avatarUrl != null ? NetworkImage(avatarUrl) : null,
                  child: avatarUrl == null
                      ? Text(
                          ch.name.isNotEmpty ? ch.name[0].toUpperCase() : '?',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: AppColors.dramaticCrimson,
                            fontWeight: FontWeight.bold,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    ch.name,
                    style: theme.textTheme.labelMedium
                        ?.copyWith(fontWeight: FontWeight.w500),
                  ),
                ),
                Text(
                  'Tap to cast',
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: AppColors.sceneGray, fontSize: 10),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // Mood color
  // ═══════════════════════════════════════════════════════════════════

  /// Return a color for a given mood string.
  static Color _moodColor(String? mood) {
    if (mood == null || mood.isEmpty) return AppColors.sceneGray;
    final m = mood.toLowerCase();
    if (m.contains('tense') || m.contains('angry') || m.contains('dark')) {
      return const Color(0xFFC62828);
    }
    if (m.contains('joyful') || m.contains('happy') || m.contains('upbeat')) {
      return const Color(0xFFF5A623);
    }
    if (m.contains('sad') ||
        m.contains('melancholic') ||
        m.contains('somber')) {
      return const Color(0xFF1565C0);
    }
    if (m.contains('romantic') || m.contains('loving')) {
      return const Color(0xFFC2185B);
    }
    if (m.contains('peaceful') || m.contains('calm') || m.contains('serene')) {
      return const Color(0xFF2E7D32);
    }
    if (m.contains('mysterious') || m.contains('suspense')) {
      return const Color(0xFF7B1FA2);
    }
    return AppColors.stageGold;
  }
}
