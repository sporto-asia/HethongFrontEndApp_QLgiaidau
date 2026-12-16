import 'package:app_quanly_giaidau/domain/services/racket_court_layout.dart';
import 'package:app_quanly_giaidau/features/match/utils/court_drag.dart';
import 'package:app_quanly_giaidau/features/match/utils/pickleball_court.dart';
import 'package:app_quanly_giaidau/features/match/widgets/pickleball_court_controls.dart';
import 'package:app_quanly_giaidau/features/match/widgets/pickleball_court_drag_widgets.dart';
import 'package:app_quanly_giaidau/features/match/widgets/pickleball_court_scoreboard.dart';
import 'package:flutter/material.dart';

const _surface = Color(0xFFF7F7F9);
const _motion = Duration(milliseconds: 240);

/// Badminton / tennis court. It is drawn by the pickleball [CourtScoreboard]
/// (same halves, buttons and sizes); this view only maps the racket state
/// onto it: tennis points as text, the server and receiver cells, the chips
/// and the banner above. Drags and taps reuse the pickleball court rules.
class RacketCourtView extends StatelessWidget {
  const RacketCourtView({
    super.key,
    required this.cells,
    required this.team1Players,
    required this.team2Players,
    this.team1Avatars = const [],
    this.team2Avatars = const [],
    required this.team1Name,
    required this.team2Name,
    required this.endsFlipped,
    required this.axis,
    required this.scoreText1,
    required this.scoreText2,
    required this.servingTeam,
    required this.resolve,
    required this.onDrop,
    this.sets = const [],
    this.note,
    this.onRotateServe,
    this.topTrailing,
    this.onEndMatch,
    this.canUndo = false,
    this.canRedo = false,
    this.tiebreakOn = false,
    this.canToggleTiebreak = false,
    this.onToggleTiebreak,
    this.onScore,
    this.onUndo,
    this.onRedo,
    this.onSwitchEnds,
    this.onMenu,
    this.onPickServer,
    this.onFinishSet,
    this.finishSetEnabled = true,
    this.onPickWinner,
    this.pickWinnerEnabled = true,
    this.onForceWin,
    this.onToggleOverride,
    this.overrideEnabled = false,
    this.sportIcon = 'tennis',
    this.onSetDeuce,
    this.deuceAdvantage = false,
    this.onSetTiebreakTarget,
    this.tiebreakTarget = 7,
  });

  /// Tennis: the 40-40 rule of the ⋯ menu; null hides it.
  final ValueChanged<bool>? onSetDeuce;
  final bool deuceAdvantage;

  /// Tennis: the tie-break target (7 / 10) of the ⋯ menu; null hides it.
  final ValueChanged<int>? onSetTiebreakTarget;
  final int tiebreakTarget;

  final List<RacketCourtCell> cells;

  /// Full names; empty when the match has no player list (the team name shows).
  final List<String> team1Players;
  final List<String> team2Players;

  /// Photos in the order of the player lists; missing entries show the icon.
  final List<String?> team1Avatars;
  final List<String?> team2Avatars;
  final String team1Name;
  final String team2Name;

  /// Team 2 on the first half (left, or top when upright).
  final bool endsFlipped;
  final Axis axis;
  final String scoreText1;
  final String scoreText2;

  /// Team whose score box is highlighted; null when nobody is known to serve.
  final int? servingTeam;
  /// Set scores drawn small in the middle of the court.
  final List<CourtSetScore> sets;

  /// One short line under the scores (set point, break, ...).
  final String? note;

  /// "Change serve" in the bottom bar: the serve goes to the next player of
  /// the rotation; null hides it.
  final VoidCallback? onRotateServe;

  /// The screen's tabs and close button, drawn at the end of the top row.
  final Widget? topTrailing;

  /// KẾT THÚC: ends the match at the score shown; null keeps the old choice.
  final VoidCallback? onEndMatch;
  final bool canUndo;

  /// Whether Redo has a step to bring back; [onRedo] null hides Redo.
  final bool canRedo;

  /// Tennis: the game is played as a tie-break. [onToggleTiebreak] null hides
  /// the switch; [canToggleTiebreak] false greys it (the game has points).
  final bool tiebreakOn;
  final bool canToggleTiebreak;
  final VoidCallback? onToggleTiebreak;

  /// Null for a viewer: no score buttons, no drag, no taps.
  final void Function(int team, bool increment)? onScore;
  final VoidCallback? onUndo;
  final VoidCallback? onRedo;
  final VoidCallback? onSwitchEnds;

  /// The "Choose server" entry of the ⋯ menu.
  final VoidCallback? onMenu;

  /// Non-null while a tap on a player is handled by the panel: choosing the
  /// first server, or (tennis doubles) the serve/receive menu.
  final void Function(int team, int playerIndex)? onPickServer;
  final ResolveCourtDrop resolve;
  final void Function(CourtDropAction action) onDrop;

