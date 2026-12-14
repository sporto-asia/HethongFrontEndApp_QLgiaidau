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

  /// Matches the Web/Backend `OverlayPosition` wire format.
  String get wireValue => switch (this) {
    ScoreboardOverlayPosition.topLeft => 'top-left',
    ScoreboardOverlayPosition.topRight => 'top-right',
    ScoreboardOverlayPosition.bottomLeft => 'bottom-left',
    ScoreboardOverlayPosition.bottomRight => 'bottom-right',
  };

  static ScoreboardOverlayPosition? fromWire(String? raw) => switch (raw) {
    'top-left' => ScoreboardOverlayPosition.topLeft,
    'top-right' => ScoreboardOverlayPosition.topRight,
    'bottom-left' => ScoreboardOverlayPosition.bottomLeft,
    'bottom-right' => ScoreboardOverlayPosition.bottomRight,
    _ => null,
  };

  static ScoreboardOverlayPosition fromStorage(
    String? raw, {
    ScoreboardOverlayPosition fallback = ScoreboardOverlayPosition.topLeft,
  }) => switch (raw) {
    'topLeft' => ScoreboardOverlayPosition.topLeft,
    'topRight' => ScoreboardOverlayPosition.topRight,
    'bottomLeft' => ScoreboardOverlayPosition.bottomLeft,
    'bottomRight' => ScoreboardOverlayPosition.bottomRight,
    _ => fallback,
  };
}

/// User preference for the scoreboard and sponsor overlays rendered over live video.
class ScoreboardOverlayPrefs {
  const ScoreboardOverlayPrefs({
    this.scale = defaultScale,
    this.position = ScoreboardOverlayPosition.topLeft,
    this.sponsorEnabled = true,
    this.sponsorPosition = ScoreboardOverlayPosition.topRight,
    this.sponsorScale = defaultScale,
    this.pinnedSponsorId,
  });

  static const double minScale = 0.6;
  static const double maxScale = 1.0;
  static const double minSponsorScale = 0.6;
  static const double maxSponsorScale = 1.5;
  static const double defaultScale = 1.0;

  final double scale;
  final ScoreboardOverlayPosition position;
  final bool sponsorEnabled;
  final ScoreboardOverlayPosition sponsorPosition;
  final double sponsorScale;
  final String? pinnedSponsorId;

  Alignment get alignment => position.alignment;

  ScoreboardOverlayPrefs copyWith({
    double? scale,
    ScoreboardOverlayPosition? position,
    bool? sponsorEnabled,
    ScoreboardOverlayPosition? sponsorPosition,
    double? sponsorScale,
    String? pinnedSponsorId,
    bool clearPinnedSponsor = false,
  }) => ScoreboardOverlayPrefs(
    scale: (scale ?? this.scale).clamp(minScale, maxScale).toDouble(),
    position: position ?? this.position,
    sponsorEnabled: sponsorEnabled ?? this.sponsorEnabled,
    sponsorPosition: sponsorPosition ?? this.sponsorPosition,
    sponsorScale: (sponsorScale ?? this.sponsorScale)
        .clamp(minSponsorScale, maxSponsorScale)
        .toDouble(),
    pinnedSponsorId: clearPinnedSponsor
        ? null
        : (pinnedSponsorId ?? this.pinnedSponsorId),
  );
}

/// Persists [ScoreboardOverlayPrefs] in [SharedPreferences].
class ScoreboardOverlayPrefsNotifier extends Notifier<ScoreboardOverlayPrefs> {
  static const _scaleKey = 'scoreboard_overlay_scale';
  static const _positionKey = 'scoreboard_overlay_position';
  static const _sponsorEnabledKey = 'sponsor_overlay_enabled';
  static const _sponsorPositionKey = 'sponsor_overlay_position';
  static const _sponsorScaleKey = 'sponsor_overlay_scale';
  static const _sponsorPinnedKey = 'sponsor_overlay_pinned_id';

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
      final savedSponsorEnabled = prefs.getBool(_sponsorEnabledKey);
      final savedSponsorPosition = prefs.getString(_sponsorPositionKey);
      final savedSponsorScale = prefs.getDouble(_sponsorScaleKey);
      final savedSponsorPinned = prefs.getString(_sponsorPinnedKey);
      state = ScoreboardOverlayPrefs(
        scale: (savedScale ?? ScoreboardOverlayPrefs.defaultScale)
            .clamp(
              ScoreboardOverlayPrefs.minScale,
              ScoreboardOverlayPrefs.maxScale,
            )
            .toDouble(),
        position: ScoreboardOverlayPosition.fromStorage(savedPosition),
        sponsorEnabled: savedSponsorEnabled ?? true,
        sponsorPosition: ScoreboardOverlayPosition.fromStorage(
          savedSponsorPosition,
          fallback: ScoreboardOverlayPosition.topRight,
        ),
        sponsorScale: (savedSponsorScale ?? ScoreboardOverlayPrefs.defaultScale)
            .clamp(
              ScoreboardOverlayPrefs.minSponsorScale,
              ScoreboardOverlayPrefs.maxSponsorScale,
            )
            .toDouble(),
        pinnedSponsorId:
            savedSponsorPinned != null && savedSponsorPinned.isNotEmpty
            ? savedSponsorPinned
            : null,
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

  Future<void> setSponsorEnabled(bool enabled) async {
    final next = state.copyWith(sponsorEnabled: enabled);
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_sponsorEnabledKey, next.sponsorEnabled);
    } catch (_) {}
  }

  Future<void> setSponsorPosition(ScoreboardOverlayPosition position) async {
    final next = state.copyWith(sponsorPosition: position);
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_sponsorPositionKey, next.sponsorPosition.name);
    } catch (_) {}
  }

  Future<void> setSponsorScale(double scale) async {
    final next = state.copyWith(sponsorScale: scale);
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_sponsorScaleKey, next.sponsorScale);
    } catch (_) {}
  }

  Future<void> setPinnedSponsorId(String? sponsorId) async {
    final next = sponsorId == null || sponsorId.isEmpty
        ? state.copyWith(clearPinnedSponsor: true)
        : state.copyWith(pinnedSponsorId: sponsorId);
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (next.pinnedSponsorId == null) {
        await prefs.remove(_sponsorPinnedKey);
      } else {
        await prefs.setString(_sponsorPinnedKey, next.pinnedSponsorId!);
      }
    } catch (_) {}
  }

  Future<void> reset() async {
    state = const ScoreboardOverlayPrefs();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_scaleKey);
      await prefs.remove(_positionKey);
      await prefs.remove(_sponsorEnabledKey);
      await prefs.remove(_sponsorPositionKey);
      await prefs.remove(_sponsorScaleKey);
      await prefs.remove(_sponsorPinnedKey);
    } catch (_) {}
  }
}

final scoreboardOverlayPrefsProvider =
    NotifierProvider<ScoreboardOverlayPrefsNotifier, ScoreboardOverlayPrefs>(
      ScoreboardOverlayPrefsNotifier.new,
    );
