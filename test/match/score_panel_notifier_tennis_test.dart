import 'package:app_quanly_giaidau/core/di/repository_providers.dart';
import 'package:app_quanly_giaidau/domain/repositories/match_repository.dart';
import 'package:app_quanly_giaidau/domain/services/sport_rule_service.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_notifier.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_end_now.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_racket.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_state.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_tennis.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _params = (tournamentId: 'tournament-1', matchId: 'match-1');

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
  }) async {}
}

/// The real score panel logic, started from a state the test chooses.
class _Panel extends ScorePanelNotifier {
  _Panel(super.arg, this.initial);

  final ScorePanelState initial;

  @override
  ScorePanelState build() => initial;
}

SportConfig _config([Map<String, dynamic> format = const {}]) =>
    resolveSportConfig({
      'kind': 'TENNIS',
      'setsToWin': 2,
      'format': format,
    }, SportRuleKind.tennis);

ProviderContainer _container(
  SportConfig config, {
  List<SetScoreData> sets = const [],
  TennisGameState? tennis,
  bool doubles = false,
}) {
  final container = ProviderContainer(
    overrides: [
      matchRepositoryProvider.overrideWithValue(_Writes()),
      scorePanelNotifierProvider.overrideWith2(
        (arg) => _Panel(
          arg,
          ScorePanelState(
            config: config,
            finishedSets: sets,
            tennis: tennis,
            tennisDoubles: doubles,
          ),
        ),
      ),
    ],
  );
  addTearDown(container.dispose);
  // The live sync fires 250ms after a change; let it land while the container
  // is still alive (tear-downs run last-in first-out).
  addTearDown(() => Future<void>.delayed(const Duration(milliseconds: 300)));
  container.listen(scorePanelNotifierProvider(_params), (_, _) {});
  return container;
}

ScorePanelNotifier _panel(ProviderContainer c) =>
    c.read(scorePanelNotifierProvider(_params).notifier);

ScorePanelState _state(ProviderContainer c) =>
    c.read(scorePanelNotifierProvider(_params));

