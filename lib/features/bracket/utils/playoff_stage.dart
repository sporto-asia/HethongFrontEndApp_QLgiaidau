import 'package:app_quanly_giaidau/domain/entities/playoff_bracket.dart';

/// Returns the first `PLAYOFF_KNOCKOUT` stage from `getDivisionStages` that has
/// a valid `roundConfig.playoff` payload, or `null` when none exists.
Map<String, dynamic>? findPlayoffStage(List<Map<String, dynamic>> stages) {
  for (final stage in stages) {
    if (stage['type'] == 'PLAYOFF_KNOCKOUT' &&
        PlayoffBracket.fromStage(stage) != null) {
      return stage;
    }
  }
  return null;
}
