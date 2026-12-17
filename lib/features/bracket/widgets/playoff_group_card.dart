import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/data/models/match_model.dart';
import 'package:app_quanly_giaidau/domain/entities/playoff_bracket.dart';
import 'package:app_quanly_giaidau/features/bracket/widgets/bracket_card_parts.dart';
import 'package:app_quanly_giaidau/features/bracket/widgets/playoff_group_ranking.dart';
import 'package:app_quanly_giaidau/features/bracket/widgets/playoff_group_tie_form.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

export 'package:app_quanly_giaidau/features/bracket/widgets/playoff_group_ranking.dart'
    show PlayoffGroupAdvance;

/// One team row of a group card, in draw order.
typedef PlayoffGroupTeam = ({int number, String? participantId, String name});

/// Teams of [set], numbered 1..n, named from [names] or their draw label.
List<PlayoffGroupTeam> playoffGroupTeams(
  PlayoffBracket bracket,
  PlayoffGroupSet set,
  Map<String, String> names,
) {
  final labels = <int, String>{
    for (final f in set.fixtures)
      for (final s in f.sources)
        if (s.kind == 'DRAW' && s.drawNumber != null) s.drawNumber!: s.label,
  };
  return [
    for (var i = 0; i < set.drawNumbers.length; i++)
      () {
        final number = set.drawNumbers[i];
        final id = bracket.draw
            .where((e) => e.number == number)
            .firstOrNull
            ?.participantId;
        final label = labels[number] ?? '$number';
        return (number: i + 1, participantId: id, name: names[id] ?? label);
      }(),
  ];
}

/// Port of Web `PlayoffGroupCard`: grey header (played count, status,
/// standings toggle), cross table per leg with ‹ › for two legs, or the
/// standings; a tied group offers the organizer the tie form.
class PlayoffGroupCard extends StatefulWidget {
  const PlayoffGroupCard({
    super.key,
    required this.bracket,
    required this.groupSet,
    required this.group,
    required this.title,
    required this.names,
    this.advance = const {},
    this.onMatchTap,
    this.onConfirmTie,
    this.rankLabels = const ['TV1', 'TV2'],
  });

  final PlayoffBracket bracket;
  final PlayoffGroupSet groupSet;
  final PlayoffGroupState group;
  final String title;

  /// Participant ID → display name.
  final Map<String, String> names;

  /// Where each rank goes next; a rank without an entry is eliminated.
  final Map<int, PlayoffGroupAdvance> advance;

  /// Tap on a played or scheduled cross-table cell.
  final ValueChanged<MatchModel>? onMatchTap;

  /// Organizer only: settles an absolute tie.
  final PlayoffGroupTieConfirm? onConfirmTie;

  /// Slot labels of rank 1 and rank 2 as on the bracket (W12 / L12).
  final List<String> rankLabels;

  @override
  State<PlayoffGroupCard> createState() => _PlayoffGroupCardState();
}

class _PlayoffGroupCardState extends State<PlayoffGroupCard> {
  bool _ranking = false;
  int _leg = 1;
  bool _tieOpen = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final fixtures = widget.groupSet.fixtures;
    final byId = {for (final m in widget.bracket.matches) m.id: m};
    final groupMatches = [for (final f in fixtures) ?byId[f.id]];
    final teams = playoffGroupTeams(
      widget.bracket,
      widget.groupSet,
      widget.names,
    );
    // Draw labels stand in for teams without a known name (preview).
    final names = {
      for (final t in teams)
        if (t.participantId != null) t.participantId!: t.name,
    };
    final legCount = fixtures.fold(
      1,
      (max, f) => f.round > max ? f.round : max,
    );
    final leg = _leg.clamp(1, legCount);
    final legMatches = [
      for (final f in fixtures)
        if (f.round == leg) ?byId[f.id],
    ];
    final tied = widget.group.status == 'TIED' && widget.onConfirmTie != null;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.bgCard,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(context, groupMatches),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_ranking)
                  PlayoffGroupRanking(
                    group: widget.group,
                    teams: teams,
                    names: names,
                    advance: widget.advance,
                    matches: groupMatches,
                  )
                else ...[
                  if (legCount > 1) _legSwitch(context, leg, legCount),
                  _CrossTable(
                    teams: teams,
                    matches: legMatches,
                    onMatchTap: widget.onMatchTap,
                  ),
                ],
                if (tied) ..._tieSection(context, teams, names),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context, List<MatchModel> groupMatches) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final played =
        widget.group.playedCount ??
        groupMatches.where((m) => m.isCompleted).length;
    final total = widget.group.totalCount ?? widget.groupSet.fixtures.length;
    final (statusText, statusColor) = switch (widget.group.status) {
      'RANKED' => (l10n.bang3GroupStatusRanked, colors.success),
      'TIED' => (l10n.bang3GroupStatusTied, colors.warning),
      _ => (l10n.bang3GroupStatusWaiting, colors.textSecondary),
    };
    return Container(
      color: colors.bgSurface,
      padding: const EdgeInsets.fromLTRB(10, 2, 2, 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              widget.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: colors.textPrimary,
              ),
            ),
          ),
          _Chip(
            text: l10n.bang3GroupPlayed(played, total),
            color: colors.textSecondary,
          ),
          const SizedBox(width: 4),
          Semantics(
            liveRegion: true,
            child: _Chip(text: statusText, color: statusColor),
          ),
          IconButton(
            tooltip: l10n.bang3GroupRankingView,
            isSelected: _ranking,
            visualDensity: VisualDensity.compact,
            color: colors.textSecondary,
            selectedIcon: const Icon(
              Icons.format_list_numbered_rounded,
              color: AppTheme.primary,
            ),
            icon: const Icon(Icons.format_list_numbered_rounded),
            onPressed: () => setState(() => _ranking = !_ranking),
          ),
        ],
      ),
    );
  }

  Widget _legSwitch(BuildContext context, int leg, int legCount) {
    final l10n = AppLocalizations.of(context)!;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          tooltip: l10n.bang3PreviousLeg,
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.chevron_left_rounded),
          onPressed: leg > 1 ? () => setState(() => _leg = leg - 1) : null,
        ),
        Text(
          l10n.bang3LegProgress(leg, legCount),
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: context.colors.textSecondary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        IconButton(
          tooltip: l10n.bang3NextLeg,
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.chevron_right_rounded),
          onPressed: leg < legCount
              ? () => setState(() => _leg = leg + 1)
              : null,
        ),
      ],
    );
  }

  List<Widget> _tieSection(
    BuildContext context,
    List<PlayoffGroupTeam> teams,
    Map<String, String> names,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final warning = context.colors.warning;
    return [
      const SizedBox(height: 8),
      OutlinedButton(
        style: OutlinedButton.styleFrom(
          foregroundColor: warning,
          side: BorderSide(color: warning),
          backgroundColor: warning.withValues(alpha: 0.08),
        ),
        onPressed: () => setState(() => _tieOpen = !_tieOpen),
        child: Text(l10n.bang3GroupChooseAdvance),
      ),
      if (_tieOpen) ...[
        const SizedBox(height: 8),
        PlayoffGroupTieForm(
          teamIds: [for (final t in teams) ?t.participantId],
          names: names,
          rankLabels: widget.rankLabels,
          onConfirm: widget.onConfirmTie!,
        ),
      ],
    ];
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: color.withValues(alpha: 0.35)),
    ),
    child: Text(
      text,
      maxLines: 1,
      softWrap: false,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: color,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    ),
  );
}

