import 'package:app_quanly_giaidau/core/di/repository_providers.dart';
import 'package:app_quanly_giaidau/domain/entities/match.dart';
import 'package:app_quanly_giaidau/domain/repositories/match_repository.dart';
import 'package:app_quanly_giaidau/domain/services/sport_rule_service.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/pickleball_court_notifier.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_notifier.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_state.dart';
import 'package:app_quanly_giaidau/features/match/utils/pickleball_court.dart';
import 'package:app_quanly_giaidau/features/match/widgets/pickleball_court_panel.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:app_quanly_giaidau/providers/match_control_notifier.dart';
import 'package:app_quanly_giaidau/providers/query_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _params = (tournamentId: 'tournament-1', matchId: 'match-1');

const _config = SportConfig(
  kind: SportRuleKind.pickleball,
  scoringModel: SportScoringModel.pickleballSideOut,
  isOpenScoring: false,
  bestOf: 3,
  setsToWin: 2,
  pointsPerSet: 11,
  mustWinByTwo: true,
  maxPoints: 0,
  tiebreakAt: 0,
);

/// Score panel that really changes its state, so undo has something to restore.
class _LiveScorePanel extends ScorePanelNotifier {
  _LiveScorePanel(super.arg, this.rally);

  final RallySetState rally;

  @override
  ScorePanelState build() => ScorePanelState(
    config: _config,
    pickleball: const PickleballServeState(serverNumber: 1, openingDone: true),
    rally: rally,
  );

  @override
  bool pickleballAwardPoint(bool isTeam1) {
    final r = state.rally!;
    state = state.copyWith(
      rally: RallySetState(
        currentP1: isTeam1 ? r.currentP1 + 1 : r.currentP1,
        currentP2: isTeam1 ? r.currentP2 : r.currentP2 + 1,
      ),
    );
    return true;
  }

  @override
  void pickleballSwitchServer() {
    final pb = state.pickleball!;
    state = state.copyWith(
      pickleball: pb.serverNumber == 1
          ? pb.copyWith(serverNumber: 2)
          : pb.copyWith(isTeam1Serving: !pb.isTeam1Serving, serverNumber: 1),
    );
  }

  /// Same rule as the real notifier: 0-0 reopens the game (single fault),
  /// any other score is a plain side-out. The score never changes.
  @override
  void pickleballSetServingTeam(bool isTeam1) {
    final pb = state.pickleball!;
    if (pb.isTeam1Serving == isTeam1) return;
    final r = state.rally!;
    state = state.copyWith(
      pickleball: pb.copyWith(
        isTeam1Serving: isTeam1,
        serverNumber: 1,
        openingDone: r.currentP1 != 0 || r.currentP2 != 0,
      ),
    );
  }

  @override
  void pickleballSetServerNumber(int number) {
    final pb = state.pickleball!;
    if (pb.serverNumber == number) return;
    state = state.copyWith(pickleball: pb.copyWith(serverNumber: number));
  }

  @override
  void pickleballRestoreStep({
    required RallySetState rally,
    required PickleballServeState serve,
  }) => state = state.copyWith(rally: rally, pickleball: serve);
}

