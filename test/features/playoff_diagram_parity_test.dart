import 'dart:convert';
import 'dart:io';

import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/domain/entities/playoff_bracket.dart';
import 'package:app_quanly_giaidau/features/bracket/utils/playoff_layout.dart';
import 'package:app_quanly_giaidau/features/bracket/widgets/playoff_diagram.dart';
import 'package:app_quanly_giaidau/features/bracket/widgets/playoff_group_card.dart';
import 'package:app_quanly_giaidau/features/bracket/widgets/playoff_group_ranking.dart';
import 'package:app_quanly_giaidau/features/bracket/widgets/playoff_stage_view.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Brackets built and moved by the Backend; shared with Web
/// `test/unit/fixtures/playoff-group-move.json`.
final Map<String, dynamic> _data =
    jsonDecode(File('test/fixtures/playoff-group-move.json').readAsStringSync())
        as Map<String, dynamic>;

PlayoffBracket _load(String key) => PlayoffBracket.tryParse(_data[key])!;

Future<void> _pump(
  WidgetTester tester,
  PlayoffBracket bracket,
  double width,
) async {
  tester.view.physicalSize = Size(width, 1600);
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
          child: PlayoffStageView(bracket: bracket, tournamentId: 't-1'),
        ),
      ),
    ),
  );
  // Cards are measured after their first frame, then packed again.
  await tester.pumpAndSettle();
}

Finder _card(String measureKey) =>
    find.byKey(ValueKey('playoff-diagram-card-$measureKey'));

Offset _origin(WidgetTester tester) =>
    tester.getTopLeft(find.byKey(const ValueKey('playoff-diagram')));

