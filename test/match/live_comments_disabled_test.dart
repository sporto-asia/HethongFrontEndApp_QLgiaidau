import 'dart:async';

import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/core/di/core_di_providers.dart';
import 'package:app_quanly_giaidau/core/di/socket_providers.dart';
import 'package:app_quanly_giaidau/core/services/dio_client.dart';
import 'package:app_quanly_giaidau/core/services/match_socket_service.dart';
import 'package:app_quanly_giaidau/domain/entities/match.dart';
import 'package:app_quanly_giaidau/domain/entities/tournament.dart';
import 'package:app_quanly_giaidau/domain/services/sport_rule_service.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_notifier.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_state.dart';
import 'package:app_quanly_giaidau/features/match/screens/live_score_screen.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:app_quanly_giaidau/providers/auth_provider.dart';
import 'package:app_quanly_giaidau/providers/match_control_notifier.dart';
import 'package:app_quanly_giaidau/providers/query_providers.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _FakeMatchSocketService extends MatchSocketService {
  int connectCalls = 0;
  String? lastMatchId;
  late final StreamController<Map<String, dynamic>> commentController =
      StreamController<Map<String, dynamic>>.broadcast(
        onListen: () => commentListeners++,
        onCancel: () => commentListeners--,
      );
  late final StreamController<Map<String, dynamic>> cheerController =
      StreamController<Map<String, dynamic>>.broadcast(
        onListen: () => cheerListeners++,
        onCancel: () => cheerListeners--,
      );

  int commentListeners = 0;
  int cheerListeners = 0;

  @override
  Future<void> connect(String? matchId, {bool joinMatch = true}) async {
    connectCalls++;
    lastMatchId = matchId;
  }

  @override
  Stream<Map<String, dynamic>> get onCommentNew => commentController.stream;

  @override
  Stream<Map<String, dynamic>> get onCheerUpdate => cheerController.stream;

  Future<void> disposeFake() async {
    await commentController.close();
    await cheerController.close();
  }
}

class _MockDioClient extends Mock implements DioClient {}

class _MockMatchController extends Mock implements MatchController {}

class _StaticScorePanelNotifier extends ScorePanelNotifier {
  _StaticScorePanelNotifier(super.arg);

  @override
  ScorePanelState build() => ScorePanelState(config: resolveSportConfig(null));
}

class _UnauthenticatedNotifier extends AuthNotifier {
  @override
  AuthState build() => const AuthState();
}

const _tournamentId = 'tournament-comments-test';
const _matchId = 'match-comments-test';

MatchModel _liveMatch() => MatchModel(
  id: _matchId,
  tournamentId: _tournamentId,
  round: 1,
  matchNumber: 1,
  team1Name: 'Đội A',
  team2Name: 'Đội B',
  status: 'live',
  bracketPosition: BracketPosition(round: 1, position: 1),
  updatedAt: DateTime.utc(2026, 1, 1),
);

DioClient _recordingDioClient(List<String> requestedPaths) {
  final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'))
    ..interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requestedPaths.add('${options.method} ${options.path}');
          handler.reject(
            DioException.connectionError(
              requestOptions: options,
              reason: 'test offline',
            ),
          );
        },
      ),
    );
  final client = _MockDioClient();
  when(() => client.dio).thenReturn(dio);
  return client;
}

Future<void> _pumpScreen(
  WidgetTester tester, {
  required _FakeMatchSocketService socket,
  required List<String> requestedPaths,
  bool? commentsEnabled,
}) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        singleMatchProvider.overrideWith(
          (ref, params) => Stream.value(_liveMatch()),
        ),
        matchControllerProvider.overrideWith(
          (ref, arg) => _MockMatchController(),
        ),
        scorePanelNotifierProvider.overrideWith2(_StaticScorePanelNotifier.new),
        dioClientProvider.overrideWithValue(_recordingDioClient(requestedPaths)),
        viewerCountProvider.overrideWith((ref, matchId) => Stream.value(0)),
        tournamentProvider.overrideWith(
          (ref, id) => Stream<Tournament?>.value(null),
        ),
        authProvider.overrideWith(_UnauthenticatedNotifier.new),
        matchSocketServiceProvider.overrideWithValue(socket),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        locale: const Locale('vi'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: commentsEnabled == null
            ? const LiveScoreScreen(
                tournamentId: _tournamentId,
                matchId: _matchId,
                isViewer: true,
              )
            : LiveScoreScreen(
                tournamentId: _tournamentId,
                matchId: _matchId,
                isViewer: true,
                commentsEnabled: commentsEnabled,
              ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  setUpAll(() {
    dotenv.loadFromString(envString: 'API_BASE_URL=https://api.example.test\n');
  });

  testWidgets('kLiveCommentsEnabled defaults to false', (tester) async {
    expect(kLiveCommentsEnabled, isFalse);
  });

  testWidgets(
    'when comments are disabled: connects socket and listens to cheers, but no comment listener or GET comments',
    (tester) async {
      final socket = _FakeMatchSocketService();
      addTearDown(socket.disposeFake);
      final requests = <String>[];

      await _pumpScreen(tester, socket: socket, requestedPaths: requests);

      expect(socket.connectCalls, 1);
      expect(socket.lastMatchId, _matchId);
      expect(socket.cheerListeners, 1);
      expect(socket.commentListeners, 0);
      expect(
        requests.where((r) => r.contains('/comments')),
        isEmpty,
      );
    },
  );

  testWidgets(
    'when comments are enabled: registers comment listener and fetches comments',
    (tester) async {
      final socket = _FakeMatchSocketService();
      addTearDown(socket.disposeFake);
      final requests = <String>[];

      await _pumpScreen(
        tester,
        socket: socket,
        requestedPaths: requests,
        commentsEnabled: true,
      );

      expect(socket.connectCalls, 1);
      expect(socket.cheerListeners, 1);
      expect(socket.commentListeners, 1);
      expect(
        requests,
        contains('GET /matches/$_matchId/comments'),
      );
    },
  );
}
