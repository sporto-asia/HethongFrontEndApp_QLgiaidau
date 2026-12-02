import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Corner of the live video where the scoreboard overlay sits.
enum ScoreboardOverlayPosition {
  topLeft,
  topRight,
  bottomLeft,
  bottomRight;

  Alignment get alignment => switch (this) {
    ScoreboardOverlayPosition.topLeft => Alignment.topLeft,
    ScoreboardOverlayPosition.topRight => Alignment.topRight,
    ScoreboardOverlayPosition.bottomLeft => Alignment.bottomLeft,
    ScoreboardOverlayPosition.bottomRight => Alignment.bottomRight,
  };

  bool get isTop =>
      this == ScoreboardOverlayPosition.topLeft ||
      this == ScoreboardOverlayPosition.topRight;

  bool get isLeft =>
      this == ScoreboardOverlayPosition.topLeft ||
      this == ScoreboardOverlayPosition.bottomLeft;

  static ScoreboardOverlayPosition fromStorage(String? raw) => switch (raw) {
    'topRight' => ScoreboardOverlayPosition.topRight,
    'bottomLeft' => ScoreboardOverlayPosition.bottomLeft,
    'bottomRight' => ScoreboardOverlayPosition.bottomRight,
    _ => ScoreboardOverlayPosition.topLeft,
  };
}

/// User preference for the scoreboard overlay rendered over live video.
class ScoreboardOverlayPrefs {
  const ScoreboardOverlayPrefs({
    this.scale = defaultScale,
    this.position = ScoreboardOverlayPosition.topLeft,
  });

  static const double minScale = 0.6;
  static const double maxScale = 1.0;
  static const double defaultScale = 1.0;

  final double scale;
  final ScoreboardOverlayPosition position;

  Alignment get alignment => position.alignment;

  ScoreboardOverlayPrefs copyWith({
    double? scale,
    ScoreboardOverlayPosition? position,
  }) => ScoreboardOverlayPrefs(
    scale: (scale ?? this.scale).clamp(minScale, maxScale).toDouble(),
    position: position ?? this.position,
  );
}

/// Persists [ScoreboardOverlayPrefs] in [SharedPreferences].
class ScoreboardOverlayPrefsNotifier extends Notifier<ScoreboardOverlayPrefs> {
  static const _scaleKey = 'scoreboard_overlay_scale';
  static const _positionKey = 'scoreboard_overlay_position';

  @override
  ScoreboardOverlayPrefs build() {
    unawaited(_load());
    return const ScoreboardOverlayPrefs();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedScale = prefs.getDouble(_scaleKey);
      final savedPosition = prefs.getString(_positionKey);
      state = ScoreboardOverlayPrefs(
        scale: (savedScale ?? ScoreboardOverlayPrefs.defaultScale)
            .clamp(
              ScoreboardOverlayPrefs.minScale,
              ScoreboardOverlayPrefs.maxScale,
            )
            .toDouble(),
        position: ScoreboardOverlayPosition.fromStorage(savedPosition),
      );
    } catch (_) {}
  }

  Future<void> setScale(double scale) async {
    final next = state.copyWith(scale: scale);
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_scaleKey, next.scale);
    } catch (_) {}
  }

  Future<void> setPosition(ScoreboardOverlayPosition position) async {
    final next = state.copyWith(position: position);
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_positionKey, next.position.name);
    } catch (_) {}
  }

  Future<void> reset() async {
    state = const ScoreboardOverlayPrefs();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_scaleKey);
      await prefs.remove(_positionKey);
    } catch (_) {}
  }
}

final scoreboardOverlayPrefsProvider =
    NotifierProvider<ScoreboardOverlayPrefsNotifier, ScoreboardOverlayPrefs>(
      ScoreboardOverlayPrefsNotifier.new,
    );
