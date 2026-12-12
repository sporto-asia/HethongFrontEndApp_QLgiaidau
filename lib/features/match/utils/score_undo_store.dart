import 'dart:convert';

import 'package:app_quanly_giaidau/core/services/app_logger.dart';
import 'package:app_quanly_giaidau/domain/services/sport_rule_service.dart';
import 'package:app_quanly_giaidau/domain/services/tennis_serve_state.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_state.dart';
import 'package:app_quanly_giaidau/features/match/utils/court_undo.dart';
import 'package:app_quanly_giaidau/features/match/utils/pickleball_court.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Undo / Redo steps kept on the device per match, so they survive closing the
// scoring panel. Each save carries the score it was made at; the steps are
// only put back while the match still shows that score.

const _log = AppLogger('ScoreUndoStore');

typedef SavedRacketUndo = ({
  String signature,
  List<RacketUndoStep> undo,
  List<RacketUndoStep> redo,
});

typedef SavedPickleballUndo = ({String signature, List<ScoreUndoStep> steps});

/// The score the steps belong to. An open 0-0 set and a missing rally or
/// tennis state read the same as 0-0, as the server sends them either way.
String undoScoreSignature(ScorePanelState state) {
  final sets = state.finishedSets
      .where((set) => set.isFinished || set.score1 != 0 || set.score2 != 0)
      .map((set) => '${set.score1}:${set.score2}:${set.isFinished}')
      .join('|');
  final rally = state.rally;
  final tennis = state.tennis;
  return '$sets#${rally?.currentP1 ?? 0}:${rally?.currentP2 ?? 0}'
      '#${tennis?.team1GamePoints ?? 0}:${tennis?.team2GamePoints ?? 0}'
      ':${tennis?.isTiebreak ?? false}';
}

String _racketKey(String matchId) => 'score_undo_racket_$matchId';
String _pickleballKey(String matchId) => 'score_undo_pickleball_$matchId';
String _deuceRuleKey(String matchId) => 'tennis_deuce_rule_$matchId';

/// Saves the tennis 40-40 rule picked for the match (true: advantage).
Future<void> saveTennisDeuceRule(String matchId, bool advantage) =>
    _write(_deuceRuleKey(matchId), {'advantage': advantage});

Future<bool?> loadTennisDeuceRule(String matchId) =>
    _read(_deuceRuleKey(matchId), (json) => json['advantage'] as bool);

/// Saves the badminton / tennis Undo and Redo stacks of [state] (or clears
/// the saved copy when both are empty).
Future<void> saveRacketUndo(String matchId, ScorePanelState state) => _write(
  _racketKey(matchId),
  state.racketUndo.isEmpty && state.racketRedo.isEmpty
      ? null
      : {
          'signature': undoScoreSignature(state),
          'undo': state.racketUndo.map(_racketStepToJson).toList(),
          'redo': state.racketRedo.map(_racketStepToJson).toList(),
        },
);

Future<SavedRacketUndo?> loadRacketUndo(String matchId) => _read(
  _racketKey(matchId),
  (json) => (
    signature: json['signature'] as String,
    undo: _list(json['undo'], _racketStepFromJson),
    redo: _list(json['redo'], _racketStepFromJson),
  ),
);

/// Saves the pickleball undo steps made at the score [signature].
Future<void> savePickleballUndo(
  String matchId,
  String signature,
  List<ScoreUndoStep> steps,
) => _write(
  _pickleballKey(matchId),
  steps.isEmpty
      ? null
      : {
          'signature': signature,
          'steps': steps.map(_pickleballStepToJson).toList(),
        },
);

Future<SavedPickleballUndo?> loadPickleballUndo(String matchId) => _read(
  _pickleballKey(matchId),
  (json) => (
    signature: json['signature'] as String,
    steps: _list(json['steps'], _pickleballStepFromJson),
  ),
);

/// Drops everything saved for a match that is over: nothing is left to undo.
Future<void> clearScoreUndo(String matchId) async {
  await _write(_racketKey(matchId), null);
  await _write(_pickleballKey(matchId), null);
  await _write(_deuceRuleKey(matchId), null);
}

/// Storage is best effort: a failure only costs the saved history.
Future<void> _write(String key, Map<String, dynamic>? json) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    if (json == null) {
      await prefs.remove(key);
    } else {
      await prefs.setString(key, jsonEncode(json));
    }
  } catch (error) {
    _log.warning('Undo history not saved: $error');
  }
}

