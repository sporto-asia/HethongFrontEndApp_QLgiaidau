import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../live_overlay_controls.dart';
import 'scoreboard_set_columns.dart';

// Broadcast Tennis scoreboard palette (matching reference broadcast bug).
const _panel = Color(0xFF0C1219);
const _priorSetBg = Color(0xFF0F172A);
const _activeSetBlue = Color(0xFF1E88E5);
const _finishedSetBlue = Color(0xFF1565C0);
const _tennisGreen = Color(0xFF5D6C3A);
const _serveCyan = Color(0xFF22D3EE);

const _rowHeight = 26.0;
const _priorSetWidth = 26.0;
const _activeSetWidth = 32.0;
const _pointWidth = 32.0;
const _minFontSize = 8.0;

double _font(double size, double scale) => math.max(_minFontSize, size * scale);

/// Formats a tennis game point for the broadcast overlay (`'A'` / `'Ad'` -> `'AD'`).
String formatTennisOverlayPoint(Object? value) {
  final text = value?.toString() ?? '0';
  return (text == 'A' || text == 'Ad') ? 'AD' : text;
}

/// Broadcast-style Tennis scoreboard overlay (matching Web `TennisScoreboardOverlay`):
/// - Dark frosted glass container (`slate-950/60`, `white/15` border)
/// - 2 rows separated by a segmented 1px divider
/// - Cyan glowing serve dot (hidden when finished) + uppercase team short label
/// - Completed prior sets (`slate-900/70`, winner bold white, loser 55% white)
/// - Current/final set games column (`blue-600`, or `blue-700/90` when finished)
/// - Current game points column (`#586D41`, hidden when [isFinished] or points are null)
class TennisLiveScoreboardOverlay extends StatelessWidget {
  const TennisLiveScoreboardOverlay({
    super.key,
    required this.team1,
    required this.team2,
    required this.sets,
    this.point1,
    this.point2,
    this.servingTeam,
    this.isFinished = false,
    this.disableScale = false,
    this.semanticsLabel,
  });

  final Widget team1;
  final Widget team2;

  /// From `tennisScoreboardSetColumns`.
  final List<SetColumn> sets;

  /// Point of the game per side; null hides the point cell.
  final String? point1;
  final String? point2;

  /// Team currently serving (1 or 2), or null if unknown / finished.
  final int? servingTeam;

  /// Whether the match is finished (hides serve dot and point column, dims blue).
  final bool isFinished;

