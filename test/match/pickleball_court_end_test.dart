import 'package:app_quanly_giaidau/core/di/repository_providers.dart';
import 'package:app_quanly_giaidau/domain/entities/match.dart';
import 'package:app_quanly_giaidau/domain/repositories/match_repository.dart';
import 'package:app_quanly_giaidau/domain/services/sport_rule_service.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_end_now.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_notifier.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_state.dart';
import 'package:app_quanly_giaidau/features/match/widgets/pickleball_court_panel.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:app_quanly_giaidau/providers/query_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _params = (tournamentId: 'tournament-1', matchId: 'match-1');

/// Results sent with a winner (the match being ended), oldest first.
final _ended =
    <({List<SetScoreData> sets, String? winnerId, String? reason})>[];

class _Writes extends Fake implements IMatchRepository {
  @override
  Future<void> updateScoreDetails(
    String tournamentId,
    String matchId, {
    required int p1SetsWon,
    required int p2SetsWon,
    required List<SetScoreData> scoreDetails,
    Map<String, dynamic>? scoreDetailsExtras,
    String? winnerId,
    String? overrideReason,
    int? expectedRevision,
    bool useLiteParticipantAccess = false,
    ({String date, String? time})? playedAt,
  }) async {
    if (winnerId == null) return;
    _ended.add((
      sets: scoreDetails,
      winnerId: winnerId,
      reason: overrideReason,
    ));
  }

  @override
  Future<MatchModel> updateCourtState(
    String matchId,
    Map<String, dynamic> courtState,
  ) async => _match();
}

/// The real score panel logic, started from a state the test chooses.
class _Panel extends ScorePanelNotifier {
  _Panel(super.arg, this.initial);

  final ScorePanelState initial;

  @override
  ScorePanelState build() => initial;
}

MatchModel _match() => MatchModel(
  id: 'match-1',
  tournamentId: 'tournament-1',
  round: 1,
  matchNumber: 1,
  team1Id: 'team-1',
  team2Id: 'team-2',
  team1Name: 'Team A',
  team2Name: 'Team B',
  team1Members: const ['An', 'Binh'],
  team2Members: const ['Chi', 'Dung'],
  status: 'LIVE',
  bracketPosition: const BracketPosition(round: 1, position: 1),
  updatedAt: DateTime.utc(2026, 12, 1),
);

const _config = SportConfig(
  kind: SportRuleKind.pickleball,
  scoringModel: SportScoringModel.rallyPointSet,
  bestOf: 3,
  setsToWin: 2,
  pointsPerSet: 11,
  mustWinByTwo: true,
  maxPoints: 15,
  tiebreakAt: 10,
);

ScorePanelState _state({
  required bool lite,
  List<SetScoreData> sets = const [],
  int p1 = 0,
  int p2 = 0,
}) => ScorePanelState(
  config: _config,
  isLite: lite,
  finishedSets: sets,
  rally: RallySetState(currentP1: p1, currentP2: p2),
  pickleball: const PickleballServeState(),
);

const _won = SetScoreData(score1: 11, score2: 5, isFinished: true);
const _lost = SetScoreData(score1: 5, score2: 11, isFinished: true);

/// Opens the panel on a second route, like the real scoring page, so that a
/// finished match can pop it.
Future<ProviderContainer> _pump(
  WidgetTester tester,
  ScorePanelState state, {
  Size size = const Size(740, 360),
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final match = _match();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        matchRepositoryProvider.overrideWithValue(_Writes()),
        singleMatchProvider.overrideWith((ref, params) => Stream.value(match)),
        scorePanelNotifierProvider.overrideWith2((arg) => _Panel(arg, state)),
      ],
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const Scaffold(
                      body: PickleballCourtPanel(
                        params: _params,
                        canScore: true,
                      ),
                    ),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(
    tester.element(find.byType(PickleballCourtPanel)),
  );
}

ScorePanelState _read(ProviderContainer c) =>
    c.read(scorePanelNotifierProvider(_params));

Future<void> _openEnd(WidgetTester tester) async {
  await tester.tap(find.text('END'));
  await tester.pumpAndSettle();
}

