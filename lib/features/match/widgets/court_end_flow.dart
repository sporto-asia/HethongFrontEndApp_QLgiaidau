import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_end_now.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_notifier.dart';
import 'package:app_quanly_giaidau/features/match/widgets/court_end_dialogs.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:app_quanly_giaidau/providers/match_control_notifier.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// KẾT THÚC on the court (racket and pickleball panels): one dialog to end
/// the set being played (the next set starts) or the whole match at the score
/// shown, which closes the screen. A tennis tie-break with points is closed
/// first (the leader takes the game) and taken back when the dialog is closed.
Future<void> endMatchFromCourt(
  BuildContext context,
  WidgetRef ref,
  MatchControlParams params,
  List<String> names,
) async {
  final provider = scorePanelNotifierProvider(params);
  final state = ref.read(provider);
  if (state.isSubmitting) return;
  final notifier = ref.read(provider.notifier);
  final l10n = AppLocalizations.of(context)!;
  final closedTiebreak = notifier.tennisCloseTiebreak();
  // That game may have won the match by the rules: it is already saved.
  if (ref.read(provider).isMatchComplete) return;
  final end = ref.read(provider).endNowResult;
  final flip = end.winner == 2;
  var won1 = 0;
  var won2 = 0;
  for (final set in end.sets) {
    if (set.score1 > set.score2) won1++;
    if (set.score2 > set.score1) won2++;
  }
  final picked = await showDialog<int>(
    context: context,
    barrierDismissible: false,
    builder: (_) => EndMatchDialog(
      winner: end.winner,
      names: names,
      setsWon: flip ? '$won2-$won1' : '$won1-$won2',
      setScores: [
        for (final s in end.sets)
          flip ? '${s.score2}-${s.score1}' : '${s.score1}-${s.score2}',
      ].join(', '),
      canFinishSet: notifier.finishSetConfirmMessage() != null,
      setNumber: notifier.currentSetNumber,
    ),
  );
  if (picked == null) {
    if (closedTiebreak) notifier.racketUndoStep();
    return;
  }
  if (!context.mounted) return;
  if (picked == 0) return notifier.finishSet();
  await notifier.finishMatchNow(picked, l10n.courtEndMatchReason);
  if (!context.mounted) return;
  final latest = ref.read(provider);
  if (!latest.isSubmitting && latest.errorMessage == null) {
    Navigator.of(context).pop();
  }
}