  /// Disables responsive scaling (e.g., 1:1 preview inside referee modals).
  final bool disableScale;

  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final board = LayoutBuilder(
      builder: (context, constraints) => _board(
        disableScale ? 1.0 : liveOverlayScale(constraints.maxWidth, share: 0.7),
        constraints.maxWidth,
      ),
    );
    final label = semanticsLabel;
    if (label == null) return board;
    return Semantics(
      container: true,
      liveRegion: true,
      label: label,
      child: ExcludeSemantics(child: board),
    );
  }

  Widget _board(double scale, double availableWidth) {
    final finishedSets = [
      for (final c in sets)
        if (c.state == SetColumnState.finished) c,
    ];
    final currentCol = sets
        .where((c) => c.state == SetColumnState.current)
        .firstOrNull;

    final List<SetColumn> priorSets;
    final ({int team1, int team2}) highlightedSet;
    if (isFinished && finishedSets.isNotEmpty && currentCol == null) {
      priorSets = finishedSets.sublist(0, finishedSets.length - 1);
      final last = finishedSets.last;
      highlightedSet = (team1: last.team1, team2: last.team2);
    } else {
      priorSets = finishedSets;
      highlightedSet = (
        team1: currentCol?.team1 ?? 0,
        team2: currentCol?.team2 ?? 0,
      );
    }

    final showPoint = !isFinished && point1 != null && point2 != null;
    final formattedP1 = showPoint ? formatTennisOverlayPoint(point1) : null;
    final formattedP2 = showPoint ? formatTennisOverlayPoint(point2) : null;

    final desiredMax =
        (210 +
            priorSets.length * _priorSetWidth +
            _activeSetWidth +
            (showPoint ? _pointWidth : 0)) *
        scale;
    final maxWidth = availableWidth.isFinite
        ? math.min(desiredMax, availableWidth * 0.80)
        : desiredMax;
    return ConstrainedBox(
      constraints: BoxConstraints(
        minWidth: 148 * scale,
        maxWidth: math.max(148 * scale, maxWidth),
      ),
      child: DecoratedBox(
        key: const ValueKey('tennis-scoreboard-panel'),
        decoration: BoxDecoration(
          color: _panel.withValues(alpha: 0.88),
          borderRadius: BorderRadius.circular(6 * scale),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.45),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.55),
              blurRadius: 16 * scale,
              offset: Offset(0, 4 * scale),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(5 * scale),
          child: liveGlassBackdrop(
            child: IntrinsicWidth(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _row(
                    name: team1,
                    side: 1,
                    priorSets: priorSets,
                    activeGames: highlightedSet.team1,
                    point: formattedP1,
                    scale: scale,
                  ),
                  _segmentedDivider(
                    priorSets: priorSets,
                    showPoint: showPoint,
                    scale: scale,
                  ),
                  _row(
                    name: team2,
                    side: 2,
                    priorSets: priorSets,
                    activeGames: highlightedSet.team2,
                    point: formattedP2,
                    scale: scale,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _segmentedDivider({
    required List<SetColumn> priorSets,
    required bool showPoint,
    required double scale,
  }) {
    final activeBg = isFinished
        ? _finishedSetBlue.withValues(alpha: 0.92)
        : _activeSetBlue;
    return SizedBox(
      height: 1,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 10 * scale),
              child: ColoredBox(color: Colors.white.withValues(alpha: 0.25)),
            ),
          ),
          for (final _ in priorSets)
            Container(
              width: _priorSetWidth * scale,
              color: _priorSetBg.withValues(alpha: 0.85),
              padding: EdgeInsets.symmetric(horizontal: 4 * scale),
              child: ColoredBox(color: Colors.white.withValues(alpha: 0.12)),
            ),
          Container(
            width: _activeSetWidth * scale,
            color: activeBg,
            child: ColoredBox(color: Colors.black.withValues(alpha: 0.22)),
          ),
          if (showPoint)
            Container(
              width: _pointWidth * scale,
              color: _tennisGreen,
              child: ColoredBox(color: Colors.black.withValues(alpha: 0.22)),
            ),
        ],
      ),
    );
  }

  Widget _row({
    required Widget name,
    required int side,
    required List<SetColumn> priorSets,
    required int activeGames,
    required String? point,
    required double scale,
  }) {
    final hasServeSlot = !isFinished && (servingTeam == 1 || servingTeam == 2);
    final isServing = !isFinished && servingTeam == side;
    final activeBg = isFinished
        ? _finishedSetBlue.withValues(alpha: 0.92)
        : _activeSetBlue;

    return SizedBox(
      height: _rowHeight * scale,
      child: Builder(
        builder: (context) => Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  left: (hasServeSlot ? 8 : 12) * scale,
                  right: 12 * scale,
                ),
                child: Row(
                  children: [
                    if (hasServeSlot) ...[
                      SizedBox(
                        width: 8 * scale,
                        height: 8 * scale,
                        child: isServing
                            ? Center(
                                child: Container(
                                  key: ValueKey('tennis-serve-dot-$side'),
                                  width: 6 * scale,
                                  height: 6 * scale,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: _serveCyan,
                                    boxShadow: [
                                      BoxShadow(
                                        color: _serveCyan,
                                        blurRadius: 8 * scale,
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            : null,
                      ),
                      SizedBox(width: 6 * scale),
                    ],
                    Expanded(
                      child: MediaQuery(
                        data: MediaQuery.of(context).copyWith(
                          textScaler: TextScaler.linear(
                            math.max(scale, _minFontSize / 10),
                          ),
                        ),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: name,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            for (final set in priorSets) _priorSetCell(set, side, scale),
            Container(
              key: ValueKey('tennis-active-games-$side'),
              width: _activeSetWidth * scale,
              color: activeBg,
              alignment: Alignment.center,
              child: Text(
                '$activeGames',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: _font(13, scale),
                  fontWeight: FontWeight.w900,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            if (point != null)
              _PointCell(point: point, side: side, scale: scale),
          ],
        ),
      ),
    );
  }

  Widget _priorSetCell(SetColumn set, int side, double scale) {
    final won = set.winner == side;
    return Container(
      width: _priorSetWidth * scale,
      decoration: BoxDecoration(
        color: _priorSetBg.withValues(alpha: 0.85),
        border: Border(
          left: BorderSide(color: Colors.white.withValues(alpha: 0.10)),
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        '${side == 1 ? set.team1 : set.team2}',
        style: TextStyle(
          color: Colors.white.withValues(alpha: won ? 1.0 : 0.55),
          fontSize: _font(12, scale),
          fontWeight: won ? FontWeight.w900 : FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _PointCell extends StatelessWidget {
  const _PointCell({
    required this.point,
    required this.side,
    required this.scale,
  });

  final String point;
  final int side;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: ValueKey('tennis-point-cell-$side'),
      width: _pointWidth * scale,
      color: _tennisGreen,
      alignment: Alignment.center,
      child: AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 180),
        child: Text(
          point,
          key: ValueKey(point),
          maxLines: 1,
          style: TextStyle(
            color: Colors.white,
            fontSize: _font(point.length > 2 ? 11 : 13, scale),
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
