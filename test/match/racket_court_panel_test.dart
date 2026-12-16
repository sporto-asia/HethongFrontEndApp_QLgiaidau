import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/core/di/repository_providers.dart';
import 'package:app_quanly_giaidau/domain/entities/match.dart';
import 'package:app_quanly_giaidau/domain/repositories/match_repository.dart';
import 'package:app_quanly_giaidau/domain/services/racket_court_layout.dart';
import 'package:app_quanly_giaidau/domain/services/sport_rule_service.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_notifier.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_racket.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_state.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_tennis.dart';
import 'package:app_quanly_giaidau/features/match/widgets/racket_court_panel.dart';
import 'package:app_quanly_giaidau/features/match/widgets/racket_court_view.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:app_quanly_giaidau/providers/query_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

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
  ) async => _match(doubles: true);
}

/// The real score panel logic, started from a state the test chooses.
class _Panel extends ScorePanelNotifier {
  _Panel(super.arg, this.initial);

  final ScorePanelState initial;

  @override
  ScorePanelState build() => initial;
}

MatchModel _match({required bool doubles, bool scheduled = false}) =>
    MatchModel(
      id: 'match-1',
      tournamentId: 'tournament-1',
      round: 1,
      matchNumber: 1,
      team1Id: 'team-1',
      team2Id: 'team-2',
      team1Name: 'Team A',
      team2Name: 'Team B',
      team1Members: doubles ? const ['An', 'Binh'] : const ['An'],
      team2Members: doubles ? const ['Chi', 'Dung'] : const ['Chi'],
      status: scheduled ? 'SCHEDULED' : 'LIVE',
      bracketPosition: const BracketPosition(round: 1, position: 1),
      updatedAt: DateTime.utc(2026, 11, 1),
    );

ScorePanelState _badminton() => ScorePanelState(
  config: resolveSportConfig(null, SportRuleKind.badminton),
  rally: const RallySetState(),
);

ScorePanelState _tennis() => ScorePanelState(
  config: resolveSportConfig({
    'kind': 'TENNIS',
    'setsToWin': 2,
    'format': const <String, dynamic>{},
  }, SportRuleKind.tennis),
  tennis: const TennisGameState(),
);

ScorePanelState _tennisDoubles({
  Map<String, dynamic> format = const {},
  TennisGameState tennis = const TennisGameState(),
}) => ScorePanelState(
  config: resolveSportConfig({
    'kind': 'TENNIS',
    'setsToWin': 2,
    'format': format,
  }, SportRuleKind.tennis),
  tennis: tennis,
  tennisDoubles: true,
);

Future<ProviderContainer> _pump(
  WidgetTester tester,
  ScorePanelState state, {
  required bool doubles,
  bool readOnly = false,
  bool scheduled = false,
  Size size = const Size(900, 420),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final match = _match(doubles: doubles, scheduled: scheduled);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        matchRepositoryProvider.overrideWithValue(_Writes()),
        singleMatchProvider.overrideWith((ref, params) => Stream.value(match)),
        scorePanelNotifierProvider.overrideWith2((arg) => _Panel(arg, state)),
      ],
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: RacketCourtPanel(params: _params, isReadOnly: readOnly),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
  return ProviderScope.containerOf(
    tester.element(find.byType(RacketCourtPanel)),
  );
}

Future<void> _flush(WidgetTester tester) async {
  // Let the notifier's debounced live-score sync run while the tree is alive.
  await tester.pump(const Duration(seconds: 2));
}

ScorePanelState _read(ProviderContainer c) =>
    c.read(scorePanelNotifierProvider(_params));

/// The tap of a round court button; null while it is greyed out.
GestureTapCallback? _onTap(WidgetTester tester, String tooltip) => tester
    .widget<InkWell>(
      find.descendant(
        of: find.byTooltip(tooltip),
        matching: find.byType(InkWell),
      ),
    )
    .onTap;

