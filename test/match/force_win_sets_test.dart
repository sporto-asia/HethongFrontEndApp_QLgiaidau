import 'package:app_quanly_giaidau/domain/repositories/match_repository.dart';
import 'package:app_quanly_giaidau/domain/services/sport_rule_service.dart';
import 'package:app_quanly_giaidau/features/match/utils/force_win_sets.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _done64 = SetScoreData(score1: 6, score2: 4, isFinished: true);
const _done36 = SetScoreData(score1: 3, score2: 6, isFinished: true);

List<Map<String, dynamic>> _json(List<SetScoreData> sets) => [
  for (final s in sets) s.toJson(),
];

void main() {
  // TC-APP-FORCEWIN-01: the sets already played stay, the set being played
  // counts for the team ahead in it.
  test('finished sets plus an open 2-1 set are all sent, 2-1 in sets', () {
    final sets = forceWinSets(const [
      _done64,
      _done36,
      SetScoreData(score1: 2, score2: 1),
    ], const SetScoreData(score1: 2, score2: 1));
    expect(
      _json(sets),
      _json(const [
        _done64,
        _done36,
        SetScoreData(score1: 2, score2: 1, isFinished: true),
      ]),
    );
    expect(computeMatchSetsWon(sets), (2, 1));
  });

  // TC-APP-FORCEWIN-02
  test('an open set still at 0-0 is left out', () {
    final sets = forceWinSets(const [
      _done64,
      _done36,
      SetScoreData(score1: 0, score2: 0),
    ], const SetScoreData(score1: 0, score2: 0));
    expect(_json(sets), _json(const [_done64, _done36]));
  });

  // TC-APP-FORCEWIN-03: a tied set cannot be finished (Backend refuses it),
  // so it goes last as still being played and counts for no one.
  test('an open tied set is sent last as not finished', () {
    final sets = forceWinSets(const [
      _done64,
      _done36,
    ], const SetScoreData(score1: 3, score2: 3));
    expect(
      sets.last.toJson(),
      const SetScoreData(score1: 3, score2: 3).toJson(),
    );
    expect(sets.last.isFinished, isFalse);
    expect(computeMatchSetsWon(sets), (1, 1));
  });

  // TC-APP-FORCEWIN-04
  test('the Backend refusal for a team not ahead in sets reads plainly', () {
    final l10n = lookupAppLocalizations(const Locale('vi'));
    const refused = ScoreWriteException(
      'Đội 2 chỉ có thể được chốt thắng khi số set/game thắng cao hơn.',
      statusCode: 400,
    );
    expect(
      forceWinErrorMessage(refused, l10n),
      'Đội này đang không dẫn về số set, chưa thể xử thắng',
    );
    expect(
      forceWinErrorMessage(
        const ScoreWriteException('Lỗi khác', statusCode: 500),
        l10n,
      ),
      isNull,
    );
  });
}
