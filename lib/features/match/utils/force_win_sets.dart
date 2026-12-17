import 'package:app_quanly_giaidau/domain/repositories/match_repository.dart';
import 'package:app_quanly_giaidau/domain/services/sport_rule_service.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';

/// Sets sent when the organizer awards the win: every finished set as
/// stored, then the set being played ([openSet]). With a leader it is closed
/// and counts for that team; tied it stays last as still being played (the
/// Backend refuses a finished tied set); at 0-0 it is left out.
List<SetScoreData> forceWinSets(
  List<SetScoreData> serverSets,
  SetScoreData? openSet,
) {
  final sets = [
    for (final set in serverSets)
      if (set.isFinished) set,
  ];
  if (openSet == null || openSet.score1 + openSet.score2 == 0) return sets;
  return [
    ...sets,
    openSet.copyWith(isFinished: openSet.score1 != openSet.score2),
  ];
}

/// Plain message for the Backend refusal of a strict match won by a team
/// that is not ahead in sets; null for any other error.
String? forceWinErrorMessage(Object error, AppLocalizations l10n) {
  if (error is! ScoreWriteException || error.statusCode != 400) return null;
  final notAhead = error.message.contains(
    'chỉ có thể được chốt thắng khi số set/game thắng cao hơn',
  );
  return notAhead ? l10n.liveForceWinNotAhead : null;
}

/// Thrown when the win is awarded before any point: there is no score to
/// send, the organizer uses Bỏ cuộc / Không có mặt instead.
class ForceWinNoScore implements Exception {
  const ForceWinNoScore();
}
