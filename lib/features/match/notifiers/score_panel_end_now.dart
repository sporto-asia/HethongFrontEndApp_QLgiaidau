import 'package:app_quanly_giaidau/domain/services/score_validator.dart';
import 'package:app_quanly_giaidau/domain/services/sport_rule_service.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_state.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_tennis.dart';

/// KẾT THÚC on the court: the result of stopping at the score shown. A tennis
/// game being played counts for the team ahead in it (tie-break included).
extension ScorePanelEndNow on ScorePanelState {
  bool get _isTennis => config.scoringModel == SportScoringModel.tennisSet;

  /// Team ahead in the tennis game being played; 0 when none or tied.
  int get gameLeader {
    final t = tennis;
    if (!_isTennis || t == null) return 0;
    if (t.team1GamePoints == t.team2GamePoints) return 0;
    return t.team1GamePoints > t.team2GamePoints ? 1 : 2;
  }

  bool get _tennisSetOpen =>
      _isTennis && finishedSets.isNotEmpty && !finishedSets.last.isFinished;

  /// The set being played as KẾT THÚC would close it; null when it has no
  /// score.
  SetScoreData? get openSetNow {
    if (!_isTennis) {
      final r = rally;
      if (r == null || r.currentP1 + r.currentP2 == 0) return null;
      return SetScoreData(score1: r.currentP1, score2: r.currentP2);
    }
    final leader = gameLeader;
    if (leader != 0 && tennisMatchTiebreakDue) {
      // Stored as 7-6 / 6-7, like a match tie-break won on points.
      return leader == 1
          ? const SetScoreData(score1: 7, score2: 6)
          : const SetScoreData(score1: 6, score2: 7);
    }
    final base = _tennisSetOpen
        ? finishedSets.last
        : const SetScoreData(score1: 0, score2: 0);
    final set = switch (leader) {
      1 => base.copyWith(score1: base.score1 + 1),
      2 => base.copyWith(score2: base.score2 + 1),
      _ => base,
    };
    return set.score1 + set.score2 == 0 ? null : set;
  }

  /// Lite pickleball: the set needs a 2 point lead (up to the points cap);
  /// false ends it at the target with any lead.
  bool get pickleballWinByTwo => pickleballWinByTwoPick ?? config.mustWinByTwo;

  /// The rally set being played has reached its end by [pickleballWinByTwo];
  /// Lite then offers KẾT THÚC instead of closing the set itself.
  bool get pickleballSetDue {
    final r = rally;
    if (_isTennis || r == null) return false;
    return isSetComplete(
      SetScoreData(score1: r.currentP1, score2: r.currentP2),
      config.copyWith(mustWinByTwo: pickleballWinByTwo),
    );
  }

  /// Sets as they would be saved, and the team with more sets (0: tied).
  ({List<SetScoreData> sets, int winner}) get endNowResult {
    final before = _tennisSetOpen
        ? finishedSets.sublist(0, finishedSets.length - 1)
        : finishedSets;
    final open = openSetNow;
    final sets = [
      for (final set in before)
        if (set.isFinished || set.score1 + set.score2 > 0)
          set.copyWith(isFinished: true),
      // A tied set has no winner: it is sent as still being played (like a
      // retirement), the server refuses a finished one that is tied.
      if (open != null) open.copyWith(isFinished: open.score1 != open.score2),
    ];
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
