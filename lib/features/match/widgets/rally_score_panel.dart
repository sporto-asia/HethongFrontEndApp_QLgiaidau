import 'package:app_quanly_giaidau/domain/services/rally_serve_rules.dart';
import 'package:app_quanly_giaidau/domain/services/sport_rule_service.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_notifier.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_state.dart';
import 'package:app_quanly_giaidau/features/match/widgets/referee_scoreboard_layout.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:app_quanly_giaidau/providers/app_providers.dart';
import 'package:app_quanly_giaidau/providers/match_control_notifier.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Rally Point scoring panel — cho Badminton, Table Tennis, Pickleball Rally.
class RallyScorePanel extends ConsumerWidget {
  final MatchControlParams params;
  final bool isReadOnly;

  const RallyScorePanel({
    required this.params,
    this.isReadOnly = false,
    super.key,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(scorePanelNotifierProvider(params));
    final notifier = ref.read(scorePanelNotifierProvider(params).notifier);
    final r = state.rally ?? const RallySetState();
    final l10n = AppLocalizations.of(context)!;

    final info = ref.watch(
      singleMatchProvider((
        tournamentId: params.tournamentId,
        matchId: params.matchId,
      )).select(
        (m) => (
          m.value?.team1Name,
          m.value?.team2Name,
          m.value?.team1Members?.length ?? 0,
          m.value?.team2Members?.length ?? 0,
          m.value?.startedAt,
        ),
      ),
    );
    final rawTeam1 = (info.$1 ?? '').trim();
    final rawTeam2 = (info.$2 ?? '').trim();
    final team1Name = rawTeam1.isNotEmpty ? rawTeam1 : l10n.pickleballTeam1;
    final team2Name = rawTeam2.isNotEmpty ? rawTeam2 : l10n.pickleballTeam2;

    final kind = state.config.kind;
    final showServe =
        !state.isOpenScoring &&
        (kind == SportRuleKind.badminton || kind == SportRuleKind.tableTennis);
    final doubles = info.$3 >= 2 || info.$4 >= 2;
    final gameIndex = state.finishedSets.length;
    final lastSet = state.finishedSets.isEmpty ? null : state.finishedSets.last;
    final serve = showServe
        ? rallyServe(
            kind: kind,
            p1: r.currentP1,
            p2: r.currentP2,
            gameIndex: gameIndex,
            doubles: doubles,
            lastWinner: r.lastWinner,
            prevGameWinner: lastSet == null
                ? null
                : (lastSet.score1 > lastSet.score2 ? 1 : 2),
            swaps1: r.swaps1,
            swaps2: r.swaps2,
          )
        : null;
    final breakNote = showServe
        ? _breakText(
            l10n,
            rallyServeBanner(
              kind: kind,
              p1: r.currentP1,
              p2: r.currentP2,
              gameIndex: gameIndex,
              bestOf: state.config.bestOf,
              lastWinner: r.lastWinner,
            ),
          )
        : null;

    return RefereeScoreboardLayout(
      team1Name: team1Name,
      team2Name: team2Name,
      score1Text: '${r.currentP1}',
      score2Text: '${r.currentP2}',
      finishedSets: state.finishedSets,
      bestOf: state.config.bestOf,
      isTeam1Serving: serve?.serverTeam == 1,
      isTeam2Serving: serve?.serverTeam == 2,
      serveLabel1: _serveLabel(l10n, serve, 1),
      serveLabel2: _serveLabel(l10n, serve, 2),
      showServeLine: showServe,
      isReadOnly: isReadOnly,
      startedAt: info.$5,
      breakNote: breakNote,
      onIncrement1: () => notifier.rallyAddPoint(true),
      onDecrement1: () => notifier.rallyRemovePoint(true),
      onIncrement2: () => notifier.rallyAddPoint(false),
      onDecrement2: () => notifier.rallyRemovePoint(false),
    );
  }

  /// "● GIAO · ô phải · VĐV 1" for the serving team, empty for the other.
  String? _serveLabel(AppLocalizations l10n, RallyServe? serve, int team) {
    if (serve == null || serve.serverTeam != team) return null;
    return [
      l10n.cbdRallyServe,
      if (serve.rightCourt != null)
        serve.rightCourt! ? l10n.cbdRallyServeRight : l10n.cbdRallyServeLeft,
      if (serve.serverPlayer != null)
        l10n.cbdRallyServePlayer(serve.serverPlayer!),
    ].join(' · ');
  }

  String? _breakText(AppLocalizations l10n, RallyBreak b) => switch (b) {
    RallyBreak.none => null,
    RallyBreak.interval60 => l10n.cbdRallyBreak60,
    RallyBreak.interval60ChangeEnds => l10n.cbdRallyBreak60ChangeEnds,
    RallyBreak.betweenGames => l10n.cbdRallyBreakBetweenGames,
    RallyBreak.changeEnds => l10n.cbdRallyChangeEnds,
  };
}
