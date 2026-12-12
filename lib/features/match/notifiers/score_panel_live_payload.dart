import 'package:app_quanly_giaidau/domain/services/sport_rule_service.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_state.dart';

/// One live score write, built from the panel state while it is alive so it
/// can still be sent after the panel has been closed.
class LiveScorePayload {
  const LiveScorePayload({
    required this.p1SetsWon,
    required this.p2SetsWon,
    required this.sets,
    required this.liveState,
    required this.hasLivePoints,
  });

  final int p1SetsWon;
  final int p2SetsWon;
  final List<SetScoreData> sets;
  final Map<String, dynamic>? liveState;

  /// False when the game being played stands at 0-0.
  final bool hasLivePoints;
}

/// True when the game being played has at least one point.
bool hasLivePoints(ScorePanelState state) {
  final rally = state.rally;
  if (rally != null) return rally.currentP1 > 0 || rally.currentP2 > 0;
  final tennis = state.tennis;
  return tennis != null &&
      (tennis.team1GamePoints > 0 || tennis.team2GamePoints > 0);
}

/// The live write for [state], or null when there is nothing to send: no
/// rally/tennis score, a finished match, or a 0-0 game the server already
/// shows as 0-0. [serverHasLivePoints] makes an undo back to 0-0 a real write.
LiveScorePayload? buildLiveScorePayload(
  ScorePanelState state, {
  required int maxSets,
  required bool serverHasLivePoints,
}) {
  final rally = state.rally;
  final tennis = state.tennis;
  if ((rally == null && tennis == null) || state.isMatchComplete) return null;
  final livePoints = hasLivePoints(state);
  final nothingScored =
      !livePoints && (rally != null || state.finishedSets.isEmpty);
  if (nothingScored && !serverHasLivePoints) return null;
  final sets = List<SetScoreData>.from(state.finishedSets);
  Map<String, dynamic>? liveState;
  if (rally != null) {
    sets.add(SetScoreData(score1: rally.currentP1, score2: rally.currentP2));
    liveState = _pickleballLiveState(state.pickleball);
  } else if (tennis != null) {
    final hasActiveSet = sets.isNotEmpty && !sets.last.isFinished;
    if (!hasActiveSet && livePoints) {
      // The first tennis game may have points before any game has been won.
      // Keep an explicit live 0-0 game/set so the point state survives a
      // reload and the viewer does not fall back to the previous set.
      sets.add(const SetScoreData(score1: 0, score2: 0));
    }
    liveState = {
      'tennisPointState': {
        'team1Point': tennis.team1GamePoints,
        'team2Point': tennis.team2GamePoints,
        'mode': tennis.isTiebreak ? 'tiebreak' : 'game',
      },
    };
  }
  if (sets.length > maxSets) sets.removeRange(maxSets, sets.length);
  final (p1Sets, p2Sets) = computeMatchSetsWon(state.finishedSets);
  return LiveScorePayload(
    p1SetsWon: p1Sets,
    p2SetsWon: p2Sets,
    sets: sets,
    liveState: liveState,
    hasLivePoints: livePoints,
  );
}

/// Who serves, in the shape the score panel reads back when it hydrates:
/// without it the serve falls back to team 1 at the opening serve whenever
/// the match is reopened.
Map<String, dynamic>? _pickleballLiveState(PickleballServeState? pb) {
  if (pb == null) return null;
  return {
    'sideOutState': {
      'servingTeam': pb.isTeam1Serving ? 1 : 2,
      'serverNumber': pb.serverNumber,
      'openingDone': pb.openingDone,
    },
  };
}

/// The `scoreDetails` extras of a football live write.
Map<String, dynamic> footballLiveExtras(FootballLiveState value) => {
  'football': {
    'team1Goals': value.team1Goals,
    'team2Goals': value.team2Goals,
    'phase': value.phase,
    'minute': value.minute,
    'addedMinute': value.addedMinute,
    'events': value.events
        .asMap()
        .entries
        .map(
          (entry) => {
            'id': 'app-${entry.key}-${value.minute}',
            'type': entry.value.type,
            'team': entry.value.isTeam1 ? 1 : 2,
            'minute': entry.value.minute,
            'addedMinute': entry.value.addedMinute,
            if (entry.value.shirt != null) 'shirt': entry.value.shirt,
          },
        )
        .toList(),
    if (value.shootoutTeam1Goals != null && value.shootoutTeam2Goals != null)
      'shootout': {
        'team1Goals': value.shootoutTeam1Goals,
        'team2Goals': value.shootoutTeam2Goals,
      },
  },
};
