import 'package:app_quanly_giaidau/core/services/dio_client.dart';
import 'package:app_quanly_giaidau/core/services/token_manager.dart';
import 'package:app_quanly_giaidau/data/repositories/api/api_tournament_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoTokenManager extends TokenManager {
  @override
  Future<String?> getAccessToken() async => null;
}

ApiTournamentRepository _buildRepository({
  required int statusCode,
  required dynamic body,
}) {
  final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test/api/v1'))
    ..interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (options.path == '/tournaments/workspace/me/latest-referee') {
            if (statusCode >= 400) {
              handler.reject(
                DioException(
                  requestOptions: options,
                  response: Response<dynamic>(
                    requestOptions: options,
                    statusCode: statusCode,
                    data: body,
                  ),
                  type: DioExceptionType.badResponse,
                ),
              );
              return;
            }
            handler.resolve(
              Response<dynamic>(
                requestOptions: options,
                statusCode: statusCode,
                data: body,
              ),
            );
            return;
          }
          handler.resolve(
            Response<dynamic>(
              requestOptions: options,
              statusCode: 200,
              data: <String, dynamic>{},
            ),
          );
        },
      ),
    );
  return ApiTournamentRepository(
    DioClient(tokenManager: _NoTokenManager(), dio: dio),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    dotenv.loadFromString(
      envString:
          'API_BASE_URL=https://api.example.test/api/v1\nAPP_API_KEY=fixture',
    );
    SharedPreferences.setMockInitialValues({});
  });

  group('ApiTournamentRepository.getLatestRefereeTournament', () {
    test('parses active tournament payload', () async {
      final repo = _buildRepository(
        statusCode: 200,
        body: {
          'data': {
            'refereeId': 'ref-1',
            'tournamentId': 'tour-99',
            'tournamentName': 'Giải Pickleball Mùa Thu',
            'tournamentStatus': 'ONGOING',
            'bannerUrl': 'https://cdn.example.test/banner.png',
            'sport': 'PICKLEBALL',
            'assignedAt': '2026-12-16T03:00:00.000Z',
            'acceptedAt': '2026-12-16T03:05:00.000Z',
          },
        },
      );

      final result = await repo.getLatestRefereeTournament();
      expect(result, isNotNull);
      expect(result!.tournamentId, 'tour-99');
      expect(result.tournamentName, 'Giải Pickleball Mùa Thu');
      expect(result.bannerUrl, 'https://cdn.example.test/banner.png');
      expect(result.sport, 'PICKLEBALL');
      expect(result.isActive, isTrue);
    });

    test('returns null when data is null', () async {
      final repo = _buildRepository(statusCode: 200, body: {'data': null});
      final result = await repo.getLatestRefereeTournament();
      expect(result, isNull);
    });

    for (final status in ['COMPLETED', 'CANCELLED', 'DRAFT', 'PENDING']) {
      test('filters out inactive status $status', () async {
        final repo = _buildRepository(
          statusCode: 200,
          body: {
            'data': {
              'refereeId': 'ref-1',
              'tournamentId': 'tour-99',
              'tournamentName': 'Giải cũ',
              'tournamentStatus': status,
            },
          },
        );
        final result = await repo.getLatestRefereeTournament();
        expect(result, isNull);
      });
    }

    test('returns null gracefully on 404', () async {
      final repo = _buildRepository(
        statusCode: 404,
        body: {'message': 'Not found'},
      );
      final result = await repo.getLatestRefereeTournament();
      expect(result, isNull);
    });
  });
}
