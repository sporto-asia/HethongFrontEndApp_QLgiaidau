import 'package:app_quanly_giaidau/domain/entities/playoff_bracket.dart';
import 'package:app_quanly_giaidau/features/bracket/utils/playoff_layout.dart';

final RegExp _winnerLabelPattern = RegExp(r'^W(\d+)$', caseSensitive: false);
final RegExp _byeSuffixPattern = RegExp(r'\s*\(BYE\)$', caseSensitive: false);

/// Formats a [PlayoffSource.label] for display in an empty slot:
/// - strips trailing `' (BYE)'`
/// - converts `W16` → `T16`
/// - preserves `T1`, `B1`, `TV1`, `PO1`, draw numbers (`'1'`), etc.
String playoffSourceLabel(String rawLabel) {
  final stripped = rawLabel.trim().replaceFirst(_byeSuffixPattern, '').trim();
  final winnerMatch = _winnerLabelPattern.firstMatch(stripped);
  if (winnerMatch != null) {
    return 'T${winnerMatch.group(1)}';
  }
  return stripped;
}

/// Slot label of a group rank, numbered as the pairing after the openings
/// like the organizers' sheet: rank 1 = `W`, rank 2 = `L` (11 openings → W12 /
/// L12; group 2 → W13 / L13). Web `playoffSourceLabel(source, openingCount)`.
String playoffGroupRankLabel({
  required int rank,
  required int group,
  required int openingCount,
}) => '${rank == 1 ? 'W' : 'L'}${openingCount + group}';

/// Formats the short match badge/code for a [PlayoffFixture], mirroring Web's
/// `playoff-match-display.ts`:
/// - `OPENING` / `GROUP` → `"Trận N"`
/// - `PLAYOFF` → `"PO<n>"` (`position + 1`)
/// - `KNOCKOUT` final round (`round == knockoutRounds`) → `"CK"` (or `"CK · Ván N"` when Bo3)
/// - `KNOCKOUT` semifinal (`round == knockoutRounds - 1`) → `"BK<n>"`
/// - `KNOCKOUT` quarterfinal (`round == knockoutRounds - 2`) → `"TK<n>"`
/// - earlier `KNOCKOUT` rounds → `"Trận N"`
String playoffMatchLabel(
  PlayoffFixture fixture, {
  required int knockoutRounds,
  required int finalBestOf,
}) {
  final phase = fixture.phase.toUpperCase();
  if (phase == 'OPENING' || phase == 'GROUP') {
    return 'Trận ${fixture.code}';
  }
  if (phase == 'PLAYOFF') {
    return 'PO${fixture.position + 1}';
  }
  if (phase == 'KNOCKOUT') {
    if (fixture.round == knockoutRounds) {
      if (finalBestOf == 3 && fixture.finalGame != null) {
        return 'CK · Ván ${fixture.finalGame}';
      }
      return 'CK';
    }
    if (knockoutRounds >= 2 && fixture.round == knockoutRounds - 1) {
      return 'BK${fixture.position + 1}';
    }
    if (knockoutRounds >= 3 && fixture.round == knockoutRounds - 2) {
      return 'TK${fixture.position + 1}';
    }
    return 'Trận ${fixture.code}';
  }
  return 'Trận ${fixture.code}';
}

final RegExp _winnerPrefix = RegExp(r'^T(?=\d)', caseSensitive: false);
final RegExp _loserPrefix = RegExp(r'^B(?=\d)', caseSensitive: false);

/// Short slot label as Web `playoffSourceLabel`: opening winners and losers
/// read W/L + pairing; with [pairingOf] a group rank reads as its first-column
/// pairing (rank 1 = W, rank 2 = L), like the organizers' sheets.
String playoffSlotLabel(
  PlayoffSource source, {
  int Function(int group)? pairingOf,
}) {
  final label = source.label.trim().replaceFirst(_byeSuffixPattern, '').trim();
  switch (source.kind) {
    case 'DRAW':
      return label.isEmpty ? '${source.drawNumber ?? ''}' : label;
    case 'WINNER':
      return label.replaceFirst(_winnerPrefix, 'W');
    case 'LOSER':
      return label.replaceFirst(_loserPrefix, 'L');
  }
  final rank = source.rank;
  if (source.kind == 'GROUP_RANK' && pairingOf != null) {
    return '${rank == 1 ? 'W' : 'L'}${pairingOf(source.group ?? 1)}';
  }
  return label.isNotEmpty ? label : (rank == null ? '' : 'TV$rank');
}

/// Match badge of every fixture by id. Once a group was moved in among the
/// openings, each opening reads as its first-column pairing ("Trận 12").
Map<String, String> playoffMatchLabels(PlayoffBracket bracket) {
  final column = playoffFirstColumn(bracket);
  final firstGroup = column.indexWhere((e) => e.isGroup);
  final moved =
      firstGroup >= 0 && column.skip(firstGroup).any((e) => !e.isGroup);
  final pairings = {
    if (moved)
      for (var i = 0; i < column.length; i++)
        if (!column[i].isGroup) column[i].fixture!.id: i + 1,
  };
  return {
    for (final f in bracket.fixtures)
      f.id: pairings.containsKey(f.id)
          ? 'Trận ${pairings[f.id]}'
          : playoffMatchLabel(
              f,
              knockoutRounds: bracket.knockoutRounds,
              finalBestOf: bracket.finalBestOf,
            ),
  };
}
