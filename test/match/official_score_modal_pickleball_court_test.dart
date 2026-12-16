import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/core/di/repository_providers.dart';
import 'package:app_quanly_giaidau/core/services/push_notification_service.dart';
import 'package:app_quanly_giaidau/core/widgets/sport_icon_widget.dart';
import 'package:app_quanly_giaidau/data/models/match_model.dart';
import 'package:app_quanly_giaidau/domain/entities/tournament.dart';
import 'package:app_quanly_giaidau/domain/repositories/match_repository.dart';
import 'package:app_quanly_giaidau/domain/services/sport_rule_service.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/pickleball_court_notifier.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_notifier.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_state.dart';
import 'package:app_quanly_giaidau/features/match/utils/pickleball_court.dart';
import 'package:app_quanly_giaidau/features/match/widgets/official_score_modal.dart';
import 'package:app_quanly_giaidau/features/match/widgets/pickleball_court_panel.dart';
import 'package:app_quanly_giaidau/features/match/widgets/pickleball_court_scoreboard.dart';
import 'package:app_quanly_giaidau/features/match/widgets/pickleball_court_view.dart';
import 'package:app_quanly_giaidau/features/match/widgets/racket_court_panel.dart';
import 'package:app_quanly_giaidau/features/match/widgets/table_tennis_score_panel.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:app_quanly_giaidau/providers/auth_provider.dart';
import 'package:app_quanly_giaidau/providers/query_providers.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _params = (tournamentId: 'tournament-1', matchId: 'match-1');

class _Referee extends AuthNotifier {
  @override
  AuthState build() =>
      const AuthState(status: AuthStatus.authenticated, role: UserRole.referee);
}

class _Viewer extends AuthNotifier {
  @override
  AuthState build() =>
      const AuthState(status: AuthStatus.authenticated, role: UserRole.viewer);
}

class _EchoCourtRepository extends Fake implements IMatchRepository {
  final reopened = <String>[];
  VoidCallback? onReopen;
  Object? reopenError;

  @override
  Future<void> reopenGroupResult(String matchId) async {
    if (reopenError != null) throw reopenError!;
    reopened.add(matchId);
    onReopen?.call();
  }

  @override
  Future<MatchModel> updateCourtState(
    String matchId,
    Map<String, dynamic> courtState,
  ) async => MatchModel.fromJson({
    'id': matchId,
    'tournamentId': 'tournament-1',
    'status': 'LIVE',
    'scoreDetails': {'courtState': courtState},
  }, matchId);
}

class _FakeScorePanel extends ScorePanelNotifier {
  _FakeScorePanel(super.arg, this.initial);

  final ScorePanelState initial;

  @override
  ScorePanelState build() => initial;
}

SportConfig _config(SportRuleKind kind, SportScoringModel model, bool open) =>
    SportConfig(
      kind: kind,
      scoringModel: model,
      isOpenScoring: open,
      bestOf: 3,
      setsToWin: 2,
      pointsPerSet: 11,
      mustWinByTwo: true,
      maxPoints: 0,
      tiebreakAt: 0,
    );

MatchModel _match(
  String? sportKey, {
  bool clubMatch = false,
  bool lite = false,
  String status = 'LIVE',
  String? groupId,
  String? stageType,
}) =>
    MatchModel.fromJson({
      'id': 'match-1',
      if (!clubMatch) 'tournamentId': 'tournament-1',
      if (groupId != null) 'groupId': groupId,
      if (stageType != null) 'stageType': stageType,
      'status': status,
      'sport': ?sportKey,
      // The page reads Lite from the match rules, not from the panel state.
      if (lite) 'sportRules': {'isLite': true},
      'team1Members': ['Lan Anh', 'Minh'],
      'team2Members': ['Bảo', 'Hà'],
    }, 'match-1');

const _context = CourtContext(
  score1: 4,
  score2: 2,
  isDoubles: true,
  team1PlayerCount: 2,
  team2PlayerCount: 2,
  servingTeam: 1,
  serverNumber: 1,
  scoringMode: CourtScoringMode.sideOut,
  setIndex: 0,
  targetPoints: 11,
  isDecidingSet: false,
);

