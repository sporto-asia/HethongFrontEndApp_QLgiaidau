import 'package:app_quanly_giaidau/domain/services/tennis_rules.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_state.dart';

/// Tennis rules applied to the live panel state. Shared by the notifier (to
/// score) and the tennis panel (to show serve, banner and DEUCE).
extension ScorePanelTennis on ScorePanelState {
  /// Plan for the set being played. Final-set options only apply to strict
  /// matches: an open (Lite) scorecard closes sets by hand.
  TennisSetPlan get tennisPlan => tennisSetPlan(
    finalSetMode: config.finalSetMode,
    tiebreakMode: config.tiebreakMode,
    tiebreakPoints: config.tiebreakPoints ?? 7,
    decidingSet:
        !isOpenScoring &&
        tennisIsDecidingSet(team1SetWins, team2SetWins, config.setsToWin),
  );

  /// True when a 10 point match tie-break is being played instead of the
  /// deciding set: no game has been played in the current set yet.
  bool get tennisMatchTiebreakDue {
    if (!tennisPlan.matchTiebreak) return false;
    final active = finishedSets.isNotEmpty && !finishedSets.last.isFinished
        ? finishedSets.last
        : null;
    return active == null || (active.score1 == 0 && active.score2 == 0);
  }

  /// Points are counted as a tie-break (normal or match tie-break).
  bool get tennisInTiebreak =>
      (tennis?.isTiebreak ?? false) || tennisMatchTiebreakDue;

  /// The rules call for the tie-break being played: games tied at the
  /// tie-break mark, or the match tie-break. One the referee switched on by
  /// hand has no such call and counts on until switched off.
  bool get tennisTiebreakByRule {
    if (tennisMatchTiebreakDue) return true;
    if (!tennisPlan.tiebreakEnabled) return false;
    final set = finishedSets.isNotEmpty && !finishedSets.last.isFinished
        ? finishedSets.last
        : null;
    if (set == null) return false;
    final at = config.tiebreakAtGames ?? config.tiebreakAt;
    return set.score1 >= at && set.score1 == set.score2;
  }

  /// The referee may switch the coming game to a tie-break, or back to a
  /// normal game, before its first point. A tie-break with points is ended by
  /// switching it off: the leader takes the game, so a tied one cannot be.
  bool get tennisCanToggleTiebreak {
    if (isMatchComplete) return false;
    final a = tennis?.team1GamePoints ?? 0;
    final b = tennis?.team2GamePoints ?? 0;
    if (tennisInTiebreak && a + b > 0) return a != b;
    return !tennisMatchTiebreakDue && a == 0 && b == 0;
  }

  /// No-Ad for the game being played: the referee's pick at 40-40 wins over
  /// the configuration.
  bool get tennisNoAd {
    final pick = tennis?.advantagePlay ?? tennisDeuceRule;
    return pick == null ? config.noAd : !pick;
  }

  /// 40-40 (or deuce again) in a normal game: the next point waits for the
  /// referee's pick between golden point and advantage.
  bool get tennisDeucePending {
    if (tennisInTiebreak) return false;
    // Asked once per match: the pick then holds (change it in the ⋯ menu).
    if (tennisDeuceRule != null || tennis?.advantagePlay != null) return false;
    final a = tennis?.team1GamePoints ?? 0;
    return a >= 3 && a == (tennis?.team2GamePoints ?? 0);
  }

  /// Team (1 or 2) serving now: [RacketServePick.firstTeam] (doubles:
  /// `tennisCourt.firstServerTeam`) serves the first game of the match (team 1
  /// unless the referee picked the other).
  int get tennisServerTeam => tennisServer(
    gamesPlayed: finishedSets.fold<int>(
      0,
      (total, set) => total + set.score1 + set.score2,
    ),
    tiebreak: tennisInTiebreak,
    tiebreakPoints:
        (tennis?.team1GamePoints ?? 0) + (tennis?.team2GamePoints ?? 0),
    firstServer: tennisDoubles
        ? (tennisCourt.firstServerTeam ?? 1)
        : racketPick.firstTeam,
  );
}
