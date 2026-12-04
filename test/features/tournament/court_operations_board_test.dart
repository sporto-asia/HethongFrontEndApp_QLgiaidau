import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/core/di/repository_providers.dart';
import 'package:app_quanly_giaidau/data/models/match_model.dart';
import 'package:app_quanly_giaidau/domain/entities/match_schedule.dart';
import 'package:app_quanly_giaidau/domain/repositories/match_repository.dart';
import 'package:app_quanly_giaidau/features/tournament/widgets/court_operations_board.dart';
import 'package:app_quanly_giaidau/features/tournament/widgets/tournament_schedule_court_grid.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeMatchRepo implements IMatchRepository {
  List<MatchModel> managedMatches = const [];
  final List<({String matchId, String? courtId, Map<String, dynamic>? matchConfig})>
      scheduleUpdates = [];
  final List<({String matchId, int? expectedRevision})> startedMatches = [];

  @override
  Future<List<MatchModel>> getManagedMatches(
    String tournamentId, {
    String? divisionId,
  }) async =>
      managedMatches;

  @override
  Future<MatchScheduleSnapshot> updateSchedule(
    String tournamentId,
    String matchId, {
    String? courtName,
    String? courtAddress,
    String? courtId,
    String? refereeId,
    DateTime? scheduledAt,
    int? durationMinutes,
    Map<String, dynamic>? matchConfig,
    Set<MatchScheduleField> clear = const {},
  }) async {
    scheduleUpdates.add((
      matchId: matchId,
      courtId: courtId,
      matchConfig: matchConfig,
    ));
    return (scheduledAt: scheduledAt, courtId: courtId, courtName: courtName);
  }

  @override
  Future<void> startMatch(
    String tournamentId,
    String matchId, {
    int? maxScore,
    int? timeLimitMinutes,
    String? refereeName,
    int? expectedRevision,
    bool useLiteParticipantAccess = false,
  }) async {
    startedMatches.add((matchId: matchId, expectedRevision: expectedRevision));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

MatchModel _match({
  required String id,
  String? matchCode,
  int matchNumber = 1,
  String status = 'SCHEDULED',
  String? courtId,
  String? operationsSlot,
  String team1Id = 'p1',
  String team2Id = 'p2',
  String team1Name = 'Team A',
  String team2Name = 'Team B',
  bool isBye = false,
  int? revision = 3,
  String? divisionId = 'div-1',
}) {
  return MatchModel(
    id: id,
    tournamentId: 't-1',
    round: 1,
    matchNumber: matchNumber,
    matchCode: matchCode,
    team1Id: team1Id,
    team2Id: team2Id,
    team1Name: team1Name,
    team2Name: team2Name,
    status: status,
    bracketPosition: const BracketPosition(round: 1, position: 1),
    courtId: courtId,
    operationsSlot: operationsSlot,
    isBye: isBye,
    revision: revision,
    divisionId: divisionId,
    updatedAt: DateTime(2026, 1, 1),
  );
}

Future<void> _pumpBoard(
  WidgetTester tester, {
  required _FakeMatchRepo repo,
  List<ScheduleCourt> courts = const [
    (id: 'c-1', name: 'Sân 1'),
    (id: 'c-2', name: 'Sân 2'),
  ],
  List<MatchModel> matches = const [],
  bool canOperate = true,
  bool canDecide = true,
  bool canEditCourts = true,
  VoidCallback? onConfigureCourts,
  ValueChanged<MatchModel>? onOpenScoreboard,
  Future<void> Function()? onChanged,
}) async {
  tester.view.physicalSize = const Size(1280, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [matchRepositoryProvider.overrideWithValue(repo)],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        locale: const Locale('vi'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: CourtOperationsBoard(
              tournamentId: 't-1',
              courts: courts,
              matches: matches,
              canOperate: canOperate,
              canDecide: canDecide,
              canEditCourts: canEditCourts,
              onConfigureCourts: onConfigureCourts,
              onOpenScoreboard: onOpenScoreboard,
              onChanged: onChanged,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows empty state when no courts and respects canEditCourts', (
    tester,
  ) async {
    final repo = _FakeMatchRepo();
    await _pumpBoard(
      tester,
      repo: repo,
      courts: const [],
      canEditCourts: true,
      onConfigureCourts: () {},
    );
    expect(find.byIcon(Icons.map_outlined), findsOneWidget);
    expect(find.text('Cấu hình sân'), findsOneWidget);

    await _pumpBoard(
      tester,
      repo: repo,
      courts: const [],
      canEditCourts: false,
      onConfigureCourts: () {},
    );
    expect(find.text('Cấu hình sân'), findsNothing);
  });

  testWidgets('classifies free, ready, live courts and prepared slot', (
    tester,
  ) async {
    final repo = _FakeMatchRepo();
    final matches = [
      _match(
        id: 'm-live',
        matchCode: 'A01',
        status: 'ONGOING',
        courtId: 'c-1',
        team1Name: 'Alpha',
        team2Name: 'Beta',
      ),
      _match(
        id: 'm-prep',
        matchCode: 'A02',
        status: 'SCHEDULED',
        courtId: 'c-1',
        operationsSlot: 'PREPARED',
        team1Name: 'Gamma',
        team2Name: 'Delta',
      ),
      _match(
        id: 'm-ready',
        matchCode: 'B01',
        status: 'SCHEDULED',
        courtId: 'c-2',
        operationsSlot: 'PRIMARY',
        team1Name: 'Epsilon',
        team2Name: 'Zeta',
      ),
      _match(
        id: 'm-wait',
        matchCode: 'C01',
        status: 'SCHEDULED',
        team1Name: 'Waiting 1',
        team2Name: 'Waiting 2',
      ),
      _match(
        id: 'm-bye',
        matchCode: 'BYE1',
        status: 'SCHEDULED',
        isBye: true,
        team1Name: 'Bye Team',
        team2Name: 'TBD',
      ),
    ];

    await _pumpBoard(tester, repo: repo, matches: matches);

    expect(find.text('Đang thi đấu'), findsAtLeastNWidgets(1));
    expect(find.text('Chờ bắt đầu'), findsAtLeastNWidgets(1));
    expect(find.text('Chuẩn bị'), findsOneWidget);
    expect(find.text('Nhập điểm'), findsOneWidget);
    expect(find.text('Bắt đầu'), findsOneWidget);
    // Queue shows C01 but not BYE1
    expect(find.text('C01'), findsOneWidget);
    expect(find.text('BYE1'), findsNothing);
  });

  testWidgets('calls match to court via modal after checking managed matches', (
    tester,
  ) async {
    final repo = _FakeMatchRepo();
    final waitingMatch = _match(
      id: 'm-wait',
      matchCode: 'A01',
      status: 'SCHEDULED',
      team1Name: 'Minh',
      team2Name: 'Hoàng',
    );
    repo.managedMatches = [waitingMatch];

    await _pumpBoard(
      tester,
      repo: repo,
      courts: const [(id: 'c-1', name: 'Sân 1')],
      matches: [waitingMatch],
    );

    await tester.tap(find.text('Gọi lên đấu'));
    await tester.pumpAndSettle();

    expect(find.text('Gọi trận lên đấu · Sân 1'), findsOneWidget);
    await tester.tap(find.text('Minh  vs  Hoàng'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Thêm vào sân'));
    await tester.pumpAndSettle();

    expect(repo.scheduleUpdates.length, 1);
    expect(repo.scheduleUpdates.single.matchId, 'm-wait');
    expect(repo.scheduleUpdates.single.courtId, 'c-1');
    expect(
      repo.scheduleUpdates.single.matchConfig?['operationsSlot'],
      'PRIMARY',
    );
  });

  testWidgets('starts ready match with expectedRevision', (tester) async {
    final repo = _FakeMatchRepo();
    final readyMatch = _match(
      id: 'm-ready',
      matchCode: 'B01',
      status: 'SCHEDULED',
      courtId: 'c-1',
      operationsSlot: 'PRIMARY',
      revision: 7,
    );

    await _pumpBoard(
      tester,
      repo: repo,
      courts: const [(id: 'c-1', name: 'Sân 1')],
      matches: [readyMatch],
    );

    await tester.tap(find.text('Bắt đầu'));
    await tester.pumpAndSettle();

    expect(repo.startedMatches.length, 1);
    expect(repo.startedMatches.single.matchId, 'm-ready');
    expect(repo.startedMatches.single.expectedRevision, 7);
  });

  testWidgets('returns scheduled match from court to queue', (tester) async {
    final repo = _FakeMatchRepo();
    final readyMatch = _match(
      id: 'm-ready',
      matchCode: 'B01',
      status: 'SCHEDULED',
      courtId: 'c-1',
      operationsSlot: 'PRIMARY',
    );

    await _pumpBoard(
      tester,
      repo: repo,
      courts: const [(id: 'c-1', name: 'Sân 1')],
      matches: [readyMatch],
    );

    await tester.tap(find.byIcon(Icons.undo_rounded));
    await tester.pumpAndSettle();

    expect(repo.scheduleUpdates.length, 1);
    expect(repo.scheduleUpdates.single.matchId, 'm-ready');
    expect(repo.scheduleUpdates.single.matchConfig?['operationsSlot'], isNull);
  });
}
