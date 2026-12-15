import 'package:app_quanly_giaidau/data/models/match_recording_catalog_model.dart';
import 'package:app_quanly_giaidau/domain/entities/match.dart';
import 'package:app_quanly_giaidau/domain/entities/tournament.dart';
import 'package:app_quanly_giaidau/features/tournament/screens/referee_desk_screen.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:app_quanly_giaidau/providers/query_providers.dart';
import 'package:app_quanly_giaidau/providers/tournament_match_livestreams_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Tournament _tournament() => Tournament(
  id: 't1',
  name: 'Giải Tennis Khang An',
  sport: 'tennis',
  status: 'ONGOING',
  format: 'KNOCKOUT',
  bracketType: 'SINGLE_ELIMINATION',
  adminToken: 'ADM-1',
  refereeToken: 'REF-1',
  viewerToken: 'VIEW-1',
  maxTeams: 16,
  creatorId: 'u1',
  createdAt: DateTime(2026, 12, 1),
  updatedAt: DateTime(2026, 12, 1),
);

MatchModel _match({
  required String id,
  required String status,
  required String team1,
  required String team2,
  String? courtId,
  String? courtName,
  String? operationsSlot,
  String? refereeName,
  DateTime? scheduledTime,
  int round = 1,
  int matchOrder = 1,
  int score1 = 0,
  DateTime? updatedAt,
}) => MatchModel(
  id: id,
  tournamentId: 't1',
  round: round,
  matchNumber: matchOrder,
  team1Id: '${id}_1',
  team2Id: '${id}_2',
  team1Name: team1,
  team2Name: team2,
  courtId: courtId,
  courtName: courtName,
  operationsSlot: operationsSlot,
  refereeName: refereeName,
  scheduledTime: scheduledTime,
  score1: score1,
  status: status,
  bracketPosition: BracketPosition(round: round, position: matchOrder),
  updatedAt: updatedAt ?? DateTime.utc(2026, 12, 1),
);

