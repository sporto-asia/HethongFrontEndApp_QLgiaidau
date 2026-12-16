import 'dart:async';

import 'package:app_quanly_giaidau/core/participants/match_side_players.dart';
import 'package:app_quanly_giaidau/core/participants/participant_display.dart';
import 'package:app_quanly_giaidau/domain/services/rally_serve_rules.dart';
import 'package:app_quanly_giaidau/domain/services/sport_rule_service.dart';
import 'package:app_quanly_giaidau/domain/services/tennis_serve_state.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_notifier.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_racket.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_state.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_tennis.dart';
import 'package:app_quanly_giaidau/features/match/utils/court_drag.dart';
import 'package:app_quanly_giaidau/features/match/utils/racket_court_drag.dart';
import 'package:app_quanly_giaidau/features/match/widgets/court_end_dialogs.dart';
import 'package:app_quanly_giaidau/features/match/widgets/court_end_flow.dart';
import 'package:app_quanly_giaidau/features/match/widgets/pickleball_court_dialogs.dart';
import 'package:app_quanly_giaidau/features/match/widgets/pickleball_court_scoreboard.dart';
import 'package:app_quanly_giaidau/features/match/widgets/racket_court_view.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:app_quanly_giaidau/providers/match_control_notifier.dart';
import 'package:app_quanly_giaidau/providers/query_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Badminton and tennis scoring on a court: wires the score panel state to
/// [RacketCourtView]. Strict matches only; Lite cards keep the plain panels.
class RacketCourtPanel extends ConsumerStatefulWidget {
  const RacketCourtPanel({
    super.key,
    required this.params,
    this.isReadOnly = false,
    this.onForceWin,
    this.topTrailing,
  });

  final MatchControlParams params;
  final bool isReadOnly;

  /// The screen's tabs and close button, drawn at the end of the top row.
  final Widget? topTrailing;

  /// "Xử thắng" of the ⋯ menu; null hides it.
  final VoidCallback? onForceWin;

  @override
  ConsumerState<RacketCourtPanel> createState() => _RacketCourtPanelState();
}

class _RacketCourtPanelState extends ConsumerState<RacketCourtPanel> {
  /// The referee chose "Choose server" in the menu: the next tap on a player
  /// corrects who serves.
  bool _correcting = false;

  /// True while the pick-winner dialog is open; a second tap must not stack
  /// another dialog on top.
  bool _pickWinnerOpen = false;

  ScorePanelNotifier get _notifier =>
      ref.read(scorePanelNotifierProvider(widget.params).notifier);

