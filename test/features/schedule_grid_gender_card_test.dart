import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/core/participants/participant_display.dart';
import 'package:app_quanly_giaidau/domain/entities/match.dart';
import 'package:app_quanly_giaidau/domain/entities/tournament.dart';
import 'package:app_quanly_giaidau/features/tournament/widgets/schedule_grid.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

MatchModel _match({String status = 'scheduled'}) => MatchModel(
  id: 'm1',
  round: 1,
  matchNumber: 1,
  team1Name: 'Đội A',
  team2Name: 'Đội B',
  divisionId: 'd1',
  status: status,
  bracketPosition: BracketPosition(round: 1, position: 1),
  court: 'Sân 1',
  courtId: 'san-1',
  courtName: 'Sân 1',
  scheduledTime: DateTime(2026, 10, 24, 8),
  durationMinutes: 60,
  updatedAt: DateTime.utc(2026, 1, 1),
);

Future<void> _pump(
  WidgetTester tester, {
  required MatchModel match,
  String? gender,
}) async {
  tester.view.physicalSize = const Size(600, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightTheme,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('vi'),
      home: Scaffold(
        body: SingleChildScrollView(
          child: ScheduleGrid(
            courts: const ['Sân 1'],
            matches: [match],
            startHour: 7,
            endHour: 10,
            onTapMatch: (_) {},
            divisionNameById: const {'d1': 'Đôi nam'},
            divisionMetadataById: {
              'd1': TournamentDivision(
                id: 'd1',
                name: 'Đôi nam',
                matchType: 'DOUBLES',
                genderRestriction: gender,
              ),
            },
          ),
        ),
      ),
    ),
  );
  // A live card pulses forever, so settle with a bounded pump.
  await tester.pump(const Duration(milliseconds: 100));
}

Color _stripeColor(WidgetTester tester) {
  final box = tester.widget<ColoredBox>(
    find.byKey(const ValueKey('schedule-match-stripe-m1')),
  );
  return box.color;
}

void main() {
  testWidgets('MALE division card has a blue stripe', (tester) async {
    await _pump(tester, match: _match(), gender: 'MALE');
    expect(_stripeColor(tester), const Color(0xFF2563EB));
  });

  testWidgets('FEMALE division card has a pink stripe', (tester) async {
    await _pump(tester, match: _match(), gender: 'FEMALE');
    expect(_stripeColor(tester), const Color(0xFFEC4899));
  });

  testWidgets('division without gender restriction is orange', (tester) async {
    await _pump(tester, match: _match());
    expect(_stripeColor(tester), const Color(0xFFEA580C));
  });

  testWidgets('live match shows a blinking dot instead of LIVE text', (
    tester,
  ) async {
    await _pump(
      tester,
      match: _match(status: 'LIVE'),
      gender: 'MALE',
    );
    expect(find.byKey(const ValueKey('schedule-live-dot-m1')), findsOneWidget);
    expect(find.text('LIVE'), findsNothing);
    // The stripe keeps its gender colour while live.
    expect(_stripeColor(tester), const Color(0xFF2563EB));
  });

  testWidgets('completed match says "Kết thúc" and has no live dot', (
    tester,
  ) async {
    await _pump(
      tester,
      match: _match(status: 'COMPLETED'),
      gender: 'MALE',
    );
    expect(find.text('Kết thúc'), findsOneWidget);
    expect(find.byKey(const ValueKey('schedule-live-dot-m1')), findsNothing);
  });

  testWidgets(
    'doubles players with different name lengths align set scores in fixed right columns',
    (tester) async {
      final match = _match(status: 'COMPLETED').copyWith(
        team1Id: 't1',
        team2Id: 't2',
        winnerId: 't1',
        team1Name: 'Hoàn / Thành',
        team2Name: 'Dương Tinh / Trương Phát',
        team1Players: const [
          ParticipantPlayer(slot: 1, fullName: 'Hoàn'),
          ParticipantPlayer(slot: 2, fullName: 'Thành'),
        ],
        team2Players: const [
          ParticipantPlayer(slot: 1, fullName: 'Dương Tinh'),
          ParticipantPlayer(slot: 2, fullName: 'Trương Phát'),
        ],
        sets: const [
          SetScore(score1: 13, score2: 15),
          SetScore(score1: 12, score2: 14),
        ],
      );
      await _pump(tester, match: match, gender: 'MALE');

      // Điểm set 1 của đội 1 (13) và đội 2 (15) phải thẳng cột (cùng toạ độ right).
      final set1Team1Right = tester.getRect(find.text('13')).right;
      final set1Team2Right = tester.getRect(find.text('15')).right;
      expect(set1Team1Right, closeTo(set1Team2Right, 0.5));

      // Điểm set 2 của đội 1 (12) và đội 2 (14) phải thẳng cột và sát mép phải thẻ.
      final set2Team1Right = tester.getRect(find.text('12')).right;
      final set2Team2Right = tester.getRect(find.text('14')).right;
      expect(set2Team1Right, closeTo(set2Team2Right, 0.5));

      final cardRight = tester
          .getRect(find.byKey(const ValueKey('schedule-match-m1')))
          .right;
      expect(cardRight - set2Team1Right, lessThanOrEqualTo(12));
    },
  );
}
