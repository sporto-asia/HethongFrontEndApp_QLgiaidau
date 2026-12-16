import 'package:app_quanly_giaidau/features/match/widgets/court_end_dialogs.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _names = ['A', 'B'];

/// Opens [dialog] from a button; what it pops lands in the returned list.
Future<List<int?>> _open(WidgetTester tester, CourtEndDialog dialog) async {
  final result = <int?>[];
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('vi'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => result.add(
            await showDialog<int>(context: context, builder: (_) => dialog),
          ),
          child: const Text('open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return result;
}

const _ready = CourtEndDialog(
  names: _names,
  game: (text: 'B lấy game → 4-5', enabled: true),
  set: (number: 1, text: '4-5 → sang set 2', enabled: true),
  match: (text: 'B thắng 1-0 (5-4)', enabled: true, winner: 2),
);

void main() {
  group('TC-COURT-END KẾT THÚC: game, set, match side by side', () {
    testWidgets('TC-COURT-END-01 the three cards; a game tap closes the game', (
      tester,
    ) async {
      final result = await _open(tester, _ready);
      expect(find.text('Kết thúc game'), findsOneWidget);
      expect(find.text('Kết thúc set 1'), findsOneWidget);
      expect(find.text('Kết thúc trận'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('court-end-game')));
      await tester.pumpAndSettle();
      expect(result, [CourtEndDialog.pickGame]);
    });

    testWidgets('TC-COURT-END-02 a blocked card shows why and has no button', (
      tester,
    ) async {
      await _open(
        tester,
        const CourtEndDialog(
          names: _names,
          game: (text: 'Game đang hoà điểm', enabled: false),
          set: (number: 1, text: 'Set đang hoà 4-4', enabled: false),
          match: (text: 'Chưa có game nào', enabled: false, winner: 0),
        ),
      );
      expect(find.text('Game đang hoà điểm'), findsOneWidget);
      expect(find.text('Set đang hoà 4-4'), findsOneWidget);
      expect(find.byKey(const ValueKey('court-end-game')), findsNothing);
      expect(find.byKey(const ValueKey('court-end-set')), findsNothing);
      expect(find.byKey(const ValueKey('court-end-match-0')), findsNothing);
    });

    testWidgets('TC-COURT-END-03 ending the match takes a second tap', (
      tester,
    ) async {
      final result = await _open(tester, _ready);
      await tester.tap(find.byKey(const ValueKey('court-end-match-2')));
      await tester.pumpAndSettle();
      expect(result, isEmpty);
      expect(find.text('Bấm lần nữa để chốt'), findsOneWidget);
      expect(find.byKey(const ValueKey('court-end-upset-1')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('court-end-match-2')));
      await tester.pumpAndSettle();
      expect(result, [2]);
    });

    testWidgets('TC-COURT-END-04 tied in sets: pick the winner, then confirm', (
      tester,
    ) async {
      final result = await _open(
        tester,
        const CourtEndDialog(
          names: _names,
          set: (number: 3, text: 'Set chưa có game', enabled: false),
          match: (text: 'Đang hoà 1-1', enabled: true, winner: 0),
        ),
      );
      expect(find.text('Kết thúc game'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('court-end-match-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('court-end-match-1')));
      await tester.pumpAndSettle();
      expect(result, [1]);
    });

    for (final size in const [
      Size(740, 360),
      Size(360, 740),
      Size(1024, 600),
    ]) {
      testWidgets(
        'TC-COURT-END-05 no overflow at ${size.width}x${size.height}',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await _open(tester, _ready);
          expect(tester.takeException(), isNull);
          expect(find.text('Kết thúc trận'), findsOneWidget);
        },
      );
    }

    testWidgets('TC-COURT-END-07 the other team wins only by exception, '
        'from a small line and a second tap', (tester) async {
      final result = await _open(
        tester,
        const CourtEndDialog(
          names: _names,
          set: (number: 2, text: 'Set chưa có game', enabled: false),
          match: (text: 'A thắng 1-0 (6-3)', enabled: true, winner: 1),
          allowUpset: true,
        ),
      );
      expect(find.byKey(const ValueKey('court-end-match-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('court-end-match-2')), findsNothing);
      final upset = find.byKey(const ValueKey('court-end-upset-2'));
      expect(find.text('Cho B thắng (ngoại lệ)'), findsOneWidget);

      await tester.tap(upset);
      await tester.pumpAndSettle();
      expect(result, isEmpty);
      expect(find.text('Bấm lần nữa để chốt B thắng'), findsOneWidget);

      await tester.tap(upset);
      await tester.pumpAndSettle();
      expect(result, [2]);
    });

    testWidgets('TC-COURT-END-06 a tied set offers a tie-break', (
      tester,
    ) async {
      final result = await _open(
        tester,
        const CourtEndDialog(
          names: _names,
          set: (number: 1, text: 'Set đang hoà 1-1', enabled: false),
          match: (text: 'Set 1 đang hoà 1-1', enabled: false, winner: 0),
          offerTiebreak: true,
        ),
      );
      await tester.tap(find.text('Đánh tiebreak'));
      await tester.pumpAndSettle();
      expect(result, [CourtEndDialog.pickTiebreak]);
    });
  });
}
