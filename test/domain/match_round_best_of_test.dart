import 'package:app_quanly_giaidau/domain/entities/match.dart';
import 'package:app_quanly_giaidau/domain/services/sport_rule_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tennis BO3 at tournament level, as Web saves it.
const _tournamentRules = {
  'kind': 'TENNIS',
  'scoringModel': 'TENNIS_SET',
  'setsToWin': 2,
  'pointsPerSet': 6,
  'scoring': {'setsToWin': 2, 'pointsPerSet': 6},
  'format': {'bestOfSets': 3, 'gamesPerSet': 6},
};

MatchModel _match(Map<String, dynamic> extra, {int round = 1}) =>
    MatchModel.fromJson({
      'id': 'match-1',
      'tournamentId': 'tournament-1',
      'roundNumber': round,
      'matchNumber': 1,
      'status': 'LIVE',
      'sportKey': 'tennis',
      'sportRules': _tournamentRules,
      ...extra,
    }, 'match-1');

int _setsToWin(MatchModel match) =>
    resolveSportConfig(match.sportRules, SportRuleKind.tennis).setsToWin;

void main() {
  // TC-APP-SETS-01: the Backend scores a round with its own set count
  // (stage.roundConfig.rounds); the App must count sets the same way, or the
  // Backend closes the match after set 1 while the scorer keeps playing.
  test('a stage round override decides the set count of that round', () {
    final stage = {
      'stage': {
        'roundConfig': {
          'rounds': {
            '1': {'bestOf': 1},
          },
        },
      },
    };
    expect(_setsToWin(_match(stage)), 1);
    expect(_setsToWin(_match(stage, round: 2)), 2);
  });

  // TC-APP-SETS-02
  test('group and match overrides win over the stage', () {
    final match = _match({
      'stage': {
        'roundConfig': {'bestOf': 1},
      },
      'group': {
        'roundConfig': {
          'scoring': {'bestOfSets': 5},
        },
      },
    });
    expect(_setsToWin(match), 3);
    final perMatch = _match({
      'stage': {
        'roundConfig': {'bestOf': 1},
      },
      'matchConfig': {'setsToWin': 2},
    });
    expect(_setsToWin(perMatch), 2);
  });

  // TC-APP-SETS-03
  test('no override keeps the tournament set count', () {
    expect(_setsToWin(_match(const {})), 2);
  });

  // TC-APP-SETS-04: a socket score event carries no stage/group, so the
  // round set count read from the full match must stay.
  test('a socket payload without the stage keeps the round set count', () {
    final merged = carryMatchConfigScoring(
      incoming: Map<String, dynamic>.from(_tournamentRules),
      previous: {..._tournamentRules, roundBestOfKey: 1},
    );
    expect(resolveSportConfig(merged, SportRuleKind.tennis).setsToWin, 1);
  });
}
