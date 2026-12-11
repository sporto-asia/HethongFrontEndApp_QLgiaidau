import 'package:app_quanly_giaidau/core/services/app_logger.dart';
import 'dart:ui';

import 'package:app_quanly_giaidau/core/services/dio_client.dart';
import 'package:app_quanly_giaidau/core/utils/json_parser.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:app_quanly_giaidau/data/models/token_model.dart';
import 'package:app_quanly_giaidau/domain/repositories/token_repository.dart';

class ApiTokenRepository implements ITokenRepository {
  static const _log = AppLogger('ApiTokenRepo');
  final DioClient _dioClient;

  ApiTokenRepository(this._dioClient);

  AppLocalizations get _l10n =>
      lookupAppLocalizations(PlatformDispatcher.instance.locale);

  @override
  Future<TokenModel> createToken({
    required String code,
    required String role,
    required String tournamentId,
  }) async {
    // Mobile không trực tiếp tạo token, vai trò này thuộc về Web.
    throw UnimplementedError(_l10n.tokenCreateUnsupported);
  }

  @override
  Future<void> createTokensForTournament({
    required String tournamentId,
    required String adminToken,
    required String refereeToken,
    required String viewerToken,
  }) async {
    throw UnimplementedError(_l10n.tokenCreateTournamentUnsupported);
  }

  @override
  Future<TokenModel?> validateToken(String code) async {
    _log.info('Validating token via API: $code');
    try {
      String cleanCode = code.toUpperCase().trim();
      String requestedRole = 'viewer';
      if (cleanCode.startsWith('ADM-')) {
        requestedRole = 'admin';
        cleanCode = cleanCode.replaceFirst('ADM-', '');
      } else if (cleanCode.startsWith('REF-')) {
        requestedRole = 'referee';
        cleanCode = cleanCode.replaceFirst('REF-', '');
      }

      final response = await _dioClient.dio.get('/tournaments/join/$cleanCode');
      if (response.statusCode == 200) {
        final data = _responseData(response.data);
        final tournamentId = JsonParser.parseString(data?['id']);
        if (data != null && tournamentId != null) {
          // Giao diện API trả về thông tin giải đấu.
          // Để map tương thích với cấu trúc TokenModel cũ, ta xác định vai trò của code.
          String role = requestedRole;
          if (role == 'viewer') {
            if (code.toUpperCase().startsWith('ADM') ||
                code == data['adminToken']) {
              role = 'admin';
            } else if (code.toUpperCase().startsWith('REF') ||
                code == data['refereeToken']) {
              role = 'referee';
            }
          }

          return TokenModel(
            id: code.toUpperCase().trim(),
            code: code.toUpperCase().trim(),
            role: role,
            tournamentId: tournamentId,
            isActive: true,
            createdAt: DateTime.now(),
          );
        }
      }
      return null;
    } catch (e, stack) {
      _log.error('Error validating token via API', e, stack);
      rethrow;
    }
  }

  @override
  Stream<TokenModel?> watchToken(String code) {
    // Mobile app currently polls token state through the backend flow.
    // Nếu token bị hủy hoặc thay đổi, interceptor 401 của Dio sẽ bắt và xử lý logout.
    return Stream.value(
      TokenModel(
        id: code,
        code: code,
        role: code.toUpperCase().startsWith('ADM')
            ? 'admin'
            : (code.toUpperCase().startsWith('REF') ? 'referee' : 'viewer'),
        tournamentId: '',
        isActive: true,
        createdAt: DateTime.now(),
      ),
    );
  }

  @override
  Future<List<TokenModel>> getTokensByTournament(String tournamentId) async {
    try {
      final response = await _dioClient.dio.get('/tournaments/$tournamentId');
      if (response.statusCode == 200) {
        final data = _responseData(response.data);
        if (data != null) {
          final adminToken =
              JsonParser.parseString(data['adminToken']) ?? 'ADM-$tournamentId';
          final refereeToken =
              JsonParser.parseString(data['refereeToken']) ??
              'REF-$tournamentId';
          final viewerToken =
              JsonParser.parseString(data['viewerToken']) ??
              'VWR-$tournamentId';
          return [
            TokenModel(
              id: adminToken,
              code: adminToken,
              role: 'admin',
              tournamentId: tournamentId,
              isActive: true,
              createdAt: DateTime.now(),
            ),
            TokenModel(
              id: refereeToken,
              code: refereeToken,
              role: 'referee',
              tournamentId: tournamentId,
              isActive: true,
              createdAt: DateTime.now(),
            ),
            TokenModel(
              id: viewerToken,
              code: viewerToken,
              role: 'viewer',
              tournamentId: tournamentId,
              isActive: true,
              createdAt: DateTime.now(),
            ),
          ];
        }
      }
      return [];
    } catch (e, stack) {
      _log.error('Error getting tokens by tournament via API', e, stack);
      return [];
    }
  }

  @override
  Future<void> deactivateToken(String tokenId) async {
    throw UnimplementedError(_l10n.tokenDeactivateUnsupported);
  }

  @override
  Future<String> regenerateToken({
    required String tournamentId,
    required String role,
    required String newCode,
  }) async {
    _log.info('Requesting token regeneration for role: $role');
    final response = await _dioClient.dio.post(
      '/tournaments/$tournamentId/regenerate-invite',
    );
    if (response.statusCode == 200) {
      final data = _responseData(response.data);
      if (data == null) throw Exception(_l10n.tokenRegenerateApiFailed);
      final key = switch (role) {
        'admin' => 'adminToken',
        'referee' => 'refereeToken',
        _ => 'viewerToken',
      };
      return JsonParser.parseString(data[key]) ?? newCode;
    }
    throw Exception(_l10n.tokenRegenerateApiFailed);
  }

  @override
  Future<void> deleteTokensByTournament(String tournamentId) async {
    _log.info('Backend mới không có token riêng — bỏ qua');
  }

  /// `response.data['data']` dạng Map, hoặc `null` khi response lệch shape.
  static Map<String, dynamic>? _responseData(Object? body) =>
      JsonParser.parseMap(JsonParser.parseMap(body)?['data']);
}
