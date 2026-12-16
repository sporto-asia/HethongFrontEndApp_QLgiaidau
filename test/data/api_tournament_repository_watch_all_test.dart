import 'dart:async';
import 'dart:convert';

import 'package:app_quanly_giaidau/core/services/dio_client.dart';
import 'package:app_quanly_giaidau/core/services/token_manager.dart';
import 'package:app_quanly_giaidau/data/repositories/api/api_tournament_repository.dart';
import 'package:app_quanly_giaidau/domain/entities/tournament.dart';
import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoTokenManager extends TokenManager {
  @override
  Future<String?> getAccessToken() async => null;
}

Map<String, dynamic> _tournamentJson(String id, {String? name}) => {
  'id': id,
  'name': name ?? 'Giải $id',
  'status': 'UPCOMING',
  'sport': 'pickleball',
  'format': 'single',
  'bracketType': 'elimination',
  'creatorId': 'u-1',
  'adminToken': '',
  'refereeToken': '',
  'viewerToken': '',
  'createdAt': '2026-10-01T00:00:00.000Z',
  'updatedAt': '2026-10-01T00:00:00.000Z',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    dotenv.loadFromString(
      envString:
          'API_BASE_URL=https://api.example.test/api/v1\nAPP_API_KEY=fixture',
    );
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'watchAll emits page 1 immediately before page 2 finishes',
    () async {
      final page2Gate = Completer<void>();
      final page1Items = [
        for (var i = 1; i <= 50; i++) _tournamentJson('p1-$i'),
      ];
      final page2Items = [_tournamentJson('p2-1')];

      final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test/api/v1'))
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) async {
              if (options.path == '/tournaments/public') {
                final cursor = options.queryParameters['cursor'];
                if (cursor == null) {
                  handler.resolve(
                    Response<dynamic>(
                      requestOptions: options,
                      statusCode: 200,
                      data: {
                        'data': page1Items,
                        'meta': {'nextCursor': 'c2', 'hasMore': true},
                      },
                    ),
                  );
                  return;
                }
                await page2Gate.future;
                handler.resolve(
                  Response<dynamic>(
                    requestOptions: options,
                    statusCode: 200,
                    data: {
                      'data': page2Items,
                      'meta': {'nextCursor': null, 'hasMore': false},
                    },
                  ),
                );
                return;
              }
              handler.resolve(
                Response<dynamic>(
                  requestOptions: options,
                  statusCode: 200,
                  data: const {'data': []},
                ),
              );
            },
          ),
        );

      final repo = ApiTournamentRepository(
        DioClient(tokenManager: _NoTokenManager(), dio: dio),
      );

      final emissions = <List<Tournament>>[];
      final sub = repo.watchAll().listen(emissions.add);
      addTearDown(() => unawaited(sub.cancel()));

      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(emissions.length, 1);
      expect(emissions.first.length, 50);
      expect(emissions.first.first.id, 'p1-1');

      page2Gate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(emissions.length, 2);
      expect(emissions[1].length, 51);
      expect(emissions[1].last.id, 'p2-1');
    },
  );

  test(
    'watchAll emits cached tournaments immediately then refreshes from network',
    () async {
      final cachedJson = [_tournamentJson('cached-1', name: 'Giải Cached')];
      SharedPreferences.setMockInitialValues({
        'cached_public_tournaments_v1': jsonEncode(cachedJson),
      });

      final networkGate = Completer<void>();
      final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test/api/v1'))
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) async {
              if (options.path == '/tournaments/public') {
                await networkGate.future;
                handler.resolve(
                  Response<dynamic>(
                    requestOptions: options,
                    statusCode: 200,
                    data: {
                      'data': [_tournamentJson('fresh-1', name: 'Giải Mới')],
                      'meta': {'nextCursor': null, 'hasMore': false},
                    },
                  ),
                );
                return;
              }
              handler.resolve(
                Response<dynamic>(
                  requestOptions: options,
                  statusCode: 200,
                  data: const {'data': []},
                ),
              );
            },
          ),
        );

      final repo = ApiTournamentRepository(
        DioClient(tokenManager: _NoTokenManager(), dio: dio),
      );

      final emissions = <List<Tournament>>[];
      final sub = repo.watchAll().listen(emissions.add);
      addTearDown(() => unawaited(sub.cancel()));

      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(emissions.length, 1);
      expect(emissions.first.map((t) => t.id), ['cached-1']);

      networkGate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(emissions.length, 2);
      expect(emissions[1].map((t) => t.id), ['fresh-1']);
    },
  );
}
