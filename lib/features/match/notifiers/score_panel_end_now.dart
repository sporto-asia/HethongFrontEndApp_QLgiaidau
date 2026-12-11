import 'package:app_quanly_giaidau/domain/services/sport_rule_service.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_state.dart';

/// KẾT THÚC on the court: the result of stopping the match at the score
/// shown, the set being played closed as it stands.
extension ScorePanelEndNow on ScorePanelState {
  /// Sets as they would be saved, and the team with more sets (0: tied).
  ({List<SetScoreData> sets, int winner}) get endNowResult {
    final sets = [
      for (final set in finishedSets)
        if (set.isFinished || set.score1 + set.score2 > 0)
          set.copyWith(isFinished: true),
    ];
    final rally = this.rally;
    if (config.scoringModel != SportScoringModel.tennisSet &&
        rally != null &&
        rally.currentP1 + rally.currentP2 > 0) {
      sets.add(
        SetScoreData(
          score1: rally.currentP1,
          score2: rally.currentP2,
          isFinished: true,
        ),
      );
    }
    var won1 = 0;
    var won2 = 0;
    for (final set in sets) {
      if (set.score1 > set.score2) won1++;
      if (set.score2 > set.score1) won2++;
    }
    final winner = won1 == won2 ? 0 : (won1 > won2 ? 1 : 2);
    return (sets: sets, winner: winner);
  }
}
