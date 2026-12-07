import 'package:app_quanly_giaidau/domain/entities/match.dart';

/// Supported sports for live video scoreboard overlays.
///
/// Resolving to an explicit enum (rather than a single boolean) prevents
/// mixing up similarly named sports (e.g. `tennis` vs `table_tennis`) and
/// prepares clean per-sport dispatch for future overlays.
enum ScoreboardSport {
  tennis,
  pickleball,
  badminton,
  tableTennis,
  football,
  other,
}

/// Identifies which sport a [MatchModel]'s live scoreboard belongs to.
///
/// Checks explicit sport fields first (match -> sportRules -> tournamentConfig
/// -> optional [tournamentSport] fallback) using exact normalized tokens so
/// `table_tennis` is never confused with `tennis`. Falls back to structural
/// scoring signals (`scoringModel`, `courtState.kind`, `tennisPointState`)
/// only when explicit sport metadata is missing or generic.
ScoreboardSport resolveScoreboardSport(
  MatchModel match, {
  String? tournamentSport,
}) {
  final explicitCandidates = <Object?>[
    match.sportKey,
    match.sportRules?['kind'],
    match.sportRules?['sport'],
    match.sportRules?['sportKey'],
    match.tournamentConfig?['sportKey'],
    match.tournamentConfig?['sport'],
    tournamentSport,
  ];

  for (final candidate in explicitCandidates) {
    final parsed = _parseExplicitSport(candidate);
    if (parsed != null) return parsed;
  }

  final scoringModel =
      (match.sportRules?['scoringModel'] ??
              match.tournamentConfig?['scoringModel'])
          ?.toString()
          .trim()
          .toUpperCase();
  if (scoringModel == 'TENNIS_SET') return ScoreboardSport.tennis;
  if (scoringModel == 'PICKLEBALL_SIDE_OUT') return ScoreboardSport.pickleball;

  final details = match.scoreDetails;
  if (details != null) {
    final courtState = details['courtState'];
    if (courtState is Map) {
      final courtKind = courtState['kind']?.toString().trim().toUpperCase();
      if (courtKind == 'TENNIS') return ScoreboardSport.tennis;
      if (courtKind == 'PICKLEBALL') return ScoreboardSport.pickleball;
    }

    final liveState = details['liveState'];
    if (liveState is Map && liveState['tennisPointState'] is Map) {
      return ScoreboardSport.tennis;
    }
    if (details['tennisPointState'] is Map) {
      return ScoreboardSport.tennis;
    }
  }

  return ScoreboardSport.other;
}

ScoreboardSport? _parseExplicitSport(Object? raw) {
  if (raw == null) return null;
  final normalized = raw
      .toString()
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[\s-]+'), '_');
  if (normalized.isEmpty) return null;

  return switch (normalized) {
    'tennis' || 'quần_vợt' || 'quan_vot' || 'tennis_set' =>
      ScoreboardSport.tennis,
    'table_tennis' ||
    'tabletennis' ||
    'bóng_bàn' ||
    'bong_ban' ||
    'ping_pong' ||
    'pingpong' =>
      ScoreboardSport.tableTennis,
    'pickleball' || 'pickleball_rally' || 'pickleball_side_out' =>
      ScoreboardSport.pickleball,
    'badminton' || 'cầu_lông' || 'cau_long' => ScoreboardSport.badminton,
    'football' || 'soccer' || 'bóng_đá' || 'bong_da' =>
      ScoreboardSport.football,
    _ => null,
  };
}