/// Null when nothing is saved or the saved text cannot be read.
Future<T?> _read<T>(
  String key,
  T Function(Map<String, dynamic> json) parse,
) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null) return null;
    return parse(jsonDecode(raw) as Map<String, dynamic>);
  } catch (error) {
    _log.warning('Undo history not read: $error');
    return null;
  }
}

List<T> _list<T>(Object? raw, T Function(Map<String, dynamic> json) read) => [
  for (final item in raw as List) read(item as Map<String, dynamic>),
];

Map<String, dynamic> _rallyToJson(RallySetState rally) => {
  'p1': rally.currentP1,
  'p2': rally.currentP2,
  'lastWinner': rally.lastWinner,
  'swaps1': rally.swaps1,
  'swaps2': rally.swaps2,
};

RallySetState _rallyFromJson(Map<String, dynamic> json) => RallySetState(
  currentP1: json['p1'] as int,
  currentP2: json['p2'] as int,
  lastWinner: json['lastWinner'] as int?,
  swaps1: json['swaps1'] as int?,
  swaps2: json['swaps2'] as int?,
);

Map<String, dynamic> _racketStepToJson(RacketUndoStep step) {
  final rally = step.rally;
  final tennis = step.tennis;
  final pick = step.pick;
  return {
    'rally': rally == null ? null : _rallyToJson(rally),
    'tennis': tennis == null
        ? null
        : {
            'p1': tennis.team1GamePoints,
            'p2': tennis.team2GamePoints,
            'tiebreak': tennis.isTiebreak,
            'advantagePlay': tennis.advantagePlay,
          },
    'sets': step.finishedSets.map((set) => set.toJson()).toList(),
    'pick': {
      'firstTeam': pick.firstTeam,
      'firstPlayerTeam1': pick.firstPlayerTeam1,
      'firstPlayerTeam2': pick.firstPlayerTeam2,
      'rightStarterTeam1': pick.rightStarterTeam1,
      'rightStarterTeam2': pick.rightStarterTeam2,
      'endsFlipped': pick.endsFlipped,
    },
    'court': step.tennisCourt.toJson(),
  };
}

RacketUndoStep _racketStepFromJson(Map<String, dynamic> json) {
  final rally = json['rally'] as Map<String, dynamic>?;
  final tennis = json['tennis'] as Map<String, dynamic>?;
  final pick = json['pick'] as Map<String, dynamic>;
  return RacketUndoStep(
    rally: rally == null ? null : _rallyFromJson(rally),
    tennis: tennis == null
        ? null
        : TennisGameState(
            team1GamePoints: tennis['p1'] as int,
            team2GamePoints: tennis['p2'] as int,
            isTiebreak: tennis['tiebreak'] as bool,
            advantagePlay: tennis['advantagePlay'] as bool?,
          ),
    finishedSets: _list(json['sets'], SetScoreData.fromJson),
    pick: RacketServePick(
      firstTeam: pick['firstTeam'] as int,
      firstPlayerTeam1: pick['firstPlayerTeam1'] as int,
      firstPlayerTeam2: pick['firstPlayerTeam2'] as int,
      rightStarterTeam1: pick['rightStarterTeam1'] as int,
      rightStarterTeam2: pick['rightStarterTeam2'] as int,
      endsFlipped: pick['endsFlipped'] as bool,
    ),
    tennisCourt: TennisCourtState.fromJson(json['court']),
  );
}

Map<String, dynamic> _pickleballStepToJson(ScoreUndoStep step) => {
  'rally': _rallyToJson(step.rally),
  'serve': {
    'team1': step.serve.isTeam1Serving,
    'number': step.serve.serverNumber,
    'openingDone': step.serve.openingDone,
  },
  'court': step.court.toJson(),
  'sets': step.finishedSetCount,
};

ScoreUndoStep _pickleballStepFromJson(Map<String, dynamic> json) {
  final serve = json['serve'] as Map<String, dynamic>;
  return ScoreUndoStep(
    rally: _rallyFromJson(json['rally'] as Map<String, dynamic>),
    serve: PickleballServeState(
      isTeam1Serving: serve['team1'] as bool,
      serverNumber: serve['number'] as int,
      openingDone: serve['openingDone'] as bool,
    ),
    court: CourtState.fromJson(json['court']),
    finishedSetCount: json['sets'] as int,
  );
}