Widget _buildApp(
  List<MatchModel> matches, {
  Map<String, MatchLivestreamSummary> livestreams = const {},
}) {
  return ProviderScope(
    overrides: [
      tournamentProvider('t1').overrideWith((ref) => Stream.value(_tournament())),
      tournamentDivisionsProvider('t1').overrideWith((ref) async => const []),
      managedMatchesWithDivisionProvider((
        tournamentId: 't1',
        divisionId: null,
      )).overrideWith((ref) => Stream.value(matches)),
      tournamentMatchLivestreamsProvider(
        't1',
      ).overrideWithBuild((ref, notifier) => livestreams),
    ],
    child: MaterialApp(
      locale: const Locale('vi'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const RefereeDeskScreen(tournamentId: 't1'),
    ),
  );
}

void main() {
  testWidgets('shows live and upcoming matches with NHẬP TỈ SỐ button', (
    tester,
  ) async {
    final matches = [
      _match(
        id: 'm_live',
        status: 'ONGOING',
        team1: 'Nguyễn Văn A',
        team2: 'Trần Văn B',
        courtName: 'Sân 1',
      ),
      _match(
        id: 'm_up',
        status: 'SCHEDULED',
        team1: 'Lê Văn C',
        team2: 'Phạm Văn D',
        courtName: 'Sân 2',
      ),
      _match(
        id: 'm_done',
        status: 'COMPLETED',
        team1: 'Hoàng Văn E',
        team2: 'Đỗ Văn F',
      ),
    ];

    await tester.pumpWidget(_buildApp(matches));
    await tester.pumpAndSettle();

    // Defaults to live tab when at least one live match exists.
    expect(find.text('Nguyễn Văn A'), findsOneWidget);
    expect(find.text('NHẬP TỈ SỐ'), findsOneWidget);
    expect(find.text('Lê Văn C'), findsNothing);

    // Switch to upcoming tab.
    await tester.tap(find.text('Sắp diễn ra (1)'));
    await tester.pumpAndSettle();

    expect(find.text('Lê Văn C'), findsOneWidget);
    expect(find.text('NHẬP TỈ SỐ'), findsOneWidget);
    expect(find.text('Nguyễn Văn A'), findsNothing);

    // Search filters across upcoming matches.
    await tester.enterText(find.byType(TextField), 'Sân 2');
    await tester.pumpAndSettle();
    expect(find.text('Lê Văn C'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Sân 99');
    await tester.pumpAndSettle();
    expect(find.text('Không có trận phù hợp'), findsOneWidget);
  });

  test('isMatchActivelyScored detects ongoing matches with scoring signals', () {
    final now = DateTime.utc(2026, 12, 1, 12, 0);
    expect(
      isMatchActivelyScored(
        _match(id: 's1', status: 'SCHEDULED', team1: 'A', team2: 'B'),
        now: now,
      ),
      isFalse,
    );
    expect(
      isMatchActivelyScored(
        _match(
          id: 'c1',
          status: 'COMPLETED',
          team1: 'A',
          team2: 'B',
          score1: 2,
        ),
        now: now,
      ),
      isFalse,
    );
    expect(
      isMatchActivelyScored(
        _match(
          id: 'l1',
          status: 'ONGOING',
          team1: 'A',
          team2: 'B',
          score1: 1,
        ),
        now: now,
      ),
      isTrue,
    );
    expect(
      isMatchActivelyScored(
        _match(
          id: 'l2',
          status: 'ONGOING',
          team1: 'A',
          team2: 'B',
          refereeName: 'Trọng tài Hùng',
        ),
        now: now,
      ),
      isTrue,
    );
    expect(
      isMatchActivelyScored(
        _match(
          id: 'l3',
          status: 'ONGOING',
          team1: 'A',
          team2: 'B',
          updatedAt: DateTime.utc(2026, 12, 1, 11, 58),
        ),
        now: now,
      ),
      isTrue,
    );
  });

  testWidgets('hides active scoring badge on live match card', (
    tester,
  ) async {
    await tester.pumpWidget(
      _buildApp([
        _match(
          id: 'm_scoring',
          status: 'ONGOING',
          team1: 'Đội 1',
          team2: 'Đội 2',
          refereeName: 'Trọng tài Minh',
        ),
      ]),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('referee-desk-scoring-badge-m_scoring')),
      findsNothing,
    );
    expect(find.text('Đang có người chấm • Trọng tài Minh'), findsNothing);
  });

  test('MatchModel.fromJson parses operationsSlot', () {
    final m1 = MatchModel.fromJson({
      'round': 1,
      'matchNumber': 1,
      'operationsSlot': 'PRIMARY',
      'updatedAt': '2026-12-01T10:00:00Z',
    }, 'm1');
    final m2 = MatchModel.fromJson({
      'round': 1,
      'matchNumber': 2,
      'operations_slot': 'PREPARED',
      'updatedAt': '2026-12-01T10:00:00Z',
    }, 'm2');
    final m3 = MatchModel.fromJson({
      'round': 1,
      'matchNumber': 3,
      'matchConfig': {'operationsSlot': 'PREPARED'},
      'updatedAt': '2026-12-01T10:00:00Z',
    }, 'm3');
    expect(m1.operationsSlot, 'PRIMARY');
    expect(m2.operationsSlot, 'PREPARED');
    expect(m3.operationsSlot, 'PREPARED');
  });

  test('compareNaturalCourtNames orders Sân 1, Sân 2, Sân 10 naturally', () {
    final names = ['Sân 10', 'Sân 2', 'Sân 1', 'Sân 11'];
    names.sort(compareNaturalCourtNames);
    expect(names, ['Sân 1', 'Sân 2', 'Sân 10', 'Sân 11']);
  });

  test('compareUpcomingRefereeMatches sorts by 4 tiers and tie-breakers', () {
    final t9 = DateTime.utc(2026, 12, 1, 9, 0);
    final t10 = DateTime.utc(2026, 12, 1, 10, 0);

    final matches = [
      // Tier 4: unassigned, later time
      _match(
        id: 't4_b',
        status: 'SCHEDULED',
        team1: 'T4B',
        team2: 'X',
        scheduledTime: t10,
        round: 1,
        matchOrder: 1,
      ),
      // Tier 4: unassigned, earlier time, round 2
      _match(
        id: 't4_a2',
        status: 'SCHEDULED',
        team1: 'T4A2',
        team2: 'X',
        scheduledTime: t9,
        round: 2,
        matchOrder: 1,
      ),
      // Tier 4: unassigned, earlier time, round 1
      _match(
        id: 't4_a1',
        status: 'SCHEDULED',
        team1: 'T4A1',
        team2: 'X',
        scheduledTime: t9,
        round: 1,
        matchOrder: 2,
      ),
      // Tier 3: assigned without operationsSlot (e.g., Lite or manual)
      _match(
        id: 't3_s10',
        status: 'SCHEDULED',
        team1: 'T3S10',
        team2: 'X',
        courtName: 'Sân 10',
        scheduledTime: t9,
      ),
      _match(
        id: 't3_s2',
        status: 'SCHEDULED',
        team1: 'T3S2',
        team2: 'X',
        courtName: 'Sân 2',
        scheduledTime: t10,
      ),
      // Tier 2: PREPARED
      _match(
        id: 't2_s2',
        status: 'SCHEDULED',
        team1: 'T2S2',
        team2: 'X',
        courtId: 'c2',
        courtName: 'Sân 2',
        operationsSlot: 'PREPARED',
      ),
      // Tier 1: PRIMARY
      _match(
        id: 't1_s10',
        status: 'SCHEDULED',
        team1: 'T1S10',
        team2: 'X',
        courtId: 'c10',
        courtName: 'Sân 10',
        operationsSlot: 'PRIMARY',
      ),
      _match(
        id: 't1_s2',
        status: 'SCHEDULED',
        team1: 'T1S2',
        team2: 'X',
        courtId: 'c2',
        courtName: 'Sân 2',
        operationsSlot: 'PRIMARY',
      ),
    ];

    matches.sort(compareUpcomingRefereeMatches);
    expect(matches.map((m) => m.id).toList(), [
      't1_s2',
      't1_s10',
      't2_s2',
      't3_s2',
      't3_s10',
      't4_a1',
      't4_a2',
      't4_b',
    ]);
  });

  testWidgets('displays court chips, court badges, and sorted upcoming list', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final matches = [
      _match(
        id: 'm_live_1',
        status: 'ONGOING',
        team1: 'Live Sân 1',
        team2: 'Opp 1',
        courtId: 'c1',
        courtName: 'Sân 1',
      ),
      _match(
        id: 'm_up_wait',
        status: 'SCHEDULED',
        team1: 'Đợi xếp sân',
        team2: 'Opp W',
      ),
      _match(
        id: 'm_up_prep',
        status: 'SCHEDULED',
        team1: 'Trận kế Sân 1',
        team2: 'Opp P',
        courtId: 'c1',
        courtName: 'Sân 1',
        operationsSlot: 'PREPARED',
      ),
      _match(
        id: 'm_up_prim',
        status: 'SCHEDULED',
        team1: 'Sẵn sàng Sân 10',
        team2: 'Opp R',
        courtId: 'c10',
        courtName: 'Sân 10',
        operationsSlot: 'PRIMARY',
      ),
    ];

    await tester.pumpWidget(_buildApp(matches));
    await tester.pumpAndSettle();

    // Court dropdown button is shown next to search bar.
    final dropdown = find.byKey(const ValueKey('referee-desk-court-dropdown'));
    expect(dropdown, findsOneWidget);

    // Open dropdown -> select Sân 1 -> stays on Đang đấu tab & filters to Sân 1.
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    expect(find.text('Sân 10'), findsOneWidget);
    await tester.tap(find.text('Sân 1').last);
    await tester.pumpAndSettle();

    expect(find.text('Live Sân 1'), findsOneWidget);
    expect(find.text('Sắp diễn ra (1)'), findsOneWidget);

    // Switch to Sắp diễn ra -> shows only Sân 1's upcoming match.
    await tester.tap(find.text('Sắp diễn ra (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Trận kế Sân 1'), findsOneWidget);
    expect(find.text('Sân 1 · Trận kế'), findsOneWidget);

    // While on Sắp diễn ra, select Sân 10 -> stays on Sắp diễn ra (no tab jump).
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    expect(find.text('Chưa xếp sân'), findsNothing);
    await tester.tap(find.text('Sân 10').last);
    await tester.pumpAndSettle();
    expect(find.text('Sẵn sàng Sân 10'), findsOneWidget);
    expect(find.text('Sân 10 · Sẵn sàng'), findsOneWidget);
    expect(find.text('Trận kế Sân 1'), findsNothing);

    // Select All courts -> shows assigned upcoming matches in priority order,
    // hides unassigned matches and hides redundant status badge inside cards.
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tất cả').last);
    await tester.pumpAndSettle();

    expect(find.text('Đợi xếp sân'), findsNothing);
    expect(find.text('Chờ xếp sân'), findsNothing);
    expect(find.text('Chưa xếp sân'), findsNothing);
    expect(
      find.byKey(const ValueKey('referee-desk-status-badge-m_up_prim')),
      findsNothing,
    );

    final primaryPos = tester.getTopLeft(find.text('Sẵn sàng Sân 10')).dy;
    final preparedPos = tester.getTopLeft(find.text('Trận kế Sân 1')).dy;
    expect(primaryPos, lessThan(preparedPos));

    expect(find.text('Sân 10 · Sẵn sàng'), findsOneWidget);
    expect(find.text('Sân 1 · Trận kế'), findsOneWidget);

    // Switch to All tab -> unassigned match & status badge are visible.
    await tester.drag(find.text('Sắp diễn ra (2)'), const Offset(-250, 0));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Tất cả (4)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tất cả (4)'));
    await tester.pumpAndSettle();
    expect(find.text('Đợi xếp sân'), findsOneWidget);
    expect(find.text('Chờ xếp sân'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('referee-desk-status-badge-m_up_prim')),
      findsOneWidget,
    );
  });

  testWidgets(
    'live match hides Sẵn sàng court suffix and completed match shows Thông tin chi tiết',
    (tester) async {
      final matches = [
        _match(
          id: 'm_live_prim',
          status: 'ONGOING',
          team1: 'Đang đấu A',
          team2: 'Đang đấu B',
          courtId: 'c1',
          courtName: 'Sân 1',
          operationsSlot: 'PRIMARY',
        ),
        _match(
          id: 'm_done_1',
          status: 'COMPLETED',
          team1: 'Đã xong A',
          team2: 'Đã xong B',
          courtId: 'c2',
          courtName: 'Sân 2',
        ),
      ];

      await tester.pumpWidget(_buildApp(matches));
      await tester.pumpAndSettle();

      // Ongoing match should show court name without "· Sẵn sàng".
      expect(find.text('Đang đấu A'), findsOneWidget);
      expect(find.text('Sân 1'), findsOneWidget);
      expect(find.text('Sân 1 · Sẵn sàng'), findsNothing);

      // Switch to Đã xong tab -> completed match shows "Thông tin chi tiết".
      await tester.tap(find.text('Đã xong (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Đã xong A'), findsOneWidget);
      expect(find.text('Thông tin chi tiết'), findsOneWidget);
    },
  );

  testWidgets(
    'prioritizes ongoing matches with active livestream at the top in live and all tabs',
    (tester) async {
      final matches = [
        _match(
          id: 'm_live_no_stream',
          status: 'ONGOING',
          team1: 'Không Stream A',
          team2: 'Đối Thủ A',
          courtId: 'c1',
          courtName: 'Sân 1',
        ),
        _match(
          id: 'm_live_idle_stream',
          status: 'ONGOING',
          team1: 'Idle Stream B',
          team2: 'Đối Thủ B',
          courtId: 'c2',
          courtName: 'Sân 2',
        ),
        _match(
          id: 'm_live_active_stream',
          status: 'ONGOING',
          team1: 'Đang Live C',
          team2: 'Đối Thủ C',
          courtId: 'c5',
          courtName: 'Sân 5',
        ),
        _match(
          id: 'm_up',
          status: 'SCHEDULED',
          team1: 'Sắp Đấu D',
          team2: 'Đối Thủ D',
          courtId: 'c3',
          courtName: 'Sân 3',
        ),
      ];

      final livestreams = {
        'm_live_idle_stream': const MatchLivestreamSummary(
          matchId: 'm_live_idle_stream',
          cameraId: 'cam-2',
          streamStatus: MatchStreamStatus.idle,
        ),
        'm_live_active_stream': const MatchLivestreamSummary(
          matchId: 'm_live_active_stream',
          cameraId: 'cam-5',
          streamStatus: MatchStreamStatus.live,
        ),
      };

      await tester.pumpWidget(_buildApp(matches, livestreams: livestreams));
      await tester.pumpAndSettle();

      // Live tab defaults to active, with active-livestream match at the top.
      final activeLiveY = tester.getTopLeft(find.text('Đang Live C')).dy;
      final noStreamY = tester.getTopLeft(find.text('Không Stream A')).dy;
      final idleStreamY = tester.getTopLeft(find.text('Idle Stream B')).dy;
      expect(activeLiveY, lessThan(noStreamY));
      expect(activeLiveY, lessThan(idleStreamY));

      expect(
        find.byKey(const ValueKey('referee-desk-livestream-m_live_active_stream')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('referee-desk-livestream-m_live_no_stream')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('referee-desk-livestream-m_live_idle_stream')),
        findsNothing,
      );

      // Switch to Tất cả tab -> active-livestream match remains at the very top.
      await tester.drag(find.text('Đang đấu (3)'), const Offset(-250, 0));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Tất cả (4)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tất cả (4)'));
      await tester.pumpAndSettle();

      final allActiveLiveY = tester.getTopLeft(find.text('Đang Live C')).dy;
      final allNoStreamY = tester.getTopLeft(find.text('Không Stream A')).dy;
      expect(allActiveLiveY, lessThan(allNoStreamY));

      await tester.scrollUntilVisible(
        find.text('Sắp Đấu D'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      expect(find.text('Sắp Đấu D'), findsOneWidget);
    },
  );
}
