import 'dart:async';

import 'package:app_quanly_giaidau/core/di/repository_providers.dart';
import 'package:app_quanly_giaidau/domain/repositories/match_repository.dart';
import 'package:app_quanly_giaidau/domain/services/sport_rule_service.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_notifier.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_state.dart';
import 'package:app_quanly_giaidau/features/match/utils/force_win_sets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _params = (tournamentId: 'tournament-1', matchId: 'match-1');

/// Records every score write; the first one waits until [release] so a live
/// write is still in flight when the organizer awards the win.
class _Writes extends Fake implements IMatchRepository {
  final writes = <({List<SetScoreData> sets, String? winnerId})>[];
  final release = Completer<void>();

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
    if (writes.isEmpty) await release.future;
    writes.add((sets: scoreDetails, winnerId: winnerId));
  }
}

class _Panel extends ScorePanelNotifier {
  _Panel(super.arg, this.initial);
  final ScorePanelState initial;
  @override
  ScorePanelState build() => initial;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // TC-APP-FORCEWIN-05: set 2 closed on this device (its write not on the
  // server yet), then KẾT THÚC xử thắng at once: the closed set is sent and
  // the result waits for the live write in flight.
  test('a set closed on the device but not saved yet is still sent', () async {
    final writes = _Writes();
    final config = resolveSportConfig({
      'kind': 'TENNIS',
      'setsToWin': 2,
    }, SportRuleKind.tennis);
    final c = ProviderContainer(
      overrides: [
        matchRepositoryProvider.overrideWithValue(writes),
        scorePanelNotifierProvider.overrideWith2(
          (arg) => _Panel(
            arg,
            ScorePanelState(
              config: config,
              tennis: const TennisGameState(),
              finishedSets: const [
                SetScoreData(score1: 6, score2: 4, isFinished: true),
                SetScoreData(score1: 3, score2: 5),
              ],
            ),
          ),
        ),
      ],
    );
    addTearDown(c.dispose);
    c.listen(scorePanelNotifierProvider(_params), (_, _) {});
    final panel = c.read(scorePanelNotifierProvider(_params).notifier);
    for (var i = 0; i < 4; i++) {
      panel.tennisAwardPoint(false); // 3-6: set 2 closes on the device
    }

    final done = panel.forceWin(
      winnerId: 'team-2',
      loserId: 'team-1',
      reason: 'Xử thắng trực tiếp (force win)',
      // The server still shows set 2 open at 3-5: it must not come back.
      serverSets: const [
        SetScoreData(score1: 6, score2: 4, isFinished: true),
        SetScoreData(score1: 3, score2: 5),
      ],
    );
    writes.release.complete();
    await done;

    final result = writes.writes.last;
    expect(result.winnerId, 'team-2');
    expect(
      [for (final s in result.sets) s.toJson()],
      [
        const SetScoreData(score1: 6, score2: 4, isFinished: true).toJson(),
        const SetScoreData(score1: 3, score2: 6, isFinished: true).toJson(),
      ],
    );
    expect(writes.writes.length, 2, reason: 'live write first, then result');
  });

  // TC-APP-FORCEWIN-06: nothing scored yet → no score write (the Backend
  // refuses an empty set list); the caller offers Bỏ cuộc / Không có mặt.
  test('a match without any point is not sent as a score', () async {
    final writes = _Writes()..release.complete();
    final config = resolveSportConfig({
      'kind': 'TENNIS',
      'setsToWin': 2,
    }, SportRuleKind.tennis);
    final c = ProviderContainer(
      overrides: [
        matchRepositoryProvider.overrideWithValue(writes),
        scorePanelNotifierProvider.overrideWith2(
          (arg) => _Panel(arg, ScorePanelState(config: config)),
        ),
      ],
    );
    addTearDown(c.dispose);
    c.listen(scorePanelNotifierProvider(_params), (_, _) {});
    final panel = c.read(scorePanelNotifierProvider(_params).notifier);
    await expectLater(
      panel.forceWin(
        winnerId: 'team-1',
        loserId: 'team-2',
        reason: 'Xử thắng trực tiếp (force win)',
        serverSets: const [SetScoreData(score1: 0, score2: 0)],
      ),
      throwsA(isA<ForceWinNoScore>()),
    );
    expect(writes.writes, isEmpty);
  });
}
