import 'dart:async';

import 'package:app_quanly_giaidau/core/participants/match_side_players.dart';
import 'package:app_quanly_giaidau/core/services/app_logger.dart';
import 'package:app_quanly_giaidau/core/utils/error_parser.dart';
import 'package:app_quanly_giaidau/domain/entities/match.dart';
import 'package:app_quanly_giaidau/domain/services/sport_rule_service.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/pickleball_court_notifier.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_end_now.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_notifier.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_state.dart';
import 'package:app_quanly_giaidau/features/match/utils/court_drag.dart';
import 'package:app_quanly_giaidau/features/match/utils/court_undo.dart';
import 'package:app_quanly_giaidau/features/match/utils/pickleball_court.dart';
import 'package:app_quanly_giaidau/features/match/utils/score_undo_store.dart';
import 'package:app_quanly_giaidau/features/match/widgets/court_end_flow.dart';
import 'package:app_quanly_giaidau/features/match/widgets/pickleball_court_controls.dart';
import 'package:app_quanly_giaidau/features/match/widgets/pickleball_court_dialogs.dart';
import 'package:app_quanly_giaidau/features/match/widgets/pickleball_court_scoreboard.dart';
import 'package:app_quanly_giaidau/features/match/widgets/pickleball_court_view.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:app_quanly_giaidau/providers/match_control_notifier.dart';
import 'package:app_quanly_giaidau/providers/query_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Gắn sơ đồ sân vào màn ghi điểm. Tự đồng bộ lượt giao và mốc đổi sân sau
/// mỗi điểm; chỉ ghi server khi cài đặt sân thực sự đổi.
class PickleballCourtPanel extends ConsumerStatefulWidget {
  const PickleballCourtPanel({
    super.key,
    required this.params,
    required this.canScore,
    this.onForceWin,
    this.axis,
    this.topTrailing,
  });

  final MatchControlParams params;

  /// The screen's tabs and close button, at the end of the court's top row.
  final Widget? topTrailing;

  /// Xử thắng nhanh của màn gọi (null thì không có mục này trong menu).
  final VoidCallback? onForceWin;

  /// Hướng sân; null thì theo hướng màn hình (dọc khi cầm dọc).
  final Axis? axis;

  /// Quyền ghi điểm: chỉ người có quyền mới chấm điểm và kéo thả trên sân.
  final bool canScore;

  @override
  ConsumerState<PickleballCourtPanel> createState() =>
      _PickleballCourtPanelState();
}

class _PickleballCourtPanelState extends ConsumerState<PickleballCourtPanel> {
  static const _log = AppLogger('PickleballCourtPanel');

  /// Every court write (user action or automatic sync) runs through this one
  /// chain, so two writes are never in flight together and always reach the
  /// server in the order they were made.
  Future<void> _chain = Future<void>.value();

  /// User actions queued or running. While > 0 an automatic sync is skipped
  /// and, if one was asked for, run once the last action is done.
  int _pendingApplies = 0;
  bool _syncSkipped = false;

  /// Scoring steps the referee can take back, oldest first. Saved on the
  /// device at every change, so they survive closing the panel.
  List<ScoreUndoStep> _undoSteps = const [];

  /// Steps Undo took back, newest last. Redo brings them back only while the
  /// score is still the one Undo left ([_redoSignature]); a new step drops them.
  List<ScoreUndoStep> _redoSteps = const [];
  String? _redoSignature;

  /// Steps an earlier session saved, waiting for the score they belong to.
  SavedPickleballUndo? _savedUndo;

  /// True while the first point is starting a scheduled match; a second tap in
  /// that moment must not start it twice.
  bool _starting = false;