void _points(ProviderContainer c, bool team1, int count) {
  for (var i = 0; i < count; i++) {
    _panel(c).tennisAwardPoint(team1);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TC-CBD-TN-06 No-Ad from the configuration', () {
    test('at 40-40 the next point wins the game', () {
      final c = _container(_config({'noAd': true}));
      _points(c, true, 3);
      _points(c, false, 3);
      expect(_state(c).tennis!.team1GamePoints, 3);

      _panel(c).tennisAwardPoint(false);

      final set = _state(c).finishedSets.last;
      expect((set.score1, set.score2), (0, 1));
      expect(_state(c).tennis!.team2GamePoints, 0);
    });

    test('without the key 40-40 still goes to advantage', () {
      final c = _container(_config());
      _points(c, true, 3);
      _points(c, false, 3);

      _panel(c).tennisAwardPoint(false);

      expect(_state(c).finishedSets, isEmpty);
      expect(_state(c).tennis!.team2GamePoints, 4);
    });
  });

  group('TC-CBD-TN-07 tie-break from the configuration', () {
    const fiveSix = [SetScoreData(score1: 5, score2: 6)];

    test('6-6 starts a tie-break to 7 by default', () {
      final c = _container(_config(), sets: fiveSix);
      _points(c, true, 4);
      expect(_state(c).tennis!.isTiebreak, isTrue);

      _points(c, true, 6);
      expect(_state(c).finishedSets.last.isFinished, isFalse);
      _points(c, true, 1);
      final set = _state(c).finishedSets.last;
      expect((set.score1, set.score2, set.isFinished), (7, 6, true));
    });

    test('SUPER_10 plays the tie-break to 10', () {
      final c = _container(
        _config({'tiebreakMode': 'SUPER_10'}),
        sets: fiveSix,
      );
      _points(c, true, 4);
      _points(c, true, 9);
      expect(_state(c).finishedSets.last.isFinished, isFalse);
      _points(c, true, 1);
      expect(_state(c).finishedSets.last.isFinished, isTrue);
    });

    test('tiebreakMode NONE keeps playing until a 2 game lead', () {
      final c = _container(_config({'tiebreakMode': 'NONE'}), sets: fiveSix);
      _points(c, true, 4);
      expect(_state(c).tennis!.isTiebreak, isFalse);
      expect(_state(c).finishedSets.last.isFinished, isFalse);

      _points(c, true, 4);
      expect(_state(c).finishedSets.last.isFinished, isFalse);

      _points(c, true, 4);
      final set = _state(c).finishedSets.last;
      expect((set.score1, set.score2, set.isFinished), (8, 6, true));
    });
  });

  group('TC-CBD-TN-08 match tie-break replaces the deciding set', () {
    const level = [
      SetScoreData(score1: 6, score2: 3, isFinished: true),
      SetScoreData(score1: 3, score2: 6, isFinished: true),
    ];
    final superTb = {'finalSetMode': 'SUPER_TIEBREAK'};

    test('points count to 10 and the set is stored as 7-6', () {
      final c = _container(_config(superTb), sets: level);
      _points(c, true, 9);
      expect(_state(c).finishedSets.length, 2);
      expect(_state(c).isMatchComplete, isFalse);

      _points(c, true, 1);

      expect(_state(c).finishedSets.length, 3);
      final set = _state(c).finishedSets.last;
      expect((set.score1, set.score2, set.isFinished), (7, 6, true));
      expect(_state(c).isMatchComplete, isTrue);
      expect(_state(c).winnerTeam, 1);
    });

    test('it still needs a 2 point lead', () {
      final c = _container(_config(superTb), sets: level);
      _points(c, true, 9);
      _points(c, false, 9);
      _points(c, true, 1);
      expect(_state(c).isMatchComplete, isFalse);
      _points(c, true, 1);
      expect(_state(c).isMatchComplete, isTrue);
    });

    test('the referee may end it early from KẾT THÚC, but not while tied', () {
      final c = _container(_config(superTb), sets: level);
      _points(c, true, 9);
      _points(c, false, 9);
      expect(_panel(c).tennisCloseGame(), isFalse);
      _points(c, true, 1);
      expect(_panel(c).tennisToggleTiebreak(), isFalse);
      expect(_panel(c).tennisCloseGame(), isTrue);
      expect(_state(c).isMatchComplete, isTrue);
    });

    test('team 2 wins it as 6-7', () {
      final c = _container(_config(superTb), sets: level);
      _points(c, false, 10);
      final set = _state(c).finishedSets.last;
      expect((set.score1, set.score2), (6, 7));
      expect(_state(c).winnerTeam, 2);
    });

    test('without the key the deciding set is a normal set', () {
      final c = _container(_config(), sets: level);
      _points(c, true, 4);
      final set = _state(c).finishedSets.last;
      expect((set.score1, set.score2, set.isFinished), (1, 0, false));
    });

    test('Lite tennis auto-closes set at 6 games and opens next 0-0 set', () {
      final liteConfig = resolveSportConfig({
        'kind': 'TENNIS',
        'mode': 'LITE',
        'setsToWin': 2,
      }, SportRuleKind.tennis);
      final c = _container(
        liteConfig,
        sets: const [SetScoreData(score1: 5, score2: 0)],
      );
      _points(c, true, 4);
      final sets = _state(c).finishedSets;
      expect(sets.first.score1, 6);
      expect(sets.first.score2, 0);
      expect(sets.first.isFinished, isTrue);
      expect(sets.last.score1, 0);
      expect(sets.last.score2, 0);
      expect(sets.last.isFinished, isFalse);
    });
  });

  group('Temporary Tennis referee rules (1 set + No-Ad)', () {
    test(
      'overrides Tennis to 1 set and No-Ad without affecting other sports',
      () {
        final tennis = applyTemporaryTennisRefereeRules(_config());
        expect(tennis.setsToWin, 1);
        expect(tennis.bestOf, 1);
        expect(tennis.noAd, isTrue);

        final badminton = applyTemporaryTennisRefereeRules(
          resolveSportConfig({
            'kind': 'BADMINTON',
            'setsToWin': 2,
            'pointsPerSet': 21,
          }, SportRuleKind.badminton),
        );
        expect(badminton.setsToWin, 2);
        expect(badminton.noAd, isFalse);
      },
    );

    test('at 40-40 next point wins the game and 1 set wins the match', () {
      final tempTennis = applyTemporaryTennisRefereeRules(_config());
      final c = _container(
        tempTennis,
        sets: const [SetScoreData(score1: 5, score2: 4)],
      );
      _points(c, true, 3); // 40-0
      _points(c, false, 3); // 40-40
      expect(_state(c).tennis!.team1GamePoints, 3);
      expect(_state(c).tennis!.team2GamePoints, 3);

      _points(c, true, 1); // Next point wins game 6-4 -> wins 1-set match
      expect(_state(c).finishedSets.single.score1, 6);
      expect(_state(c).finishedSets.single.score2, 4);
      expect(_state(c).finishedSets.single.isFinished, isTrue);
      expect(_state(c).isMatchComplete, isTrue);
      expect(_state(c).winnerTeam, 1);
    });

    test(
      'the tournament rules apply by default; the tier only switches before the first point',
      () {
        final c = _container(_config());
        expect(_state(c).refereeTier, RefereeScoringTier.professional);
        expect(_state(c).config.setsToWin, 2);
        expect(_state(c).config.noAd, isFalse);

        // Score 1 point -> tier becomes locked
        _points(c, true, 1);
        expect(_state(c).hasNoPoints, isFalse);
        _panel(c).setRefereeScoringTier(RefereeScoringTier.amateur);
        expect(_state(c).refereeTier, RefereeScoringTier.professional);
        expect(_state(c).config.setsToWin, 2);
        expect(_state(c).config.noAd, isFalse);
      },
    );
  });
  group('TC-TN-4040 the referee picks golden point or advantage at 40-40', () {
    test('golden point: the next point wins the game', () {
      final c = _container(_config());
      _points(c, true, 3);
      _points(c, false, 3);
      expect(_state(c).tennisDeucePending, isTrue);

      _panel(c).tennisAwardPoint(false, advantagePlay: false);

      final set = _state(c).finishedSets.last;
      expect((set.score1, set.score2), (0, 1));
    });

    test('advantage: two clear points, not asked again back at deuce', () {
      final c = _container(_config({'noAd': true}));
      _points(c, true, 3);
      _points(c, false, 3);
      _panel(c).tennisAwardPoint(false, advantagePlay: true);
      expect(_state(c).finishedSets, isEmpty);
      _panel(c).tennisAwardPoint(true);
      expect(_state(c).tennisDeucePending, isFalse);

      _points(c, true, 2);

      final set = _state(c).finishedSets.last;
      expect((set.score1, set.score2), (1, 0));
    });

    test('undo brings 40-40 back, redo the same game', () {
      final c = _container(_config());
      _points(c, true, 3);
      _points(c, false, 3);
      _panel(c).tennisAwardPoint(false, advantagePlay: false);

      _panel(c).racketUndoStep();
      expect(_state(c).finishedSets, isEmpty);
      expect(_state(c).tennis!.team2GamePoints, 3);
      // The pick is a setting of the match: Undo keeps it (change it in ⋯).
      expect(_state(c).tennisNoAd, isTrue);

      _panel(c).racketRedoStep();
      final set = _state(c).finishedSets.last;
      expect((set.score1, set.score2), (0, 1));
    });

    test('no question inside a tie-break', () {
      final c = _container(
        _config(),
        tennis: const TennisGameState(
          team1GamePoints: 3,
          team2GamePoints: 3,
          isTiebreak: true,
        ),
      );
      expect(_state(c).tennisDeucePending, isFalse);
    });
  });

  group('TC-TN-DEUCE-RULE the 40-40 pick holds for the whole match', () {
    test('golden point picked once decides the next 40-40 too', () {
      final c = _container(_config());
      _points(c, true, 3);
      _points(c, false, 3);
      _panel(c).tennisAwardPoint(false, advantagePlay: false);
      expect(_state(c).tennisDeuceRule, isFalse);

      _points(c, true, 3);
      _points(c, false, 3);
      expect(_state(c).tennisDeucePending, isFalse);
      _panel(c).tennisAwardPoint(true);

      final set = _state(c).finishedSets.last;
      expect((set.score1, set.score2), (1, 1));
    });

    test('the menu switch changes the rule for this game and the next', () {
      final c = _container(_config());
      _points(c, true, 3);
      _points(c, false, 3);

      _panel(c).tennisSetDeuceRule(advantage: false);
      expect(_state(c).tennisDeucePending, isFalse);
      expect(_state(c).tennisNoAd, isTrue);
      _panel(c).tennisAwardPoint(true);
      expect(_state(c).finishedSets.last.score1, 1);

      _panel(c).tennisSetDeuceRule(advantage: true);
      _points(c, true, 3);
      _points(c, false, 3);
      expect(_state(c).tennisNoAd, isFalse);
      _panel(c).tennisAwardPoint(true);
      expect(_state(c).tennis!.team1GamePoints, 4, reason: 'advantage');
    });

    test(
      'the pick is kept on this device when the match is reopened',
      () async {
        SharedPreferences.setMockInitialValues({});
        final first = _container(_config());
        _points(first, true, 3);
        _points(first, false, 3);
        _panel(first).tennisAwardPoint(true, advantagePlay: false);
        await Future<void>.delayed(Duration.zero);

        final reopened = _container(_config());
        await _panel(reopened).restoreUndoHistory();

        expect(_state(reopened).tennisDeuceRule, isFalse);
        expect(_state(reopened).tennisNoAd, isTrue);
      },
    );
  });

  group(
    'TC-TN-TBM the Tiebreak switch: ends at its target, or from KẾT THÚC',
    () {
      test(
        'TC-TN-TBM-01 a tie-break switched on by hand ends at 7 with a 2 point lead',
        () {
          final c = _container(_config());
          expect(_panel(c).tennisToggleTiebreak(), isTrue);
          _points(c, true, 6);
          _points(c, false, 6);
          _points(c, true, 1);
          // 7-6: one point ahead is not enough.
          expect(_state(c).finishedSets, isEmpty);
          _points(c, true, 1);

          final set = _state(c).finishedSets.last;
          expect((set.score1, set.score2), (1, 0));
          expect(_state(c).tennis!.isTiebreak, isFalse);
        },
      );

      test(
        'TC-TN-TBM-02 the switch cannot end a tie-break that has points',
        () {
          final c = _container(_config());
          _panel(c).tennisToggleTiebreak();
          _points(c, true, 5);
          _points(c, false, 3);

          expect(_state(c).tennisCanToggleTiebreak, isFalse);
          expect(_panel(c).tennisToggleTiebreak(), isFalse);
          expect(_state(c).tennis!.team1GamePoints, 5);
          expect(_state(c).finishedSets, isEmpty);
        },
      );

      test('TC-TN-TBM-03 closing it gives the game to the leader', () {
        final c = _container(_config());
        _panel(c).tennisToggleTiebreak();
        _points(c, true, 5);
        _points(c, false, 3);

        expect(_panel(c).tennisCloseGame(), isTrue);

        final set = _state(c).finishedSets.last;
        expect((set.score1, set.score2), (1, 0));
        expect(_state(c).tennis!.isTiebreak, isFalse);
        expect(_state(c).tennis!.team1GamePoints, 0);
      });

      test('TC-TN-TBM-04 a tied tie-break cannot be closed', () {
        final c = _container(_config());
        _panel(c).tennisToggleTiebreak();
        _points(c, true, 5);
        _points(c, false, 5);
        expect(_state(c).tennisCanToggleTiebreak, isFalse);
        expect(_panel(c).tennisCloseGame(), isFalse);
        expect(_state(c).tennis!.team1GamePoints, 5);
      });

      test('TC-TN-TBM-05 the ⋯ menu moves the target to 10 points', () {
        final c = _container(_config());
        _panel(c).tennisSetTiebreakTarget(10);
        expect(_state(c).tennisPlan.tiebreakTarget, 10);
        _panel(c).tennisToggleTiebreak();
        _points(c, true, 7);
        expect(_state(c).finishedSets, isEmpty);
        _points(c, true, 3);

        final set = _state(c).finishedSets.last;
        expect((set.score1, set.score2), (1, 0));
      });

      test(
        'TC-TN-TBM-06 lowering the target ends a tie-break already past it',
        () {
          final c = _container(_config());
          _panel(c).tennisSetTiebreakTarget(10);
          _panel(c).tennisToggleTiebreak();
          _points(c, false, 8);
          _points(c, true, 5);

          _panel(c).tennisSetTiebreakTarget(7);

          final set = _state(c).finishedSets.last;
          expect((set.score1, set.score2), (0, 1));
        },
      );
    },
  );

  group('TC-END-NOW the game being played counts for its leader', () {
    test(
      'TC-END-NOW-01 a tie-break ahead 3-0 at 4-4 ends the match 4-5, not tied',
      () {
        final c = _container(
          _config(),
          sets: const [SetScoreData(score1: 4, score2: 4)],
        );
        _panel(c).tennisToggleTiebreak();
        _points(c, false, 3);

        final end = _state(c).endNowResult;
        expect([for (final s in end.sets) (s.score1, s.score2)], [(4, 5)]);
        expect(end.winner, 2);
      },
    );

    test(
      'TC-END-NOW-02 a normal game ahead counts too; a tied one does not',
      () {
        final c = _container(
          _config(),
          sets: const [SetScoreData(score1: 3, score2: 3)],
        );
        _points(c, true, 2);
        expect(_state(c).openSetNow?.score1, 4);
        _points(c, false, 2);
        expect(_state(c).gameLeader, 0);
        expect(_state(c).openSetNow?.score1, 3);
      },
    );

    test('TC-END-NOW-04 a tied set being played is sent unfinished, '
        'so the server takes the result', () {
      final c = _container(
        _config(),
        sets: const [
          SetScoreData(score1: 6, score2: 3, isFinished: true),
          SetScoreData(score1: 4, score2: 4),
        ],
      );

      final end = _state(c).endNowResult;
      expect(
        [for (final s in end.sets) (s.score1, s.score2, s.isFinished)],
        [(6, 3, true), (4, 4, false)],
      );
      expect(end.winner, 1);
    });

    test('TC-END-NOW-03 closing a normal game gives it to the leader', () {
      final c = _container(_config());
      _points(c, true, 2);
      _points(c, false, 1);

      expect(_panel(c).tennisCloseGame(), isTrue);

      final set = _state(c).finishedSets.last;
      expect((set.score1, set.score2), (1, 0));
      expect(_state(c).tennis!.team1GamePoints, 0);
    });
  });

  group('TC-TN-ROT Change serve hands the serve to the next server', () {
    test('singles: the other player serves, undo takes it back', () {
      final c = _container(_config());
      expect(_state(c).racketServerTeam, 1);

      expect(_panel(c).racketRotateServer(), isTrue);
      expect(_state(c).racketServerTeam, 2);

      _panel(c).racketUndoStep();
      expect(_state(c).racketServerTeam, 1);
    });

    (int?, int?) server(ProviderContainer c) => (
      _state(c).racketServerTeam,
      _state(c).racketServerPlayerIndex(doubles: true),
    );

    test('doubles at 2-1: the serve goes round all four players', () {
      final c = _container(_config(), doubles: true);
      _panel(c).racketCorrectServer(1, 0);
      _points(c, true, 2);
      _points(c, false, 1);
      expect(server(c), (1, 0));

      final seen = <(int?, int?)>[];
      for (var i = 0; i < 4; i++) {
        expect(_panel(c).racketRotateServer(), isTrue);
        seen.add(server(c));
      }

      expect(seen, [(2, 0), (1, 1), (2, 1), (1, 0)]);
      expect(_state(c).tennis!.team1GamePoints, 2, reason: 'score kept');
    });

    test('doubles: the games after a change follow the new rotation', () {
      final c = _container(_config(), doubles: true);
      _panel(c).racketCorrectServer(1, 0);
      _panel(c).racketRotateServer(); // Team 2, player 0 serves game 1.

      final seen = <(int?, int?)>[server(c)];
      for (var game = 0; game < 3; game++) {
        _points(c, true, 4);
        seen.add(server(c));
      }

      expect(seen, [(2, 0), (1, 1), (2, 1), (1, 0)]);
    });

    test('doubles: each change is one Undo step, Redo brings it back', () {
      final c = _container(_config(), doubles: true);
      _panel(c).racketCorrectServer(1, 0);
      _points(c, true, 2);
      _points(c, false, 1);
      _panel(c).racketRotateServer();
      _panel(c).racketRotateServer();
      expect(server(c), (1, 1));

      _panel(c).racketUndoStep();
      expect(server(c), (2, 0));
      _panel(c).racketUndoStep();
      expect(server(c), (1, 0));
      _panel(c).racketRedoStep();
      _panel(c).racketRedoStep();
      expect(server(c), (1, 1));
      expect(_state(c).tennis!.team1GamePoints, 2);
    });
  });

  group('TC-TN-END the match ends at the score on the court', () {
    test('the live set is closed with its games, the leader wins', () {
      final c = _container(
        _config(),
        sets: const [
          SetScoreData(score1: 6, score2: 3, isFinished: true),
          SetScoreData(score1: 2, score2: 4),
        ],
      );
      final end = _state(c).endNowResult;
      expect(end.winner, 0);
      expect(
        [for (final s in end.sets) (s.score1, s.score2)],
        [(6, 3), (2, 4)],
      );
    });

    test('a 0-0 live set is dropped', () {
      final c = _container(
        _config(),
        sets: const [
          SetScoreData(score1: 6, score2: 3, isFinished: true),
          SetScoreData(score1: 0, score2: 0),
        ],
      );
      final end = _state(c).endNowResult;
      expect(end.winner, 1);
      expect(end.sets.length, 1);
    });
  });
}
