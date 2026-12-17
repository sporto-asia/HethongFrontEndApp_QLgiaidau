import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/data/models/match_model.dart';
import 'package:app_quanly_giaidau/domain/entities/playoff_bracket.dart';
import 'package:app_quanly_giaidau/features/bracket/widgets/playoff_group_card.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

PlayoffFixture _fixture(String id, int code, int a, int b, int round) =>
    PlayoffFixture(
      id: id,
      code: code,
      phase: 'GROUP',
      round: round,
      position: 0,
      sources: [
        PlayoffSource(kind: 'DRAW', label: '$a', drawNumber: a),
        PlayoffSource(kind: 'DRAW', label: '$b', drawNumber: b),
      ],
    );

MatchModel _match(
  String id,
  String a,
  String b, {
  String status = 'scheduled',
  String winner = '',
  List<SetScore> sets = const [],
}) => MatchModel(
  id: id,
  tournamentId: 't-1',
  round: 1,
  matchNumber: 1,
  bracketPosition: BracketPosition(round: 1, position: 0),
  team1Id: a,
  team1Name: 'Đội $a',
  team2Id: b,
  team2Name: 'Đội $b',
  status: status,
  winnerId: winner,
  sets: sets,
  updatedAt: DateTime.utc(2026, 1, 1),
);

const _names = {'p1': 'An', 'p2': 'Bình', 'p3': 'Cường'};

PlayoffBracket _bracket({
  required PlayoffGroupState group,
  bool twoLegs = true,
}) {
  final fixtures = [
    _fixture('g1', 1, 1, 2, 1),
    _fixture('g2', 2, 1, 3, 1),
    _fixture('g3', 3, 2, 3, 1),
    if (twoLegs) ...[
      _fixture('g4', 4, 1, 2, 2),
      _fixture('g5', 5, 1, 3, 2),
      _fixture('g6', 6, 2, 3, 2),
    ],
  ];
  return PlayoffBracket(
    version: 1,
    finalBestOf: 1,
    knockoutRounds: 2,
    fixtures: fixtures,
    groups: [group],
    draw: const [
      (number: 1, participantId: 'p1'),
      (number: 2, participantId: 'p2'),
      (number: 3, participantId: 'p3'),
    ],
    matches: [
      _match(
        'g1',
        'p1',
        'p2',
        status: 'completed',
        winner: 'p1',
        sets: const [SetScore(score1: 6, score2: 3)],
      ),
      _match('g2', 'p1', 'p3'),
      _match('g3', 'p2', 'p3'),
      if (twoLegs) ...[
        _match('g4', 'p1', 'p2'),
        _match('g5', 'p1', 'p3'),
        _match('g6', 'p2', 'p3'),
      ],
    ],
  );
}

const _advance = <int, PlayoffGroupAdvance>{
  1: (toPlayoff: false, label: 'Vào Bán kết'),
  2: (toPlayoff: true, label: 'Xuống vớt'),
};

