import 'package:app_quanly_giaidau/domain/services/sport_rule_service.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_end_now.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_notifier.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_state.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_tennis.dart';
import 'package:app_quanly_giaidau/features/match/widgets/court_end_dialogs.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:app_quanly_giaidau/providers/match_control_notifier.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// KẾT THÚC on the court (and after a won tie-break): one dialog to end the
/// game being played (its leader takes it), the set (the next one starts) or
/// the whole match at the score shown, which closes the screen. A game in
/// progress counts for its leader in the set and match results.
Future<void> endMatchFromCourt(
  BuildContext context,
  WidgetRef ref,
  MatchControlParams params,
  List<String> names,
) async {
  final provider = scorePanelNotifierProvider(params);
  final state = ref.read(provider);
  if (state.isSubmitting || state.isMatchComplete) return;
  final notifier = ref.read(provider.notifier);
  final l10n = AppLocalizations.of(context)!;
  final game = _gameCard(state, names, l10n);
  final set = _setCard(state, notifier.currentSetNumber, l10n);
  final match = _matchCard(state, names, l10n);
  final offerTiebreak = _canOfferTiebreak(state);
  if (!(game?.enabled ?? false) &&
      !set.enabled &&
      !match.enabled &&
      !offerTiebreak) {
    // Nothing can be ended: a note instead of a dialog with no button.
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.courtEndNothing)));
    return;
  }
  final picked = await showDialog<int>(
    context: context,
    barrierDismissible: false,
    builder: (_) => CourtEndDialog(
      names: names,
      game: game,
      set: set,
      match: match,
      offerTiebreak: offerTiebreak,
      allowUpset: state.isLite,
    ),
  );
  if (picked == null || !context.mounted) return;
  if (picked == CourtEndDialog.pickTiebreak) {
    notifier.tennisToggleTiebreak();
    return;
  }
  if (picked == CourtEndDialog.pickGame) {
    notifier.tennisCloseGame();
    return;
  }
  if (picked == CourtEndDialog.pickSet) return _endSet(ref, params);
  // Lite only: a winner against (or without) the score is an exception.
  final reason = picked == match.winner
      ? l10n.courtEndMatchReason
      : l10n.courtEndPickReason;
  await notifier.finishMatchNow(picked, reason);
  if (!context.mounted) return;
  final latest = ref.read(provider);
  if (!latest.isSubmitting && latest.errorMessage == null) {
    Navigator.of(context).pop();
  }
}

/// The game being played goes to its leader first; the rules may close the
/// set (or the match) with it, then there is nothing left to end.
Future<void> _endSet(WidgetRef ref, MatchControlParams params) async {
  final provider = scorePanelNotifierProvider(params);
  final notifier = ref.read(provider.notifier);
  final setBefore = notifier.currentSetNumber;
  notifier.tennisCloseGame();
  if (ref.read(provider).isMatchComplete) return;
  if (notifier.currentSetNumber != setBefore) return;
  await notifier.finishSet();
}

/// A tennis set tied in games, no point played: a tie-break decides it.
bool _canOfferTiebreak(ScorePanelState s) {
  final set = s.openSetNow;
  if (set == null || set.score1 != set.score2) return false;
  return s.tennisCanToggleTiebreak && !s.tennisInTiebreak;
}

String _score(SetScoreData set) => '${set.score1}-${set.score2}';

CourtEndCard? _gameCard(
  ScorePanelState s,
  List<String> names,
  AppLocalizations l10n,
) {
  if (s.config.scoringModel != SportScoringModel.tennisSet) return null;
  final t = s.tennis;
  final points = (t?.team1GamePoints ?? 0) + (t?.team2GamePoints ?? 0);
  final leader = s.gameLeader;
  final set = s.openSetNow;
  if (leader == 0 || set == null) {
    return (
      text: points == 0 ? l10n.courtEndGameNoPoint : l10n.courtEndGameTied,
      enabled: false,
    );
  }
  return (
    text: l10n.courtEndGameTakes(names[leader - 1], _score(set)),
    enabled: true,
  );
}

({int number, String text, bool enabled}) _setCard(
  ScorePanelState s,
  int number,
  AppLocalizations l10n,
) {
  ({int number, String text, bool enabled}) blocked(String text) =>
      (number: number, text: text, enabled: false);
  final t = s.tennis;
  final points = (t?.team1GamePoints ?? 0) + (t?.team2GamePoints ?? 0);
  final tennis = s.config.scoringModel == SportScoringModel.tennisSet;
  if (tennis && s.gameLeader == 0 && points > 0) {
    return blocked(l10n.courtEndGameTied);
  }
  final set = s.openSetNow;
  if (set == null) {
    // Rally sports have no games: the set has no point yet.
    return blocked(tennis ? l10n.courtEndSetEmpty : l10n.pickleballEndNoPoints);
  }
  if (set.score1 == set.score2) {
    return blocked(l10n.courtEndSetTied(_score(set)));
  }
  return (
    number: number,
    text: l10n.courtEndSetResult(_score(set), number + 1),
    enabled: true,
  );
}

({String text, bool enabled, int winner}) _matchCard(
  ScorePanelState s,
  List<String> names,
  AppLocalizations l10n,
) {
  ({String text, bool enabled, int winner}) blocked(String text) =>
      (text: text, enabled: false, winner: 0);
  final end = s.endNowResult;
  if (end.sets.isEmpty) return blocked(l10n.courtEndMatchNoScore);
  // Standard rules: the server only takes the team ahead in sets.
  if (!s.isLite) {
    for (final (i, set) in end.sets.indexed) {
      if (set.score1 != set.score2) continue;
      return blocked(l10n.courtEndMatchSetTied(i + 1, _score(set)));
    }
  }
  // Read from the winner's side ("2-1", "6-3, 4-6, 6-4").
  final flip = end.winner == 2;
  final (won1, won2) = computeMatchSetsWon(end.sets);
  final sets = flip ? '$won2-$won1' : '$won1-$won2';
  final scores = [
    for (final set in end.sets)
      flip ? '${set.score2}-${set.score1}' : _score(set),
  ].join(', ');
  if (end.winner == 0) {
    if (!s.isLite) return blocked(l10n.courtEndMatchPlayOn(sets, scores));
    return (
      text: l10n.courtEndMatchTied(sets, scores),
      enabled: true,
      winner: 0,
    );
  }
  final text =
      '${l10n.courtEndMatchWinner(names[end.winner - 1], sets)} ($scores)';
  return (text: text, enabled: true, winner: end.winner);
}
