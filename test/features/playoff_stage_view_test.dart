import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/data/models/match_model.dart';
import 'package:app_quanly_giaidau/domain/entities/playoff_bracket.dart';
import 'package:app_quanly_giaidau/features/bracket/widgets/playoff_stage_view.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

PlayoffBracket _sampleBracket({
  PlayoffGroupState? group,
  PlayoffFinalResult? finalResult,
  String playoffStatus = 'scheduled',
}) {
  final matches = [
    MatchModel(
      id: 'm-open-1',
      tournamentId: 't-1',
      round: 1,
      matchNumber: 1,
      bracketPosition: BracketPosition(round: 1, position: 0),
      team1Id: 'p1',
      team1Name: 'Đội Alpha',
      team2Id: 'p2',
      team2Name: 'Đội Beta',
      status: 'completed',
      winnerId: 'p1',
      updatedAt: DateTime.utc(2026, 1, 1),
    ),
    MatchModel(
      id: 'm-po-1',
      tournamentId: 't-1',
      round: 1,
      matchNumber: 2,
      bracketPosition: BracketPosition(round: 1, position: 0),
      status: playoffStatus,
      winnerId: playoffStatus == 'completed' ? 'p1' : '',
      updatedAt: DateTime.utc(2026, 1, 1),
    ),
    MatchModel(
      id: 'm-final',
      tournamentId: 't-1',
      round: 2,
      matchNumber: 3,
      bracketPosition: BracketPosition(round: 2, position: 0),
      team1Id: 'p1',
      team1Name: 'Đội Alpha',
      team2Id: 'p3',
      team2Name: 'Đội Gamma',
      status: 'completed',
      winnerId: 'p1',
      updatedAt: DateTime.utc(2026, 1, 1),
    ),
  ];

  return PlayoffBracket(
    version: 1,
    finalBestOf: 1,
    knockoutRounds: 2,
    group: group,
    finalResult: finalResult,
    matches: matches,
    fixtures: const [
      PlayoffFixture(
        id: 'm-open-1',
        code: 1,
        phase: 'OPENING',
        round: 1,
        position: 0,
        sources: [
          PlayoffSource(kind: 'DRAW', label: '1'),
          PlayoffSource(kind: 'DRAW', label: '2'),
        ],
      ),
      PlayoffFixture(
        id: 'm-po-1',
        code: 2,
        phase: 'PLAYOFF',
        round: 1,
        position: 0,
        sources: [
          PlayoffSource(kind: 'WINNER', label: 'W16 (BYE)'),
          PlayoffSource(kind: 'LOSER', label: 'B1'),
        ],
      ),
      PlayoffFixture(
        id: 'm-final',
        code: 3,
        phase: 'KNOCKOUT',
        round: 2,
        position: 0,
        sources: [
          PlayoffSource(kind: 'WINNER', label: 'PO1'),
          PlayoffSource(kind: 'WINNER', label: 'T1'),
        ],
      ),
    ],
  );
}

Future<void> _pump(
  WidgetTester tester,
  PlayoffBracket bracket, {
  bool canEditBracket = false,
}) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightTheme,
      locale: const Locale('vi'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SingleChildScrollView(
          child: PlayoffStageView(
            bracket: bracket,
            tournamentId: 't-1',
            canEditBracket: canEditBracket,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets(
    'auto-selects first unfinished phase and lets user page prev/next',
    (tester) async {
      // OPENING (m-open-1) is completed, PLAYOFF (m-po-1) is scheduled -> starts on PLAYOFF (2/3).
      await _pump(tester, _sampleBracket(), canEditBracket: true);

      expect(find.text('PLAYOFF · 2/3'), findsOneWidget);
      expect(find.text('PO1'), findsOneWidget);
      expect(find.text('W16'), findsOneWidget);
      expect(find.text('L1'), findsOneWidget);
      expect(find.text('Trận 1'), findsNothing);
      // Organizer web hint
      expect(find.text('Chỉnh sơ đồ Playoff trên Web'), findsOneWidget);
      // Final results hidden when null
      expect(find.text('Kết quả cuối'), findsNothing);
      // Empty GROUP phase is skipped
      expect(find.text('Nhóm vòng tròn ba đội'), findsNothing);

      // Go back to OPENING (1/3)
      await tester.tap(find.byKey(const ValueKey('playoff-stage-prev')));
      await tester.pumpAndSettle();
      expect(find.text('Vòng 1 · 1/3'), findsOneWidget);
      expect(find.text('Trận 1'), findsOneWidget);

      // Go forward to PLAYOFF (2/3) then Chung kết (3/3)
      await tester.tap(find.byKey(const ValueKey('playoff-stage-next')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('playoff-stage-next')));
      await tester.pumpAndSettle();
      expect(find.text('Chung kết · 3/3'), findsOneWidget);
      expect(find.text('CK'), findsOneWidget);
    },
  );

  testWidgets(
    'auto-opens final phase with podium when all phases are completed',
    (tester) async {
      await _pump(
        tester,
        _sampleBracket(
          playoffStatus: 'completed',
          finalResult: const PlayoffFinalResult(
            winnerId: 'p1',
            runnerUpId: 'p3',
            bronzeIds: ['p2'],
          ),
        ),
      );

      expect(find.text('Chung kết · 3/3'), findsOneWidget);
      expect(find.text('Kết quả cuối'), findsOneWidget);
      expect(find.text('Vô địch'), findsOneWidget);
      expect(find.text('Á quân'), findsOneWidget);
      expect(find.text('Đồng hạng 3'), findsOneWidget);
      expect(find.text('Đội Alpha'), findsWidgets);
      expect(find.text('Đội Gamma'), findsWidgets);
      expect(find.text('Đội Beta'), findsWidgets);
    },
  );

  testWidgets('tapping a match opens GroupMatchSheet', (tester) async {
    await _pump(tester, _sampleBracket());

    await tester.tap(find.text('PO1'));
    await tester.pumpAndSettle();

    expect(find.byType(BottomSheet), findsOneWidget);
  });

  test('defaultPhaseIndex treats BYE as finished and falls back to last', () {
    const f1 = PlayoffFixture(
      id: 'f1',
      code: 1,
      phase: 'OPENING',
      round: 1,
      position: 0,
      sources: [
        PlayoffSource(kind: 'DRAW', label: '1'),
        PlayoffSource(kind: 'DRAW', label: '2'),
      ],
    );
    const f2 = PlayoffFixture(
      id: 'f2',
      code: 2,
      phase: 'PLAYOFF',
      round: 1,
      position: 0,
      sources: [
        PlayoffSource(kind: 'WINNER', label: 'T1'),
        PlayoffSource(kind: 'DRAW', label: '3'),
      ],
    );
    final byeMatch = MatchModel(
      id: 'f1',
      tournamentId: 't-1',
      round: 1,
      matchNumber: 1,
      bracketPosition: BracketPosition(round: 1, position: 0),
      status: 'scheduled',
      isBye: true,
      updatedAt: DateTime.utc(2026, 1, 1),
    );
    final doneMatch = byeMatch.copyWith(id: 'f2', isBye: false, status: 'completed');

    expect(
      PlayoffStageView.defaultPhaseIndex(
        [
          [f1],
          [f2],
        ],
        {'f1': byeMatch},
      ),
      1,
    );
    expect(
      PlayoffStageView.defaultPhaseIndex(
        [
          [f1],
          [f2],
        ],
        {'f1': byeMatch, 'f2': doneMatch},
      ),
      1,
    );
    expect(PlayoffStageView.defaultPhaseIndex(const [], const {}), 0);
  });
}
