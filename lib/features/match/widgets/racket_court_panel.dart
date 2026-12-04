import 'dart:async';

import 'package:app_quanly_giaidau/core/participants/match_side_players.dart';
import 'package:app_quanly_giaidau/domain/services/rally_serve_rules.dart';
import 'package:app_quanly_giaidau/domain/services/sport_rule_service.dart';
import 'package:app_quanly_giaidau/domain/services/tennis_serve_state.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_notifier.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_racket.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_state.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_tennis.dart';
import 'package:app_quanly_giaidau/features/match/utils/racket_court_drag.dart';
import 'package:app_quanly_giaidau/features/match/widgets/pickleball_court_dialogs.dart';
import 'package:app_quanly_giaidau/features/match/widgets/racket_court_view.dart';
import 'package:app_quanly_giaidau/features/match/widgets/referee_scoreboard_layout.dart';
import 'package:app_quanly_giaidau/features/match/widgets/tennis_referee_scoreboard_layout.dart';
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
  });

  final MatchControlParams params;
  final bool isReadOnly;

  /// "Xử thắng" of the ⋯ menu; null hides it.
  final VoidCallback? onForceWin;

  @override
  ConsumerState<RacketCourtPanel> createState() => _RacketCourtPanelState();
}

class _RacketCourtPanelState extends ConsumerState<RacketCourtPanel> {
  /// The referee chose "Choose server" in the menu: the next tap on a player
  /// corrects who serves.
  bool _correcting = false;

  /// Mặc định hiển thị bảng điểm 3 cột; trọng tài có thể chuyển sang sơ đồ sân trong menu ⋯.
  bool _showCourtView = false;
  bool _pickWinnerOpen = false;

  ScorePanelNotifier get _notifier =>
      ref.read(scorePanelNotifierProvider(widget.params).notifier);

  void _score(bool tennis, int team, bool increment) {
    final first = team == 1;
    if (tennis) {
      increment
          ? _notifier.tennisAwardPoint(first)
          : _notifier.tennisRemovePoint(first);
      return;
    }
    increment
        ? _notifier.rallyAddPoint(first)
        : _notifier.rallyRemovePoint(first);
  }

  /// Where the server picked last stands, until the next point is played: a
  /// pick never moves anyone, the ball just goes to the tapped player's cell.
  ({bool right, String scoreKey})? _stayPut;

  String _scoreKey(ScorePanelState s) {
    final i = s.racketTennisInput;
    return '${i.setIndex}/${i.gamesBefore}/${i.games1}/${i.games2}/'
        '${i.points1}/${i.points2}';
  }

  /// The server cell side to draw, null once the score moved on.
  bool? _serverRightOverride(ScorePanelState s) {
    final stay = _stayPut;
    return stay != null && stay.scoreKey == _scoreKey(s) ? stay.right : null;
  }