Future<void> _pump(
  WidgetTester tester, {
  required String? sportKey,
  SportRuleKind kind = SportRuleKind.pickleball,
  SportScoringModel model = SportScoringModel.pickleballSideOut,
  bool lite = false,
  List<SetScoreData> finishedSets = const [],
  Size size = const Size(360, 780),
  bool? canScore,
  AuthNotifier Function()? authOverride,
  bool clubMatch = false,
  TennisGameState? tennis,
  String status = 'LIVE',
  Map<String, dynamic>? tournamentJson,
  _EchoCourtRepository? repository,
  MatchModel? initialMatch,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final match =
      initialMatch ??
      _match(sportKey, clubMatch: clubMatch, lite: lite, status: status);
  var current = match;
  final repo = repository ?? _EchoCourtRepository();
  repo.onReopen ??= () => current = _match(sportKey, clubMatch: clubMatch, lite: lite);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authProvider.overrideWith(authOverride ?? _Referee.new),
        singleMatchProvider.overrideWith((ref, params) => Stream.value(current)),
        tournamentProvider.overrideWith(
          (ref, id) => Stream.value(
            tournamentJson == null
                ? null
                : Tournament.fromJson(tournamentJson, 'tournament-1'),
          ),
        ),
        pickleballCourtContextProvider.overrideWith((ref, params) => _context),
        scorePanelNotifierProvider.overrideWith2(
          (arg) => _FakeScorePanel(
            arg,
            ScorePanelState(
              config: _config(kind, model, lite),
              isLite: lite,
              pickleball: const PickleballServeState(),
              rally: const RallySetState(currentP1: 4, currentP2: 2),
              finishedSets: finishedSets,
              tennis: tennis,
            ),
          ),
        ),
        matchRepositoryProvider.overrideWithValue(repo),
      ],
      child: MaterialApp(
        theme: AppTheme.darkTheme.copyWith(
          splashFactory: NoSplash.splashFactory,
        ),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showOfficialScoreModal(
                  context,
                  tournamentId: clubMatch ? '' : _params.tournamentId,
                  matchId: _params.matchId,
                  match: match,
                  canScore: canScore,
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
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('pickleball scores on the court', () {
    testWidgets(
      'portrait: same scoreboard stacked, no bottom bar, no big score block',
      (tester) async {
        await _pump(tester, sportKey: 'PICKLEBALL');

        final view = tester.widget<PickleballCourtView>(
          find.byType(PickleballCourtView),
        );
        expect(view.axis, Axis.vertical);
        // The bottom bar of the other sports is gone: its chips and buttons.
        expect(find.byType(FilterChip), findsNothing);
        expect(find.text('Override'), findsNothing);
        expect(find.text('Force win'), findsNothing);
        expect(find.text('FINISH SET'), findsNothing);
        // Each score is drawn once, inside the court.
        expect(find.text('4'), findsOneWidget);
        expect(find.text('2'), findsOneWidget);
      },
    );

    testWidgets('landscape: horizontal court', (tester) async {
      await _pump(tester, sportKey: 'PICKLEBALL', size: const Size(800, 360));

      final view = tester.widget<PickleballCourtView>(
        find.byType(PickleballCourtView),
      );
      expect(view.axis, Axis.horizontal);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Lite shows the court too, with the one serve button', (
      tester,
    ) async {
      await _pump(
        tester,
        sportKey: 'PICKLEBALL',
        lite: true,
        model: SportScoringModel.rallyPointSet,
      );

      expect(find.byType(PickleballCourtPanel), findsOneWidget);
      expect(find.byTooltip('Change serve'), findsOneWidget);
    });

    testWidgets('TC-LMT-APP-07 Lite match info shows the scoring rule in use', (
      tester,
    ) async {
      await _pump(tester, sportKey: 'PICKLEBALL', lite: true);

      await tester.tap(find.byTooltip('Match Information'));
      await tester.pumpAndSettle();

      expect(find.text('Pickleball side-out'), findsOneWidget);
      // The dialog title row overflows with the wide test font only.
      expect(tester.takeException(), isA<FlutterError>());
    });
  });

  group('TC-RACKET-LITE Lite tennis and badminton score on the court', () {
    testWidgets('TC-RACKET-LITE-01 Lite tennis opens the court panel', (
      tester,
    ) async {
      await _pump(
        tester,
        sportKey: 'TENNIS',
        kind: SportRuleKind.tennis,
        model: SportScoringModel.tennisSet,
        lite: true,
        tennis: const TennisGameState(),
      );

      expect(find.byType(RacketCourtPanel), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('TC-RACKET-LITE-02 Lite badminton opens the court panel', (
      tester,
    ) async {
      await _pump(
        tester,
        sportKey: 'BADMINTON',
        kind: SportRuleKind.badminton,
        model: SportScoringModel.rallyPointSet,
        lite: true,
      );

      expect(find.byType(RacketCourtPanel), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('TC-COURT-10 swipe on the court does not slide the tabs', () {
    for (final size in const [Size(360, 780), Size(800, 360)]) {
      testWidgets('pressing a player and moving keeps Scoring open $size', (
        tester,
      ) async {
        await _pump(tester, sportKey: 'PICKLEBALL', size: size);
        final tabs = DefaultTabController.of(
          tester.element(find.byType(TabBarView)),
        );

        // Move sideways before the long-press delay: the grab is not armed
        // yet, so the tab view must not take the swipe either.
        final gesture = await tester.startGesture(
          tester.getCenter(find.text('L. Anh')),
        );
        await gesture.moveBy(const Offset(-150, 0));
        await tester.pump(const Duration(milliseconds: 50));
        await gesture.moveBy(const Offset(-150, 0));
        await gesture.up();
        await tester.pumpAndSettle();

        expect(tabs.index, 0);
        expect(tabs.animation!.value, 0);
      });
    }

    testWidgets('the Penalties tab still opens by tapping its label', (
      tester,
    ) async {
      await _pump(tester, sportKey: 'PICKLEBALL', size: const Size(800, 360));
      final tabs = DefaultTabController.of(
        tester.element(find.byType(TabBarView)),
      );

      await tester.tap(find.text('Penalties'));
      await tester.pumpAndSettle();

      expect(tabs.index, 1);
    });
  });

  testWidgets('rotating the screen keeps the court panel State', (
    tester,
  ) async {
    await _pump(tester, sportKey: 'PICKLEBALL');
    final before = tester.state(find.byType(PickleballCourtPanel));
    final tabs = tester.widget<TabBar>(find.byType(TabBar)).controller;

    tester.view.physicalSize = const Size(800, 360);
    await tester.pumpAndSettle();

    // Same State object: a drag or a save in progress survives the rotation.
    expect(
      identical(tester.state(find.byType(PickleballCourtPanel)), before),
      isTrue,
    );
    expect(
      tester.widget<PickleballCourtView>(find.byType(PickleballCourtView)).axis,
      Axis.horizontal,
    );
    expect(
      identical(tester.widget<TabBar>(find.byType(TabBar)).controller, tabs),
      isTrue,
    );
  });

  group('pickleball header', () {
    for (final size in const [Size(640, 360), Size(390, 800)]) {
      testWidgets('no names title; info and close sit on the tab row $size', (
        tester,
      ) async {
        await _pump(tester, sportKey: 'PICKLEBALL', size: size);

        // The names are already on the court, so no title row repeats them.
        expect(find.textContaining('VS'), findsNothing);
        final tabs = tester.getRect(find.byType(TabBar));
        final info = tester.getCenter(find.byIcon(Icons.info_outline_rounded));
        final close = tester.getCenter(find.byIcon(Icons.close_rounded));
        expect((info.dy - tabs.center.dy).abs(), lessThan(20));
        expect((close.dy - tabs.center.dy).abs(), lessThan(20));
        expect(info.dx, lessThan(close.dx));
        // The tabs keep a usable width next to the two buttons.
        expect(tabs.width, greaterThan(size.width * 0.4));
      });
    }

    testWidgets('wide landscape: tabs, info and close sit right of END', (
      tester,
    ) async {
      await _pump(tester, sportKey: 'PICKLEBALL', size: const Size(800, 360));

      expect(find.textContaining('VS'), findsNothing);
      final end = tester.getRect(find.text('END'));
      final tabs = tester.getRect(find.byType(TabBar));
      final info = tester.getCenter(find.byIcon(Icons.info_outline_rounded));
      final close = tester.getCenter(find.byIcon(Icons.close_rounded));
      // Same row as END, no row of their own above the court.
      expect((tabs.center.dy - end.center.dy).abs(), lessThan(12));
      expect(tabs.left, greaterThan(end.right));
      expect(info.dx, greaterThan(tabs.center.dx));
      expect(close.dx, greaterThan(info.dx));
      expect(close.dx, lessThan(800));
    });

    testWidgets('wide landscape: tabs, info, close and END all take taps', (
      tester,
    ) async {
      await _pump(tester, sportKey: 'PICKLEBALL', size: const Size(800, 360));

      // The overlay row sits on top of the court: nothing may be covered.
      for (final target in [
        find.text('Scoring'),
        find.text('Penalties'),
        find.text('END'),
        find.byIcon(Icons.info_outline_rounded),
        find.byIcon(Icons.close_rounded),
      ]) {
        expect(target.hitTestable(), findsOneWidget);
      }
    });

    testWidgets('wide landscape: penalties page fits one screen, no scroll', (
      tester,
    ) async {
      await _pump(tester, sportKey: 'PICKLEBALL', size: const Size(800, 360));
      await tester.tap(find.text('Penalties'));
      await tester.pumpAndSettle();

      final scroll = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byType(TabBarView),
              matching: find.byType(Scrollable),
            )
            .last,
      );
      expect(scroll.position.maxScrollExtent, 0);
      expect(find.text('Record penalty').hitTestable(), findsOneWidget);
    });

    testWidgets(
      'TC-CBD-PB-06 wide landscape: the court runs to both screen edges',
      (tester) async {
        // The phone reports a 46.8dp inset on the camera side (left or right)
        // and on top.
        const inset = FakeViewPadding(top: 47, left: 47, right: 47);
        tester.view.viewPadding = inset;
        tester.view.padding = inset;
        await _pump(tester, sportKey: 'PICKLEBALL', size: const Size(800, 360));

        final court = tester.getRect(find.byKey(courtSurfaceKey));
        expect(court.left, 0);
        expect(court.right, 800);
      },
    );

    testWidgets('TC-CBD-PB-06 wide landscape: controls stay clear of the '
        'camera hole on both sides', (tester) async {
      const inset = FakeViewPadding(top: 47, left: 47, right: 47);
      tester.view.viewPadding = inset;
      tester.view.padding = inset;
      await _pump(tester, sportKey: 'PICKLEBALL', size: const Size(800, 360));

      // The corner mark of the top row is the control nearest the left edge.
      final mark = tester.getRect(find.byType(SportIconWidget));
      expect(mark.left, greaterThanOrEqualTo(47));
      // The bottom bar buttons sit inside both insets.
      for (final tip in ['Add point for team 1', 'Add point for team 2']) {
        final plus = tester.getRect(find.byTooltip(tip));
        expect(plus.left, greaterThanOrEqualTo(47), reason: tip);
        expect(plus.right, lessThanOrEqualTo(800 - 47), reason: tip);
      }
    });

    testWidgets('TC-CBD-PB-07 camera hole on one side only: the score buttons '
        'stay centred on the court', (tester) async {
      const inset = FakeViewPadding(top: 47, right: 47);
      tester.view.viewPadding = inset;
      tester.view.padding = inset;
      await _pump(tester, sportKey: 'PICKLEBALL', size: const Size(800, 360));

      final plus = [
        for (final tip in ['Add point for team 1', 'Add point for team 2'])
          tester.getRect(find.byTooltip(tip)),
      ];
      // Outermost plus of each pair: the gap to each screen edge is equal.
      final left = plus.map((r) => r.left).reduce((a, b) => a < b ? a : b);
      final right = plus.map((r) => r.right).reduce((a, b) => a > b ? a : b);
      expect(left + right, closeTo(800, 0.5));
    });

    testWidgets('wide landscape: no margin above or below the scoreboard', (
      tester,
    ) async {
      // Only the status bar inset stays on top; the system bars are hidden.
      const inset = FakeViewPadding(top: 47);
      tester.view.viewPadding = inset;
      tester.view.padding = inset;
      await _pump(tester, sportKey: 'PICKLEBALL', size: const Size(800, 360));

      final board = tester.getRect(find.byType(CourtScoreboard));
      expect(board.top, 47);
      expect(board.bottom, 360);
    });

    testWidgets('wide landscape hides the system bars, portrait restores', (
      tester,
    ) async {
      final modes = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'SystemChrome.setEnabledSystemUIMode') {
            modes.add(call.arguments as String);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      await _pump(tester, sportKey: 'PICKLEBALL', size: const Size(800, 360));
      expect(modes.last, 'SystemUiMode.immersiveSticky');

      tester.view.physicalSize = const Size(390, 800);
      await tester.pumpAndSettle();
      expect(modes.last, 'SystemUiMode.edgeToEdge');
    });

    testWidgets(
      'landscape: finished sets sit small on the court, tabs in line with its buttons',
      (tester) async {
        await _pump(
          tester,
          sportKey: 'PICKLEBALL',
          size: const Size(800, 360),
          finishedSets: const [
            SetScoreData(score1: 11, score2: 7, isFinished: true),
          ],
        );

        expect(find.text('Set 1: 11-7'), findsNothing);
        final court = tester.getRect(find.byKey(courtSurfaceKey));
        expect(court.contains(tester.getCenter(find.text('11-7'))), isTrue);
        // The tabs share the court's top row and cover none of its buttons.
        final tabs = tester.getRect(find.byType(TabBar));
        final menu = tester.getRect(find.byTooltip('More actions'));
        expect((tabs.center.dy - menu.center.dy).abs(), lessThan(8));
        expect(tabs.overlaps(menu), isFalse);
        expect(tabs.bottom, lessThanOrEqualTo(court.top));
      },
    );

    testWidgets('portrait: no empty-sets row, court runs edge to edge', (
      tester,
    ) async {
      await _pump(tester, sportKey: 'PICKLEBALL');

      expect(find.text('Chưa chốt set nào'), findsNothing);
      final court = tester.getRect(find.byType(PickleballCourtView));
      expect(court.left, 0);
      expect(court.right, tester.getSize(find.byType(Scaffold).first).width);
    });

    testWidgets('portrait: no set strip on top, the sets are on the court', (
      tester,
    ) async {
      await _pump(
        tester,
        sportKey: 'PICKLEBALL',
        finishedSets: const [
          SetScoreData(score1: 11, score2: 7, isFinished: true),
        ],
      );

      expect(find.text('Set 1: 11-7'), findsNothing);
      final court = tester.getRect(find.byKey(courtSurfaceKey));
      expect(court.contains(tester.getCenter(find.text('11-7'))), isTrue);
    });

    testWidgets(
      'viewer with canScore: true (e.g. Co-Organizer / Dong BTC) enables scoring on court',
      (tester) async {
        await _pump(
          tester,
          sportKey: 'PICKLEBALL',
          authOverride: _Viewer.new,
          canScore: true,
        );

        final courtPanel = tester.widget<PickleballCourtPanel>(
          find.byType(PickleballCourtPanel),
        );
        expect(courtPanel.canScore, isTrue);
      },
    );

    testWidgets(
      'viewer without canScore remains read-only',
      (tester) async {
        await _pump(
          tester,
          sportKey: 'PICKLEBALL',
          authOverride: _Viewer.new,
          canScore: false,
        );

        final courtPanel = tester.widget<PickleballCourtPanel>(
          find.byType(PickleballCourtPanel),
        );
        expect(courtPanel.canScore, isFalse);
      },
    );
  });

  // TC-CLUB-SCORE-01: club / social matches open the page without a
  // tournament; a plain member scores them as before the co-organizer fix.
  testWidgets('club match outside a tournament stays scorable for a member', (
    tester,
  ) async {
    await _pump(
      tester,
      sportKey: 'TABLE_TENNIS',
      kind: SportRuleKind.tableTennis,
      model: SportScoringModel.rallyPointSet,
      authOverride: _Viewer.new,
      clubMatch: true,
    );

    final panel = tester.widget<TableTennisScorePanel>(
      find.byType(TableTennisScorePanel),
    );
    expect(panel.isReadOnly, isFalse);
  });

  testWidgets('other sports keep the shared bottom bar', (tester) async {
    await _pump(
      tester,
      sportKey: 'TABLE_TENNIS',
      kind: SportRuleKind.tableTennis,
      model: SportScoringModel.rallyPointSet,
    );

    expect(find.byType(PickleballCourtView), findsNothing);
    expect(find.byType(FilterChip), findsOneWidget);
    expect(find.text('Override'), findsOneWidget);
  });

  // TC-RACKET-MODAL-01: badminton and tennis score on the court like
  // pickleball, so the shared bottom bar (override chip) is gone.
  testWidgets('TC-RACKET-MODAL-01 badminton court has no shared bottom bar', (
    tester,
  ) async {
    await _pump(
      tester,
      sportKey: 'BADMINTON',
      kind: SportRuleKind.badminton,
      model: SportScoringModel.rallyPointSet,
    );

    expect(find.byType(RacketCourtPanel), findsOneWidget);
    expect(find.byType(FilterChip), findsNothing);
  });

  // TC-REOPEN-APP-01: the referee desk lists matches without their sport; the
  // page must take the sport from the tournament, not fall back to badminton.
  testWidgets('TC-REOPEN-APP-01 a pickleball match without its own sport '
      'opens the pickleball court', (tester) async {
    await _pump(
      tester,
      sportKey: null,
      tournamentJson: {
        'id': 'tournament-1',
        'name': 'Giải pickleball',
        'sportRules': {'kind': 'PICKLEBALL_SIDE_OUT'},
      },
    );

    expect(find.byType(PickleballCourtPanel), findsOneWidget);
    expect(find.byType(RacketCourtPanel), findsNothing);
  });

  group('TC-REOPEN-APP finished match', () {
    testWidgets('TC-REOPEN-APP-02 the scorer reopens a group match and keeps scoring', (
      tester,
    ) async {
      final repository = _EchoCourtRepository();
      await _pump(
        tester,
        sportKey: 'PICKLEBALL',
        status: 'COMPLETED',
        canScore: true,
        repository: repository,
        initialMatch: _match(
          'PICKLEBALL',
          status: 'COMPLETED',
          groupId: 'group-1',
          stageType: 'ROUND_ROBIN',
        ),
      );
      expect(
        tester.widget<PickleballCourtPanel>(find.byType(PickleballCourtPanel))
            .canScore,
        isFalse,
      );

      await tester.tap(find.text('Reopen to keep scoring'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reopen'));
      await tester.pumpAndSettle();

      expect(repository.reopened, ['match-1']);
      expect(find.text('Reopen to keep scoring'), findsNothing);
      expect(
        tester.widget<PickleballCourtPanel>(find.byType(PickleballCourtPanel))
            .canScore,
        isTrue,
      );
    });

    testWidgets('TC-REOPEN-APP-03 cancelling the confirm reopens nothing', (
      tester,
    ) async {
      final repository = _EchoCourtRepository();
      await _pump(
        tester,
        sportKey: 'PICKLEBALL',
        status: 'COMPLETED',
        canScore: true,
        repository: repository,
        initialMatch: _match(
          'PICKLEBALL',
          status: 'COMPLETED',
          groupId: 'group-1',
          stageType: 'ROUND_ROBIN',
        ),
      );

      await tester.tap(find.text('Reopen to keep scoring'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(repository.reopened, isEmpty);
    });

    testWidgets('TC-REOPEN-APP-04 a viewer gets no reopen button', (
      tester,
    ) async {
      await _pump(
        tester,
        sportKey: 'PICKLEBALL',
        status: 'COMPLETED',
        canScore: false,
        authOverride: _Viewer.new,
        initialMatch: _match(
          'PICKLEBALL',
          status: 'COMPLETED',
          groupId: 'group-1',
          stageType: 'ROUND_ROBIN',
        ),
      );

      expect(find.text('Reopen to keep scoring'), findsNothing);
    });

    testWidgets('TC-REOPEN-APP-05 knockout match hides reopen button and shows Web hint', (
      tester,
    ) async {
      await _pump(
        tester,
        sportKey: 'PICKLEBALL',
        status: 'COMPLETED',
        canScore: true,
        initialMatch: _match(
          'PICKLEBALL',
          status: 'COMPLETED',
          stageType: 'SINGLE_ELIMINATION',
        ),
      );

      expect(find.text('Reopen to keep scoring'), findsNothing);
      expect(
        find.text('Knockout / Playoff matches can only be edited or reopened on Web.'),
        findsOneWidget,
      );
    });

    testWidgets('TC-REOPEN-APP-06 400/409 error shows snackbar message', (
      tester,
    ) async {
      final repository = _EchoCourtRepository()
        ..reopenError = DioException(
          requestOptions: RequestOptions(path: '/matches/match-1/reopen-group-result'),
          response: Response(
            requestOptions: RequestOptions(path: '/matches/match-1/reopen-group-result'),
            statusCode: 409,
            data: {'message': 'Bảng đã chốt thứ hạng'},
          ),
          type: DioExceptionType.badResponse,
        );
      await _pump(
        tester,
        sportKey: 'PICKLEBALL',
        status: 'COMPLETED',
        canScore: true,
        repository: repository,
        initialMatch: _match(
          'PICKLEBALL',
          status: 'COMPLETED',
          groupId: 'group-1',
          stageType: 'ROUND_ROBIN',
        ),
      );

      await tester.tap(find.text('Reopen to keep scoring'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reopen'));
      await tester.pumpAndSettle();

      expect(repository.reopened, isEmpty);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.textContaining('Bảng đã chốt thứ hạng'), findsOneWidget);
    });
  });

  group('app notifications stay off the scoring page', () {
    testWidgets(
      'TC-SCORE-MUTE-01 an app-wide SnackBar (notification) is not drawn on the page',
      (tester) async {
        await _pump(tester, sportKey: 'PICKLEBALL');

        ScaffoldMessenger.of(
          tester.element(find.text('open', skipOffstage: false)),
        ).showSnackBar(const SnackBar(content: Text('app noise')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('app noise'), findsNothing);
      },
    );

    testWidgets('TC-SCORE-MUTE-02 a message raised by the page still shows', (
      tester,
    ) async {
      await _pump(tester, sportKey: 'PICKLEBALL');

      ScaffoldMessenger.of(
        tester.element(find.byType(PickleballCourtPanel)),
      ).showSnackBar(const SnackBar(content: Text('save failed')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('save failed'), findsOneWidget);
    });

    testWidgets(
      'TC-SCORE-MUTE-03 push banners are muted only while the page is open',
      (tester) async {
        expect(PushNotificationService.foregroundMuted, isFalse);
        await _pump(tester, sportKey: 'PICKLEBALL');
        expect(PushNotificationService.foregroundMuted, isTrue);

        Navigator.of(tester.element(find.byType(OfficialScorePage))).pop();
        await tester.pumpAndSettle();

        expect(PushNotificationService.foregroundMuted, isFalse);
      },
    );
  });
}
