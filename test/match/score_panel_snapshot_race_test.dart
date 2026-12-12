import 'dart:async';

import 'package:app_quanly_giaidau/core/di/repository_providers.dart';
import 'package:app_quanly_giaidau/domain/entities/match.dart';
import 'package:app_quanly_giaidau/domain/repositories/match_repository.dart';
import 'package:app_quanly_giaidau/domain/services/sport_rule_service.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_notifier.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'score_sync_test_support.dart';

const _params = (tournamentId: 'tournament-1', matchId: 'match-1');

class _Writes extends Fake implements IMatchRepository {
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
  }) async {}
}

/// The real score panel logic, started from a 0-0 badminton rally state.
class _Panel extends ScorePanelNotifier {
  _Panel(super.arg);

  @override
  ScorePanelState build() => ScorePanelState(
    config: resolveSportConfig(null, SportRuleKind.badminton),
    rally: const RallySetState(),
  );
}

/// A server snapshot that still shows the set at [p1]-[p2].
MatchModel _snapshot({required int p1, required int p2, required int revision}) =>
    MatchModel(
      id: 'match-1',
      tournamentId: 'tournament-1',
      round: 1,
      matchNumber: 1,
      team1Id: 'team-1',
      team2Id: 'team-2',
      team1Name: 'Team A',
      team2Name: 'Team B',
      sportKey: 'badminton',
      status: 'LIVE',
      revision: revision,
      scoreDetails: {
        'sets': [
          {'score1': p1, 'score2': p2, 'isFinished': false},
        ],
      },
      bracketPosition: const BracketPosition(round: 1, position: 1),
      updatedAt: DateTime.utc(2026, 11, 7),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('TC-SYNC-01 a snapshot that lacks an unsent tap does not roll the score back', () async {
    final container = ProviderContainer(
      overrides: [
        matchRepositoryProvider.overrideWithValue(_Writes()),
        scorePanelNotifierProvider.overrideWith2((arg) => _Panel(arg)),
      ],
    );
    addTearDown(container.dispose);
    // The live sync fires 250 ms after a tap; let it land while the container is alive.
    addTearDown(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    container.listen(scorePanelNotifierProvider(_params), (_, _) {});
    final panel = container.read(scorePanelNotifierProvider(_params).notifier);

    panel.rallyAddPoint(true);
    panel.rallyAddPoint(true);
    // Echo of an earlier write: the server still shows 1-0 while the 2nd tap is unsent.
    panel.applyMatchSnapshot(_snapshot(p1: 1, p2: 0, revision: 7));

    expect(container.read(scorePanelNotifierProvider(_params)).rally!.currentP1, 2);
  });

  /// The seeded 0-0 badminton panel on top of a recording repository.
  (ProviderContainer, ScorePanelNotifier) seeded(RecordingMatchRepository repo) {
    final container = ProviderContainer(
      overrides: [
        matchRepositoryProvider.overrideWithValue(repo),
        scorePanelNotifierProvider.overrideWith2((arg) => _Panel(arg)),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(() => wait(400));
    container.listen(scorePanelNotifierProvider(_params), (_, _) {});
    return (
      container,
      container.read(scorePanelNotifierProvider(_params).notifier),
    );
  }

  test('TC-SYNC-02 a revision conflict keeps the local score and sends it '
      'again on the fresh revision', () async {
    final repo = RecordingMatchRepository();
    var server = syncMatch(revision: 5);
    repo.onWrite = (write) async {
      if (write.expectedRevision != server.revision) {
        throw const ScoreWriteException(
          'Điểm đã thay đổi từ thiết bị khác.',
          statusCode: 409,
        );
      }
    };
    final container = syncContainer(repo, () => server);
    final opened = await openSyncPanel(container);
    // Another write (a court edit) moved the revision on; the score is the same.
    server = syncMatch(revision: 6);

    opened.panel.rallyAddPoint(true);
    await wait(600);

    final state = container.read(scorePanelNotifierProvider(syncParams));
    expect(state.rally!.currentP1, 1);
    expect(repo.writes.map((w) => w.expectedRevision), [5, 6]);
    expect(repo.writes.last.live, '1-0');
    expect(state.errorMessage, isNull);
  });

  test('TC-SYNC-03 undo back to 0-0 is written to the server', () async {
    final repo = RecordingMatchRepository();
    final (_, panel) = seeded(repo);

    panel.rallyAddPoint(true);
    await wait(400);
    expect(panel.racketUndoStep(), isTrue);
    await wait(400);

    expect(repo.writes.last.live, '0-0');
  });

  test('TC-SYNC-04 a snapshot arriving while a write is in flight does not '
      'replace a newer undo', () async {
    final repo = RecordingMatchRepository();
    final (container, panel) = seeded(repo);
    panel.rallyAddPoint(true);
    panel.rallyAddPoint(true);
    await wait(400);
    final gate = Completer<void>();
    repo.onWrite = (_) => gate.future;

    expect(panel.racketUndoStep(), isTrue); // 1-0, its write is held
    await wait(300);
    // Late echo of the earlier 2-0 write.
    panel.applyMatchSnapshot(_snapshot(p1: 2, p2: 0, revision: 8));

    expect(
      container.read(scorePanelNotifierProvider(_params)).rally!.currentP1,
      1,
    );
    gate.complete();
  });

  test('TC-SYNC-05 a point tapped while a set-close write is in flight waits '
      'for it and uses the next revision', () async {
    final repo = RecordingMatchRepository();
    final container = syncContainer(repo, syncMatch);
    final opened = await openSyncPanel(container);
    final panel = opened.panel;
    panel.rallyAddPoint(true);
    panel.rallyAddPoint(true);
    await wait(400);
    panel.setOverride(true, 'test');
    final gate = Completer<void>();
    repo.onWrite = (_) => gate.future;

    final closing = panel.finishSet(); // held by the gate
    await wait(20);
    panel.rallyAddPoint(true); // first point of the next set
    await wait(300);
    expect(repo.maxInFlight, 1);
    gate.complete();
    await closing;
    await wait(400);

    final revisions = [for (final w in repo.writes) w.expectedRevision!];
    expect(revisions, [...revisions]..sort());
    expect(revisions.toSet(), hasLength(revisions.length));
    expect(repo.writes.last.sets, hasLength(2));
    expect(repo.writes.last.live, '1-0');
  });

  test('TC-SYNC-17 ending the match right after a tap sends no live write '
      'behind the final result', () async {
    final repo = RecordingMatchRepository();
    final container = syncContainer(repo, syncMatch);
    final opened = await openSyncPanel(container);
    final panel = opened.panel;
    panel.rallyAddPoint(true);
    await wait(10);
    panel.rallyAddPoint(true); // still waiting in the coalescing window
    final gate = Completer<void>();
    repo.onWrite = (_) => gate.future;

    final ending = panel.finishMatchNow(1, 'test'); // held by the gate
    await wait(300);
    gate.complete();
    await ending;
    await wait(100);

    expect(repo.writes.last.winnerId, 'team-1');
    expect(
      container.read(scorePanelNotifierProvider(syncParams)).errorMessage,
      isNull,
    );
  });
}
