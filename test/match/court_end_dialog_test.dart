import 'package:app_quanly_giaidau/features/match/widgets/court_end_dialogs.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Opens [dialog] from a button and returns what it popped (via [result]).
Future<List<int?>> _open(WidgetTester tester, EndMatchDialog dialog) async {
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

void main() {
  group('TC-COURT-END KẾT THÚC: end the set or the whole match', () {
    testWidgets(
      'TC-COURT-END-01 ending the set is a big choice naming the next set',
      (tester) async {
        final result = await _open(
          tester,
          const EndMatchDialog(
            winner: 1,
            names: ['A', 'B'],
            setsWon: '1-0',
            setScores: '1-0',
            canFinishSet: true,
            setNumber: 1,
          ),
        );
        final endSet = find.widgetWithText(
          FilledButton,
          'Kết thúc set 1, sang set 2',
        );
        expect(endSet, findsOneWidget);

        await tester.tap(endSet);
        await tester.pumpAndSettle();
        expect(result, [0]);
      },
    );

    testWidgets('TC-COURT-END-02 mid-game the set cannot end and says why', (
      tester,
    ) async {
      await _open(
        tester,
        const EndMatchDialog(
          winner: 0,
          names: ['A', 'B'],
          setsWon: '0-0',
          setScores: '1-1',
          setNumber: 1,
        ),
      );
      final endSet = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Kết thúc set 1, sang set 2'),
      );
      expect(endSet.onPressed, isNull);
      expect(
        find.text('Đánh xong game đang dở rồi mới kết thúc set được'),
        findsOneWidget,
      );
    });

    testWidgets(
      'TC-COURT-END-03 no game yet: no winner to pick, nothing is sent',
      (tester) async {
        await _open(
          tester,
          const EndMatchDialog(
            winner: 0,
            names: ['A', 'B'],
            setsWon: '0-0',
            setScores: '',
            setNumber: 1,
          ),
        );
        expect(find.widgetWithText(FilledButton, 'A'), findsNothing);
        expect(find.widgetWithText(FilledButton, 'B'), findsNothing);
        expect(
          find.text('Chưa có game nào: chưa kết thúc trận được.'),
          findsOneWidget,
        );
      },
    );

    testWidgets('TC-COURT-TBD-01 a won tie-break asks: next set or go on', (
      tester,
    ) async {
      final result = <bool?>[];
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('vi'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => result.add(
                await showDialog<bool>(
                  context: context,
                  builder: (_) =>
                      const TiebreakDoneDialog(teamName: 'A', setNumber: 1),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('A thắng tiebreak'), findsOneWidget);
      await tester.tap(find.text('Kết thúc set 1, sang set 2'));
      await tester.pumpAndSettle();
      expect(result, [true]);

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chỉ kết thúc game'));
      await tester.pumpAndSettle();
      expect(result, [true, false]);
    });
  });
}
