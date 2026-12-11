import 'package:app_quanly_giaidau/data/models/match_model.dart';
import 'package:app_quanly_giaidau/domain/services/sport_rule_service.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_state.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_tennis.dart';
import 'package:app_quanly_giaidau/features/match/widgets/viewer/scoreboard_sport.dart';

/// Returns `true` when a live tennis [match] is in a match-deciding game or
/// tie-break (a team is 1 set short of winning the match and is 1 game away
/// from taking the current set, or is playing a deciding tie-break).
bool isTennisMatchNearEnd(MatchModel match) {
  if (!match.isLive || match.isCompleted) return false;
  if (resolveScoreboardSport(match) != ScoreboardSport.tennis) return false;

  final format = match.sportRules?['format'];
  final formatMap = format is Map ? format : const <String, dynamic>{};
  final setsToWin =
      match.setsToWin ??
      (formatMap['setsToWin'] as num?)?.toInt() ??
      2;
  final gamesToWin = (formatMap['gamesToWin'] as num?)?.toInt() ?? 6;

  final sets = match.sets;
  var t1SetWins = match.score1;
  var t2SetWins = match.score2;
  var g1 = 0;
  var g2 = 0;

  if (sets.isNotEmpty) {
    // Recompute finished set wins vs active set games when sets are present.
    var finished1 = 0;
    var finished2 = 0;
    for (var i = 0; i < sets.length - 1; i++) {
      if (sets[i].score1 > sets[i].score2) {
        finished1++;
      } else if (sets[i].score2 > sets[i].score1) {
        finished2++;
      }
    }
    final last = sets.last;
    final lastIsFinished =
        (last.score1 >= gamesToWin && last.score1 - last.score2 >= 2) ||
        (last.score2 >= gamesToWin && last.score2 - last.score1 >= 2) ||
        (last.score1 == gamesToWin + 1 && last.score2 == gamesToWin) ||
        (last.score2 == gamesToWin + 1 && last.score1 == gamesToWin);
    if (lastIsFinished) {
      if (last.score1 > last.score2) {
        finished1++;
      } else if (last.score2 > last.score1) {
        finished2++;
      }
      t1SetWins = finished1 > t1SetWins ? finished1 : t1SetWins;
      t2SetWins = finished2 > t2SetWins ? finished2 : t2SetWins;
    } else {
      t1SetWins = finished1 > t1SetWins ? finished1 : t1SetWins;
      t2SetWins = finished2 > t2SetWins ? finished2 : t2SetWins;
      g1 = last.score1;
      g2 = last.score2;
    }
  }

  final details = match.scoreDetails;
  final liveState = details?['liveState'];
  final pointState = liveState is Map
      ? liveState['tennisPointState']
      : details?['tennisPointState'];
  final inTiebreak =
      pointState is Map &&
      pointState['mode']?.toString().toLowerCase() == 'tiebreak';

  return _evaluateTennisNearEnd(
    setsToWin: setsToWin,
    gamesToWin: gamesToWin,
    t1SetWins: t1SetWins,
    t2SetWins: t2SetWins,
    currentSetGames1: g1,
    currentSetGames2: g2,
    inTiebreak: inTiebreak,
    isMatchTiebreak: false,
  );
}

/// Returns `true` when the live [ScorePanelState] for a tennis match is in a
/// match-deciding game or tie-break.
bool isTennisPanelNearEnd(ScorePanelState state) {
  if (state.config.kind != SportRuleKind.tennis || state.isServerTerminal) {
    return false;
  }
  if (state.team1SetWins >= state.config.setsToWin ||
      state.team2SetWins >= state.config.setsToWin) {
    return false;
  }
  final activeSet =
      state.finishedSets.isNotEmpty && !state.finishedSets.last.isFinished
      ? state.finishedSets.last
      : null;
  final g1 = activeSet?.score1 ?? 0;
  final g2 = activeSet?.score2 ?? 0;

  return _evaluateTennisNearEnd(
    setsToWin: state.config.setsToWin,
    gamesToWin: state.config.pointsPerSet > 0 ? state.config.pointsPerSet : 6,
    t1SetWins: state.team1SetWins,
    t2SetWins: state.team2SetWins,
    currentSetGames1: g1,
    currentSetGames2: g2,
    inTiebreak: state.tennisInTiebreak,
    isMatchTiebreak: state.tennisPlan.matchTiebreak,
  );
}

bool _evaluateTennisNearEnd({
  required int setsToWin,
  required int gamesToWin,
  required int t1SetWins,
  required int t2SetWins,
  required int currentSetGames1,
  required int currentSetGames2,
  required bool inTiebreak,
  required bool isMatchTiebreak,
}) {
  final targetSets = setsToWin < 1 ? 1 : setsToWin;
  final t1OneSetAway = t1SetWins >= targetSets - 1;
  final t2OneSetAway = t2SetWins >= targetSets - 1;
  if (!t1OneSetAway && !t2OneSetAway) return false;

  if (isMatchTiebreak && t1OneSetAway && t2OneSetAway) {
    return true;
  }
  if (inTiebreak && (t1OneSetAway || t2OneSetAway)) {
    return true;
  }

  final nearGames = (gamesToWin - 1).clamp(1, 99);
  final t1CanFinishSet =
      t1OneSetAway &&
      currentSetGames1 >= nearGames &&
      currentSetGames1 >= currentSetGames2;
  final t2CanFinishSet =
      t2OneSetAway &&
      currentSetGames2 >= nearGames &&
      currentSetGames2 >= currentSetGames1;
  return t1CanFinishSet || t2CanFinishSet;
}
