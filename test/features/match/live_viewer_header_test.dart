import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/features/match/widgets/viewer/live_side_avatars.dart';
import 'package:app_quanly_giaidau/features/match/widgets/viewer/live_viewer_header.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('TC-LIVEVIEW-01 shows title and info parts without cheer count', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        LiveViewerHeader(
          title: 'Alpha vs Beta',
          viewersLabel: '12 watching',
          roundLabel: 'Round 1',
          tournamentLabel: 'Cup ABC',
          onOpenTournament: () {},
          cheerCount: 1234,
          onCheer: () {},
          onShare: () {},
          onMore: () {},
        ),
      ),
    );

    expect(find.text('Alpha vs Beta'), findsOneWidget);
    expect(find.text('12 watching'), findsOneWidget);
    expect(find.text('Round 1'), findsOneWidget);
    expect(find.text('1234'), findsNothing);
  });

  testWidgets('TC-LIVEVIEW-02 buttons, tournament link and details fire', (
    tester,
  ) async {
    var cheers = 0, shares = 0, mores = 0, tournaments = 0;
    await tester.pumpWidget(
      _app(
        LiveViewerHeader(
          title: 'A vs B',
          cheerCount: 0,
          onCheer: () => cheers++,
          onShare: () => shares++,
          onMore: () => mores++,
          tournamentLabel: 'Cup ABC',
          onOpenTournament: () => tournaments++,
        ),
      ),
    );

    await tester.tap(find.text('Cheer'));
    await tester.tap(find.text('Share'));
    await tester.tap(find.text('Cup ABC'));
    await tester.tap(find.text('Details'));

    expect([cheers, shares, tournaments, mores], [1, 1, 1, 1]);
  });

  testWidgets('TC-LIVEVIEW-03 only cheer and share are buttons', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        LiveViewerHeader(
          title: 'A vs B',
          cheerCount: 0,
          onCheer: () {},
          onShare: () {},
          onMore: () {},
        ),
      ),
    );

    // No tournament -> no link; the report action lives in the details sheet.
    expect(find.text('Report'), findsNothing);
    expect(find.byIcon(Icons.emoji_events_outlined), findsNothing);
    expect(find.text('Cheer'), findsOneWidget);
    expect(find.text('Share'), findsOneWidget);
  });

  testWidgets('TC-LIVEVIEW-04 renders 2-row doubles matchup with avatars and VS', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        LiveViewerHeader(
          title: 'Viet Nguyen / BUI QUOC PHAM vs Toàn Thắng / Nguyen Thien An',
          leftSide: const LiveViewerSideData(
            players: [
              LiveAvatarData(name: 'Viet Nguyen'),
              LiveAvatarData(name: 'BUI QUOC PHAM'),
            ],
          ),
          rightSide: const LiveViewerSideData(
            players: [
              LiveAvatarData(name: 'Toàn Thắng'),
              LiveAvatarData(name: 'Nguyen Thien An'),
            ],
          ),
          cheerCount: 0,
          onCheer: () {},
          onShare: () {},
          onMore: () {},
        ),
      ),
    );

    expect(find.text('Viet Nguyen'), findsOneWidget);
    expect(find.text('BUI QUOC PHAM'), findsOneWidget);
    expect(find.text('Toàn Thắng'), findsOneWidget);
    expect(find.text('Nguyen Thien An'), findsOneWidget);
    expect(find.text('VS'), findsOneWidget);
    expect(find.byType(LiveSideAvatars), findsNWidgets(4));
  });

  testWidgets('TC-LIVEVIEW-05 abbreviates long names on narrow widths', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        SizedBox(
          width: 320,
          child: LiveViewerHeader(
            title: 'Nguyễn Thị Minh Khai vs Trần Văn Hoàng',
            leftSide: const LiveViewerSideData(
              players: [LiveAvatarData(name: 'Nguyễn Thị Minh Khai')],
            ),
            rightSide: const LiveViewerSideData(
              players: [LiveAvatarData(name: 'Trần Văn Hoàng')],
            ),
            cheerCount: 0,
            onCheer: () {},
            onShare: () {},
            onMore: () {},
          ),
        ),
      ),
    );

    expect(find.text('N. T. M. Khai'), findsOneWidget);
    expect(find.text('T. V. Hoàng'), findsOneWidget);
  });

  testWidgets(
    'TC-LIVEVIEW-06 renders tournament/round above players with eye viewer badge',
    (tester) async {
      await tester.pumpWidget(
        _app(
          LiveViewerHeader(
            title: 'Viet Nguyen vs Toàn Thắng',
            leftSide: const LiveViewerSideData(
              players: [LiveAvatarData(name: 'Viet Nguyen')],
            ),
            rightSide: const LiveViewerSideData(
              players: [LiveAvatarData(name: 'Toàn Thắng')],
            ),
            tournamentLabel: 'Tennis',
            roundLabel: 'Bảng A · Lượt 1',
            viewersLabel: '18 đang xem',
            onOpenTournament: () {},
            cheerCount: 0,
            onCheer: () {},
            onShare: () {},
            onMore: () {},
          ),
        ),
      );

      expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);
      expect(find.text('18 đang xem'), findsOneWidget);

      final infoY = tester.getTopLeft(find.text('Tennis')).dy;
      final playerY = tester.getTopLeft(find.text('Viet Nguyen')).dy;
      expect(infoY, lessThan(playerY));
    },
  );
}

Widget _app(Widget child) => MaterialApp(
  theme: AppTheme.darkTheme,
  locale: const Locale('en'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: child),
);