  /// True while the KẾT THÚC dialog is open; a second tap must not stack
  /// another dialog on top.
  bool _endOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_sync());
    });
    unawaited(_loadUndoSteps());
  }

  Future<void> _loadUndoSteps() async {
    final saved = await loadPickleballUndo(widget.params.matchId);
    if (!mounted || _undoSteps.isNotEmpty) return;
    _savedUndo = saved;
    _restoreUndoSteps();
  }

  /// Puts the saved steps back, only while the score is the one they were
  /// saved at.
  void _restoreUndoSteps() {
    final saved = _savedUndo;
    if (saved == null) return;
    final score = ref.read(scorePanelNotifierProvider(widget.params));
    if (saved.signature != undoScoreSignature(score)) return;
    _savedUndo = null;
    setState(() => _undoSteps = saved.steps);
  }

  /// Replaces the undo steps and saves them with the score shown now.
  void _setUndoSteps(List<ScoreUndoStep> steps) {
    _savedUndo = null;
    setState(() => _undoSteps = steps);
    final score = ref.read(scorePanelNotifierProvider(widget.params));
    unawaited(
      savePickleballUndo(
        widget.params.matchId,
        undoScoreSignature(score),
        steps,
      ),
    );
  }

  Future<void> _enqueue(Future<void> Function() job) {
    final run = _chain.then((_) => job());
    // A failed job must not break the chain for the writes behind it, but it
    // is logged: it is a bug, not a normal save error.
    _chain = run.catchError((Object error, StackTrace stack) {
      _log.error('Court write step failed', error, stack);
    });
    return run;
  }

  /// A finished or cancelled match: nothing is edited or written any more.
  static bool _isOver(MatchModel? match) =>
      (match?.isCompleted ?? false) || match?.normalizedStatus == 'CANCELLED';

  /// Automatic sync after a score change.
  Future<void> _sync() {
    if (_pendingApplies > 0) {
      _syncSkipped = true;
      return Future<void>.value();
    }
    return _enqueue(_runSync);
  }

  Future<void> _runSync() async {
    // Only a user who can score writes the court; a viewer or a finished match
    // that merely receives a score change over the socket must not.
    final match = ref.read(singleMatchProvider(widget.params)).value;
    if (!mounted || !widget.canScore || _isOver(match)) return;
    final notifier = ref.read(
      pickleballCourtNotifierProvider(widget.params).notifier,
    );
    await _reportError(notifier, await notifier.syncAutomatic(), dedupe: true);
  }

  /// Chạy một hành động cài đặt sân qua notifier (ghi server, hoàn tác được).
  Future<void> _apply(
    CourtState Function(CourtState state, CourtContext context) action,
  ) {
    _pendingApplies++;
    return _enqueue(() async {
      try {
        if (!mounted) return;
        final notifier = ref.read(
          pickleballCourtNotifierProvider(widget.params).notifier,
        );
        await _reportError(notifier, await notifier.apply(action));
      } finally {
        _pendingApplies--;
        if (_pendingApplies == 0 && _syncSkipped && mounted) {
          _syncSkipped = false;
          unawaited(_sync());
        }
      }
    });
  }

  /// [dedupe]: the automatic sync repeats on every point, so the same error is
  /// shown once. A user action always explains why it was not saved.
  Future<void> _reportError(
    PickleballCourtNotifier notifier,
    Object? error, {
    bool dedupe = false,
  }) async {
    if (error == null || !mounted) return;
    final l10n = AppLocalizations.of(context)!;
    final message = ErrorParser.parse(
      error,
      l10n.pickleballCourtSaveError,
      l10n,
    );
    if (dedupe && !notifier.claimErrorReport(message)) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(behavior: SnackBarBehavior.floating, content: Text(message)),
    );
  }

  /// Runs one scoring action and remembers how things were before it, so undo
  /// can take it back. Nothing is remembered when the action changed nothing
  /// (a rejected point) or closed a game (older steps no longer apply).
  void _runScoringStep(void Function() action) {
    final before = ref.read(scorePanelNotifierProvider(widget.params));
    final court = ref.read(pickleballCourtNotifierProvider(widget.params));
    action();
    final after = ref.read(scorePanelNotifierProvider(widget.params));
    if (after.finishedSets.length != before.finishedSets.length) return;
    final rally = before.rally ?? const RallySetState();
    final serve = before.pickleball ?? const PickleballServeState();
    final unchanged =
        after.rally?.currentP1 == rally.currentP1 &&
        after.rally?.currentP2 == rally.currentP2 &&
        after.pickleball?.isTeam1Serving == serve.isTeam1Serving &&
        after.pickleball?.serverNumber == serve.serverNumber &&
        after.pickleball?.openingDone == serve.openingDone;
    if (unchanged) return;
    _redoSteps = const [];
    _setUndoSteps(
      pushUndoStep(
        _undoSteps,
        ScoreUndoStep(
          rally: rally,
          serve: serve,
          court: court,
          finishedSetCount: before.finishedSets.length,
        ),
      ),
    );
  }

  /// Takes back the newest thing the referee did: a court edit made after the
  /// last scoring step first, then scoring steps one by one.
  void _undo() {
    final score = ref.read(scorePanelNotifierProvider(widget.params));
    final court = ref.read(pickleballCourtNotifierProvider(widget.params));
    final action = resolveUndoAction(
      _undoSteps,
      courtDepth: court.history.length,
      finishedSetCount: score.finishedSets.length,
    );
    if (action == UndoAction.court) {
      unawaited(_apply((state, _) => undoCourtChange(state)));
      return;
    }
    if (action != UndoAction.score) return;
    final step = _undoSteps.last;
    final now = _stepNow(score, court);
    ref
        .read(scorePanelNotifierProvider(widget.params).notifier)
        .pickleballRestoreStep(rally: step.rally, serve: step.serve);
    // After the restore: the steps left are saved with the restored score.
    _setUndoSteps(_undoSteps.sublist(0, _undoSteps.length - 1));
    _keepRedo([..._redoSteps, now]);
    unawaited(_apply((_, _) => step.court));
  }

  ScoreUndoStep _stepNow(ScorePanelState score, CourtState court) =>
      ScoreUndoStep(
        rally: score.rally ?? const RallySetState(),
        serve: score.pickleball ?? const PickleballServeState(),
        court: court,
        finishedSetCount: score.finishedSets.length,
      );

  void _keepRedo(List<ScoreUndoStep> steps) {
    final score = ref.read(scorePanelNotifierProvider(widget.params));
    setState(() {
      _redoSteps = steps;
      _redoSignature = undoScoreSignature(score);
    });
  }

  bool _canRedo(ScorePanelState score) =>
      _redoSteps.isNotEmpty && _redoSignature == undoScoreSignature(score);

  /// Brings back the newest step Undo took back; it becomes an undo step again.
  void _redo() {
    final score = ref.read(scorePanelNotifierProvider(widget.params));
    if (!_canRedo(score)) return;
    final court = ref.read(pickleballCourtNotifierProvider(widget.params));
    final step = _redoSteps.last;
    final back = _stepNow(score, court);
    ref
        .read(scorePanelNotifierProvider(widget.params).notifier)
        .pickleballRestoreStep(rally: step.rally, serve: step.serve);
    _setUndoSteps(pushUndoStep(_undoSteps, back));
    _keepRedo(_redoSteps.sublist(0, _redoSteps.length - 1));
    unawaited(_apply((_, _) => step.court));
  }

  void _changeScore(
    int team,
    bool increment, {
    required bool isSideOut,
    required CourtContext court,
  }) {
    final wasDue = ref
        .read(scorePanelNotifierProvider(widget.params))
        .pickleballSetDue;
    _runScoringStep(
      () => _applyScoreChange(
        team,
        increment,
        isSideOut: isSideOut,
        court: court,
      ),
    );
    unawaited(_offerEndIfDue(wasDue));
  }

  /// A scheduled match is started by its first point, so the referee never has
  /// to look for a start button first. A failed start scores nothing.
  Future<void> _scoreOrStart(
    int team,
    bool increment, {
    required bool isSideOut,
    required CourtContext court,
  }) async {
    final match = ref.read(singleMatchProvider(widget.params)).value;
    if (increment && (match?.isScheduled ?? false)) {
      if (_starting) return;
      _starting = true;
      try {
        await ref.read(matchControllerProvider(widget.params)).startMatch();
      } catch (error) {
        if (!mounted) return;
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(
              ErrorParser.parse(error, l10n.liveMatchStartError, l10n),
            ),
          ),
        );
        return;
      } finally {
        _starting = false;
      }
      if (!mounted) return;
    }
    _changeScore(team, increment, isSideOut: isSideOut, court: court);
  }

  void _applyScoreChange(
    int team,
    bool increment, {
    required bool isSideOut,
    required CourtContext court,
  }) {
    final score = ref.read(scorePanelNotifierProvider(widget.params).notifier);
    final isTeam1 = team == 1;
    if (!increment) {
      score.rallyRemovePoint(isTeam1);
    } else if (isSideOut && _receiverWonStrictRally(isTeam1)) {
      // Strict side-out: only the serving team scores. The receiver winning
      // the rally just takes the serve step, the score stays. No toast: it
      // floated over the lower "+" button; the serve badge already shows it.
      _loseServe(court);
    } else if (isSideOut) {
      score.pickleballAwardPoint(isTeam1);
    } else {
      score.rallyAddPoint(isTeam1);
    }
  }

  bool _receiverWonStrictRally(bool isTeam1) {
    final panel = ref.read(scorePanelNotifierProvider(widget.params));
    if (!panel.isPickleballSideOut) return false;
    final serve = panel.pickleball ?? const PickleballServeState();
    return serve.isTeam1Serving != isTeam1;
  }

  /// Chọn đội giao đầu ván (0-0: chỉ một lượt lỗi); người giao do [_applyDrop]
  /// đặt ngay sau đó.
  void _setServingTeam(int team, CourtContext court) {
    if (court.servingTeam == team) return;
    _runScoringStep(
      () => ref
          .read(scorePanelNotifierProvider(widget.params).notifier)
          .pickleballSetServingTeam(team == 1),
    );
  }

  /// True when the next lose-serve press only moves the serve to the partner
  /// (doubles, after the opening serve, server 1): the bar button then reads
  /// "Switch server". Every other press hands the serve over.
  bool _nextPressChangesHand(ScorePanelState score, CourtContext court) {
    final serve = score.pickleball ?? const PickleballServeState();
    return court.isDoubles && serve.openingDone && serve.serverNumber == 1;
  }

  /// Bên nhận thắng pha bóng: đôi đi từng bước (người giao 1 → 2 → đội kia) qua
  /// `pickleballSwitchServer`; đánh đơn chuyển thẳng sang đội kia.
  void _loseServe(CourtContext court) {
    final score = ref.read(scorePanelNotifierProvider(widget.params).notifier);
    if (court.isDoubles) {
      score.pickleballSwitchServer();
    } else {
      score.pickleballSideOut();
    }
  }

  /// Turning override on asks for the reason at once; cancelling puts the
  /// switch back off. Turning it off needs nothing.
  Future<void> _toggleOverride() async {
    final score = ref.read(scorePanelNotifierProvider(widget.params));
    final notifier = ref.read(
      scorePanelNotifierProvider(widget.params).notifier,
    );
    if (score.overrideEnabled) {
      notifier.setOverride(false, score.overrideReason);
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => OverrideReasonDialog(params: widget.params),
    );
    if (confirmed != true) notifier.setOverride(false, '');
  }

  /// KẾT THÚC: the court dialog shared with tennis and badminton (end the
  /// set, or the match at the score shown). Ending the match saves the result
  /// and closes the scoring page; on an error the page stays so the warning
  /// shows in the tab.
  Future<void> _openEnd() async {
    if (_endOpen) return;
    final match = ref.read(singleMatchProvider(widget.params)).value;
    final l10n = AppLocalizations.of(context)!;
    final names = match == null
        ? [l10n.pickleballTeam1, l10n.pickleballTeam2]
        : [matchSideLabel(match, 1), matchSideLabel(match, 2)];
    _endOpen = true;
    try {
      await endMatchFromCourt(context, ref, widget.params, names);
    } finally {
      _endOpen = false;
    }
  }

  /// Lite closes sets by hand: the step that brings the set to its end (by
  /// the rule picked in the ⋯ menu) opens KẾT THÚC at once; closing it plays
  /// on.
  Future<void> _offerEndIfDue(bool wasDue) async {
    final score = ref.read(scorePanelNotifierProvider(widget.params));
    if (wasDue || !score.isOpenScoring || !score.pickleballSetDue) return;
    if (!mounted) return;
    await _openEnd();
  }

  /// ⋯ menu: end at the target at once, or win by 2. A set already past the
  /// new end offers KẾT THÚC at once.
  void _setWinByTwo(bool winByTwo) {
    final provider = scorePanelNotifierProvider(widget.params);
    final wasDue = ref.read(provider).pickleballSetDue;
    ref.read(provider.notifier).pickleballSetWinByTwo(winByTwo);
    unawaited(_offerEndIfDue(wasDue));
  }

  /// Lite only: asks which rule the match is scored by and saves it. The
  /// notifier refuses a second save while one is in flight; a failure shows
  /// the error and leaves the rule as it was.
  Future<void> _changeScoring() async {
    final current = ref.read(scorePanelNotifierProvider(widget.params)).config;
    final picked = await showDialog<SportScoringModel>(
      context: context,
      builder: (_) => PickleballScoringDialog(current: current.scoringModel),
    );
    if (picked == null || picked == current.scoringModel || !mounted) return;
    final error = await ref
        .read(scorePanelNotifierProvider(widget.params).notifier)
        .setPickleballScoring(picked);
    if (error == null || !mounted) return;
    final l10n = AppLocalizations.of(context)!;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(
          ErrorParser.parse(error, l10n.pickleballScoringSaveError, l10n),
        ),
      ),
    );
  }

  void _applyDrop(CourtDropAction action) {
    switch (action) {
      case SwapPlaces(:final team):
        unawaited(
          _apply(
            (state, context) => setStartingRight(
              state,
              context,
              team,
              1 - state.startingRightOf(team),
            ),
          ),
        );
      case SwitchEnds():
        unawaited(_apply(swapEndsNow));
      // Handing the serve to the other team is one scoring step (taken just
      // before by onSetServingTeam, court included): the ball move must not
      // add a court undo entry, or undo would need two presses.
      case SetServer(
        :final team,
        :final playerIndex,
        :final changesServingTeam,
      ):
        unawaited(
          _apply(
            (state, context) => changesServingTeam
                ? setServerAfterTeamChange(state, context, team, playerIndex)
                : setServerOverride(state, context, team, playerIndex),
          ),
        );
      case SetServerNumber(:final number):
        _pickServerNumber(number);
    }
  }

  /// Referee picks serve 1 or 2: the number lives in the score panel, the ball
  /// moves to the partner of the player shown now.
  void _pickServerNumber(int number) {
    final context = ref.read(pickleballCourtContextProvider(widget.params));
    final court = ref.read(pickleballCourtNotifierProvider(widget.params));
    if (context == null) return;
    final layout = resolveCourtLayout(court, context);
    final server = layout.serverPlayerIndex;
    if (server == null || layout.callServerNumber == number) return;
    _runScoringStep(
      () => ref
          .read(scorePanelNotifierProvider(widget.params).notifier)
          .pickleballSetServerNumber(number),
    );
    unawaited(_apply((state, ctx) => setServerTurn(state, ctx, 1 - server)));
  }

  /// Photo of the named player on the court: looked up by name, since the
  /// court lists names from `team1Members` and the photos live on the side.
  static String? _avatarOf(MatchModel match, int team, int index) {
    final names =
        (team == 1 ? match.team1Members : match.team2Members) ??
        const <String>[];
    if (index >= names.length) return null;
    for (final p in matchSidePlayers(match, team)) {
      if (p.fullName == names[index]) return p.avatarUrl;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(pickleballCourtContextProvider(widget.params), (previous, next) {
      if (next != null) unawaited(_sync());
      _restoreUndoSteps();
    });

    final courtContext = ref.watch(
      pickleballCourtContextProvider(widget.params),
    );
    if (courtContext == null) return const SizedBox.shrink();
    final score = ref.watch(scorePanelNotifierProvider(widget.params));
    final court = ref.watch(pickleballCourtNotifierProvider(widget.params));
    final match = ref.watch(singleMatchProvider(widget.params)).value;

    // Serve turns show for every pickleball match; only the strict side-out
    // rule stops the receiving team from scoring.
    final isLite = score.isOpenScoring;
    const isSideOut = true;
    // The receiver's plus stays enabled in every mode: in strict side-out it
    // means "receiver won the rally" and moves the serve (see _changeScore).
    const receiverCanScore = true;
    final axis =
        widget.axis ??
        (MediaQuery.orientationOf(context) == Orientation.landscape
            ? Axis.horizontal
            : Axis.vertical);

    // A cancelled match is over: the repository maps it to 'cancelled', which
    // is neither isCompleted nor isScheduled.
    final canEdit = widget.canScore && !_isOver(match);
    final canChangeScore = canEdit && !(match?.isScheduled ?? false);

    return PickleballCourtView(
      axis: axis,
      layout: resolveCourtLayout(court, courtContext),
      team1Players: match?.team1Members ?? const <String>[],
      team2Players: match?.team2Members ?? const <String>[],
      avatarOf: match == null ? null : (team, i) => _avatarOf(match, team, i),
      team1Score: courtContext.score1,
      team2Score: courtContext.score2,
      isSideOut: isSideOut,
      isDoubles: courtContext.isDoubles,
      receiverCanScore: receiverCanScore,
      autoSwitchEnds: court.autoSwitchEnds,
      overrideEnabled: score.overrideEnabled,
      // No match clock, like tennis: on an upright phone it sat on the ⋯ button.
      setNumber: courtContext.setIndex + 1,
      sets: [
        for (final set in score.finishedSets)
          if (set.isFinished) CourtSetScore(set.score1, set.score2),
      ],
      topTrailing: widget.topTrailing,
      onScoreChange: canEdit
          ? (team, increment) => unawaited(
              _scoreOrStart(
                team,
                increment,
                isSideOut: isSideOut,
                court: courtContext,
              ),
            )
          : null,
      onSetServingTeam: canEdit && isSideOut
          ? (team) => _setServingTeam(team, courtContext)
          : null,
      onDrop: canEdit ? _applyDrop : null,
      onSwitchEnds: canEdit ? () => unawaited(_apply(swapEndsNow)) : null,
      // KẾT THÚC opens the shared court dialog; a save in progress opens none.
      onEndMatch: canChangeScore ? () => unawaited(_openEnd()) : null,
      onToggleOverride: canEdit && !isLite ? _toggleOverride : null,
      onForceWin: canEdit ? widget.onForceWin : null,
      scoringMenu: canEdit && isLite
          ? CourtScoringMenu(
              currentLabel: pickleballScoringLabel(
                AppLocalizations.of(context)!,
                score.config.scoringModel,
              ),
              onTap: score.hasNoPoints ? _changeScoring : null,
            )
          : null,
      onSetWinByTwo: canEdit && isLite ? _setWinByTwo : null,
      winByTwo: score.pickleballWinByTwo,
      setTarget: score.config.pointsPerSet,
      onUndo:
          canEdit &&
              resolveUndoAction(
                    _undoSteps,
                    courtDepth: court.history.length,
                    finishedSetCount: score.finishedSets.length,
                  ) !=
                  null
          ? _undo
          : null,
      onRedo: canEdit && _canRedo(score) ? _redo : null,
      showRedo: canEdit,
      // Same step as the receiver's "+": Giao 1 → Giao 2 → other team, one undo.
      // No serving team yet (0-0, nobody chosen) means nothing to hand over.
      // Serve 1/2 exist wherever the court follows side-out turns (Lite too);
      // a rally court has none.
      loseServeChangesHand: _nextPressChangesHand(score, courtContext),
      onLoseServe:
          canChangeScore &&
              courtContext.scoringMode == CourtScoringMode.sideOut &&
              courtContext.servingTeam != null
          ? () => _runScoringStep(() => _loseServe(courtContext))
          : null,
      onRestoreAutomatic: canEdit
          ? () => unawaited(_apply(restoreAutomaticCourt))
          : null,
      onToggleAutoSwitch: canEdit
          ? () => unawaited(
              _apply(
                (state, ctx) =>
                    setAutoSwitchEnds(state, ctx, !state.autoSwitchEnds),
              ),
            )
          : null,
    );
  }
}
