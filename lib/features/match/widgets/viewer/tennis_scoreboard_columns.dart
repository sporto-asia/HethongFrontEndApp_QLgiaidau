import 'package:app_quanly_giaidau/core/utils/tennis_game_point_display.dart';
import 'package:app_quanly_giaidau/domain/entities/match.dart';
import 'package:app_quanly_giaidau/domain/services/sport_rule_service.dart';
import 'package:app_quanly_giaidau/domain/services/tennis_rules.dart';
import 'package:app_quanly_giaidau/features/match/widgets/viewer/scoreboard_set_columns.dart';
import 'package:app_quanly_giaidau/features/match/widgets/viewer/scoreboard_sport.dart';

/// Whether [match] should render the tennis broadcast scoreboard overlay.
bool isTennisScoreboardMatch(MatchModel match, {String? tournamentSport}) =>
    resolveScoreboardSport(match, tournamentSport: tournamentSport) ==
    ScoreboardSport.tennis;

/// Tennis columns: the games of every set that has started, oldest first.
/// Set 1 always shows; a later set shows once a game of it is played, or a
/// point of it when it is the set being played ([pointsInPlay]). Unlike
/// [scoreboardSetColumns], the set being played is a column too: the score
/// cell of the tennis board holds the point of the game.
List<SetColumn> tennisScoreboardSetColumns(
  List<SetScoreData> sets, {
  bool pointsInPlay = false,
  bool matchFinished = false,
}) {
  if (sets.isEmpty) {
    return matchFinished
        ? const []
        : const [
            SetColumn(
              setNumber: 1,
              team1: 0,
              team2: 0,
              state: SetColumnState.current,
              winner: null,
            ),
          ];
  }
  final active = activeSetIndex(sets);
  final columns = <SetColumn>[];
  for (var i = 0; i < sets.length; i++) {
    final set = sets[i];
    final current = !matchFinished && i == active && !set.isFinished;
    final started =
        i == 0 ||
        set.isFinished ||
        set.score1 + set.score2 > 0 ||
        (current && pointsInPlay);
    if (!started) continue;
    columns.add(
      SetColumn(
        setNumber: i + 1,
        team1: set.score1,
        team2: set.score2,
        state: current ? SetColumnState.current : SetColumnState.finished,
        winner: current || set.score1 == set.score2
            ? null
            : (set.score1 > set.score2 ? 1 : 2),
      ),
    );
  }
  final from = columns.length - maxScoreboardSetColumns;
  return from > 0 ? columns.sublist(from) : columns;
}

/// Point of the game in play as the board shows it: 0/15/30/40/AD (40-40 at
/// deuce), or tie-break points. Reads the App's int indexes and the Web's
/// strings. Null once the match is finished.
({String team1, String team2})? tennisScoreboardPoints(MatchModel match) {
  if (match.isCompleted) return null;
  final display = readTennisGamePointDisplay(match, isLive: true);
  if (display == null) return (team1: '0', team2: '0');
  String board(String point) =>
      point == 'Ad' || point == 'A' ? 'AD' : point;
  return (team1: board(display.team1), team2: board(display.team2));
}

/// First server team (1 or 2) from `scoreDetails.liveState.tennisFirstServerTeam`,
/// `scoreDetails.courtState.firstServerTeam`, or `1` by default.
int readTennisFirstServerTeam(MatchModel match) {
  final details = match.scoreDetails;
  if (details == null) return 1;
  final liveState = details['liveState'];
  if (liveState is Map) {
    final first = liveState['tennisFirstServerTeam'];
    if (first == 1 || first == 2) return first as int;
  }
  final courtState = details['courtState'];
  if (courtState is Map &&
      courtState['kind']?.toString().toUpperCase() == 'TENNIS') {
    final first = courtState['firstServerTeam'];
    if (first == 1 || first == 2) return first as int;
  }
  return 1;
}

/// Team (1 or 2) currently serving in a tennis match, or null when finished/cancelled.
int? resolveTennisServingTeam(MatchModel match, List<SetScoreData> sets) {
  if (match.isCompleted || match.status.toUpperCase() == 'CANCELLED') {
    return null;
  }
  final firstServer = readTennisFirstServerTeam(match);
  final activeIdx = sets.isEmpty ? 0 : activeSetIndex(sets);
  var gamesPlayed = 0;
  for (var i = 0; i < sets.length && i <= activeIdx; i++) {
    gamesPlayed += sets[i].score1 + sets[i].score2;
  }
  final liveState = match.scoreDetails?['liveState'];
  final pointState = liveState is Map
      ? liveState['tennisPointState']
      : match.scoreDetails?['tennisPointState'];
  var isTiebreak = false;
  var tiebreakPoints = 0;
  if (pointState is Map &&
      pointState['mode']?.toString().toLowerCase() == 'tiebreak') {
    isTiebreak = true;
    int asInt(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
    tiebreakPoints =
        asInt(pointState['team1Point']) + asInt(pointState['team2Point']);
  }
  return tennisServer(
    gamesPlayed: gamesPlayed,
    tiebreak: isTiebreak,
    tiebreakPoints: tiebreakPoints,
    firstServer: firstServer,
  );
}