Future<void> _pump(
  WidgetTester tester,
  PlayoffBracket bracket, {
  double width = 412,
  Future<void> Function(String method, List<String> order)? onConfirmTie,
}) async {
  tester.view.physicalSize = Size(width, 900);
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
          child: PlayoffGroupCard(
            bracket: bracket,
            groupSet: bracket.groupSets().single,
            group: bracket.groups.single,
            title: 'Bảng 3',
            names: _names,
            advance: _advance,
            onConfirmTie: onConfirmTie,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

const _waiting = PlayoffGroupState(
  status: 'WAITING',
  order: [],
  playedCount: 1,
  totalCount: 6,
);

const _ranked = PlayoffGroupState(
  status: 'RANKED',
  order: ['p1', 'p2', 'p3'],
  playedCount: 6,
  totalCount: 6,
  table: [
    PlayoffGroupTableRow(
      participantId: 'p1',
      played: 4,
      wins: 3,
      losses: 1,
      gameDiff: 4,
      gamesWon: 22,
      rank: 1,
      decidedBy: 'GAME_DIFF',
    ),
    PlayoffGroupTableRow(
      participantId: 'p2',
      played: 4,
      wins: 3,
      losses: 1,
      gameDiff: -2,
      gamesWon: 18,
      rank: 2,
      decidedBy: 'GAME_DIFF',
    ),
    PlayoffGroupTableRow(
      participantId: 'p3',
      played: 4,
      losses: 4,
      gameDiff: -2,
      gamesWon: 12,
      rank: 3,
      decidedBy: 'WINS',
    ),
  ],
);

void main() {
  // TC-APP-BANG3-02
  testWidgets('cross table shows played count, status and leg arrows', (
    tester,
  ) async {
    await _pump(tester, _bracket(group: _waiting));

    expect(find.text('Bảng 3'), findsOneWidget);
    expect(find.text('1/6 trận'), findsOneWidget);
    expect(find.text('Đang đấu'), findsOneWidget);
    expect(find.text('Lượt 1 / 2'), findsOneWidget);
    expect(find.text('6-3'), findsOneWidget);
    expect(find.text('3-6'), findsOneWidget);
    expect(find.text('Thắng'), findsOneWidget);
    expect(find.text('Thua'), findsOneWidget);

    final prev = find.byTooltip('Lượt trước');
    expect(
      tester
          .widget<IconButton>(
            find.ancestor(of: prev, matching: find.byType(IconButton)),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.byTooltip('Lượt tiếp theo'));
    await tester.pump();
    expect(find.text('Lượt 2 / 2'), findsOneWidget);
    expect(find.text('6-3'), findsNothing);
  });

  testWidgets('one leg shows no leg arrows', (tester) async {
    await _pump(tester, _bracket(group: _waiting, twoLegs: false));
    expect(find.byTooltip('Lượt tiếp theo'), findsNothing);
  });

  // TC-APP-BANG3-03 / TC-APP-BANG3-04
  testWidgets('standings: coloured rank buttons, no "Đi tiếp" column', (
    tester,
  ) async {
    await _pump(tester, _bracket(group: _ranked));
    await tester.tap(find.byTooltip('Xếp hạng'));
    await tester.pump();

    for (final header in ['#', 'Đội', 'T-B', 'HS', 'Game']) {
      expect(find.text(header), findsOneWidget, reason: header);
    }
    expect(find.text('Hiệu set'), findsNothing);
    expect(find.textContaining('Đi tiếp'), findsNothing);
    expect(find.textContaining('Xếp theo'), findsNothing);
    expect(find.textContaining('TV1 vào'), findsNothing);
    expect(find.text('+4'), findsOneWidget);
    expect(find.text('3-1'), findsNWidgets(2));

    expect(find.bySemanticsLabel('1 · Vào Bán kết'), findsOneWidget);
    expect(find.bySemanticsLabel('2 · Xuống vớt'), findsOneWidget);
    expect(find.bySemanticsLabel('3 · Bị loại'), findsOneWidget);

    final colors = AppTheme.lightTheme.extension<AppColorsExtension>()!;
    Color badge(int rank) =>
        ((tester.widget<Container>(
                  find.byKey(ValueKey('bang3-rank-badge-$rank')),
                )).decoration!
                as BoxDecoration)
            .border!
            .top
            .color;
    expect(badge(1), colors.success);
    expect(badge(2), colors.warning);
    expect(badge(3), colors.border);

    expect(find.text('An xếp Nhất nhờ hiệu game +4'), findsOneWidget);
  });

  // TC-APP-BANG3-05
  testWidgets('tied group: organizer picks method and order', (tester) async {
    String? sentMethod;
    List<String>? sentOrder;
    await _pump(
      tester,
      _bracket(
        group: const PlayoffGroupState(status: 'TIED', order: []),
      ),
      onConfirmTie: (method, order) async {
        sentMethod = method;
        sentOrder = order;
      },
    );
    expect(find.text('Hoà'), findsOneWidget);
    await tester.tap(find.text('Chọn đội đi tiếp'));
    await tester.pump();

    Future<void> pick(String key, String option) async {
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
      await tester.tap(find.text(option).last);
      await tester.pumpAndSettle();
    }

    await pick('bang3-tie-method', 'Bốc thăm công khai');
    await pick('bang3-tie-rank-0', 'Bình');
    await pick('bang3-tie-rank-1', 'An');
    await pick('bang3-tie-rank-2', 'Cường');
    await tester.tap(find.text('Chốt thứ hạng'));
    await tester.pump();

    expect(sentMethod, 'DRAW');
    expect(sentOrder, ['p2', 'p1', 'p3']);
  });

  testWidgets('tied group: a failed save shows the error', (tester) async {
    await _pump(
      tester,
      _bracket(
        group: const PlayoffGroupState(status: 'TIED', order: []),
      ),
      onConfirmTie: (_, _) async => throw Exception('500'),
    );
    await tester.tap(find.text('Chọn đội đi tiếp'));
    await tester.pump();
    for (final (key, option) in [
      ('bang3-tie-method', 'Vòng tròn mini'),
      ('bang3-tie-rank-0', 'An'),
      ('bang3-tie-rank-1', 'Bình'),
      ('bang3-tie-rank-2', 'Cường'),
    ]) {
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
      await tester.tap(find.text(option).last);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Chốt thứ hạng'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Không chốt được thứ hạng nhóm PLAYOFF.'), findsOneWidget);
  });

  testWidgets('fits 360 / 768 / 1280 widths in both views', (tester) async {
    for (final width in const [360.0, 768.0, 1280.0]) {
      await _pump(tester, _bracket(group: _ranked), width: width);
      expect(tester.takeException(), isNull, reason: 'matrix $width');
      await tester.tap(find.byTooltip('Xếp hạng'));
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'standings $width');
    }
  });
}
