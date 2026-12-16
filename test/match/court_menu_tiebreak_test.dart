import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/features/match/widgets/pickleball_court_controls.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'TC-COURT-TBT-01 the ⋯ menu shows the tie-break target and a tap switches 7 to 10',
    (tester) async {
      final picked = <int>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          locale: const Locale('vi'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Center(
              child: CourtMenuButton(
                actions: CourtMenuActions(
                  onSetTiebreakTarget: picked.add,
                  tiebreakTarget: 7,
                  compact: true,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byType(CourtMenuButton));
      await tester.pumpAndSettle();

      expect(find.text('Tiebreak tới 7 điểm'), findsOneWidget);
      await tester.tap(find.text('Tiebreak tới 7 điểm'));
      await tester.pumpAndSettle();
      expect(picked, [10]);
    },
  );
}
