import 'package:app_quanly_giaidau/features/tournament/widgets/schedule_grid.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'ScheduleGrid keeps the blue court header pinned at the top when scrolling vertically',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('vi'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SizedBox(
              width: 390,
              height: 480,
              child: ScheduleGrid(
                courts: const ['Sân 1', 'Sân 2', 'Sân 3'],
                matches: const [],
                startHour: 7,
                endHour: 22,
                onTapMatch: (_) {},
              ),
            ),
          ),
        ),
      );

      final headerBefore = tester.getRect(find.text('1'));
      expect(headerBefore.top, lessThan(40));

      final verticalScroll = find.byKey(
        const ValueKey('schedule-grid-vertical-scroll'),
      );
      expect(verticalScroll, findsOneWidget);

      await tester.drag(verticalScroll, const Offset(0, -400));
      await tester.pumpAndSettle();

      final headerAfter = tester.getRect(find.text('1'));
      expect(headerAfter.top, equals(headerBefore.top));
    },
  );
}
