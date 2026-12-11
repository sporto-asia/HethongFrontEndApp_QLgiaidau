// Backend trả lệch kiểu không được làm model/repository ném TypeError.
// Change: ep-kieu-json-an-toan.

import 'package:app_quanly_giaidau/core/services/dio_client.dart';
import 'package:app_quanly_giaidau/core/services/match_socket_service.dart';
import 'package:app_quanly_giaidau/core/services/token_manager.dart';
import 'package:app_quanly_giaidau/data/models/community_invite_model.dart';
import 'package:app_quanly_giaidau/data/models/community_tournament_model.dart';
import 'package:app_quanly_giaidau/data/models/payment_model.dart';
import 'package:app_quanly_giaidau/data/repositories/api/api_match_repository.dart';
import 'package:app_quanly_giaidau/data/repositories/api/api_payment_repository.dart';
import 'package:app_quanly_giaidau/data/repositories/api/api_token_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _baseUrl = 'https://api.example.test/api/v1';

class _NoTokenManager extends TokenManager {
  @override
  Future<String?> getAccessToken() async => null;
}

class _UnusedMatchSocketService implements MatchSocketService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// DioClient trả [body] cho mọi request.
DioClient _clientReturning(Object? body) {
  final dio = Dio(BaseOptions(baseUrl: _baseUrl));
  final client = DioClient(tokenManager: _NoTokenManager(), dio: dio);
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) => handler.resolve(
        Response<dynamic>(
          requestOptions: options,
          statusCode: 200,
          data: body,
        ),
      ),
    ),
  );
  return client;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  dotenv.loadFromString(envString: 'API_BASE_URL=$_baseUrl');

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('CommunityInviteModel.fromJson', () {
    test('prefers nested community and reads numeric ids', () {
      final invite = CommunityInviteModel.fromJson({
        'id': 12,
        'communityName': 'Flat',
        'community': {'id': 3, 'name': 'Nested', 'logoUrl': 'logo.png'},
        'inviter': {'fullName': 'An'},
      });

      expect(invite.id, '12');
      expect(invite.communityId, '3');
      expect(invite.communityName, 'Nested');
      expect(invite.communityLogoUrl, 'logo.png');
      expect(invite.inviterName, 'An');
    });

    test('uses flat fields and defaults when nested data is missing', () {
      final invite = CommunityInviteModel.fromJson({
        'communityName': 'Flat',
        'community': 'c-1',
        'inviter': 7,
      });

      expect(invite.id, '');
      expect(invite.communityId, '');
      expect(invite.communityName, 'Flat');
      expect(invite.inviterName, '');
      expect(invite.role, 'MEMBER');
      expect(invite.status, 'PENDING');
    });
  });

  group('PaymentModel.fromJson', () {
    test('parses dates without converting to local time', () {
      final payment = PaymentModel.fromJson({
        'id': 'p1',
        'amount': 100000,
        'createdAt': '2026-12-10T07:00:00Z',
        'payment': {'paidAt': '2026-12-10T08:00:00Z'},
      });

      expect(payment.createdAt, DateTime.utc(2026, 12, 10, 7));
      expect(payment.createdAt.isUtc, isTrue);
      expect(payment.completedAt, DateTime.utc(2026, 12, 10, 8));
    });

    test('does not throw on invalid or non-string dates', () {
      final payment = PaymentModel.fromJson({
        'id': 'p1',
        'createdAt': 'not-a-date',
        'completedAt': 12345,
      });

      expect(payment.createdAt, isA<DateTime>());
      expect(payment.completedAt, isNull);
    });
  });

  test('CommunityTournamentModel reads numeric name as text', () {
    final model = CommunityTournamentModel.fromJson({'id': 't1', 'name': 2026});
    expect(model.name, '2026');
  });

  group('PaymentRepository', () {
    test('skips non-map items in the payment list', () async {
      final repo = PaymentRepository(
        _clientReturning({
          'data': [
            {'id': 'p1', 'amount': 1},
            null,
            'bad',
            {'id': 'p2', 'amount': 2},
          ],
        }),
      );

      final payments = await repo.getMyPayments();

      expect(payments.map((p) => p.id), ['p1', 'p2']);
    });

    test('returns empty list when data is not a list', () async {
      final repo = PaymentRepository(_clientReturning({'data': 'oops'}));

      expect(await repo.getMyPayments(), isEmpty);
      expect(await repo.getPaymentById('p1'), isNull);
    });
  });

  group('ApiTokenRepository', () {
    test('validateToken accepts a numeric tournament id', () async {
      final repo = ApiTokenRepository(
        _clientReturning({
          'data': {'id': 15},
        }),
      );

      final token = await repo.validateToken('ABC123');

      expect(token, isNotNull);
      expect(token!.tournamentId, '15');
    });

    test('validateToken returns null when the id is missing', () async {
      final repo = ApiTokenRepository(_clientReturning({'data': {}}));

      expect(await repo.validateToken('ABC123'), isNull);
    });

    test('getTokensByTournament falls back for non-string tokens', () async {
      final repo = ApiTokenRepository(
        _clientReturning({
          'data': {'adminToken': 'ADM-X', 'refereeToken': 99},
        }),
      );

      final tokens = await repo.getTokensByTournament('t1');

      expect(tokens.map((t) => t.code), ['ADM-X', '99', 'VWR-t1']);
    });
  });

  test('ApiMatchRepository maps numeric ids and text bools', () async {
    final repo = ApiMatchRepository(
      _clientReturning({
        'data': [
          {
            'id': 'm1',
            'status': 'SCHEDULED',
            'roundNumber': 2.0,
            'matchOrder': '4',
            'winnerId': 7,
            'isBye': 'true',
            'revision': 3.0,
          },
        ],
        'meta': {'total': 1, 'hasMore': false},
      }),
      _UnusedMatchSocketService(),
    );

    final page = await repo.getPublicMatchesPaged();
    final match = page.matches.single;

    expect(match.round, 2);
    expect(match.matchNumber, 4);
    expect(match.bracketPosition.position, 4);
    expect(match.winnerId, '7');
    expect(match.isBye, isTrue);
    expect(match.revision, 3);
  });
}