PlayoffLinkPainter _painter(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((c) => c.painter)
    .whereType<PlayoffLinkPainter>()
    .single;

void main() {
  final before = _load('before');
  final after = _load('after');
  final koKo = _load('koKo');

  testWidgets('TC-KEO-APP-20 the group card stands where pairing 11 stood and '
      'the pairing below it packs right under it (360)', (tester) async {
    await _pump(tester, after, 360);
    final o10 = tester.getRect(_card('m10'));
    final group = tester.getRect(_card('playoff-group'));
    final o11 = tester.getRect(_card('m11'));
    expect(o10.bottom, lessThan(group.top));
    expect(group.bottom, lessThan(o11.top));
    // Same 16 gap as between pairings, plus the 32 between openings and groups.
    expect(o11.top - group.bottom, closeTo(16 + 32, 1));
    expect(o10.top - tester.getRect(_card('m9')).bottom, closeTo(16, 1));
    expect(find.text('Trận 12'), findsOneWidget);
    expect(find.text('Trận 11'), findsNothing);
    expect(tester.takeException(), isNull);

    await _pump(tester, before, 360);
    expect(
      tester.getRect(_card('playoff-group')).top,
      greaterThan(tester.getRect(_card('m11')).bottom),
    );
    expect(find.text('Trận 11'), findsOneWidget);
  });

  testWidgets('TC-KEO-APP-21 a runner-up sent straight to the knockout: one '
      '"Miễn vòng" L card with the Bảng chip, one straight line from the '
      'group card, none after it (1280)', (tester) async {
    await _pump(tester, koKo, 1280);
    final layout = layoutPlayoffBracket(koKo, 100);
    final playoffColumn = layout.byes
        .where((b) => b.column < layout.knockoutColumn)
        .where((b) => b.source.kind == 'GROUP_RANK')
        .toList();
    expect(playoffColumn.single.source.rank, 2);
    final label = 'L${playoffPairingNumbers(koKo).group[1]}';
    final byeFinder = _card(playoffColumn.single.measureKey!);
    expect(byeFinder, findsOneWidget);
    expect(
      find.descendant(of: byeFinder, matching: find.text('Miễn vòng')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: byeFinder, matching: find.text(label)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: byeFinder, matching: find.text('Bảng 3')),
      findsOneWidget,
    );
    // The winner has no card in the playoff column: only the runner-up.
    final inPlayoffColumn = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith(
            'playoff-diagram-card-',
          ) &&
          (w.key! as ValueKey<String>).value.contains(':bye:1:'),
    );
    expect(
      inPlayoffColumn,
      findsNWidgets(layout.byes.where((b) => b.column == 1).length),
    );

    final origin = _origin(tester);
    final group = tester.getRect(_card('playoff-group')).shift(-origin);
    final bye = tester.getRect(byeFinder).shift(-origin);
    expect(bye.center.dy, closeTo(group.center.dy, 0.5));
    final lines = _painter(tester).lines;
    expect(
      lines.where(
        (l) =>
            (l.x1 - group.right).abs() < 1 &&
            (l.y1 - group.center.dy).abs() < 1 &&
            (l.x2 - bye.left).abs() < 1 &&
            (l.y2 - bye.center.dy).abs() < 1,
      ),
      hasLength(1),
      reason: 'one straight line from the group card to the bye card',
    );
    expect(
      lines.where(
        (l) => (l.x1 - bye.right).abs() < 1 && (l.y1 - bye.center.dy).abs() < 1,
      ),
      isEmpty,
      reason: 'no line after the bye card',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('TC-KEO-APP-22 slot labels are W/L by first-column pairing and '
      'LUCKY marks the rank skipping the first knockout round', (tester) async {
    await _pump(tester, koKo, 1280);
    final pairing = playoffPairingNumbers(koKo).group[1];
    expect(find.text('W$pairing'), findsWidgets);
    expect(find.text('L$pairing'), findsWidgets);
    expect(find.text('TV1'), findsNothing);
    expect(find.text('TV2'), findsNothing);
    expect(find.text('LUCKY'), findsWidgets);

    await _pump(tester, after, 360);
    await tester.tap(find.byKey(const ValueKey('playoff-stage-next')));
    await tester.pumpAndSettle();
    final moved = playoffPairingNumbers(after);
    expect(find.text('L${moved.group[1]}'), findsWidgets);
    expect(find.text('L${moved.opening['m11']}'), findsWidgets);
    expect(find.text('B12'), findsNothing);
  });

  testWidgets('TC-KEO-APP-23 the group card has no grip, no up/down button and '
      'no box inside its box', (tester) async {
    await _pump(tester, after, 360);
    final card = find.byType(PlayoffGroupCard);
    for (final icon in [
      Icons.drag_indicator,
      Icons.drag_handle,
      Icons.swap_vert,
      Icons.unfold_more,
      Icons.import_export,
      Icons.arrow_upward,
      Icons.arrow_downward,
    ]) {
      expect(
        find.descendant(of: card, matching: find.byIcon(icon)),
        findsNothing,
      );
    }
    final table = tester.widget<Table>(
      find.descendant(of: card, matching: find.byType(Table)),
    );
    final border = table.border!;
    for (final side in [border.top, border.bottom, border.left, border.right]) {
      expect(side, BorderSide.none, reason: 'the cross table has no own frame');
    }
    await tester.tap(find.byTooltip('Xếp hạng').first);
    await tester.pumpAndSettle();
    final boxes = tester.widgetList<DecoratedBox>(
      find.descendant(
        of: find.byType(PlayoffGroupRanking),
        matching: find.byType(DecoratedBox),
      ),
    );
    for (final box in boxes) {
      expect((box.decoration as BoxDecoration).border, isNull);
    }
  });

  for (final width in [360.0, 768.0, 1280.0]) {
    testWidgets('TC-KEO-APP-24 every page fits at ${width.toInt()} wide', (
      tester,
    ) async {
      await _pump(tester, koKo, width);
      final pages = layoutPlayoffBracket(koKo, 100).columns;
      for (var page = 2; page <= pages; page++) {
        await tester.tap(find.byKey(const ValueKey('playoff-stage-next')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'page $page');
      }
      expect(tester.takeException(), isNull);
    });
  }
}