  /// A tennis point won at 40-40 first asks how it counts: golden point
  /// (the game ends) or advantage. Cancel scores nothing.
  Future<void> _score(
    bool tennis,
    int team,
    bool increment,
    String teamName,
  ) async {
    final first = team == 1;
    if (!tennis) {
      increment
          ? _notifier.rallyAddPoint(first)
          : _notifier.rallyRemovePoint(first);
      return;
    }
    if (!increment) return _notifier.tennisRemovePoint(first);
    bool? advantage;
    if (ref
        .read(scorePanelNotifierProvider(widget.params))
        .tennisDeucePending) {
      advantage = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => DeuceChoiceDialog(team: team, teamName: teamName),
      );
      if (advantage == null || !mounted) return;
    }
    final before = ref.read(scorePanelNotifierProvider(widget.params));
    _notifier.tennisAwardPoint(first, advantagePlay: advantage);
    await _askAfterTiebreak(before, teamName);
  }

  /// A tie-break just won (Lite closes sets by hand): ask at once whether the
  /// set ends and the next one starts, or play goes on in this set.
  Future<void> _askAfterTiebreak(ScorePanelState before, String team) async {
    final after = ref.read(scorePanelNotifierProvider(widget.params));
    if (!before.tennisInTiebreak || after.tennisInTiebreak) return;
    if (after.isMatchComplete || _notifier.finishSetConfirmMessage() == null) {
      return;
    }
    final nextSet = await showDialog<bool>(
      context: context,
      builder: (_) => TiebreakDoneDialog(
        teamName: team,
        setNumber: _notifier.currentSetNumber,
      ),
    );
    if (nextSet == true && mounted) await _notifier.finishSet();
  }

  /// "Change serve": the ball goes to the next server where they stand now.
  /// Nobody changes cell; the rules alone would put every server on the right.
  void _rotateServe() {
    final before = ref.read(scorePanelNotifierProvider(widget.params));
    final places = _placesNow(before);
    if (!_notifier.racketRotateServer() || !before.tennisDoubles) return;
    _keepPlaces(places, ref.read(scorePanelNotifierProvider(widget.params)));
  }

  /// A pick never moves anyone, the ball just goes to the tapped player's
  /// cell. Every later point of the same game moves the server to the other
  /// cell from there, so the serve still alternates point by point.
  ({Map<(int, int), bool> places, String gameKey, int points})? _stayPut;

  String _gameKey(ScorePanelState s) {
    final i = s.racketTennisInput;
    return '${i.setIndex}/${i.gamesBefore}/${i.games1}/${i.games2}';
  }

  /// The server cell side to draw, null outside the game of the last pick
  /// and on a No-Ad deciding point (the receiving team chose the court).
  bool? _serverRightOverride(ScorePanelState s) {
    final stay = _stayPut;
    final input = s.racketTennisInput;
    if (stay == null || stay.gameKey != _gameKey(s)) return null;
    if (input.isDecidingPoint) return null;
    final team = s.racketServerTeam;
    final index = s.racketServerPlayerIndex(doubles: true);
    if (team == null || index == null) return null;
    final stood = stay.places[(team, index)];
    if (stood == null) return null;
    final moved = (input.pointsPlayed - stay.points).isOdd;
    return stood != moved;
  }

  /// Where each player is drawn now: (team, player index) -> right cell.
  Map<(int, int), bool> _placesNow(ScorePanelState s) => {
    for (final c in s.racketCells(
      doubles: true,
      serverRight: _serverRightOverride(s),
    ))
      if (c.playerIndex case final i?) (c.team, i): c.rightCourt,
  };

  void _keepPlaces(Map<(int, int), bool> places, ScorePanelState s) => setState(
    () => _stayPut = (
      places: places,
      gameKey: _gameKey(s),
      points: s.racketTennisInput.pointsPlayed,
    ),
  );

  /// Runs a server pick and keeps the picked player in the cell where they
  /// stood. The rules would put the server in the cell of the point parity.
  bool _pickInPlace(int team, int index, bool Function() pick) {
    // Read the cells as drawn now, so a second pick keeps the cell shown.
    final places = _placesNow(
      ref.read(scorePanelNotifierProvider(widget.params)),
    );
    if (!pick()) return false;
    _keepPlaces(places, ref.read(scorePanelNotifierProvider(widget.params)));
    return true;
  }

  void _pickServer(int team, int playerIndex) {
    // Stay in the correcting mode when the pick was refused, so the referee
    // can tap another player.
    final doubles = ref
        .read(scorePanelNotifierProvider(widget.params))
        .tennisDoubles;
    final changed = doubles
        ? _pickInPlace(
            team,
            playerIndex,
            () => _notifier.racketCorrectServer(team, playerIndex),
          )
        : _notifier.racketCorrectServer(team, playerIndex);
    if (changed && _correcting) setState(() => _correcting = false);
  }

  /// Tennis doubles tap: picks the server at once while the team has not
  /// chosen, otherwise opens the menu of what the rules still allow.
  Future<void> _tapTennis(int team, int index, String title) async {
    if (_correcting) {
      _pickServer(team, index);
      return;
    }
    final state = ref.read(scorePanelNotifierProvider(widget.params));
    if (state.racketTennisQuickPick(team)) {
      _applyTennis(
        TennisCellAction(
          TennisCellActionKind.pickServer,
          team: team,
          playerIndex: index,
        ),
      );
      return;
    }
    final actions = state.racketTennisActions(team, index);
    // A player of the team that is not serving can be made the server too.
    final canTakeServe =
        state.racketServerTeam != team &&
        !actions.any((a) => a.kind == TennisCellActionKind.pickServer);
    final picked = await showDialog<TennisCellAction>(
      context: context,
      builder: (_) => _TennisMenu(
        title: title,
        actions: [
          if (canTakeServe)
            TennisCellAction(
              TennisCellActionKind.takeServe,
              team: team,
              playerIndex: index,
            ),
          ...actions,
        ],
      ),
    );
    if (picked != null && mounted) _applyTennis(picked);
  }

  /// Applies a tennis menu action; actions that set the server keep everyone
  /// where they stand.
  bool _applyTennis(TennisCellAction action) {
    final setsServer = switch (action.kind) {
      TennisCellActionKind.pickServer ||
      TennisCellActionKind.correctServer ||
      TennisCellActionKind.takeServe => true,
      _ => false,
    };
    return setsServer
        ? _pickInPlace(
            action.team,
            action.playerIndex,
            () => _notifier.racketApplyTennisAction(action),
          )
        : _notifier.racketApplyTennisAction(action);
  }

  /// "Choose server" of the ⋯ menu: the next tap on a player corrects who serves.
  void _chooseServer() => setState(() => _correcting = true);

  Future<void> _confirmFinishSet() async {
    if (ref.read(scorePanelNotifierProvider(widget.params)).isSubmitting) {
      return;
    }
    if (_notifier.rejectTiedRallySet()) return;
    final message = _notifier.finishSetConfirmMessage();
    if (message == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => FinishSetDialog(params: widget.params, message: message),
    );
    if (confirmed != true || !mounted) return;
    await _notifier.finishSet();
  }

  /// Picks the winner and saves; closes the screen on success, keeps it open
  /// on an error so the warning stays visible.
  Future<void> _pickWinner() async {
    if (ref.read(scorePanelNotifierProvider(widget.params)).isSubmitting ||
        _pickWinnerOpen) {
      return;
    }
    _pickWinnerOpen = true;
    final int? winner;
    try {
      winner = await showDialog<int>(
        context: context,
        builder: (_) => PickWinnerDialog(params: widget.params),
      );
    } finally {
      _pickWinnerOpen = false;
    }
    if (winner == null || !mounted) return;
    await _notifier.completeMatch(winner);
    if (!mounted) return;
    final latest = ref.read(scorePanelNotifierProvider(widget.params));
    if (!latest.isSubmitting && latest.errorMessage == null) {
      Navigator.of(context).pop();
    }
  }

  /// Turning override on asks for the reason first; cancelling puts it back off.
  Future<void> _toggleOverride() async {
    final state = ref.read(scorePanelNotifierProvider(widget.params));
    if (state.overrideEnabled) {
      _notifier.setOverride(false, state.overrideReason);
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => OverrideReasonDialog(params: widget.params),
    );
    if (confirmed != true) _notifier.setOverride(false, '');
  }

  /// Sets drawn small in the middle: the finished ones, then (tennis) the
  /// games of the set being played.
  List<CourtSetScore> _sets(ScorePanelState state, bool tennis) => [
    for (final set in state.finishedSets)
      if (set.isFinished || tennis)
        CourtSetScore(set.score1, set.score2, current: !set.isFinished),
  ];

  /// One short line under the scores: a set point, a break, the server
  /// pick mode. Hints on what to tap are gone: the court shows who serves.
  String? _note(
    AppLocalizations l10n,
    ScorePanelState state,
    bool tennis,
    RallySetState rally,
    List<String> names,
  ) {
    if (_correcting) return l10n.racketPickServerHint;
    final chips = _chips(l10n, state, tennis, names);
    if (chips.isNotEmpty) return chips.first;
    if (tennis) {
      return state.tennisMatchTiebreakDue ? l10n.cbdTennisMatchTiebreak : null;
    }
    return switch (rallyServeBanner(
      kind: SportRuleKind.badminton,
      p1: rally.currentP1,
      p2: rally.currentP2,
      gameIndex: state.finishedSets.length,
      bestOf: state.config.bestOf,
      lastWinner: rally.lastWinner,
    )) {
      RallyBreak.none => null,
      RallyBreak.interval60 => l10n.cbdRallyBreak60,
      RallyBreak.interval60ChangeEnds => l10n.cbdRallyBreak60ChangeEnds,
      RallyBreak.betweenGames => l10n.cbdRallyBreakBetweenGames,
      RallyBreak.changeEnds => l10n.cbdRallyChangeEnds,
    };
  }

  List<String> _chips(
    AppLocalizations l10n,
    ScorePanelState state,
    bool tennis,
    List<String> names,
  ) {
    final config = state.config;
    if (!tennis) {
      final r = state.rally ?? const RallySetState();
      if (rallyGoldenPoint(
        p1: r.currentP1,
        p2: r.currentP2,
        cap: config.maxPoints,
      )) {
        return [l10n.racketGoldenPoint(config.maxPoints)];
      }
      final team = rallySetPointTeam(
        p1: r.currentP1,
        p2: r.currentP2,
        target: config.pointsPerSet,
        winByTwo: config.mustWinByTwo,
        cap: config.maxPoints,
      );
      return [if (team != 0) l10n.racketGamePoint(names[team - 1])];
    }
    final t = state.tennis ?? const TennisGameState();
    if (state.tennisInTiebreak) return const [];
    final a = t.team1GamePoints;
    final b = t.team2GamePoints;
    if (a < 3 || b < 3) return const [];
    if (state.tennisNoAd) {
      return a == b ? [l10n.racketDecidingPoint] : const [];
    }
    if (a == b) return [l10n.tennisDeuce];
    return [l10n.racketAdvantage(names[a > b ? 0 : 1])];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(scorePanelNotifierProvider(widget.params));
    final match = ref.watch(singleMatchProvider(widget.params)).value;
    final tennis = state.config.kind == SportRuleKind.tennis;
    final side1 = match == null
        ? const <ParticipantPlayer>[]
        : matchSidePlayers(match, 1);
    final side2 = match == null
        ? const <ParticipantPlayer>[]
        : matchSidePlayers(match, 2);
    final players1 = [for (final p in side1) p.fullName];
    final players2 = [for (final p in side2) p.fullName];
    final name1 =
        (match == null ? null : matchSideTeamName(match, 1)) ??
        l10n.pickleballTeam1;
    final name2 =
        (match == null ? null : matchSideTeamName(match, 2)) ??
        l10n.pickleballTeam2;
    final doubles = players1.length >= 2 || players2.length >= 2;
    final rally = state.rally ?? const RallySetState();
    final t = state.tennis ?? const TennisGameState();
    final inTiebreak = state.tennisInTiebreak;
    final score1 = tennis
        ? formatTennisPoint(t.team1GamePoints, t.team2GamePoints, inTiebreak)
        : '${rally.currentP1}';
    final score2 = tennis
        ? formatTennisPoint(t.team2GamePoints, t.team1GamePoints, inTiebreak)
        : '${rally.currentP2}';
    final server = state.racketServerTeam;
    final finished = state.isMatchComplete;
    final readOnly = widget.isReadOnly || finished;
    // A scheduled match cannot take set / match actions yet, as in pickleball.
    final canChangeScore = !widget.isReadOnly && !(match?.isScheduled ?? false);
    final picking =
        !readOnly && (_correcting || state.racketCanPickFirstServer);
    final tennisDoubles = !readOnly && doubles && state.tennisDoubles;
    String teamLabel(int team) {
      final players = team == 1 ? players1 : players2;
      final named = [
        for (final p in players)
          if (p.trim().isNotEmpty) p,
      ];
      return named.isEmpty ? (team == 1 ? name1 : name2) : named.join('/');
    }

    void swap(CourtDropAction action) {
      if (tennisDoubles && action is SwapPlaces && action.team == server) {
        _swapServingPair(action.team);
        return;
      }
      _notifier.racketApplyDrop(action);
    }

    String title(int team, int i) {
      final players = team == 1 ? players1 : players2;
      return i < players.length && players[i].trim().isNotEmpty
          ? players[i]
          : (team == 1 ? name1 : name2);
    }

    final courtView = LayoutBuilder(
      builder: (context, box) => RacketCourtView(
        cells: state.racketCells(
          doubles: doubles,
          serverRight: _serverRightOverride(state),
        ),
        team1Players: players1,
        team2Players: players2,
        team1Avatars: [for (final p in side1) p.avatarUrl],
        team2Avatars: [for (final p in side2) p.avatarUrl],
        team1Name: name1,
        team2Name: name2,
        endsFlipped: state.racketEndsFlipped,
        axis: box.maxWidth >= box.maxHeight ? Axis.horizontal : Axis.vertical,
        scoreText1: score1,
        scoreText2: score2,
        servingTeam: server,
        sets: _sets(state, tennis),
        note: _note(l10n, state, tennis, rally, [name1, name2]),
        topTrailing: widget.topTrailing,
        onRotateServe: tennis && !readOnly ? _rotateServe : null,
        canUndo: state.canRacketUndo,
        canRedo: state.canRacketRedo,
        tiebreakOn: tennis && state.tennisInTiebreak,
        canToggleTiebreak: state.tennisCanToggleTiebreak,
        onToggleTiebreak: tennis ? _notifier.tennisToggleTiebreak : null,
        onScore: readOnly
            ? null
            : (team, inc) =>
                  unawaited(_score(tennis, team, inc, teamLabel(team))),
        onEndMatch: canChangeScore && !finished
            ? () => unawaited(
                endMatchFromCourt(context, ref, widget.params, [
                  teamLabel(1),
                  teamLabel(2),
                ]),
              )
            : null,
        onUndo: _notifier.racketUndoStep,
        onRedo: _notifier.racketRedoStep,
        onSwitchEnds: _notifier.racketSwitchEnds,
        onMenu: _chooseServer,
        // Set / match controls live on the court, like pickleball.
        onFinishSet: canChangeScore && !finished ? _confirmFinishSet : null,
        finishSetEnabled:
            !state.isSubmitting && _notifier.finishSetConfirmMessage() != null,
        onPickWinner: canChangeScore ? _pickWinner : null,
        pickWinnerEnabled: !state.isSubmitting,
        onForceWin: canChangeScore ? widget.onForceWin : null,
        onToggleOverride: canChangeScore && !state.isOpenScoring
            ? _toggleOverride
            : null,
        overrideEnabled: state.overrideEnabled,
        sportIcon: tennis ? 'tennis' : 'badminton',
        onSetDeuce: tennis && !readOnly
            ? (advantage) => _notifier.tennisSetDeuceRule(advantage: advantage)
            : null,
        deuceAdvantage: !state.tennisNoAd,
        onSetTiebreakTarget: tennis && !readOnly
            ? _notifier.tennisSetTiebreakTarget
            : null,
        tiebreakTarget: state.tennisPlan.tiebreakTarget,
        onPickServer: tennisDoubles
            ? (team, i) => unawaited(_tapTennis(team, i, title(team, i)))
            : picking
            ? _pickServer
            : null,
        resolve: (source, target) => racketResolveDrop(
          source: source,
          target: target,
          servingTeam: server,
          isDoubles: doubles,
          isTennis: tennis,
          finished: finished,
        ),
        onDrop: swap,
      ),
    );
    return courtView;
  }

  /// Tennis doubles: the swap button of the serving pair swaps where the two
  /// players stand for this point; the server stays the same player.
  void _swapServingPair(int team) {
    final state = ref.read(scorePanelNotifierProvider(widget.params));
    final places = _placesNow(state);
    final a = places[(team, 0)];
    final b = places[(team, 1)];
    if (a == null || b == null) return;
    _keepPlaces({...places, (team, 0): b, (team, 1): a}, state);
  }
}

