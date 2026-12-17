import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/data/models/match_model.dart';
import 'package:app_quanly_giaidau/domain/entities/playoff_bracket.dart';
import 'package:app_quanly_giaidau/features/bracket/widgets/bracket_card_parts.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Where a group rank goes next: the knockout ("Vào Bán kết") or the playoff
/// branch ("Xuống vớt").
typedef PlayoffGroupAdvance = ({bool toPlayoff, String label});

/// Signed number with a real minus sign: +2, 0, −2.
String formatSigned(int value) {
  if (value > 0) return '+$value';
  return value < 0 ? '−${value.abs()}' : '0';
}

/// Port of Web `GroupRanking`: rank button coloured by destination, Đội,
/// T-B, Hiệu set (only when a match had several sets), HS, Game, plus one
/// reason line when a tie-break step decided a place.
class PlayoffGroupRanking extends StatelessWidget {
  const PlayoffGroupRanking({
    super.key,
    required this.group,
    required this.teams,
    required this.names,
    required this.advance,
    required this.matches,
  });

  final PlayoffGroupState group;
  final List<({int number, String? participantId, String name})> teams;
  final Map<String, String> names;
  final Map<int, PlayoffGroupAdvance> advance;

  /// Every match of the group (all legs), for the head-to-head score.
  final List<MatchModel> matches;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final ranked = group.status == 'RANKED';
    final rows = group.table.isNotEmpty
        ? group.table
        : [
            for (final (i, id)
                in (ranked
                        ? group.order
                        : [for (final t in teams) ?t.participantId])
                    .indexed)
              PlayoffGroupTableRow(
                participantId: id,
                rank: ranked ? i + 1 : null,
              ),
          ];
    final hasNumbers = group.table.isNotEmpty;
    final showSetDiff = group.table.any((r) => r.setDiff != null);
    final head = TextStyle(
      fontSize: 11.5,
      fontWeight: FontWeight.w700,
      color: colors.textSecondary,
    );
    final number = TextStyle(
      fontSize: 13,
      color: colors.textPrimary,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    Widget numCell(String text, TextStyle style) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 6),
      child: Text(
        text,
        softWrap: false,
        textAlign: TextAlign.right,
        style: style,
      ),
    );
    String n(int? v) => hasNumbers && v != null ? '$v' : '—';
    String signed(int? v) => hasNumbers && v != null ? formatSigned(v) : '—';
    final reasons = _reasons(l10n, rows);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: l10n.bang3GroupCaption,
          child: Table(
            columnWidths: {
              0: const FixedColumnWidth(36),
              1: const FlexColumnWidth(),
              for (var i = 2; i < (showSetDiff ? 6 : 5); i++)
                i: const IntrinsicColumnWidth(),
            },
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            border: TableBorder(
              horizontalInside: BorderSide(color: colors.borderLight),
            ),
            children: [
              TableRow(
                children: [
                  Center(child: Text('#', style: head)),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 4,
                    ),
                    child: Text(l10n.bang3ColTeam, style: head),
                  ),
                  Tooltip(
                    message: l10n.bang3ColRecordTitle,
                    child: numCell(l10n.bang3ColRecord, head),
                  ),
                  if (showSetDiff) numCell(l10n.bang3ColSetDiff, head),
                  numCell(l10n.bang3ColGameDiff, head),
                  numCell(l10n.bang3ColGamesWon, head),
                ],
              ),
              for (final row in rows)
                TableRow(
                  children: [
                    Center(child: _rankBadge(context, row.rank)),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 6,
                      ),
                      child: Text(
                        names[row.participantId] ?? l10n.playoff_slotNA,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    numCell('${n(row.wins)}-${n(row.losses)}', number),
                    if (showSetDiff) numCell(signed(row.setDiff), number),
                    numCell(signed(row.gameDiff), number),
                    numCell(n(row.gamesWon), number),
                  ],
                ),
            ],
          ),
        ),
        if (reasons.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              reasons.join(' · '),
              style: TextStyle(fontSize: 13, color: colors.textPrimary),
            ),
          ),
      ],
    );
  }

  Widget _rankBadge(BuildContext context, int? rank) {
    final colors = context.colors;
    final l10n = AppLocalizations.of(context)!;
    if (rank == null) {
      return Text('—', style: TextStyle(color: colors.textMuted));
    }
    final target = advance[rank];
    final label = target?.label ?? l10n.bang3Eliminated;
    final tone = target == null
        ? colors.textSecondary
        : (target.toPlayoff ? colors.warning : colors.success);
    final ring = target == null ? colors.border : tone;
    return Tooltip(
      message: label,
      child: Semantics(
        label: '$rank · $label',
        excludeSemantics: true,
        child: Container(
          key: ValueKey('bang3-rank-badge-$rank'),
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: target == null
                ? colors.bgSurface
                : tone.withValues(alpha: 0.12),
            shape: BoxShape.circle,
            border: Border.all(color: ring),
          ),
          child: Text(
            '$rank',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: tone,
            ),
          ),
        ),
      ),
    );
  }

  /// One line per adjacent pair a tie-break step split (ranks 1–2 and 2–3).
  List<String> _reasons(
    AppLocalizations l10n,
    List<PlayoffGroupTableRow> rows,
  ) {
    if (group.table.isEmpty || group.status != 'RANKED') return const [];
    String name(String id) => names[id] ?? l10n.playoff_slotNA;
    if (rows.any((r) => r.decidedBy == 'ORGANIZER')) {
      final method = switch (group.resolution) {
        'DRAW' => l10n.bang3DrawMethod,
        'MINI_ROUND_ROBIN' => l10n.bang3MiniMethod,
        _ => null,
      };
      return method == null ? const [] : [l10n.bang3ReasonOrganizer(method)];
    }
    final lines = <String>[];
    for (final lowerRank in const [1, 2]) {
      final upper = rows.where((r) => r.rank == lowerRank).firstOrNull;
      final lower = rows.where((r) => r.rank == lowerRank + 1).firstOrNull;
      final decider = lower?.decidedBy;
      if (upper == null || lower == null || decider == null) continue;
      if (decider == 'HEAD_TO_HEAD') {
        lines.add(
          l10n.bang3ReasonHeadToHead(
            name(upper.participantId),
            name(lower.participantId),
            _headToHead(upper.participantId, lower.participantId),
          ),
        );
        continue;
      }
      final subject = lowerRank == 1 ? upper : lower;
      final (criterion, value) = switch (decider) {
        'SET_DIFF' => (
          l10n.bang3CriterionSetDiff,
          formatSigned(subject.setDiff ?? 0),
        ),
        'GAME_DIFF' => (
          l10n.bang3CriterionGameDiff,
          formatSigned(subject.gameDiff),
        ),
        'GAMES_WON' => (l10n.bang3CriterionGamesWon, '${subject.gamesWon}'),
        _ => (null, ''),
      };
      if (criterion == null) continue;
      final team = name(subject.participantId);
      lines.add(
        lowerRank == 1
            ? l10n.bang3ReasonFirst(team, criterion, value)
            : l10n.bang3ReasonThird(team, criterion, value),
      );
    }
    return lines;
  }

  /// Every completed meeting of the pair, read from [upper]'s side:
  /// "6–4, 3–6 · 6–2".
  String _headToHead(String upper, String lower) {
    final pair = {upper, lower};
    return [
      for (final m in matches)
        if (m.isCompleted &&
            pair.contains(m.team1Id) &&
            pair.contains(m.team2Id))
          () {
            final side = m.team1Id == upper ? 1 : 2;
            final mine = bracketSideScores(m, side);
            final theirs = bracketSideScores(m, 3 - side);
            return [
              for (var i = 0; i < mine.length && i < theirs.length; i++)
                '${mine[i]}–${theirs[i]}',
            ].join(', ');
          }(),
    ].join(' · ');
  }
}
