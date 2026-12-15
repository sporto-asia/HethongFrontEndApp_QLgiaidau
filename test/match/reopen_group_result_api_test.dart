import 'package:app_quanly_giaidau/core/services/dio_client.dart';
import 'package:app_quanly_giaidau/core/services/match_socket_service.dart';
import 'package:app_quanly_giaidau/data/repositories/api/api_match_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockDioClient extends Mock implements DioClient {}

class _MockMatchSocketService extends Mock implements MatchSocketService {}

void main() {
  test('ApiMatchRepository.reopenGroupResult calls POST /matches/:id/reopen-group-result', () async {
    final recorded = <({String method, String path})>[];
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'))
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            recorded.add((method: options.method, path: options.path));
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {'status': 'success'},
              ),
            );
          },
        ),
      );
    final client = _MockDioClient();
    when(() => client.dio).thenReturn(dio);

    final repo = ApiMatchRepository(client, _MockMatchSocketService());
    await repo.reopenGroupResult('match-42');

    expect(recorded, [(method: 'POST', path: '/matches/match-42/reopen-group-result')]);
  });
}