/// Tennis doubles menu for one player: the actions the rules allow now, with
/// a short note when the team is locked and only corrections remain.
class _TennisMenu extends StatelessWidget {
  const _TennisMenu({required this.title, required this.actions});

  final String title;
  final List<TennisCellAction> actions;

  String _label(
    AppLocalizations l10n,
    TennisCellActionKind kind,
  ) => switch (kind) {
    TennisCellActionKind.pickServer => l10n.racketTennisActionServe,
    TennisCellActionKind.correctServer => l10n.racketTennisActionCorrectServer,
    TennisCellActionKind.takeServe => l10n.racketTennisActionServe,
    TennisCellActionKind.pickReceiveRight =>
      l10n.racketTennisActionSwapReceiver,
    TennisCellActionKind.fixReceiver => l10n.racketTennisActionFixReceiver,
    TennisCellActionKind.decidingReceiver => l10n.racketTennisActionDeciding,
    TennisCellActionKind.switchEnds => l10n.pickleballCourtActionSwitchEnds,
  };

  String? _note(AppLocalizations l10n, TennisCellActionKind kind) =>
      switch (kind) {
        TennisCellActionKind.correctServer => l10n.racketTennisNoteServeLocked,
        TennisCellActionKind.fixReceiver => l10n.racketTennisNoteReceiveLocked,
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final notes = [for (final a in actions) ?_note(l10n, a.kind)];
    return AlertDialog(
      scrollable: true,
      title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          for (final action in actions)
            FilledButton(
              onPressed: () => Navigator.pop(context, action),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              child: Text(
                _label(l10n, action.kind),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          for (final note in notes)
            Text(note, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.close),
        ),
      ],
    );
  }
}
