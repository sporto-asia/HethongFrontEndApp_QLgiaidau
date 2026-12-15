import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/data/models/tournament_model.dart';
import 'package:app_quanly_giaidau/features/tournament/widgets/gallery_tab.dart';
import 'package:app_quanly_giaidau/features/tournament/widgets/intro_tab.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:app_quanly_giaidau/shared/widgets/app_image_viewer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Tournament _tournament({required List<String> galleryImages}) =>
    Tournament.fromJson({
      'name': 'Gallery Cup',
      'sport': 'pickleball',
      'format': 'doubles',
      'bracketType': 'single_elimination',
      'status': 'REGISTRATION_OPEN',
      'visibility': 'PUBLIC',
      'maxTeams': 8,
      'description': '<p>Giới thiệu giải đấu</p>',
      'showFounder': false,
      'galleryImages': galleryImages,
      'createdAt': '2026-01-01T00:00:00Z',
      'updatedAt': '2026-01-01T00:00:00Z',
    }, 't-gallery');

Future<void> _pumpIntro(WidgetTester tester, Tournament tournament) async {
  tester.view.physicalSize = const Size(390, 844);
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
        body: IntroTab(
          tournament: tournament,
          resolveImageUrl: (url) => url ?? '',
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('hides album section when galleryImages is empty', (
    tester,
  ) async {
    await _pumpIntro(tester, _tournament(galleryImages: const []));

    expect(find.text('ALBUM ẢNH'), findsNothing);
    expect(find.byType(TournamentGalleryGrid), findsNothing);
  });

  testWidgets('renders 3 images in IntroTab album section', (tester) async {
    await _pumpIntro(
      tester,
      _tournament(
        galleryImages: const [
          'https://cdn.example.test/1.jpg',
          'https://cdn.example.test/2.jpg',
          'https://cdn.example.test/3.jpg',
        ],
      ),
    );

    expect(find.text('ALBUM ẢNH'), findsOneWidget);
    expect(find.byType(TournamentGalleryGrid), findsOneWidget);
    expect(find.byType(Image), findsNWidgets(3));
  });

  testWidgets('tapping image 2 opens AppImageViewer with initialIndex: 1', (
    tester,
  ) async {
    await _pumpIntro(
      tester,
      _tournament(
        galleryImages: const [
          'https://cdn.example.test/1.jpg',
          'https://cdn.example.test/2.jpg',
          'https://cdn.example.test/3.jpg',
        ],
      ),
    );

    final secondImage = find.byType(Image).at(1);
    await tester.ensureVisible(secondImage);
    await tester.tap(secondImage);
    await tester.pumpAndSettle();

    final viewerFinder = find.byType(AppImageViewer);
    expect(viewerFinder, findsOneWidget);
    final viewer = tester.widget<AppImageViewer>(viewerFinder);
    expect(viewer.initialIndex, 1);
    expect(viewer.imageUrls, const [
      'https://cdn.example.test/1.jpg',
      'https://cdn.example.test/2.jpg',
      'https://cdn.example.test/3.jpg',
    ]);
  });
}
