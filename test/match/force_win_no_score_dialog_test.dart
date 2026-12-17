import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/features/match/widgets/force_win_no_score_dialog.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<String?> _pick(WidgetTester tester, String? label, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  String? picked;
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightTheme,
      locale: const Locale('vi'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async =>
              picked = await showForceWinNoScoreDialog(context),
          child: const Text('open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  expect(
    find.text('Chưa có điểm, hãy dùng Bỏ cuộc hoặc Không có mặt'),
    findsOneWidget,
  );
  expect(tester.takeException(), isNull);
  if (label != null) {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }
  return picked;
}

void main() {
  // TC-APP-FORCEWIN-07: a match without any point is decided by Bỏ cuộc or
  // Không có mặt, the dialog says why.
  for (final size in const [Size(360, 740), Size(768, 1024), Size(1280, 800)]) {
    testWidgets('Bỏ cuộc gives WALKOVER at ${size.width}', (tester) async {
      expect(await _pick(tester, 'Bỏ cuộc', size), 'WALKOVER');
    });
  }

  testWidgets('Không có mặt gives NO_SHOW', (tester) async {
    expect(
      await _pick(tester, 'Không có mặt', const Size(360, 740)),
      'NO_SHOW',
    );
  });
}
