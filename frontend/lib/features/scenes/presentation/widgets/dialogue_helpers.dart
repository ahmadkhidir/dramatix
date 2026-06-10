/// Dialogue line helpers for the Scene Studio.
///
/// Provides a mutable [LineState] class for editing dialogue lines,
/// and utility functions for duration estimation, hashing, and
/// speaker detection — shared between the [SceneStudioScreen] and
/// its extracted widgets.
library;

import 'dart:math' show max;

import 'package:flutter/foundation.dart' show UniqueKey;

import 'package:dramatix/core/domain/entities/scene.dart' as scene_model;

// ---------------------------------------------------------------------------
// Constants
// ---------------------------------------------------------------------------

/// Average seconds to speak one word (used for duration estimation).
const double secondsPerWord = 0.35;

/// Minimum number of seconds allocated per line, regardless of word count.
const double minSecondsPerLine = 1.0;

// ---------------------------------------------------------------------------
// LineState — mutable dialogue line for in-progress editing
// ---------------------------------------------------------------------------

/// Mutable representation of a single dialogue line during editing.
///
/// Unlike the immutable [scene_model.DialogueLine], [LineState] fields
/// can be updated in-place so the UI reacts instantly without rebuilding
/// the entire list.
class LineState {
  LineState({
    required this.speakerId,
    required this.lineText,
    this.emotion = scene_model.DialogueEmotion.neutral,
    this.pauseBeforeMs = 0,
    this.pauseAfterMs = 0,
    this.intensity = scene_model.DialogueIntensity.medium,
  });

  String speakerId;
  String lineText;
  scene_model.DialogueEmotion emotion;
  int pauseBeforeMs;
  int pauseAfterMs;
  scene_model.DialogueIntensity intensity;

  /// Unique key used by [ReorderableListView] to track items across
  /// reorders. Recreated on every instantiation so the widget tree
  /// can distinguish items reliably.
  final UniqueKey key = UniqueKey();

  Map<String, dynamic> toJson() => {
        'speaker_id': speakerId,
        'line_text': lineText,
        'emotion': emotion.name,
        'pause_before_ms': pauseBeforeMs,
        'pause_after_ms': pauseAfterMs,
        'intensity': intensity.name,
      };

  /// Build a [LineState] from a persisted [scene_model.DialogueLine].
  factory LineState.fromDialogueLine(scene_model.DialogueLine dl) => LineState(
        speakerId: dl.speakerId,
        lineText: dl.lineText,
        emotion: dl.emotion,
        pauseBeforeMs: dl.pauseBeforeMs,
        pauseAfterMs: dl.pauseAfterMs,
        intensity: dl.intensity,
      );
}

// ---------------------------------------------------------------------------
// Duration estimation
// ---------------------------------------------------------------------------

/// Estimate the total duration in seconds for [lines].
int estimateDuration(List<LineState> lines) {
  if (lines.isEmpty) return 0;
  double words = 0;
  double pause = 0;
  for (final l in lines) {
    words += l.lineText.trim().isNotEmpty
        ? l.lineText.trim().split(RegExp(r'\s+')).length
        : 0;
    pause += (l.pauseBeforeMs + l.pauseAfterMs) / 1000.0;
  }
  final sec = words * secondsPerWord + pause;
  final floor = lines.length * minSecondsPerLine;
  return max(sec, floor).ceil().clamp(1, 999999);
}

/// Format a duration in seconds as a human-readable string.
String formatDuration(int s) {
  if (s <= 0) return '--';
  final m = s ~/ 60;
  final sec = s % 60;
  return m > 0 ? '${m}m ${sec}s' : '${sec}s';
}

// ---------------------------------------------------------------------------
// Hashing
// ---------------------------------------------------------------------------

/// Generate a simple hash string from a list of lines for change detection.
///
/// Used to compare current line state against the last-saved state to
/// determine whether unsaved changes exist (without full deep equality).
String hashLines(List<LineState> lines) {
  final b = StringBuffer();
  for (final l in lines) {
    b.write(
      '${l.speakerId}|${l.lineText}|${l.emotion.name}|'
      '${l.pauseBeforeMs}|${l.pauseAfterMs}',
    );
  }
  return b.toString();
}

// ---------------------------------------------------------------------------
// Speaker detection
// ---------------------------------------------------------------------------

/// Detect the character with the most lines, or null if none.
///
/// Used to set the primary speaker when saving dialogue.
String? detectPrimarySpeaker(List<LineState> lines) {
  if (lines.isEmpty) return null;
  final counts = <String, int>{};
  for (final l in lines) {
    if (l.speakerId.isNotEmpty) {
      counts[l.speakerId] = (counts[l.speakerId] ?? 0) + 1;
    }
  }
  if (counts.isEmpty) return null;
  return counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
}