  /// Runs a server pick and keeps the picked player in the cell where they
  /// stood. The rules would put the server in the cell of the point parity.
  bool _pickInPlace(int team, int index, bool Function() pick) {
    final before = ref.read(scorePanelNotifierProvider(widget.params));
    // Read the cells as drawn now, so a second pick keeps the cell shown.
    final right = before
        .racketCells(doubles: true, serverRight: _serverRightOverride(before))
        .where((c) => c.team == team && c.playerIndex == index)
        .map((c) => c.rightCourt)
        .firstOrNull;
    final done = pick();
    if (!done || right == null) return done;
    final after = ref.read(scorePanelNotifierProvider(widget.params));
    setState(() => _stayPut = (right: right, scoreKey: _scoreKey(after)));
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

  /// Reminder under the chips: why nothing is highlighted, or what to tap.
  String? _banner(
    AppLocalizations l10n,
    ScorePanelState state,
    bool tennis,
    bool doubles,
    RallySetState rally,
  ) {
    if (_correcting) return l10n.racketPickServerHint;
    if (state.tennisDoubles) {
      return switch (state.racketTennisHint) {
        TennisHint.pickServer => l10n.racketTennisHintPickServer,
        TennisHint.swapReceiver => l10n.racketTennisHintSwapReceiver,
        TennisHint.decidingReceiver => l10n.racketTennisHintDeciding,
        null =>
          state.tennisMatchTiebreakDue ? l10n.cbdTennisMatchTiebreak : null,
      };
    }
    if (state.racketCanPickFirstServer) return l10n.racketPickFirstHint;
    // After a minus, doubles may know the serving team but not the player.
    if (state.racketServerTeam == null ||
        (doubles && state.racketServerPlayerIndex(doubles: true) == null)) {
      return l10n.racketServeUnknown;
    }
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
    if (state.tennisInTiebreak) {
      return [l10n.racketTiebreakServe(state.tennisPlan.tiebreakTarget)];
    }
    final a = t.team1GamePoints;
    final b = t.team2GamePoints;
    if (a < 3 || b < 3) return const [];
    if (config.noAd) return a == b ? [l10n.racketDecidingPoint] : const [];
    if (a == b) return [l10n.tennisDeuce];
    return [l10n.racketAdvantage(names[a > b ? 0 : 1])];
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<ScorePanelState>(scorePanelNotifierProvider(widget.params), (
      prev,
      next,
    ) {
      if (prev == null || widget.isReadOnly) return;
      final match = ref.read(singleMatchProvider(widget.params)).value;
      if (match?.isScheduled == true) return;
      final prevFinished = prev.finishedSets.where((s) => s.isFinished).length;
      final nextFinished = next.finishedSets.where((s) => s.isFinished).length;
      if (nextFinished > prevFinished &&
          !next.isMatchComplete &&
          !next.isSubmitting &&
          !next.isServerTerminal &&
          !_pickWinnerOpen) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_pickWinner());
        });
      }
    });

    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(scorePanelNotifierProvider(widget.params));
    final match = ref.watch(singleMatchProvider(widget.params)).value;
    final tennis = state.config.kind == SportRuleKind.tennis;
    final players1 = match == null
        ? const <String>[]
        : [for (final p in matchSidePlayers(match, 1)) p.fullName];
    final players2 = match == null
        ? const <String>[]
        : [for (final p in matchSidePlayers(match, 2)) p.fullName];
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
    final call = server == 2 ? '$score2-$score1' : '$score1-$score2';
    final last = state.finishedSets.isEmpty ? null : state.finishedSets.last;
    final live = last == null || last.isFinished ? null : last;
    final setText = tennis
        ? '${l10n.racketGames(live?.score1 ?? 0, live?.score2 ?? 0)}'
              ' · ${state.team1SetWins}-${state.team2SetWins}'
        : l10n.racketGames(state.team1SetWins, state.team2SetWins);
    final finished = state.isMatchComplete;
    final readOnly = widget.isReadOnly || finished;
    // A scheduled match cannot take set / match actions yet, as in pickleball.
    final canChangeScore = !widget.isReadOnly && !(match?.isScheduled ?? false);
    final picking =
        !readOnly && (_correcting || state.racketCanPickFirstServer);
    final tennisDoubles = !readOnly && doubles && state.tennisDoubles;
    String title(int team, int i) {
      final players = team == 1 ? players1 : players2;
      return i < players.length && players[i].trim().isNotEmpty
          ? players[i]
          : (team == 1 ? name1 : name2);
    }

    String pairDisplayName(int team, List<String> players, String fallback) {
      final clean = [
        for (final p in players)
          if (p.trim().isNotEmpty) p.trim(),
      ];
      if (clean.length >= 2) return '${clean[0]}\n${clean[1]}';
      if (clean.length == 1) return clean[0];
      if (match != null) {
        final label = matchSideLabel(match, team).trim();
        if (label.isNotEmpty) return label;
      }
      return fallback;
    }

    if (!_showCourtView) {
      final display1 = pairDisplayName(1, players1, name1);
      final display2 = pairDisplayName(2, players2, name2);
      final serverPlayerIdx = state.racketServerPlayerIndex(doubles: doubles);
      final serverPlayerName = (server != null && serverPlayerIdx != null)
          ? title(server, serverPlayerIdx)
          : null;
      final serveSuffix =
          serverPlayerName != null && doubles ? ' · $serverPlayerName' : '';
      final serveLabel1 = server == 1 ? '● GIAO BÓNG$serveSuffix' : null;
      final serveLabel2 = server == 2 ? '● GIAO BÓNG$serveSuffix' : null;
      final canFinishSet =
          canChangeScore &&
          !state.isSubmitting &&
          _notifier.finishSetConfirmMessage() != null;

      final moreMenu = PopupMenuButton<String>(
        tooltip: l10n.pickleballCourtMenu,
        icon: const Icon(Icons.more_horiz_rounded),
        onSelected: (value) {
          switch (value) {
            case 'court':
              setState(() => _showCourtView = true);
            case 'override':
              _toggleOverride();
            case 'force_win':
              widget.onForceWin?.call();
          }
        },
        itemBuilder: (_) => [
          const PopupMenuItem(value: 'court', child: Text('Sơ đồ sân')),
          if (!readOnly && !state.isOpenScoring)
            PopupMenuItem(
              value: 'override',
              child: Text(
                state.overrideEnabled ? 'Tắt ghi đè điểm' : 'Ghi đè điểm',
              ),
            ),
          if (!readOnly && widget.onForceWin != null)
            const PopupMenuItem(value: 'force_win', child: Text('Xử thắng')),
        ],
      );

      if (tennis) {
        return TennisRefereeScoreboardLayout(
          team1DisplayName: display1,
          team2DisplayName: display2,
          score1Text: score1,
          score2Text: score2,
          currentSet1Text: '${live?.score1 ?? 0}',
          currentSet2Text: '${live?.score2 ?? 0}',
          finishedSets: state.finishedSets.where((s) => s.isFinished).toList(),
          bestOf: state.config.bestOf,
          isTeam1Serving: server == 1,
          isTeam2Serving: server == 2,
          serveLabel1: serveLabel1,
          serveLabel2: serveLabel2,
          isReadOnly: readOnly,
          startedAt: finished ? null : match?.startedAt,
          onIncrement1: !readOnly ? () => _score(true, 1, true) : null,
          onDecrement1: !readOnly ? () => _score(true, 1, false) : null,
          onIncrement2: !readOnly ? () => _score(true, 2, true) : null,
          onDecrement2: !readOnly ? () => _score(true, 2, false) : null,
          increment1Tooltip: l10n.pickleballCourtAddPoint(1),
          increment2Tooltip: l10n.pickleballCourtAddPoint(2),
          onTapServe1: !readOnly && state.racketCanPickFirstServer
              ? () => _pickServer(1, 0)
              : null,
          onTapServe2: !readOnly && state.racketCanPickFirstServer
              ? () => _pickServer(2, 0)
              : null,
          onFinishSet: canFinishSet ? _confirmFinishSet : null,
          onPickWinner:
              canChangeScore && !state.isSubmitting ? _pickWinner : null,
          moreButton: moreMenu,
          refereeTier: state.refereeTier,
          canChangeTier: canChangeScore && state.hasNoPoints,
          onSelectTier: _notifier.setRefereeScoringTier,
        );
      }

      return RefereeScoreboardLayout(
        team1Name: display1,
        team2Name: display2,
        score1Text: score1,
        score2Text: score2,
        finishedSets: state.finishedSets,
        bestOf: state.config.bestOf,
        isTeam1Serving: server == 1,
        isTeam2Serving: server == 2,
        serveLabel1: serveLabel1,
        serveLabel2: serveLabel2,
        isReadOnly: readOnly,
        startedAt: finished ? null : match?.startedAt,
        breakNote: _banner(l10n, state, false, doubles, rally),
        onIncrement1: !readOnly ? () => _score(false, 1, true) : null,
        onDecrement1: !readOnly ? () => _score(false, 1, false) : null,
        onIncrement2: !readOnly ? () => _score(false, 2, true) : null,
        onDecrement2: !readOnly ? () => _score(false, 2, false) : null,
        increment1Tooltip: l10n.pickleballCourtAddPoint(1),
        increment2Tooltip: l10n.pickleballCourtAddPoint(2),
        onTapServe1: !readOnly && state.racketCanPickFirstServer
            ? () => _pickServer(1, 0)
            : null,
        onTapServe2: !readOnly && state.racketCanPickFirstServer
            ? () => _pickServer(2, 0)
            : null,
        onFinishSet: canFinishSet ? _confirmFinishSet : null,
        onPickWinner:
            canChangeScore && !state.isSubmitting ? _pickWinner : null,
        moreButton: moreMenu,
      );
    }

    return LayoutBuilder(
      builder: (context, box) => RacketCourtView(
        cells: state.racketCells(
          doubles: doubles,
          serverRight: _serverRightOverride(state),
        ),
        team1Players: players1,
        team2Players: players2,
        team1Name: name1,
        team2Name: name2,
        endsFlipped: state.racketEndsFlipped,
        axis: box.maxWidth >= box.maxHeight ? Axis.horizontal : Axis.vertical,
        scoreText1: score1,
        scoreText2: score2,
        servingTeam: server,
        call: call,
        setText: setText,
        chips: _chips(l10n, state, tennis, [name1, name2]),
        banner: _banner(l10n, state, tennis, doubles, rally),
        canUndo: state.canRacketUndo,
        onScore: readOnly ? null : (team, inc) => _score(tennis, team, inc),
        onUndo: _notifier.racketUndoStep,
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
        onDrop: _notifier.racketApplyDrop,
      ),
    );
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
