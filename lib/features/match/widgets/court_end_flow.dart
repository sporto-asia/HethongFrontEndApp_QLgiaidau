import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_end_now.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_notifier.dart';
import 'package:app_quanly_giaidau/features/match/widgets/court_end_dialogs.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:app_quanly_giaidau/providers/match_control_notifier.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// KẾT THÚC on the court (racket and pickleball panels): one dialog with the
/// result at the score shown. Confirming ends the match and closes the
/// screen; "end this set only" closes the set being played.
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
  final end = state.endNowResult;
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
      canFinishSet:
          !state.isMatchComplete && notifier.finishSetConfirmMessage() != null,
    ),
  );
  if (picked == null || !context.mounted) return;
  if (picked == 0) return notifier.finishSet();
  await notifier.finishMatchNow(picked, l10n.courtEndMatchReason);
  if (!context.mounted) return;
  final latest = ref.read(provider);
  if (!latest.isSubmitting && latest.errorMessage == null) {
    Navigator.of(context).pop();
  }
}
