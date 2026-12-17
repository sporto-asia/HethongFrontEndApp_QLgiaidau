import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/domain/entities/playoff_bracket.dart';
import 'package:app_quanly_giaidau/features/bracket/widgets/playoff_group_card.dart';
import 'package:app_quanly_giaidau/features/bracket/widgets/playoff_stage_view.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

PlayoffSource _draw(int n) =>
    PlayoffSource(kind: 'DRAW', label: '$n', drawNumber: n);

PlayoffSource _rank(int rank, int group, {List<String> bypass = const []}) =>
    PlayoffSource(
      kind: 'GROUP_RANK',
      label: 'TV$rank·B$group',
      rank: rank,
      group: group,
      bypass: bypass,
    );

PlayoffFixture _group(String id, int code, int a, int b, int group) =>
    PlayoffFixture(
      id: id,
      code: code,
      phase: 'GROUP',
      round: 1,
      position: 0,
      group: group,
      sources: [_draw(a), _draw(b)],
    );

/// Six teams, two groups of three, semifinals cross the groups.
PlayoffBracket _bracket({
  String group2Status = 'WAITING',
  PlayoffGroupState group1 = const PlayoffGroupState(
    status: 'WAITING',
    order: [],
    index: 1,
  ),
}) => PlayoffBracket(
  version: 1,
  finalBestOf: 1,
  knockoutRounds: 2,
  draw: [for (var n = 1; n <= 6; n++) (number: n, participantId: 'p$n')],
  groups: [
    group1,
    PlayoffGroupState(status: group2Status, order: const [], index: 2),
  ],
  fixtures: [
    _group('g1', 1, 1, 2, 1),
    _group('g2', 2, 1, 3, 1),
    _group('g3', 3, 2, 3, 1),
    _group('g4', 4, 4, 5, 2),
    _group('g5', 5, 4, 6, 2),
    _group('g6', 6, 5, 6, 2),
    PlayoffFixture(
      id: 'k1',
      code: 7,
      phase: 'KNOCKOUT',
      round: 1,
      position: 0,
      sources: [_rank(1, 1), _rank(2, 2)],
    ),
    PlayoffFixture(
      id: 'k2',
      code: 8,
      phase: 'KNOCKOUT',
      round: 1,
      position: 1,
      sources: [_rank(1, 2), _rank(2, 1)],
    ),
    const PlayoffFixture(
      id: 'f',
      code: 9,
      phase: 'KNOCKOUT',
      round: 2,
      position: 0,
      sources: [
        PlayoffSource(kind: 'WINNER', label: 'W7', matchId: 'k1'),
        PlayoffSource(kind: 'WINNER', label: 'W8', matchId: 'k2'),
      ],
    ),
  ],
);

Future<void> _pump(
  WidgetTester tester,
  PlayoffBracket bracket, {
  Future<void> Function(String method, List<String> order, int groupIndex)?
  onConfirmGroup,
}) async {
  tester.view.physicalSize = const Size(412, 800);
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
            onConfirmGroup: onConfirmGroup,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  // TC-APP-BANG3-06
  testWidgets('group cards sit on the Vòng 1 page instead of match cards', (
    tester,
  ) async {
    await _pump(tester, _bracket());

    expect(find.text('Vòng 1'), findsWidgets);
    expect(find.byType(PlayoffGroupCard), findsNWidgets(2));
    expect(find.text('Bảng 1'), findsOneWidget);
    expect(find.text('Bảng 2'), findsOneWidget);
    expect(find.text('Trận 1'), findsNothing);
    expect(find.text('Nhóm vòng tròn ba đội'), findsNothing);
  });

  testWidgets('a target match chip scrolls back to its group', (tester) async {
    await _pump(tester, _bracket());
    await tester.tap(find.byKey(const ValueKey('playoff-stage-next')));
    await tester.pumpAndSettle();
    expect(find.text('Bán kết'), findsWidgets);
    expect(find.byType(PlayoffGroupCard), findsNothing);

    // No opening match: group 2's winner reads W2, its runner-up L2.
    expect(find.text('TV1·B2'), findsNothing);
    expect(find.text('L2'), findsOneWidget);
    final placeholder = tester.widget<Text>(find.text('W2'));
    expect(placeholder.style?.fontStyle, FontStyle.italic);

    await tester.tap(find.bySemanticsLabel('Xem Bảng 2').first);
    await tester.pumpAndSettle();
    expect(find.text('Vòng 1'), findsWidgets);
    expect(find.byType(PlayoffGroupCard), findsNWidgets(2));
    expect(find.text('Bảng 2'), findsOneWidget);
  });

  testWidgets('standings show where each rank goes', (tester) async {
    await _pump(
      tester,
      _bracket(
        group1: const PlayoffGroupState(
          status: 'RANKED',
          order: ['p2', 'p1', 'p3'],
          index: 1,
        ),
      ),
    );
    await tester.tap(find.byTooltip('Xếp hạng').first);
    await tester.pump();
    expect(find.bySemanticsLabel('1 · Vào Bán kết'), findsOneWidget);
    expect(find.bySemanticsLabel('2 · Vào Bán kết'), findsOneWidget);
    expect(find.bySemanticsLabel('3 · Bị loại'), findsOneWidget);
  });

  testWidgets('settling a tie sends the group index', (tester) async {
    int? sentIndex;
    await _pump(
      tester,
      _bracket(group2Status: 'TIED'),
      onConfirmGroup: (method, order, index) async => sentIndex = index,
    );
    await tester.tap(find.text('Chọn đội đi tiếp'));
    // The card is measured after its first frame, then packed again.
    await tester.pumpAndSettle();
    // Rank pickers use the bracket slot labels of group 2.
    expect(find.text('W2'), findsOneWidget);
    expect(find.text('L2'), findsOneWidget);
    for (final (key, option) in const [
      ('bang3-tie-method', 'Bốc thăm công khai'),
      ('bang3-tie-rank-0', '5'),
      ('bang3-tie-rank-1', '4'),
      ('bang3-tie-rank-2', '6'),
    ]) {
      await tester.ensureVisible(find.byKey(ValueKey(key)));
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
      await tester.tap(find.text(option).last);
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(find.text('Chốt thứ hạng'));
    await tester.tap(find.text('Chốt thứ hạng'));
    await tester.pump();
    expect(sentIndex, 2);
  });

  // Rule update 2026-12-17 (Web #57): a group rank that skips the first
  // knockout round carries LUCKY like an opening winner. As on Web the tag
  // sits on the "Miễn vòng" card standing in the skipped round.
  testWidgets('a group rank skipping the first knockout round shows LUCKY', (
    tester,
  ) async {
    final base = _bracket();
    final bracket = PlayoffBracket(
      version: 1,
      finalBestOf: 1,
      knockoutRounds: 2,
      seedingPolicy: 'CROSS_V1',
      draw: base.draw,
      groups: base.groups,
      fixtures: [
        for (final f in base.fixtures)
          if (f.id == 'f')
            PlayoffFixture(
              id: 'f',
              code: 9,
              phase: 'KNOCKOUT',
              round: 2,
              position: 0,
              sources: [
                const PlayoffSource(kind: 'WINNER', label: 'W7', matchId: 'k1'),
                _rank(1, 2, bypass: const ['KNOCKOUT']),
              ],
            )
          else
            f,
      ],
    );
    await _pump(tester, bracket);
    expect(find.text('LUCKY'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('playoff-stage-next')));
    await tester.pumpAndSettle();
    expect(find.text('LUCKY'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('playoff-stage-next')));
    await tester.pumpAndSettle();
    expect(find.text('LUCKY'), findsNothing);
  });
}
