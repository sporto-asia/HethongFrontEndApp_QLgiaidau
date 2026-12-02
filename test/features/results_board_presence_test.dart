import 'package:app_quanly_giaidau/domain/entities/match.dart';
import 'package:app_quanly_giaidau/domain/entities/organizer_ops.dart';
import 'package:app_quanly_giaidau/features/tournament/widgets/results_match_board.dart';
import 'package:app_quanly_giaidau/features/tournament/widgets/results_match_row.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

MatchModel _match({
  String id = 'm1',
  String p1Id = 'p1',
  String p2Id = 'p2',
  bool isBye = false,
  String status = 'SCHEDULED',
}) => MatchModel(
  id: id,
  tournamentId: 't1',
  round: 1,
  matchNumber: 1,
  team1Id: p1Id,
  team2Id: p2Id,
  team1Name: 'Team 1',
  team2Name: 'Team 2',
  isBye: isBye,
  status: status,
  bracketPosition: const BracketPosition(round: 1, position: 1),
  updatedAt: DateTime.utc(2026, 11, 30),
);

Widget _wrap(Widget child) => MaterialApp(
  locale: const Locale('vi'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: Center(child: child)),
);

void main() {
  group('parseResultsFilter & resultsFilterToQuery', () {
    test('parses rosterReady and serializes back', () {
      expect(
        parseResultsFilter('rosterReady'),
        ResultsBoardFilter.rosterReady,
      );
      expect(
        resultsFilterToQuery(ResultsBoardFilter.rosterReady),
        'rosterReady',
      );
      expect(resultsFilterToQuery(ResultsBoardFilter.all), isNull);
      expect(parseResultsFilter('unknown'), ResultsBoardFilter.all);
    });
  });

  group('isMatchRosterReady', () {
    test('true only when non-BYE, both sides exist, and both are full', () {
      final presence = {
        'p1': const SidePresence(present: 2, total: 2),
        'p2': const SidePresence(present: 1, total: 1),
        'p3': const SidePresence(present: 1, total: 2),
      };

      expect(isMatchRosterReady(_match(), presence), isTrue);
      expect(
        isMatchRosterReady(_match(p2Id: 'p3'), presence),
        isFalse,
      );
      expect(
        isMatchRosterReady(_match(isBye: true), presence),
        isFalse,
      );
      expect(
        isMatchRosterReady(_match(p2Id: ''), presence),
        isFalse,
      );
      expect(isMatchRosterReady(_match(), null), isFalse);
    });
  });

  group('PresenceMark', () {
    testWidgets('renders full, partial badge, and none states', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PresenceMark(presence: SidePresence(present: 2, total: 2)),
              PresenceMark(presence: SidePresence(present: 1, total: 2)),
              PresenceMark(presence: SidePresence(present: 0, total: 2)),
              PresenceMark(presence: null),
            ],
          ),
        ),
      );

      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      expect(find.byIcon(Icons.remove_rounded), findsOneWidget);
      expect(find.text('1/2'), findsOneWidget);
      expect(find.text('—'), findsOneWidget);
    });
  });
}