void main() {
  testWidgets(
    'TC-RACKET-TIER-01 tennis has no amateur/pro picker and keeps the tournament rules',
    (tester) async {
      final c = await _pump(tester, _tennis(), doubles: false);
      expect(find.textContaining('Nghiệp dư'), findsNothing);
      expect(find.textContaining('Chuyên nghiệp'), findsNothing);
      // The tournament plays best of 3 sets: no 1-set No-Ad override.
      expect(_read(c).config.setsToWin, 2);
      expect(_read(c).config.noAd, isFalse);
      await _flush(tester);
    },
  );

  testWidgets(
    'TC-RACKET-TIER-02 badminton and read-only courts show no tier toggle',
    (tester) async {
      await _pump(tester, _badminton(), doubles: true);
      expect(find.textContaining('Nghiệp dư'), findsNothing);
      await _pump(tester, _tennis(), doubles: false, readOnly: true);
      expect(find.textContaining('Nghiệp dư'), findsNothing);
    },
  );

  testWidgets('TC-RACKET-P-01 first server is picked by tapping a player', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final c = await _pump(tester, _badminton(), doubles: true);
    // No hint strip over the court: the server cell says who serves.
    expect(find.text('Tap a player to choose who serves first.'), findsNothing);
    // Team 1 serves by default until the referee taps someone else.
    expect(_read(c).racketServerTeam, 1);
    await tester.tap(find.text('Dung'));
    await tester.pump();
    expect(_read(c).racketServerTeam, 2);
    expect(_read(c).racketServerPlayerIndex(doubles: true), 1);
    expect(
      find.bySemanticsLabel(RegExp(r'^\w+: \w+, Serving')),
      findsOneWidget,
    );
    // Still 0-0, so the server can be changed again; the hint goes with the
    // first point.
    await tester.tap(find.byTooltip('Add point for team 2'));
    await tester.pump();
    expect(find.text('Tap a player to choose who serves first.'), findsNothing);
    await _flush(tester);
    semantics.dispose();
  });

  testWidgets('TC-RACKET-P-02 plus adds a point and moves the call', (
    tester,
  ) async {
    final c = await _pump(tester, _badminton(), doubles: true);
    await tester.tap(find.text('An'));
    await tester.pump();
    await tester.tap(find.byTooltip('Add point for team 1'));
    await tester.pump();
    expect(_read(c).rally!.currentP1, 1);
    expect(find.text('1'), findsWidgets);
    await _flush(tester);
  });

  testWidgets('TC-RACKET-P-03 undo restores the score and the server', (
    tester,
  ) async {
    final c = await _pump(tester, _badminton(), doubles: true);
    await tester.tap(find.text('An'));
    await tester.pump();
    await tester.tap(find.byTooltip('Add point for team 2'));
    await tester.pump();
    expect(_read(c).racketServerTeam, 2);
    await tester.tap(find.byTooltip('Undo'));
    await tester.pump();
    expect(_read(c).rally!.currentP2, 0);
    expect(_read(c).racketServerTeam, 1);
    await _flush(tester);
  });

  testWidgets(
    'TC-RACKET-REDO-UI-01 redo stays grey until undo, then brings the point back',
    (tester) async {
      final c = await _pump(tester, _tennis(), doubles: false);
      await tester.tap(find.text('An'));
      await tester.pump();
      await tester.tap(find.byTooltip('Add point for team 1'));
      await tester.pump();

      final redo = find.byTooltip('Redo');
      expect(_onTap(tester, 'Redo'), isNull);

      await tester.tap(find.byTooltip('Undo'));
      await tester.pump();
      expect(_read(c).tennis!.team1GamePoints, 0);
      expect(_onTap(tester, 'Redo'), isNotNull);

      await tester.tap(redo);
      await tester.pump();
      expect(_read(c).tennis!.team1GamePoints, 1);
      expect(find.text('15'), findsOneWidget);
      expect(_onTap(tester, 'Redo'), isNull);
      await _flush(tester);
    },
  );

  testWidgets(
    'TC-RACKET-REDO-UI-04 at 2-1 undo and redo cover points and Change serve',
    (tester) async {
      final c = await _pump(tester, _tennisDoubles(), doubles: true);
      await tester.tap(find.text('An'));
      await tester.pump();
      for (final team in [1, 1, 2]) {
        await tester.tap(find.byTooltip('Add point for team $team'));
        await tester.pump();
      }
      expect(_read(c).tennis!.team1GamePoints, 2);
      final before = _read(c).racketServerTeam;

      await tester.tap(find.text('Change serve'));
      await tester.pump();
      expect(_read(c).racketServerTeam, isNot(before));

      // Undo: the serve change first, then the last point.
      await tester.tap(find.byTooltip('Undo'));
      await tester.pump();
      expect(_read(c).racketServerTeam, before);
      expect(_onTap(tester, 'Undo'), isNotNull);
      await tester.tap(find.byTooltip('Undo'));
      await tester.pump();
      expect(_read(c).tennis!.team2GamePoints, 0);

      // Redo brings both back in order.
      expect(_onTap(tester, 'Redo'), isNotNull);
      await tester.tap(find.byTooltip('Redo'));
      await tester.pump();
      expect(_read(c).tennis!.team2GamePoints, 1);
      await tester.tap(find.byTooltip('Redo'));
      await tester.pump();
      expect(_read(c).racketServerTeam, isNot(before));
      expect(_onTap(tester, 'Redo'), isNull);
      await _flush(tester);
    },
  );

  group('TC-TN-DEUCE-MENU-02 the 40-40 rule in the court ⋯ menu', () {
    testWidgets('tennis: one row shows the rule in play, a tap switches it', (
      tester,
    ) async {
      final c = await _pump(tester, _tennis(), doubles: false);
      await tester.tap(find.byTooltip('More actions'));
      await tester.pumpAndSettle();
      expect(find.text('At 40-40'), findsOneWidget);
      expect(find.text('Deuce · win by 2 (AD)'), findsOneWidget);
      expect(find.text('Golden point'), findsNothing);

      await tester.tap(find.text('At 40-40'));
      await tester.pumpAndSettle();

      expect(_read(c).tennisDeuceRule, isFalse);
      await _flush(tester);
    });

    testWidgets('badminton has no 40-40 rule', (tester) async {
      await _pump(tester, _badminton(), doubles: false);
      await tester.tap(find.byTooltip('More actions'));
      await tester.pumpAndSettle();
      expect(find.text('At 40-40'), findsNothing);
    });
  });

  testWidgets(
    'TC-RACKET-MENU-COMPACT-01 the court menu leaves out what never works here',
    (tester) async {
      await _pump(tester, _tennis(), doubles: false);
      await tester.tap(find.byTooltip('More actions'));
      await tester.pumpAndSettle();
      for (final label in ['Restore automatic', 'Auto switch ends']) {
        expect(find.text(label), findsNothing, reason: label);
      }
      expect(find.text('Choose server'), findsOneWidget);
    },
  );

  testWidgets('TC-TN-TB-NOTE-01 the tie-break shows no serve/ends note', (
    tester,
  ) async {
    final c = await _pump(tester, _tennis(), doubles: false);
    await tester.tap(find.byTooltip('Tiebreak'));
    await tester.pump();
    expect(_read(c).tennisInTiebreak, isTrue);
    expect(find.textContaining('Tie-break 7'), findsNothing);
    await _flush(tester);
  });

  testWidgets(
    'TC-TN-SERVE-4-01 Change serve walks the ball over all four players, nobody moves',
    (tester) async {
      await _pump(tester, _tennisDoubles(), doubles: true);
      await tester.tap(find.text('An'));
      await tester.pump();
      List<RacketCourtCell> cells() =>
          tester.widget<RacketCourtView>(find.byType(RacketCourtView)).cells;
      String spot(RacketCourtCell x) => '${x.team}${x.rightCourt ? 'R' : 'L'}';
      Map<String, String> places() => {
        for (final x in cells())
          if (x.playerIndex != null) '${x.team}/${x.playerIndex}': spot(x),
      };
      final start = places();
      final served = <String>{};
      for (var i = 0; i < 4; i++) {
        await tester.tap(find.text('Change serve'));
        await tester.pump();
        expect(places(), start, reason: 'press ${i + 1}');
        served.add(
          spot(cells().firstWhere((x) => x.role == CourtCellRole.server)),
        );
      }
      expect(served, hasLength(4));

      // Undo brings the serve back; the old spot must not stick to it.
      await tester.tap(find.byTooltip('Undo'));
      await tester.pump();
      await tester.tap(find.byTooltip('Undo'));
      await tester.pump();
      expect(places(), start);
      await _flush(tester);
    },
  );

  testWidgets(
    'TC-RACKET-REDO-UI-02 undo and redo are round icon buttons without words',
    (tester) async {
      await _pump(tester, _tennis(), doubles: false);
      expect(find.byTooltip('Undo'), findsOneWidget);
      expect(find.byTooltip('Redo'), findsOneWidget);
      expect(find.text('Undo'), findsNothing);
      expect(find.text('Redo'), findsNothing);
    },
  );

  for (final size in const [Size(320, 568), Size(568, 320), Size(1024, 768)]) {
    testWidgets(
      'TC-RACKET-REDO-UI-03 undo / redo fit at ${size.width.toInt()}x${size.height.toInt()}',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await _pump(tester, _tennis(), doubles: true);
        expect(find.byTooltip('Redo'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('TC-RACKET-P-04 tennis shows 15 after one point', (tester) async {
    final c = await _pump(tester, _tennis(), doubles: false);
    await tester.tap(find.text('An'));
    await tester.pump();
    await tester.tap(find.byTooltip('Add point for team 1'));
    await tester.pump();
    expect(_read(c).tennis!.team1GamePoints, 1);
    expect(find.text('15'), findsOneWidget);
    await _flush(tester);
  });

  testWidgets('TC-RACKET-P-05 singles shows one name per side', (tester) async {
    await _pump(tester, _tennis(), doubles: false);
    expect(find.text('An'), findsOneWidget);
    expect(find.text('Chi'), findsOneWidget);
    expect(find.text('Binh'), findsNothing);
  });

  testWidgets('TC-RACKET-P-06 menu lets the referee correct the server', (
    tester,
  ) async {
    final c = await _pump(tester, _badminton(), doubles: true);
    await tester.tap(find.text('An'));
    await tester.pump();
    await tester.tap(find.byTooltip('Add point for team 1'));
    await tester.pump();
    await tester.tap(find.byTooltip('More actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose server'));
    await tester.pumpAndSettle();
    expect(
      find.text('Tap the player who is serving to correct it.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Chi'));
    await tester.pump();
    expect(_read(c).racketServerTeam, 2);
    expect(
      find.text('Tap the player who is serving to correct it.'),
      findsNothing,
    );
    await _flush(tester);
  });

  testWidgets('TC-RACKET-P-07 a read-only panel has no score buttons', (
    tester,
  ) async {
    await _pump(tester, _badminton(), doubles: true, readOnly: true);
    expect(find.byTooltip('Add point for team 1'), findsNothing);
    expect(find.byTooltip('Undo'), findsNothing);
  });

  testWidgets('TC-RACKET-P-08 doubles after minus says the server is unknown', (
    tester,
  ) async {
    await _pump(tester, _badminton(), doubles: true);
    await tester.tap(find.text('An'));
    await tester.pump();
    for (final tip in [
      'Add point for team 1',
      'Add point for team 1',
      'Remove point for team 1',
    ]) {
      await tester.tap(find.byTooltip(tip));
      await tester.pump();
    }
    await tester.tap(find.byTooltip('Add point for team 1'));
    await tester.pump();
    // The hint strip is gone; the court simply shows no server.
    expect(
      find.text('Server unknown. Undo, or ⋯ → Choose server.'),
      findsNothing,
    );
    await _flush(tester);
  });

  testWidgets(
    'TC-RACKET-P-09 tennis doubles: pick the server, receiver shows',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final c = await _pump(tester, _tennisDoubles(), doubles: true);
      expect(find.text('Tap a player to choose who serves.'), findsNothing);
      await tester.tap(find.text('Binh'));
      await tester.pump();
      expect(_read(c).racketServerPlayerIndex(doubles: true), 1);
      expect(
        find.bySemanticsLabel(RegExp(r'^\w+: \w+, Serving')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp(r'^\w+: \w+, RECEIVE')),
        findsOneWidget,
      );
      expect(find.text('Tap a receiver to swap who receives.'), findsNothing);
      await _flush(tester);
      semantics.dispose();
    },
  );

  testWidgets('TC-RACKET-P-10 locked receivers only get the correction', (
    tester,
  ) async {
    final c = await _pump(tester, _tennisDoubles(), doubles: true);
    await tester.tap(find.text('An'));
    await tester.pump();
    await tester.tap(find.text('Chi'));
    await tester.pumpAndSettle();
    expect(find.text('Swap right/left'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add point for team 1'));
    await tester.pump();
    await tester.tap(find.text('Chi'));
    await tester.pumpAndSettle();
    expect(find.text('Swap right/left'), findsNothing);
    await tester.tap(find.text('Correction: swap the receiver for this game'));
    await tester.pumpAndSettle();
    expect(_read(c).tennisCourt.gameFix?.playerIndex, 1);
    await _flush(tester);
  });

  testWidgets(
    'TC-RACKET-P-13 the serving pair swap moves the players, the server stays',
    (tester) async {
      final c = await _pump(tester, _tennisDoubles(), doubles: true);
      await tester.tap(find.text('Binh'));
      await tester.pump();
      expect(_read(c).racketServerPlayerIndex(doubles: true), 1);
      final swaps = find.byTooltip('Swap left and right');
      expect(swaps, findsNWidgets(2));
      final binhBefore = tester.getCenter(find.text('Binh'));
      final anBefore = tester.getCenter(find.text('An'));
      // Team 1 serves and plays the first (left) half.
      await tester.tap(swaps.first);
      await tester.pumpAndSettle();
      expect(_read(c).racketServerTeam, 1);
      expect(_read(c).racketServerPlayerIndex(doubles: true), 1);
      expect(tester.getCenter(find.text('Binh')), anBefore);
      expect(tester.getCenter(find.text('An')), binhBefore);
      await _flush(tester);
    },
  );

  testWidgets('TC-COURT-LAND-04 a swap shows no SnackBar, undo restores', (
    tester,
  ) async {
    await _pump(tester, _tennisDoubles(), doubles: true);
    final chi = tester.getCenter(find.text('Chi'));
    final dung = tester.getCenter(find.text('Dung'));
    // Team 2 does not serve: its swap is a step that Undo takes back.
    await tester.tap(find.byTooltip('Swap left and right').last);
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.text('Chi')), dung);
    expect(find.byType(SnackBar), findsNothing);
    await tester.tap(find.byTooltip('Undo'));
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.text('Chi')), chi);
    await _flush(tester);
  });

  testWidgets('TC-COURT-LAND-05 the serving pair swap shows no SnackBar', (
    tester,
  ) async {
    await _pump(tester, _tennisDoubles(), doubles: true);
    await tester.tap(find.text('Binh'));
    await tester.pump();
    final an = tester.getCenter(find.text('An'));
    final swap = find.byTooltip('Swap left and right').first;
    await tester.tap(swap);
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    // Pressing the swap again puts them back.
    await tester.tap(swap);
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.text('An')), an);
    await _flush(tester);
  });

  testWidgets('TC-RACKET-P-12 picking the server twice moves nobody', (
    tester,
  ) async {
    final c = await _pump(tester, _tennisDoubles(), doubles: true);
    final an = tester.getCenter(find.text('An'));
    final binh = tester.getCenter(find.text('Binh'));
    await tester.tap(find.text('Binh'));
    await tester.pump();
    expect(_read(c).racketServerPlayerIndex(doubles: true), 1);
    expect(tester.getCenter(find.text('An')), an);
    expect(tester.getCenter(find.text('Binh')), binh);
    await tester.tap(find.text('An'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('This player serves'));
    await tester.pumpAndSettle();
    expect(_read(c).racketServerPlayerIndex(doubles: true), 0);
    expect(tester.getCenter(find.text('An')), an);
    expect(tester.getCenter(find.text('Binh')), binh);
    await _flush(tester);
  });

  testWidgets('TC-RACKET-P-14 a server picked in place still changes cell '
      'every point', (tester) async {
    final c = await _pump(tester, _tennisDoubles(), doubles: true);
    final an = tester.getCenter(find.text('An'));
    final binh = tester.getCenter(find.text('Binh'));
    // Binh stands in the left cell; the pick keeps him there.
    await tester.tap(find.text('Binh'));
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.text('Binh')), binh);
    final notifier = c.read(scorePanelNotifierProvider(_params).notifier);
    notifier.tennisAwardPoint(false); // 0-15: the pair swaps cells
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.text('Binh')), an);
    expect(tester.getCenter(find.text('An')), binh);
    notifier.tennisAwardPoint(true); // 15-15: back where they started
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.text('Binh')), binh);
    expect(tester.getCenter(find.text('An')), an);
    await _flush(tester);
  });

  testWidgets('TC-RACKET-P-11 No-Ad 40-40 offers the deciding receiver', (
    tester,
  ) async {
    final state = _tennisDoubles(
      format: const {'noAd': true},
      tennis: const TennisGameState(team1GamePoints: 3, team2GamePoints: 3),
    );
    await _pump(tester, state, doubles: true);
    expect(
      find.text('Deciding point: tap a receiver to choose who returns.'),
      findsNothing,
    );
    await tester.tap(find.text('Dung'));
    await tester.pumpAndSettle();
    expect(find.text('This player returns the deciding point'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
  });

  for (final size in const [Size(320, 640), Size(768, 1024)]) {
    testWidgets(
      'TC-RACKET-P-12 tennis doubles menu fits at ${size.width.toInt()} px',
      (tester) async {
        await _pump(tester, _tennisDoubles(), doubles: true, size: size);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('An'));
        await tester.pump();
        await tester.tap(find.byTooltip('Add point for team 1'));
        await tester.pump();
        await tester.tap(find.text('Binh'));
        await tester.pumpAndSettle();
        expect(find.text('Correction: this player is serving'), findsOneWidget);
        expect(tester.takeException(), isNull);
        final button = tester.getSize(
          find.ancestor(
            of: find.text('Correction: this player is serving'),
            matching: find.byType(FilledButton),
          ),
        );
        expect(button.height, greaterThanOrEqualTo(44));
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();
        await _flush(tester);
      },
    );
  }

  testWidgets(
    'TC-RACKET-TB-UI-01 the Tiebreak switch on top, taken back by Undo / Redo',
    (tester) async {
      final c = await _pump(tester, _tennis(), doubles: false);
      final tiebreak = find.byTooltip('Tiebreak');
      expect(_onTap(tester, 'Tiebreak'), isNotNull);

      await tester.tap(tiebreak);
      await tester.pump();
      expect(_read(c).tennisInTiebreak, isTrue);

      await tester.tap(find.byTooltip('Undo'));
      await tester.pump();
      expect(_read(c).tennisInTiebreak, isFalse);

      await tester.tap(find.byTooltip('Redo'));
      await tester.pump();
      expect(_read(c).tennisInTiebreak, isTrue);
      await _flush(tester);
    },
  );

  testWidgets(
    'TC-RACKET-TB-UI-02 the switch greys out once the game has a point',
    (tester) async {
      await _pump(tester, _tennis(), doubles: false);
      await tester.tap(find.text('An'));
      await tester.pump();
      await tester.tap(find.byTooltip('Add point for team 1'));
      await tester.pump();
      expect(_onTap(tester, 'Tiebreak'), isNull);
      await _flush(tester);
    },
  );

  testWidgets('TC-RACKET-TB-UI-03 badminton has no Tiebreak switch', (
    tester,
  ) async {
    await _pump(tester, _badminton(), doubles: false);
    expect(find.byTooltip('Tiebreak'), findsNothing);
  });

  for (final size in const [Size(320, 568), Size(568, 320)]) {
    testWidgets(
      'TC-RACKET-TB-UI-04 the switch fits at ${size.width.toInt()}x${size.height.toInt()}',
      (tester) async {
        await _pump(tester, _tennisDoubles(), doubles: true, size: size);
        expect(find.byTooltip('Tiebreak'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('TC-RACKET-P-40 a point at 40-40 asks: END GAME ends it', (
    tester,
  ) async {
    final state = _tennisDoubles(
      tennis: const TennisGameState(team1GamePoints: 3, team2GamePoints: 3),
    );
    final c = await _pump(tester, state, doubles: true);
    await tester.tap(find.byTooltip('Add point for team 1'));
    await tester.pumpAndSettle();
    expect(find.text('END GAME'), findsOneWidget);
    expect(find.text('WIN BY 2'), findsOneWidget);
    // A tap outside does not close it: no point slips in by mistake.
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(find.text('END GAME'), findsOneWidget);

    await tester.tap(find.text('END GAME'));
    await tester.pumpAndSettle();
    final set = _read(c).finishedSets.last;
    expect((set.score1, set.score2), (1, 0));
    await _flush(tester);
  });

  testWidgets('TC-RACKET-P-41 cancel at 40-40 scores nothing', (tester) async {
    final state = _tennisDoubles(
      tennis: const TennisGameState(team1GamePoints: 3, team2GamePoints: 3),
    );
    final c = await _pump(tester, state, doubles: true);
    await tester.tap(find.byTooltip('Add point for team 2'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel (no point)'));
    await tester.pumpAndSettle();
    expect(_read(c).tennis!.team2GamePoints, 3);
    expect(_read(c).finishedSets, isEmpty);
    await _flush(tester);
  });

  testWidgets('TC-RACKET-P-42 END opens one dialog with the result', (
    tester,
  ) async {
    await _pump(
      tester,
      ScorePanelState(
        config: _tennis().config,
        tennis: const TennisGameState(),
        finishedSets: const [SetScoreData(score1: 2, score2: 1)],
      ),
      doubles: false,
    );
    await tester.tap(find.text('END'));
    await tester.pumpAndSettle();
    expect(find.text('End match'), findsOneWidget);
    expect(find.text('Finish set'), findsNothing);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await _flush(tester);
  });

  testWidgets('TC-RACKET-P-43 a tied set offers a tie-break from END', (
    tester,
  ) async {
    final c = await _pump(
      tester,
      ScorePanelState(
        config: _tennis().config,
        tennis: const TennisGameState(),
        finishedSets: const [SetScoreData(score1: 1, score2: 1)],
      ),
      doubles: false,
    );
    await tester.tap(find.text('END'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Play a tie-break'));
    await tester.pumpAndSettle();

    expect(find.text('End match'), findsNothing);
    expect(
      c.read(scorePanelNotifierProvider(_params)).tennisInTiebreak,
      isTrue,
    );
    await _flush(tester);
  });

  testWidgets(
    'TC-RACKET-P-44 nothing to end: a note instead of a dead dialog',
    (tester) async {
      await _pump(tester, _tennis(), doubles: false);
      await tester.tap(find.text('END'));
      await tester.pumpAndSettle();

      expect(find.text('End match'), findsNothing);
      expect(
        find.text('Nothing to end yet: score a point first'),
        findsOneWidget,
      );
      await _flush(tester);
    },
  );
  ScorePanelState endState({
    required bool lite,
    required List<SetScoreData> sets,
  }) => ScorePanelState(
    config: _tennis().config,
    tennis: const TennisGameState(),
    finishedSets: sets,
    isLite: lite,
  );

  const tiedOpen = [
    SetScoreData(score1: 6, score2: 3, isFinished: true),
    SetScoreData(score1: 3, score2: 6, isFinished: true),
    SetScoreData(score1: 4, score2: 4),
  ];

  testWidgets('TC-RACKET-P-45 Lite, tied: both teams can be picked', (
    tester,
  ) async {
    await _pump(tester, endState(lite: true, sets: tiedOpen), doubles: false);
    await tester.tap(find.text('END'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('court-end-match-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('court-end-match-2')), findsOneWidget);
    expect(
      find.text('Tied 1-1 (6-3, 3-6, 4-4), pick the winner'),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await _flush(tester);
  });

  testWidgets('TC-RACKET-P-46 Lite, one team ahead: the other by exception', (
    tester,
  ) async {
    await _pump(
      tester,
      endState(
        lite: true,
        sets: const [
          SetScoreData(score1: 6, score2: 3, isFinished: true),
          SetScoreData(score1: 2, score2: 2),
        ],
      ),
      doubles: false,
    );
    await tester.tap(find.text('END'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('court-end-match-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('court-end-match-2')), findsNothing);
    expect(find.byKey(const ValueKey('court-end-upset-2')), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await _flush(tester);
  });

  testWidgets(
    'TC-RACKET-P-47 standard rules: no exception, a tie is played on',
    (tester) async {
      await _pump(
        tester,
        endState(lite: false, sets: tiedOpen),
        doubles: false,
      );
      await tester.tap(find.text('END'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('court-end-match-1')), findsNothing);
      expect(find.byKey(const ValueKey('court-end-match-2')), findsNothing);
      expect(
        find.text('Set 3 is tied 4-4: play on to decide it'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await _flush(tester);
    },
  );

  testWidgets(
    'TC-RACKET-P-48 standard rules, tied 1-1 in sets: no winner pick',
    (tester) async {
      await _pump(
        tester,
        endState(
          lite: false,
          sets: const [
            SetScoreData(score1: 6, score2: 3, isFinished: true),
            SetScoreData(score1: 3, score2: 6, isFinished: true),
          ],
        ),
        doubles: false,
      );
      await tester.tap(find.text('END'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('court-end-match-1')), findsNothing);
      expect(
        find.text('Nothing to end yet: score a point first'),
        findsOneWidget,
      );
      await _flush(tester);
    },
  );

  testWidgets(
    'TC-RACKET-P-49 Lite exception: the team behind wins, the tied set '
    'goes unfinished, with the reason',
    (tester) async {
      _ended.clear();
      await _pump(
        tester,
        endState(
          lite: true,
          sets: const [
            SetScoreData(score1: 6, score2: 3, isFinished: true),
            SetScoreData(score1: 2, score2: 2),
          ],
        ),
        doubles: false,
      );
      await tester.tap(find.text('END'));
      await tester.pumpAndSettle();
      final upset = find.byKey(const ValueKey('court-end-upset-2'));
      await tester.tap(upset);
      await tester.pumpAndSettle();
      await tester.tap(upset);
      await tester.pumpAndSettle();

      expect(_ended, hasLength(1));
      expect(_ended.single.winnerId, 'team-2');
      expect(
        [
          for (final s in _ended.single.sets)
            (s.score1, s.score2, s.isFinished),
        ],
        [(6, 3, true), (2, 2, false)],
      );
      expect(
        _ended.single.reason,
        'Referee picked the winner as an exception, not by the score on court',
      );
      await _flush(tester);
    },
  );
}
