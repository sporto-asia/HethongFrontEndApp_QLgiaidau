import 'package:app_quanly_giaidau/data/models/match_model.dart';
import 'package:app_quanly_giaidau/domain/services/sport_rule_service.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_state.dart';
import 'package:app_quanly_giaidau/features/match/utils/tennis_near_end.dart';
import 'package:flutter_test/flutter_test.dart';

MatchModel _tennisMatch({
  String status = 'ONGOING',
  int score1 = 0,
  int score2 = 0,
  int setsToWin = 2,
  List<SetScore> sets = const [],
  Map<String, dynamic>? scoreDetails,
}) {
  return MatchModel(
    id: 'm1',
    round: 1,
    matchNumber: 1,
    status: status,
    sportKey: 'tennis',
    score1: score1,
    score2: score2,
    setsToWin: setsToWin,
    sets: sets,
    scoreDetails: scoreDetails,
    bracketPosition: const BracketPosition(round: 1, position: 1),
    updatedAt: DateTime(2026, 12, 8, 10),
  );
}

void main() {
  group('isTennisMatchNearEnd', () {
    test('returns true when a side is 1 set away and leading 5-4 in active set', () {
      final match = _tennisMatch(
        score1: 1,
        score2: 0,
        setsToWin: 2,
        sets: const [
          SetScore(score1: 6, score2: 3),
          SetScore(score1: 5, score2: 4),
        ],
      );
      expect(isTennisMatchNearEnd(match), isTrue);
    });

    test('returns false early in the deciding set', () {
      final match = _tennisMatch(
        score1: 1,
        score2: 1,
        setsToWin: 2,
        sets: const [
          SetScore(score1: 6, score2: 4),
          SetScore(score1: 3, score2: 6),
          SetScore(score1: 2, score2: 1),
        ],
      );
      expect(isTennisMatchNearEnd(match), isFalse);
    });

    test('returns true in deciding tiebreak', () {
      final match = _tennisMatch(
        score1: 1,
        score2: 1,
        setsToWin: 2,
        sets: const [
          SetScore(score1: 6, score2: 4),
          SetScore(score1: 4, score2: 6),
          SetScore(score1: 6, score2: 6),
        ],
        scoreDetails: const {
          'liveState': {
            'tennisPointState': {'mode': 'tiebreak', 'team1Point': 4, 'team2Point': 3},
          },
        },
      );
      expect(isTennisMatchNearEnd(match), isTrue);
    });
  });

  group('isTennisPanelNearEnd', () {
    test('returns true when score panel is 5-3 in deciding set', () {
      const state = ScorePanelState(
        config: SportConfig(
          kind: SportRuleKind.tennis,
          scoringModel: SportScoringModel.tennisSet,
          bestOf: 3,
          setsToWin: 2,
          pointsPerSet: 6,
          mustWinByTwo: true,
          maxPoints: 7,
          tiebreakAt: 6,
        ),
        finishedSets: [
          SetScoreData(score1: 6, score2: 2, isFinished: true),
          SetScoreData(score1: 5, score2: 3, isFinished: false),
        ],
      );
      expect(isTennisPanelNearEnd(state), isTrue);
    });
  });
}