  /// Set / match controls drawn on the net; a null callback hides its icon.
  final VoidCallback? onFinishSet;
  final bool finishSetEnabled;
  final VoidCallback? onPickWinner;
  final bool pickWinnerEnabled;

  /// ⋯ menu items: quick win and the override switch (Strict only).
  final VoidCallback? onForceWin;
  final VoidCallback? onToggleOverride;
  final bool overrideEnabled;

  /// Mark in the corner of the court: 'tennis' or 'badminton'.
  final String sportIcon;

  bool get _interactive => onScore != null;

  RacketCourtCell? _cellWith(CourtCellRole role) {
    for (final cell in cells) {
      if (cell.role == role) return cell;
    }
    return null;
  }

  CourtTeamSlots _slotsOf(int team) {
    int? playerAt({required bool right}) {
      for (final cell in cells) {
        if (cell.team == team && cell.rightCourt == right) {
          return cell.playerIndex;
        }
      }
      return null;
    }

    return CourtTeamSlots(
      rightPlayerIndex: playerAt(right: true),
      leftPlayerIndex: playerAt(right: false),
    );
  }

  CourtCell _courtCell(RacketCourtCell cell) =>
      cell.rightCourt ? CourtCell.right : CourtCell.left;

  CourtLayout _layout() {
    final server = _cellWith(CourtCellRole.server);
    final receiver = _cellWith(CourtCellRole.receiver);
    return CourtLayout(
      team1First: !endsFlipped,
      team1: _slotsOf(1),
      team2: _slotsOf(2),
      servingTeam: servingTeam,
      serverPlayerIndex: server?.playerIndex,
      serverCell: server == null ? null : _courtCell(server),
      callServerNumber: null,
      servingScore: null,
      receivingScore: null,
      receiverCell: receiver == null ? null : _courtCell(receiver),
      receiverPlayerIndex: receiver?.playerIndex,
    );
  }

  /// With no player list the team name stands in for the single player.
  List<String> _namesOf(List<String> players, String teamName) =>
      players.isEmpty ? [teamName] : players;

  @override
  Widget build(BuildContext context) {
    final interactive = _interactive;
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : _motion;
    return ColoredBox(
      color: _surface,
      child: Column(
        children: [
          Expanded(
            child: CourtScoreboard(
              axis: axis,
              layout: _layout(),
              team1Players: _namesOf(team1Players, team1Name),
              team2Players: _namesOf(team2Players, team2Name),
              // The points are text; the number only feeds the plain display.
              scoreOf: (_) => 0,
              scoreTextOf: (team) => team == 1 ? scoreText1 : scoreText2,
              // A minus is a correction the notifier judges, not the board.
              canRemovePoint: (_) => true,
              lockReceiverPlus: false,
              onScoreChange: onScore,
              onLoseServe: interactive ? onRotateServe : null,
              loseServeChangesHand: false,
              callText: null,
              sets: sets,
              note: note,
              topTrailing: topTrailing,
              net: CourtNetActions(
                menu: CourtMenuActions(
                  onUndo: interactive && canUndo ? onUndo : null,
                  onRedo: interactive && canRedo ? onRedo : null,
                  showRedo: interactive && onRedo != null,
                  onPickServer: interactive ? onMenu : null,
                  onForceWin: onForceWin,
                  onToggleOverride: onToggleOverride,
                  overrideEnabled: overrideEnabled,
                  onSetDeuce: interactive ? onSetDeuce : null,
                  deuceAdvantage: deuceAdvantage,
                  onSetTiebreakTarget: interactive ? onSetTiebreakTarget : null,
                  tiebreakTarget: tiebreakTarget,
                  compact: true,
                ),
                onFinishSet: onFinishSet,
                finishSetEnabled: finishSetEnabled,
                onPickWinner: onPickWinner,
                pickWinnerEnabled: pickWinnerEnabled,
                onToggleTiebreak: interactive && canToggleTiebreak
                    ? onToggleTiebreak
                    : null,
                showTiebreak: interactive && onToggleTiebreak != null,
                tiebreakOn: tiebreakOn,
                onEndMatch: onEndMatch,
              ),
              onSwitchEnds: interactive ? onSwitchEnds : null,
              overrideEnabled: overrideEnabled,
              startedAt: null,
              setNumber: null,
              motion: motion,
              dragEnabled: interactive,
              resolve: resolve,
              onDrop: onDrop,
              onPlayerTap: onPickServer,
              sportIcon: sportIcon,
              avatarOf: (team, index) {
                final photos = team == 1 ? team1Avatars : team2Avatars;
                return index < photos.length ? photos[index] : null;
              },
            ),
          ),
        ],
      ),
    );
  }
}
