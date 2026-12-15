import 'dart:async';

import 'package:app_quanly_giaidau/core/di/repository_providers.dart';
import 'package:app_quanly_giaidau/core/di/socket_providers.dart';
import 'package:app_quanly_giaidau/core/services/match_socket_service.dart';
import 'package:app_quanly_giaidau/domain/entities/match.dart';
import 'package:app_quanly_giaidau/domain/repositories/tournament_repository.dart';
import 'package:app_quanly_giaidau/providers/query_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

MatchModel _match(String id) => MatchModel(
  id: id,
  tournamentId: 'tour-1',
  round: 1,
  matchNumber: 1,
  bracketPosition: const BracketPosition(round: 1, position: 1),
  team1Id: 't1',
  team2Id: 't2',
  status: 'ONGOING',
  updatedAt: DateTime(2026, 1, 1),
);

/// Trả danh sách ở lần gọi đầu, các lần sau lỗi (mạng rớt giữa chừng).
class _FlakyRepository extends Fake implements ITournamentRepository {
  int calls = 0;

  @override
  Future<List<MatchModel>> getBracketMatches(
    String tournamentId, {
    String? divisionId,
  }) async {
    calls++;
    if (calls == 1) return [_match('m1')];
    throw StateError('network down');
  }
}

class _CountingRepository extends Fake implements ITournamentRepository {
  int calls = 0;

  @override
  Future<List<MatchModel>> getBracketMatches(
    String tournamentId, {
    String? divisionId,
  }) async {
    calls++;
    return [_match('m$calls')];
  }
}

class _FakeMatchSocketService extends Fake implements MatchSocketService {
  final _updates = StreamController<Map<String, dynamic>>.broadcast();
  final List<String> joinedTournaments = [];
  final List<String> leftTournaments = [];

  @override
  Stream<Map<String, dynamic>> get onTournamentMatchUpdate => _updates.stream;

  @override
  Future<void> connect(String? matchId, {bool joinMatch = true}) async {}

  @override
  void joinTournament(String tournamentId) {
    joinedTournaments.add(tournamentId);
  }

  @override
  void leaveTournament(String tournamentId) {
    leftTournaments.add(tournamentId);
  }

  @override
  void disconnect() {
    unawaited(_updates.close());
  }

  void emitMatchUpdate(Map<String, dynamic> payload) {
    _updates.add(payload);
  }
}

void main() {
  testWidgets(
    'TC-OPEN-SPEED-07 lite bracket keeps the last matches when a poll fails',
    (tester) async {
      final repo = _FlakyRepository();
      final socket = _FakeMatchSocketService();
      final container = ProviderContainer(
        overrides: [
          tournamentRepositoryProvider.overrideWithValue(repo),
          matchSocketServiceProvider.overrideWithValue(socket),
        ],
      );
      addTearDown(container.dispose);
      final seen = <List<String>>[];
      container.listen(liteBracketMatchesProvider('tour-1'), (_, next) {
        final value = next.value;
        if (value != null) seen.add(value.map((m) => m.id).toList());
      }, fireImmediately: true);

      await tester.pump(const Duration(milliseconds: 10));
      await tester.pump(const Duration(seconds: 16));
      await tester.pump(const Duration(milliseconds: 10));

      expect(repo.calls, greaterThan(1));
      expect(seen.first, ['m1']);
      expect(seen.every((ids) => ids.isNotEmpty), isTrue);

      // Stop the 15 s poll timer before the framework checks for leftovers.
      container.dispose();
      await tester.pump();
    },
  );

  testWidgets(
    'lite bracket refreshes immediately on matching match:update socket event',
    (tester) async {
      final repo = _CountingRepository();
      final socket = _FakeMatchSocketService();
      final container = ProviderContainer(
        overrides: [
          tournamentRepositoryProvider.overrideWithValue(repo),
          matchSocketServiceProvider.overrideWithValue(socket),
        ],
      );
      addTearDown(container.dispose);
      final seen = <List<String>>[];
      container.listen(
        liteBracketMatchesWithDivisionProvider((
          tournamentId: 'tour-1',
          divisionId: 'div-1',
        )),
        (_, next) {
          if (next.hasError) {
            fail('Unexpected provider error: ${next.error}\n${next.stackTrace}');
          }
          final value = next.value;
          if (value != null) seen.add(value.map((m) => m.id).toList());
        },
        fireImmediately: true,
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 10));
      await container.read(
        liteBracketMatchesWithDivisionProvider((
          tournamentId: 'tour-1',
          divisionId: 'div-1',
        )).future,
      );
      expect(socket.joinedTournaments, ['tour-1']);
      expect(seen, [
        ['m1'],
      ]);

      // Unrelated tournament / division should be ignored.
      socket.emitMatchUpdate({'tournamentId': 'tour-2', 'divisionId': 'div-1'});
      socket.emitMatchUpdate({'tournamentId': 'tour-1', 'divisionId': 'div-2'});
      await tester.pump(const Duration(milliseconds: 10));
      expect(repo.calls, 1);

      // Matching tournament + division triggers immediate refresh.
      socket.emitMatchUpdate({'tournamentId': 'tour-1', 'divisionId': 'div-1'});
      await tester.pump(const Duration(milliseconds: 10));
      expect(repo.calls, 2);
      expect(seen.last, ['m2']);

      // Payload omitting divisionId also triggers refresh for safety.
      socket.emitMatchUpdate({'tournamentId': 'tour-1'});
      await tester.pump(const Duration(milliseconds: 10));
      expect(repo.calls, 3);
      expect(seen.last, ['m3']);

      container.dispose();
      await tester.pump();
      expect(socket.leftTournaments, ['tour-1']);
    },
  );
}
