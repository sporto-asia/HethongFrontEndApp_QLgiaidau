import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/domain/services/sport_rule_service.dart';
import 'package:app_quanly_giaidau/features/match/widgets/referee_scoreboard_layout.dart';
import 'package:app_quanly_giaidau/features/match/widgets/tennis_referee_scoreboard_layout.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrapWithOverlay({
  required Size size,
  required Widget child,
}) {
  return MediaQuery(
    data: MediaQueryData(size: size),
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('vi'),
      home: Scaffold(
        body: SizedBox(
          width: size.width,
          height: size.height,
          child: RefereeCenterHeaderScope(
            topInset: 46,
            child: Stack(
              children: [
                Positioned.fill(child: child),
                Positioned(
                  top: 6,
                  left: 6,
                  right: 6,
                  child: Row(
                    children: [
                      const Expanded(flex: 26, child: SizedBox.shrink()),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 48,
                        child: Container(
                          key: const Key('overlay_tab_bar'),
                          height: 32,
                          alignment: Alignment.center,
                          child: const Text('Tính điểm | Phạm lỗi'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(flex: 26, child: SizedBox.shrink()),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('RefereeScoreboardLayout', () {
    testWidgets(
      'aligns KẾT THÚC with side +/- buttons and keeps timer clear of top bar',
      (tester) async {
        const size = Size(667, 375);
        await tester.pumpWidget(
          _wrapWithOverlay(
            size: size,
            child: RefereeScoreboardLayout(
              team1Name: 'Quốc\nHoàng Triều',
              team2Name: 'Nguyễn Xuân Hoàn\nPhạm Văn Chính',
              score1Text: '0',
              score2Text: '0',
              finishedSets: const [
                SetScoreData(score1: 11, score2: 7, isFinished: true),
              ],
              bestOf: 3,
              isTeam1Serving: true,
              isTeam2Serving: false,
              startedAt: DateTime.now().subtract(const Duration(minutes: 12)),
              onIncrement1: () {},
              onDecrement1: () {},
              onIncrement2: () {},
              onDecrement2: () {},
              onPickWinner: () {},
              pickWinnerLabel: 'KẾT THÚC',
            ),
          ),
        );
        await tester.pump();

        expect(tester.takeException(), isNull);

        final overlayBarRect = tester.getRect(
          find.byKey(const Key('overlay_tab_bar')),
        );
        final timerRect = tester.getRect(find.byIcon(Icons.timer_outlined));
        expect(
          timerRect.top,
          greaterThan(overlayBarRect.bottom),
          reason: 'Timer must stay below the Tính điểm | Phạm lỗi overlay bar',
        );

        final ketThucRect = tester.getRect(find.text('KẾT THÚC'));
        final buttonRect = tester.getRect(
          find.ancestor(
            of: find.text('KẾT THÚC'),
            matching: find.byType(OutlinedButton),
          ),
        );
        final plusIcons = find.byIcon(Icons.add_rounded);
        final minusIcons = find.byIcon(Icons.remove_rounded);
        expect(plusIcons, findsNWidgets(2));
        expect(minusIcons, findsNWidgets(2));

        final leftMinusBtn = tester.getRect(
          find
              .ancestor(
                of: minusIcons.first,
                matching: find.byType(Material),
              )
              .first,
        );
        final rightPlusBtn = tester.getRect(
          find
              .ancestor(
                of: plusIcons.last,
                matching: find.byType(Material),
              )
              .first,
        );

        expect(ketThucRect.center.dy, closeTo(leftMinusBtn.center.dy, 2.0));
        expect(buttonRect.bottom, closeTo(leftMinusBtn.bottom, 0.5));
        expect(buttonRect.top, closeTo(leftMinusBtn.top, 0.5));
        expect(buttonRect.bottom, closeTo(rightPlusBtn.bottom, 0.5));
      },
    );

    testWidgets(
      'shrinks SET columns and font sizes when more SET columns are added',
      (tester) async {
        const size = Size(667, 375);

        await tester.pumpWidget(
          _wrapWithOverlay(
            size: size,
            child: RefereeScoreboardLayout(
              team1Name: 'Team A',
              team2Name: 'Team B',
              score1Text: '0',
              score2Text: '0',
              finishedSets: const [],
              bestOf: 5,
              isTeam1Serving: true,
              isTeam2Serving: false,
              onPickWinner: () {},
              pickWinnerLabel: 'KẾT THÚC',
            ),
          ),
        );
        await tester.pump();
        final set1WidthOneCol = tester.getSize(find.text('SET 1').first).width;
        final set1ParentWidthOneCol = tester
            .getSize(
              find.ancestor(
                of: find.text('SET 1'),
                matching: find.byType(SizedBox),
              ).first,
            )
            .width;
        final fontOneCol =
            tester.widget<Text>(find.text('SET 1')).style!.fontSize!;

        await tester.pumpWidget(
          _wrapWithOverlay(
            size: size,
            child: RefereeScoreboardLayout(
              team1Name: 'Team A',
              team2Name: 'Team B',
              score1Text: '0',
              score2Text: '0',
              finishedSets: const [
                SetScoreData(score1: 11, score2: 7, isFinished: true),
                SetScoreData(score1: 9, score2: 11, isFinished: true),
                SetScoreData(score1: 11, score2: 5, isFinished: true),
                SetScoreData(score1: 8, score2: 11, isFinished: true),
              ],
              bestOf: 5,
              isTeam1Serving: true,
              isTeam2Serving: false,
              onPickWinner: () {},
              pickWinnerLabel: 'KẾT THÚC',
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.text('SET 5'), findsOneWidget);

        final set1ParentWidthFiveCols = tester
            .getSize(
              find.ancestor(
                of: find.text('SET 1'),
                matching: find.byType(SizedBox),
              ).first,
            )
            .width;
        final fontFiveCols =
            tester.widget<Text>(find.text('SET 1')).style!.fontSize!;

        expect(set1ParentWidthFiveCols, lessThan(set1ParentWidthOneCol));
        expect(fontFiveCols, lessThan(fontOneCol));
        expect(set1WidthOneCol, greaterThan(0));
      },
    );
  });

  group('TennisRefereeScoreboardLayout', () {
    testWidgets(
      'aligns KẾT THÚC with side +/- buttons and keeps timer clear of top bar',
      (tester) async {
        const size = Size(667, 375);
        await tester.pumpWidget(
          _wrapWithOverlay(
            size: size,
            child: TennisRefereeScoreboardLayout(
              team1DisplayName: 'Quốc\nHoàng Triều',
              team2DisplayName: 'Nguyễn Xuân Hoàn\nPhạm Văn Chính',
              score1Text: '0',
              score2Text: '0',
              currentSet1Text: '0',
              currentSet2Text: '0',
              finishedSets: const [
                SetScoreData(score1: 6, score2: 6, isFinished: true),
              ],
              bestOf: 3,
              isTeam1Serving: true,
              isTeam2Serving: false,
              startedAt: DateTime.now().subtract(const Duration(minutes: 94)),
              onIncrement1: () {},
              onDecrement1: () {},
              onIncrement2: () {},
              onDecrement2: () {},
              onPickWinner: () {},
              pickWinnerLabel: 'KẾT THÚC',
            ),
          ),
        );
        await tester.pump();

        expect(tester.takeException(), isNull);

        final overlayBarRect = tester.getRect(
          find.byKey(const Key('overlay_tab_bar')),
        );
        final timerFinder = find.textContaining(':');
        expect(timerFinder, findsOneWidget);
        final timerRect = tester.getRect(timerFinder);
        expect(
          timerRect.top,
          greaterThan(overlayBarRect.bottom),
          reason: 'Tennis timer must stay below the Tính điểm | Phạm lỗi bar',
        );

        final buttonRect = tester.getRect(
          find.ancestor(
            of: find.text('KẾT THÚC'),
            matching: find.byType(OutlinedButton),
          ),
        );
        final minusIcons = find.byIcon(Icons.remove_rounded);
        final leftMinusBtn = tester.getRect(
          find
              .ancestor(
                of: minusIcons.first,
                matching: find.byType(Material),
              )
              .first,
        );
        expect(buttonRect.bottom, closeTo(leftMinusBtn.bottom, 0.5));
        expect(buttonRect.top, closeTo(leftMinusBtn.top, 0.5));
      },
    );

    testWidgets(
      'places tier toggle above timer with larger font size',
      (tester) async {
        const size = Size(667, 375);
        await tester.pumpWidget(
          _wrapWithOverlay(
            size: size,
            child: TennisRefereeScoreboardLayout(
              team1DisplayName: 'Player A',
              team2DisplayName: 'Player B',
              score1Text: '0',
              score2Text: '0',
              currentSet1Text: '0',
              currentSet2Text: '0',
              finishedSets: const [],
              bestOf: 3,
              isTeam1Serving: true,
              isTeam2Serving: false,
              startedAt: DateTime.now().subtract(const Duration(minutes: 5)),
              refereeTier: RefereeScoringTier.amateur,
              canChangeTier: true,
              onSelectTier: (_) {},
              onIncrement1: () {},
              onDecrement1: () {},
              onIncrement2: () {},
              onDecrement2: () {},
            ),
          ),
        );
        await tester.pump();

        expect(tester.takeException(), isNull);
        final amateurFinder = find.text('Nghiệp dư (1 set · No-Ad)');
        final proFinder = find.text('Chuyên nghiệp (Chuẩn giải)');
        final timerFinder = find.textContaining(':');
        expect(amateurFinder, findsOneWidget);
        expect(proFinder, findsOneWidget);
        expect(timerFinder, findsOneWidget);

        final amateurRect = tester.getRect(amateurFinder);
        final timerRect = tester.getRect(timerFinder);
        expect(amateurRect.bottom, lessThanOrEqualTo(timerRect.top));

        final amateurText = tester.widget<Text>(amateurFinder);
        expect(amateurText.style?.fontSize, greaterThanOrEqualTo(13));
      },
    );
  });
}