Future<void> _tapTwice(WidgetTester tester, String key) async {
  final button = find.byKey(ValueKey(key));
  await tester.tap(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

/// Lets the debounced live sync run while the tree is alive.
Future<void> _flush(WidgetTester tester) =>
    tester.pump(const Duration(seconds: 2));

Finder _key(String key) => find.byKey(ValueKey(key));

void main() {
  setUp(_ended.clear);

  group('TC-PB-END the shared KẾT THÚC dialog on the pickleball court', () {
    testWidgets('TC-PB-END-01 Lite, tied: no game card, both teams can be '
        'picked, the tied set cannot be ended', (tester) async {
      await _pump(
        tester,
        _state(lite: true, sets: const [_won, _lost], p1: 4, p2: 4),
      );
      await _openEnd(tester);

      expect(find.text('End game'), findsNothing);
      expect(find.text('End set 3'), findsOneWidget);
      expect(find.text('The set is tied 4-4'), findsOneWidget);
      expect(_key('court-end-set'), findsNothing);
      expect(_key('court-end-match-1'), findsOneWidget);
      expect(_key('court-end-match-2'), findsOneWidget);
      expect(
        find.text('Tied 1-1 (11-5, 5-11, 4-4), pick the winner'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await _flush(tester);
    });

    testWidgets('TC-PB-END-02 Lite, one team ahead: a big leader button and '
        'a small exception line for the other', (tester) async {
      await _pump(tester, _state(lite: true, sets: const [_won], p1: 2, p2: 2));
      await _openEnd(tester);

      expect(_key('court-end-match-1'), findsOneWidget);
      expect(_key('court-end-match-2'), findsNothing);
      expect(_key('court-end-upset-2'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await _flush(tester);
    });

    testWidgets('TC-PB-END-03 standard rules, tied in sets: no winner pick, '
        'play on; the set can still be ended', (tester) async {
      await _pump(
        tester,
        _state(lite: false, sets: const [_won], p1: 4, p2: 6),
      );
      await _openEnd(tester);

      expect(_key('court-end-match-1'), findsNothing);
      expect(_key('court-end-match-2'), findsNothing);
      expect(
        find.text('Tied 1-1 (11-5, 4-6): play on to decide it'),
        findsOneWidget,
      );
      expect(find.text('4-6 → set 3'), findsOneWidget);
      expect(_key('court-end-set'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await _flush(tester);
    });

    testWidgets('TC-PB-END-04 standard rules, a leader: no exception line', (
      tester,
    ) async {
      await _pump(
        tester,
        _state(lite: false, sets: const [_won], p1: 6, p2: 4),
      );
      await _openEnd(tester);

      expect(_key('court-end-match-1'), findsOneWidget);
      expect(_key('court-end-upset-2'), findsNothing);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await _flush(tester);
    });

    testWidgets('TC-PB-END-05 nothing to end: a note instead of a dead '
        'dialog', (tester) async {
      await _pump(tester, _state(lite: false));
      await _openEnd(tester);

      expect(find.text('End match'), findsNothing);
      expect(
        find.text('Nothing to end yet: score a point first'),
        findsOneWidget,
      );
      await _flush(tester);
    });

    testWidgets('TC-PB-END-06 Lite exception: the team behind wins, the tied '
        'set goes unfinished, with the reason; the page closes', (
      tester,
    ) async {
      await _pump(tester, _state(lite: true, sets: const [_won], p1: 2, p2: 2));
      await _openEnd(tester);
      await _tapTwice(tester, 'court-end-upset-2');

      expect(_ended, hasLength(1));
      expect(_ended.single.winnerId, 'team-2');
      expect(
        [
          for (final s in _ended.single.sets)
            (s.score1, s.score2, s.isFinished),
        ],
        [(11, 5, true), (2, 2, false)],
      );
      expect(
        _ended.single.reason,
        'Referee picked the winner as an exception, not by the score on court',
      );
      expect(find.byType(PickleballCourtPanel), findsNothing);
    });

    testWidgets('TC-PB-END-07 Lite leader at a tied open set: the tied set '
        'is not sent as finished', (tester) async {
      await _pump(tester, _state(lite: true, sets: const [_won], p1: 2, p2: 2));
      await _openEnd(tester);
      await _tapTwice(tester, 'court-end-match-1');

      expect(_ended, hasLength(1));
      expect(_ended.single.winnerId, 'team-1');
      expect(
        [
          for (final s in _ended.single.sets)
            (s.score1, s.score2, s.isFinished),
        ],
        [(11, 5, true), (2, 2, false)],
      );
    });

    testWidgets('TC-PB-END-08 the set card ends the set and the next starts', (
      tester,
    ) async {
      final c = await _pump(tester, _state(lite: true, p1: 5, p2: 3));
      await _openEnd(tester);
      expect(find.text('5-3 → set 2'), findsOneWidget);

      await tester.tap(_key('court-end-set'));
      await tester.pumpAndSettle();

      final set = _read(c).finishedSets.single;
      expect((set.score1, set.score2, set.isFinished), (5, 3, true));
      expect(_read(c).rally?.currentP1, 0);
      await _flush(tester);
    });

    for (final size in const [
      Size(740, 360),
      Size(360, 740),
      Size(1024, 600),
    ]) {
      testWidgets('TC-PB-END-09 the dialog fits at '
          '${size.width.toInt()}x${size.height.toInt()}', (tester) async {
        await _pump(
          tester,
          _state(lite: true, sets: const [_won], p1: 2, p2: 2),
          size: size,
        );
        await _openEnd(tester);

        expect(tester.takeException(), isNull);
        expect(find.text('End match'), findsOneWidget);
        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();
        await _flush(tester);
      });
    }
  });

  group('TC-PB-WB2 ⋯ menu: end at the target at once, or win by 2', () {
    testWidgets('TC-PB-WB2-01 default follows the configuration (win by 2): '
        '11-10 is not the end, 12-10 is', (tester) async {
      final c = await _pump(tester, _state(lite: true, p1: 11, p2: 10));
      expect(_read(c).pickleballWinByTwo, isTrue);
      expect(_read(c).pickleballSetDue, isFalse);
      c
          .read(scorePanelNotifierProvider(_params).notifier)
          .pickleballAwardPoint(true);
      expect(_read(c).pickleballSetDue, isTrue);
      await _flush(tester);
    });

    testWidgets('TC-PB-WB2-02 "end at once": 11-10 ends, 10-9 does not; win '
        'by 2 still stops at the cap (15-14)', (tester) async {
      final c = await _pump(tester, _state(lite: true, p1: 10, p2: 9));
      final panel = c.read(scorePanelNotifierProvider(_params).notifier);
      panel.pickleballSetWinByTwo(false);
      expect(_read(c).pickleballWinByTwo, isFalse);
      expect(_read(c).pickleballSetDue, isFalse);
      panel.pickleballRestoreStep(
        rally: const RallySetState(currentP1: 11, currentP2: 10),
        serve: const PickleballServeState(),
      );
      expect(_read(c).pickleballSetDue, isTrue);

      panel.pickleballSetWinByTwo(true);
      expect(_read(c).pickleballSetDue, isFalse);
      panel.pickleballRestoreStep(
        rally: const RallySetState(currentP1: 15, currentP2: 14),
        serve: const PickleballServeState(),
      );
      expect(_read(c).pickleballSetDue, isTrue);
      await _flush(tester);
    });

    testWidgets('TC-PB-WB2-03 Lite, "end at once": the point that reaches 11 '
        'opens KẾT THÚC by itself', (tester) async {
      final c = await _pump(tester, _state(lite: true, p1: 10, p2: 10));
      c
          .read(scorePanelNotifierProvider(_params).notifier)
          .pickleballSetWinByTwo(false);
      await tester.pump();

      await tester.tap(find.byTooltip('Add point for team 1'));
      await tester.pumpAndSettle();

      expect(find.text('End match'), findsOneWidget);
      expect(find.text('11-10 → set 2'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await _flush(tester);
    });

    testWidgets('TC-PB-WB2-04 Lite, win by 2: 11-10 plays on, no dialog', (
      tester,
    ) async {
      await _pump(tester, _state(lite: true, p1: 10, p2: 10));

      await tester.tap(find.byTooltip('Add point for team 1'));
      await tester.pumpAndSettle();

      expect(find.text('End match'), findsNothing);
      await _flush(tester);
    });

    testWidgets('TC-PB-WB2-05 one tap in the ⋯ menu switches the rule; past '
        'the new end it opens KẾT THÚC at once', (tester) async {
      final c = await _pump(tester, _state(lite: true, p1: 11, p2: 10));
      await tester.tap(find.byTooltip('More actions'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('To 11 points: win by 2'));
      await tester.pumpAndSettle();

      expect(_read(c).pickleballWinByTwo, isFalse);
      expect(find.text('11-10 → set 2'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('More actions'));
      await tester.pumpAndSettle();
      expect(find.text('To 11 points: end at once'), findsOneWidget);
      await tester.tap(find.text('To 11 points: end at once'));
      await tester.pumpAndSettle();
      expect(_read(c).pickleballWinByTwo, isTrue);
      await _flush(tester);
    });

    testWidgets('TC-PB-WB2-06 standard rules keep the tournament rule: no '
        'switch in the menu', (tester) async {
      await _pump(tester, _state(lite: false, p1: 3, p2: 2));
      await tester.tap(find.byTooltip('More actions'));
      await tester.pumpAndSettle();

      expect(find.textContaining('To 11 points'), findsNothing);
      await _flush(tester);
    });
  });
}
