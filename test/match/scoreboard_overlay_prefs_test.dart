import 'package:app_quanly_giaidau/features/match/widgets/viewer/scoreboard_overlay_settings_sheet.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:app_quanly_giaidau/providers/scoreboard_overlay_prefs_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('ScoreboardOverlayPrefsNotifier updates and persists scale & position', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final initial = container.read(scoreboardOverlayPrefsProvider);
    expect(initial.scale, 1.0);
    expect(initial.position, ScoreboardOverlayPosition.topLeft);

    final notifier = container.read(scoreboardOverlayPrefsProvider.notifier);
    await notifier.setScale(0.4);
    expect(container.read(scoreboardOverlayPrefsProvider).scale, 0.6);

    await notifier.setScale(0.75);
    await notifier.setPosition(ScoreboardOverlayPosition.bottomRight);

    final updated = container.read(scoreboardOverlayPrefsProvider);
    expect(updated.scale, 0.75);
    expect(updated.position, ScoreboardOverlayPosition.bottomRight);
    expect(updated.alignment, Alignment.bottomRight);

    await notifier.reset();
    final reset = container.read(scoreboardOverlayPrefsProvider);
    expect(reset.scale, 1.0);
    expect(reset.position, ScoreboardOverlayPosition.topLeft);
  });

  testWidgets('ScoreboardOverlaySettingsSheet changes size and position', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          locale: const Locale('vi'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: ScoreboardOverlaySettingsSheet()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('100%'), findsOneWidget);

    await tester.tap(find.text('Nhỏ (70%)'));
    await tester.pumpAndSettle();
    expect(find.text('70%'), findsOneWidget);
    expect(container.read(scoreboardOverlayPrefsProvider).scale, 0.7);

    await tester.tap(find.byKey(const ValueKey('scoreboard-pos-bottomRight')));
    await tester.pumpAndSettle();
    expect(
      container.read(scoreboardOverlayPrefsProvider).position,
      ScoreboardOverlayPosition.bottomRight,
    );

    await tester.tap(find.text('Đặt lại mặc định'));
    await tester.pumpAndSettle();
    expect(container.read(scoreboardOverlayPrefsProvider).scale, 1.0);
    expect(
      container.read(scoreboardOverlayPrefsProvider).position,
      ScoreboardOverlayPosition.topLeft,
    );
  });
}