class _EchoCourtRepository extends Fake implements IMatchRepository {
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

/// Court context that follows the score panel, as the real provider does.
CourtContext _contextFromScore(Ref ref, MatchControlParams params) {
  final score = ref.watch(scorePanelNotifierProvider(params));
  final serve = score.pickleball!;
  return CourtContext(
    score1: score.rally!.currentP1,
    score2: score.rally!.currentP2,
    isDoubles: true,
    team1PlayerCount: 2,
    team2PlayerCount: 2,
    servingTeam: serve.isTeam1Serving ? 1 : 2,
    serverNumber: serve.serverNumber,
    scoringMode: CourtScoringMode.sideOut,
    setIndex: 0,
    targetPoints: 11,
    isDecidingSet: false,
  );
}

Future<ProviderContainer> _pump(
  WidgetTester tester, {
  bool followScore = false,
  RallySetState rally = const RallySetState(currentP1: 2, currentP2: 1),
}) async {
  tester.view.physicalSize = const Size(360, 700);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        singleMatchProvider.overrideWith(
          (ref, params) => Stream.value(
            MatchModel.fromJson({
              'id': 'match-1',
              'tournamentId': 'tournament-1',
              'status': 'LIVE',
              'team1Members': ['Lan Anh', 'Minh'],
              'team2Members': ['Bảo', 'Hà'],
            }, 'match-1'),
          ),
        ),
        pickleballCourtContextProvider.overrideWith(
          (ref, params) => followScore
              ? _contextFromScore(ref, params)
              : const CourtContext(
                  score1: 2,
                  score2: 1,
                  isDoubles: true,
                  team1PlayerCount: 2,
                  team2PlayerCount: 2,
                  servingTeam: 1,
                  serverNumber: 1,
                  scoringMode: CourtScoringMode.sideOut,
                  setIndex: 0,
                  targetPoints: 11,
                  isDecidingSet: false,
                ),
        ),
        scorePanelNotifierProvider.overrideWith2(
          (arg) => _LiveScorePanel(arg, rally),
        ),
        matchRepositoryProvider.overrideWithValue(_EchoCourtRepository()),
      ],
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(
          body: PickleballCourtPanel(params: _params, canScore: true),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(
    tester.element(find.byType(PickleballCourtPanel)),
  );
}

/// The undo button's tap handler: null when it is greyed out.
GestureTapCallback? _undoTap(WidgetTester tester) => tester
    .widget<InkWell>(
      find.ancestor(
        of: find.byIcon(Icons.undo_rounded),
        matching: find.byType(InkWell),
      ),
    )
    .onTap;

/// The redo button's tap handler: null when it is greyed out.
GestureTapCallback? _redoTap(WidgetTester tester) => tester
    .widget<InkWell>(
      find.ancestor(
        of: find.byIcon(Icons.redo_rounded),
        matching: find.byType(InkWell),
      ),
    )
    .onTap;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TC-REDO-APP-PB pickleball redo', () {
    testWidgets('redo brings back what undo took, step by step', (
      tester,
    ) async {
      final container = await _pump(tester);
      ScorePanelState read() =>
          container.read(scorePanelNotifierProvider(_params));
      expect(_redoTap(tester), isNull, reason: 'nothing to redo yet');

      await tester.tap(find.byTooltip('Add point for team 1')); // 3-1
      await tester.pump();
      await tester.tap(find.byTooltip('Add point for team 2')); // server 2
      await tester.pump();
      await tester.tap(find.byTooltip('Add point for team 1')); // 4-1
      await tester.pump();
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byTooltip('Undo'));
        await tester.pumpAndSettle();
      }
      expect(read().rally!.currentP1, 2);

      await tester.tap(find.byTooltip('Redo'));
      await tester.pumpAndSettle();
      expect(read().rally!.currentP1, 3);
      expect(read().pickleball!.serverNumber, 1);
      await tester.tap(find.byTooltip('Redo'));
      await tester.pumpAndSettle();
      expect(read().pickleball!.serverNumber, 2);
      await tester.tap(find.byTooltip('Redo'));
      await tester.pumpAndSettle();
      expect(read().rally!.currentP1, 4);
      expect(read().rally!.currentP2, 1);
      expect(_redoTap(tester), isNull, reason: 'all brought back');