/// Row team's score against each column team in one leg.
class _CrossTable extends StatelessWidget {
  const _CrossTable({
    required this.teams,
    required this.matches,
    this.onMatchTap,
  });

  static const double _cellWidth = 46;

  final List<PlayoffGroupTeam> teams;
  final List<MatchModel> matches;
  final ValueChanged<MatchModel>? onMatchTap;

  MatchModel? _between(String? a, String? b) {
    if (a == null || b == null) return null;
    return matches
        .where(
          (m) =>
              (m.team1Id == a && m.team2Id == b) ||
              (m.team1Id == b && m.team2Id == a),
        )
        .firstOrNull;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final head = TextStyle(
      fontSize: 11.5,
      fontWeight: FontWeight.w700,
      color: colors.textSecondary,
    );
    return Semantics(
      label: l10n.bang3GroupMatrixCaption,
      child: Table(
        columnWidths: {
          0: const FlexColumnWidth(),
          for (var i = 1; i <= teams.length; i++)
            i: const FixedColumnWidth(_cellWidth),
        },
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        border: TableBorder(
          horizontalInside: BorderSide(color: colors.borderLight),
        ),
        children: [
          TableRow(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(l10n.bang3ColTeam, style: head),
              ),
              for (final t in teams)
                Center(
                  child: Tooltip(
                    message: l10n.bang3GroupTeamNumber(t.number),
                    child: Text('${t.number}', style: head),
                  ),
                ),
            ],
          ),
          for (final row in teams)
            TableRow(
              children: [
                _teamName(context, row),
                for (final col in teams) _cell(context, row, col),
              ],
            ),
        ],
      ),
    );
  }

  Widget _teamName(BuildContext context, PlayoffGroupTeam team) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 20,
            height: 20,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.bgSurface,
              shape: BoxShape.circle,
            ),
            child: Text(
              '${team.number}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: colors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              team.name,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cell(
    BuildContext context,
    PlayoffGroupTeam row,
    PlayoffGroupTeam col,
  ) {
    final colors = context.colors;
    final l10n = AppLocalizations.of(context)!;
    if (row == col) {
      return ExcludeSemantics(
        child: Container(height: 44, color: colors.bgSurface),
      );
    }
    final match = _between(row.participantId, col.participantId);
    final mySide = match?.team1Id == row.participantId ? 1 : 2;
    final mine = match == null
        ? const <String>[]
        : bracketSideScores(match, mySide);
    final theirs = match == null
        ? const <String>[]
        : bracketSideScores(match, 3 - mySide);
    final played = match != null && (match.isCompleted || match.isLive);
    final won =
        match != null &&
        match.isCompleted &&
        match.winnerId == row.participantId;
    final lost =
        match != null && match.isCompleted && match.winnerId.isNotEmpty && !won;
    final tone = won
        ? colors.success
        : (lost ? colors.error : colors.textMuted);
    final style = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      color: tone,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final content = played && mine.isNotEmpty
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < mine.length && i < theirs.length; i++)
                Text('${mine[i]}-${theirs[i]}', softWrap: false, style: style),
              if (won || lost)
                Text(
                  won ? l10n.bang3GroupWin : l10n.bang3GroupLoss,
                  softWrap: false,
                  style: style.copyWith(fontSize: 10.5),
                ),
            ],
          )
        : Text('–', style: style);
    final body = Container(
      constraints: const BoxConstraints(minHeight: 44),
      alignment: Alignment.center,
      color: won
          ? colors.success.withValues(alpha: 0.08)
          : (lost ? colors.error.withValues(alpha: 0.06) : null),
      child: content,
    );
    final tap = onMatchTap;
    if (match == null || tap == null) return body;
    return InkWell(onTap: () => tap(match), child: body);
  }
}
