import 'dart:async';

import 'package:app_quanly_giaidau/core/services/dio_client.dart';
import 'package:app_quanly_giaidau/core/services/match_socket_service.dart';
import 'package:app_quanly_giaidau/core/services/token_manager.dart';
import 'package:app_quanly_giaidau/data/models/match_model.dart';
import 'package:app_quanly_giaidau/data/repositories/api/api_match_repository.dart';
import 'package:app_quanly_giaidau/domain/services/sport_rule_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoTokenManager extends TokenManager {
  @override
  Future<String?> getAccessToken() async => null;
}

class _FakeSocket implements MatchSocketService {
  final scores = StreamController<Map<String, dynamic>>.broadcast();

  @override
  Stream<Map<String, dynamic>> get onScoreUpdate => scores.stream;

  @override
  Stream<Map<String, dynamic>> get onOverlayVisibility => const Stream.empty();

  @override
  Stream<Map<String, dynamic>> get onMatchStatus => const Stream.empty();

  @override
  Stream<Map<String, dynamic>> get onTournamentMatchUpdate =>
      const Stream.empty();

  @override
  Stream<Map<String, dynamic>> get onScoreboardVisibility =>
      const Stream.empty();

  @override
  Future<void> connect(String? matchId, {bool joinMatch = true}) async {}

  @override
  void leave(String matchId) {}

  @override
  void leaveTournament(String tournamentId) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Tennis BO3 at tournament level, round 1 played as one set.
const _tournamentRules = {
  'kind': 'TENNIS',
  'scoringModel': 'TENNIS_SET',
  'setsToWin': 2,
  'scoring': {'setsToWin': 2},
};

Map<String, dynamic> _matchJson() => {
  'id': 'match-1',
  'tournamentId': 'tournament-1',
  'roundNumber': 1,
  'status': 'LIVE',
  'sportKey': 'tennis',
  'updatedAt': '2026-12-17T08:00:00Z',
  'sportRules': _tournamentRules,
  'stage': {
    'roundConfig': {
      'rounds': {
        '1': {'bestOf': 1},
      },
    },
  },
};

int _setsToWin(MatchModel match) =>
    resolveSportConfig(match.sportRules, SportRuleKind.tennis).setsToWin;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  dotenv.loadFromString(
    envString: 'API_BASE_URL=https://api.example.test/api/v1',
  );
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // TC-APP-SETS-05: a socket event carrying matchConfig (for example after the
  // Lite scoring choice) but no stage must keep the round set count.
  for (final withMatchConfig in [true, false]) {
    test('socket event (matchConfig: $withMatchConfig) keeps BO1', () async {
      final socket = _FakeSocket();
      final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test/api/v1'))
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) => handler.resolve(
              Response<dynamic>(
                requestOptions: options,
                statusCode: 200,
                data: {'data': _matchJson(), 'meta': {}},
              ),
            ),
          ),
        );
      final repository = ApiMatchRepository(
        DioClient(tokenManager: _NoTokenManager(), dio: dio),
        socket,
      );
      final first = Completer<MatchModel>();
      final emitted = <MatchModel>[];
      final sub = repository.watchMatch('tournament-1', 'match-1').listen((m) {
        if (m == null) return;
        emitted.add(m);
        if (!first.isCompleted) first.complete(m);
      });
      addTearDown(sub.cancel);
      expect(_setsToWin(await first.future), 1);

      socket.scores.add({
        'id': 'match-1',
        'tournamentId': 'tournament-1',
        'status': 'LIVE',
        'sportRules': _tournamentRules,
        'scoreDetails': {'sets': const []},
        if (withMatchConfig) 'matchConfig': {'durationMinutes': 30},
      });
      await Future<void>.delayed(Duration.zero);
      expect(emitted.length, greaterThan(1));
      expect(_setsToWin(emitted.last), 1);
    });
  }
}