      // Undo still walks back after a redo.
      await tester.tap(find.byTooltip('Undo'));
      await tester.pumpAndSettle();
      expect(read().rally!.currentP1, 3);
    });

    testWidgets('a new point after undo drops the redo steps', (tester) async {
      final container = await _pump(tester);
      ScorePanelState read() =>
          container.read(scorePanelNotifierProvider(_params));

      await tester.tap(find.byTooltip('Add point for team 1')); // 3-1
      await tester.pump();
      await tester.tap(find.byTooltip('Undo'));
      await tester.pumpAndSettle();
      expect(_redoTap(tester), isNotNull);

      await tester.tap(find.byTooltip('Add point for team 1')); // 3-1 again
      await tester.pump();
      expect(read().rally!.currentP1, 3);
      expect(_redoTap(tester), isNull);
    });
  });

  testWidgets('TC-UNDO-APP-02 undo is off until the referee does something', (
    tester,
  ) async {
    await _pump(tester);

    expect(_undoTap(tester), isNull);
  });

  testWidgets('TC-UNDO-APP-03 undo walks back point, lose-serve and point, '
      'as often as pressed', (tester) async {
    final container = await _pump(tester);
    ScorePanelState read() =>
        container.read(scorePanelNotifierProvider(_params));

    await tester.tap(find.byTooltip('Add point for team 1')); // 3-1
    await tester.pump();
    await tester.tap(
      find.byTooltip('Add point for team 2'),
    ); // lose serve -> server 2
    await tester.pump();
    await tester.tap(find.byTooltip('Add point for team 1')); // 4-1
    await tester.pump();
    expect(read().rally!.currentP1, 4);
    expect(read().pickleball!.serverNumber, 2);

    await tester.tap(find.byTooltip('Undo'));
    await tester.pumpAndSettle();
    expect(read().rally!.currentP1, 3);
    expect(read().pickleball!.serverNumber, 2);

    await tester.tap(find.byTooltip('Undo'));
    await tester.pumpAndSettle();
    expect(read().pickleball!.serverNumber, 1, reason: 'lose-serve taken back');

    await tester.tap(find.byTooltip('Undo'));
    await tester.pumpAndSettle();
    expect(read().rally!.currentP1, 2);
    expect(read().rally!.currentP2, 1);

    expect(_undoTap(tester), isNull, reason: 'nothing left to undo');
  });

  group('TC-SERVE-APP-03 manual serve change is one undo step', () {
    testWidgets('give serve to the other team: score kept, one undo restores '
        'team, number and court', (tester) async {
      final container = await _pump(tester, followScore: true);
      ScorePanelState read() =>
          container.read(scorePanelNotifierProvider(_params));
      CourtState court() =>
          container.read(pickleballCourtNotifierProvider(_params));
      final courtBefore = court();

      await tester.tap(find.text('Bảo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Give serve here'));
      await tester.pumpAndSettle();
      expect(read().pickleball!.isTeam1Serving, isFalse);
      expect(read().pickleball!.serverNumber, 1);
      expect(read().pickleball!.openingDone, isTrue);
      expect(read().rally!.currentP1, 2);
      expect(read().rally!.currentP2, 1);

      await tester.tap(find.byTooltip('Undo'));
      await tester.pumpAndSettle();
      expect(read().pickleball!.isTeam1Serving, isTrue);
      expect(read().pickleball!.serverNumber, 1);
      expect(read().pickleball!.openingDone, isTrue);
      expect(court().serverOverride, courtBefore.serverOverride);
      expect(court().history, isEmpty);
      expect(_undoTap(tester), isNull, reason: 'one step only');
    });

    testWidgets('serve 1 -> 2: score kept, one undo puts serve 1 back', (
      tester,
    ) async {
      final container = await _pump(tester, followScore: true);
      ScorePanelState read() =>
          container.read(scorePanelNotifierProvider(_params));

      await tester.tap(find.text('L. Anh'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Make server 2'));
      await tester.pumpAndSettle();
      expect(read().pickleball!.isTeam1Serving, isTrue);
      expect(read().pickleball!.serverNumber, 2);
      expect(read().rally!.currentP1, 2);

      await tester.tap(find.byTooltip('Undo'));
      await tester.pumpAndSettle();
      expect(read().pickleball!.serverNumber, 1);
      expect(_undoTap(tester), isNull, reason: 'one step only');
    });
  });

  testWidgets('TC-SERVE-APP-07 the middle serve button walks Giao 1 -> Giao 2 '
      '-> other team, score kept, each press undoable', (tester) async {
    final container = await _pump(tester, followScore: true);
    ScorePanelState read() =>
        container.read(scorePanelNotifierProvider(_params));

    // Serve 1 after the opening: the button is "Switch server" (hand change).
    await tester.tap(find.byTooltip('Switch server'));
    await tester.pumpAndSettle();
    expect(read().pickleball!.isTeam1Serving, isTrue);
    expect(read().pickleball!.serverNumber, 2);

    // Serve 2: the same button now reads "Change serve" (hand the serve over).
    await tester.tap(find.byTooltip('Change serve'));
    await tester.pumpAndSettle();
    expect(read().pickleball!.isTeam1Serving, isFalse);
    expect(read().pickleball!.serverNumber, 1);
    expect(read().rally!.currentP1, 2);
    expect(read().rally!.currentP2, 1);

    await tester.tap(find.byTooltip('Undo'));
    await tester.pumpAndSettle();
    expect(read().pickleball!.isTeam1Serving, isTrue);
    expect(read().pickleball!.serverNumber, 2);

    await tester.tap(find.byTooltip('Undo'));
    await tester.pumpAndSettle();
    expect(read().pickleball!.serverNumber, 1);
    expect(_undoTap(tester), isNull, reason: 'back at the start');
  });

  group('TC-UNDO-APP-11 undo steps survive closing the panel', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    /// Scores 3-1, closes the panel and opens it again on [reopenedAt].
    Future<ProviderContainer> scoreCloseReopen(
      WidgetTester tester,
      RallySetState reopenedAt,
    ) async {
      await _pump(tester, followScore: true);
      await tester.tap(find.byTooltip('Add point for team 1')); // 3-1
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      return _pump(tester, followScore: true, rally: reopenedAt);
    }

    testWidgets('the step is still there when the score is unchanged', (
      tester,
    ) async {
      final container = await scoreCloseReopen(
        tester,
        const RallySetState(currentP1: 3, currentP2: 1),
      );

      expect(_undoTap(tester), isNotNull);
      await tester.tap(find.byTooltip('Undo'));
      await tester.pumpAndSettle();
      final rally = container.read(scorePanelNotifierProvider(_params)).rally!;
      expect((rally.currentP1, rally.currentP2), (2, 1));
    });

    testWidgets('steps saved at another score are not restored', (
      tester,
    ) async {
      await scoreCloseReopen(
        tester,
        const RallySetState(currentP1: 5, currentP2: 1),
      );

      expect(_undoTap(tester), isNull);
    });
  });
}
