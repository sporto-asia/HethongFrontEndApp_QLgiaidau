import 'dart:async';

import 'package:app_quanly_giaidau/core/di/repository_providers.dart';
import 'package:app_quanly_giaidau/domain/entities/match.dart';
import 'package:app_quanly_giaidau/domain/repositories/match_repository.dart';
import 'package:app_quanly_giaidau/domain/services/sport_rule_service.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_notifier.dart';
import 'package:app_quanly_giaidau/providers/query_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// A club-session match: no tournament provider is needed to score it.
const syncParams = (tournamentId: '', matchId: 'match-1');

/// One score write as the repository received it.
class RecordedWrite {
  RecordedWrite(this.sets, this.extras, this.expectedRevision, this.winnerId);

  final List<SetScoreData> sets;
  final Map<String, dynamic>? extras;
  final int? expectedRevision;

  /// Set only by the write that ends the match.
  final String? winnerId;

  /// Points of the set being played, as "p1-p2".
  String get live =>
      sets.isEmpty ? '-' : '${sets.last.score1}-${sets.last.score2}';
}

/// Records every score write and how many were in flight together.
class RecordingMatchRepository extends Fake implements IMatchRepository {
  final List<RecordedWrite> writes = [];
  int starts = 0;
  int inFlight = 0;
  int maxInFlight = 0;

  /// Runs inside each write: await a gate to hold it, throw to refuse it.
  Future<void> Function(RecordedWrite write)? onWrite;

  /// When set, starting the match waits for it.
  Completer<void>? startGate;

  @override
  Future<void> updateScoreDetails(
    String tournamentId,
    String matchId, {
    required int p1SetsWon,
    required int p2SetsWon,
    required List<SetScoreData> scoreDetails,
    Map<String, dynamic>? scoreDetailsExtras,
    String? winnerId,
    String? overrideReason,
    int? expectedRevision,
    bool useLiteParticipantAccess = false,
    ({String date, String? time})? playedAt,
  }) async {
    final write = RecordedWrite(
      List.of(scoreDetails),
      scoreDetailsExtras,
      expectedRevision,
      winnerId,
    );
    writes.add(write);
    inFlight++;
    if (inFlight > maxInFlight) maxInFlight = inFlight;
    try {
      await onWrite?.call(write);
    } finally {
      inFlight--;
    }
  }

  @override
  Future<void> startMatch(
    String tournamentId,
    String matchId, {
    int? maxScore,
    int? timeLimitMinutes,
    String? refereeName,
    int? expectedRevision,
    bool useLiteParticipantAccess = false,
  }) async {
    starts++;
    await startGate?.future;
  }
}

/// The match as the server has it: one open set at [p1]-[p2].
MatchModel syncMatch({
  String sportKey = 'badminton',
  String status = 'LIVE',
  int p1 = 0,
  int p2 = 0,
  int revision = 5,
}) => MatchModel(
  id: 'match-1',
  tournamentId: '',
  round: 1,
  matchNumber: 1,
  team1Id: 'team-1',
  team2Id: 'team-2',
  team1Name: 'Team A',
  team2Name: 'Team B',
  sportKey: sportKey,
  status: status,
  revision: revision,
  scoreDetails: {
    'sets': [
      {'score1': p1, 'score2': p2, 'isFinished': false},
    ],
  },
  bracketPosition: const BracketPosition(round: 1, position: 1),
  updatedAt: DateTime.utc(2026, 12, 12),
);

/// A container whose match stream re-reads [server] on every (re)fetch.
ProviderContainer syncContainer(
  RecordingMatchRepository repository,
  MatchModel Function() server,
) {
  final container = ProviderContainer(
    overrides: [
      matchRepositoryProvider.overrideWithValue(repository),
      singleMatchProvider.overrideWith((ref, params) => Stream.value(server())),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

/// Opens the real score panel on a loaded match. Closing [panelSub] is the
/// referee leaving the screen; the match stream itself stays listened to.
Future<({ProviderSubscription<Object?> panelSub, ScorePanelNotifier panel})>
openSyncPanel(ProviderContainer container) async {
  container.listen(singleMatchProvider(syncParams), (_, _) {});
  await container.read(singleMatchProvider(syncParams).future);
  final panelSub = container.listen(
    scorePanelNotifierProvider(syncParams),
    (_, _) {},
  );
  return (
    panelSub: panelSub,
    panel: container.read(scorePanelNotifierProvider(syncParams).notifier),
  );
}

/// Closes the panel and lets the auto-dispose run.
Future<void> closeSyncPanel(
  ProviderContainer container,
  ProviderSubscription<Object?> panelSub,
) async {
  panelSub.close();
  await container.pump();
}

Future<void> wait(int milliseconds) =>
    Future<void>.delayed(Duration(milliseconds: milliseconds));
