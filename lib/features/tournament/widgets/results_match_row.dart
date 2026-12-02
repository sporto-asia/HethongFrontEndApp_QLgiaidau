import 'package:app_quanly_giaidau/core/participants/match_side_players.dart';
import 'package:app_quanly_giaidau/core/participants/participant_display.dart';
import 'package:app_quanly_giaidau/core/utils/tournament_location_formatter.dart';
import 'package:app_quanly_giaidau/domain/entities/match.dart';
import 'package:app_quanly_giaidau/domain/entities/organizer_ops.dart';
import 'package:app_quanly_giaidau/features/tournament/utils/results_rounds.dart';
import 'package:app_quanly_giaidau/features/tournament/widgets/results_board_palette.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Mockup `.row` grid: a 44px code column, the two sides, a 56px points column.
const double _codeWidth = 44;
const double _pointsWidth = 56;
const double _presenceWidth = 54;
const double _gap = 6;

/// Width of the status border on the left of a row; the column header and the
/// row content are both inset by it so they stay aligned.
const double _toneWidth = 3;

/// `# · Cặp đấu · (Đủ người) · Kết quả` strip under a box head, aligned with the row grid.
class ResultsColumnHeader extends StatelessWidget {
  const ResultsColumnHeader({super.key, this.showPresence = false});

  final bool showPresence;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final palette = ResultsBoardPalette.of(context);
    final style = TextStyle(
      fontSize: 10.5,
      fontWeight: FontWeight.w700,
      color: palette.faint,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(10 + _toneWidth, 4, 10, 4),
      child: Row(
        children: [
          SizedBox(
            width: _codeWidth + _gap,
            child: Text('#', style: style),
          ),
          Expanded(child: Text(l10n.resultsBoard_colPair, style: style)),
          if (showPresence)
            SizedBox(
              width: _presenceWidth,
              child: Text(
                l10n.resultsBoard_colPresence,
                textAlign: TextAlign.center,
                style: style,
              ),
            ),
          SizedBox(
            width: _pointsWidth,
            child: Text(
              l10n.resultsBoard_colResult,
              textAlign: TextAlign.center,
              style: style,
            ),
          ),
        ],
      ),
    );
  }
}

/// One side's check-in mark: green tick when every athlete is present,
/// amber dash + `present/total` when some are, white box when none.
class PresenceMark extends StatelessWidget {
  const PresenceMark({super.key, required this.presence});

  final SidePresence? presence;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final palette = ResultsBoardPalette.of(context);
    final p = presence;
    if (p == null) {
      return Text('—', style: TextStyle(fontSize: 12, color: palette.faint));
    }
    final full = p.isFull;
    final partial = p.isPartial;
    final label = full
        ? l10n.resultsBoard_presenceFull(p.present, p.total)
        : partial
        ? l10n.resultsBoard_presencePartial(p.present, p.total)
        : l10n.resultsBoard_presenceNone(p.total);

    return Tooltip(
      message: label,
      child: Semantics(
        label: label,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 18,
              height: 18,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: full
                    ? const Color(0xFF059669) // emerald-600
                    : partial
                    ? const Color(0xFFFFFBEB) // amber-50
                    : Colors.white,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color: full
                      ? const Color(0xFF059669)
                      : partial
                      ? const Color(0xFFF59E0B) // amber-500
                      : const Color(0xFFCBD5E1), // slate-300
                  width: 1.8,
                ),
              ),
              child: full
                  ? const Icon(
                      Icons.check_rounded,
                      size: 13,
                      color: Colors.white,
                    )
                  : partial
                  ? const Icon(
                      Icons.remove_rounded,
                      size: 13,
                      color: Color(0xFFD97706), // amber-600
                    )
                  : null,
            ),
            if (partial) ...[
              const SizedBox(width: 3),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7), // amber-100
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${p.present}/${p.total}',
                  style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFB45309), // amber-700
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One match of the board, laid out like the Lavish mockup: code (red dot when
/// live), the two sides with a "vs" line between them and their points on the
/// same line, then a meta line. No icons: like the Web, the row itself is the
/// button. [onScore] (organisers, matches that take a score) makes the whole row
/// open the score popup and shows a round "+" button between the two sides;
/// [onSchedule]
/// makes the time line open the schedule dialog; [onTap] opens the live room.
class ResultsMatchRow extends StatelessWidget {
  const ResultsMatchRow({
    super.key,
    required this.match,
    required this.label,
    this.roundLabel,
    this.waitingFor = const (null, null),
    this.presenceByParticipantId,
    this.onTap,
    this.onScore,
    this.onSchedule,
  });

  final MatchModel match;

  /// `#V1602` for organisers, the running number for viewers.
  final String label;

  /// Round name shown as a badge on live rows (the live box mixes rounds).
  final String? roundLabel;

  /// Codes of the matches feeding side 1 and side 2 when those are still empty.
  final (String?, String?) waitingFor;
  final Map<String, SidePresence>? presenceByParticipantId;
  final VoidCallback? onTap;
  final VoidCallback? onScore;
  final VoidCallback? onSchedule;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final palette = ResultsBoardPalette.of(context);
    final live = isLiveMatch(match);
    final addScore = onScore != null && !_hasPoints(match);
    final presenceMap = presenceByParticipantId;
    return InkWell(
      key: onScore == null ? null : ValueKey('results-score-${match.id}'),
      onTap: onScore ?? onTap,
      child: Container(
        key: ValueKey('results-tone-${match.id}'),
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              color: ResultsBoardPalette.toneBorder(matchTone(match)),
              width: _toneWidth,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _Code(match: match, label: label, live: live),
                  const SizedBox(width: _gap),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _SideLine(
                          match: match,
                          side: 1,
                          waiting: waitingFor.$1,
                          hidePoints: addScore,
                          presence:
                              presenceMap != null && match.team1Id.isNotEmpty
                              ? presenceMap[match.team1Id]
                              : null,
                          showPresence: presenceMap != null,
                        ),
                        _VsLine(
                          label: l10n.resultsBoard_vs,
                          palette: palette,
                          reservePoints: !addScore,
                          reservePresence: presenceMap != null,
                        ),
                        _SideLine(
                          match: match,
                          side: 2,
                          waiting: waitingFor.$2,
                          hidePoints: addScore,
                          presence:
                              presenceMap != null && match.team2Id.isNotEmpty
                              ? presenceMap[match.team2Id]
                              : null,
                          showPresence: presenceMap != null,
                        ),
                      ],
                    ),
                  ),
                  if (addScore) _AddScoreButton(matchId: match.id),
                ],
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.only(left: _codeWidth + _gap),
                child: _MetaLine(
                  match: match,
                  live: live,
                  roundLabel: roundLabel,
                  palette: palette,
                  onSchedule: onSchedule,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// `.code`: 11.5px / 800, with the red `.dot` in front on live matches.
class _Code extends StatelessWidget {
  const _Code({required this.match, required this.label, required this.live});

  final MatchModel match;
  final String label;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final palette = ResultsBoardPalette.of(context);
    return SizedBox(
      width: _codeWidth,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (live) ...[
              Container(
                key: ValueKey('results-live-dot-${match.id}'),
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: ResultsBoardPalette.live,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: ResultsBoardPalette.liveRing,
                      spreadRadius: 3,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
            ],
            Text(
              label,
              maxLines: 1,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: palette.text,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Sân 1 - Nhà thi đấu A" -> "Sân 1": the venue is not repeated on each row.
String resultsMatchCourt(MatchModel match) {
  final short = TournamentLocationFormatter.matchShortCourt(
    match.court.isNotEmpty ? match.court : match.courtName,
  );
  return short.split(' - ').first.trim();
}

/// HH:mm of the match: the time the organiser typed when saving the score,
/// else the system finish or schedule time; empty when none exists.
String resultsMatchClock(MatchModel match) {
  final typed = match.playedTime;
  if (typed != null) return typed;
  final time = match.completedAt ?? match.scheduledTime;
  return time == null ? '' : DateFormat('HH:mm').format(time.toLocal());
}

/// Points are shown once the match is live or closed and both sides exist.
bool _hasPoints(MatchModel match) =>
    match.hasTeams && (isLiveMatch(match) || isMatchClosed(match));

/// `.vs`: tiny "vs" followed by a hairline, ending before the points column
/// when [reservePoints] is set.
class _VsLine extends StatelessWidget {
  const _VsLine({
    required this.label,
    required this.palette,
    required this.reservePoints,
    this.reservePresence = false,
  });

  final String label;
  final ResultsBoardPalette palette;
  final bool reservePoints;
  final bool reservePresence;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Text(label, style: TextStyle(fontSize: 9.5, color: palette.faint)),
          const SizedBox(width: 6),
          Expanded(child: Container(height: 1, color: palette.chipBg)),
          if (reservePresence) const SizedBox(width: _presenceWidth),
          if (reservePoints) const SizedBox(width: _pointsWidth),
        ],
      ),
    );
  }
}

/// Round "+" in the result column, centred between the two sides. The key sits
/// on the 44dp touch target; the visible disc is 32dp. The whole row opens the
/// score popup, so the button needs no handler of its own.
class _AddScoreButton extends StatelessWidget {
  const _AddScoreButton({required this.matchId});

  final String matchId;

  @override
  Widget build(BuildContext context) {
    final label = AppLocalizations.of(context)!.resultsBoard_enterScore;
    return SizedBox(
      width: _pointsWidth,
      child: Center(
        child: Semantics(
          button: true,
          label: label,
          excludeSemantics: true,
          child: SizedBox(
            key: ValueKey('results-add-score-$matchId'),
            width: 44,
            height: 44,
            child: Center(
              child: Container(
                width: 32,
                height: 32,
                decoration: const BoxDecoration(
                  color: ResultsBoardPalette.chipOn,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.add_rounded,
                  size: 22,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One side of the match with its points in the right column ([hidePoints]
/// drops the column because the "+" button stands in for both sides).
class _SideLine extends StatelessWidget {
  const _SideLine({
    required this.match,
    required this.side,
    required this.waiting,
    required this.hidePoints,
    this.presence,
    this.showPresence = false,
  });

  final MatchModel match;
  final int side;
  final String? waiting;
  final bool hidePoints;
  final SidePresence? presence;
  final bool showPresence;

  bool get _closed => isMatchClosed(match);

  bool get _won {
    if (!_closed || match.winnerId.isEmpty) return false;
    return match.winnerId == (side == 1 ? match.team1Id : match.team2Id);
  }

  bool get _lost => _closed && match.winnerId.isNotEmpty && !_won;

  bool get _showPoints => _hasPoints(match);

  String get _points {
    if (!_showPoints) return '–';
    final sets = match.scoreHistory.isNotEmpty
        ? match.scoreHistory
        : [SetScore(score1: match.score1, score2: match.score2)];
    return sets.map((s) => side == 1 ? s.score1 : s.score2).join('  ');
  }

  Color _pointsColor(ResultsBoardPalette palette) {
    if (!_showPoints || _lost) return palette.fadedScore;
    return isLiveMatch(match) ? ResultsBoardPalette.live : palette.text;
  }

  @override
  Widget build(BuildContext context) {
    final palette = ResultsBoardPalette.of(context);
    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: ParticipantSideLines(
              teamName: matchSideTeamName(match, side),
              players: matchSidePlayers(match, side),
              logoUrl: side == 1 ? match.team1LogoUrl : match.team2LogoUrl,
              teamOnly: isFootballMatch(match),
              won: _won,
              waitingFor: waiting,
            ),
          ),
        ),
        if (showPresence)
          SizedBox(
            width: _presenceWidth,
            child: Center(child: PresenceMark(presence: presence)),
          ),
        if (!hidePoints)
          SizedBox(
            width: _pointsWidth,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                _points,
                key: ValueKey('results-points-${match.id}-$side'),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: _pointsColor(palette),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// `.meta`: 11.5px line. Live rows read "Sân 2 [Bán kết]"; the others read
/// "08:30 [Sân 1]" (the grey `b` badge is the second item).
class _MetaLine extends StatelessWidget {
  const _MetaLine({
    required this.match,
    required this.live,
    required this.roundLabel,
    required this.palette,
    required this.onSchedule,
  });

  final MatchModel match;
  final bool live;
  final String? roundLabel;
  final ResultsBoardPalette palette;

  /// Organisers: tapping the line opens the schedule dialog.
  final VoidCallback? onSchedule;

  @override
  Widget build(BuildContext context) {
    final line = _line(context);
    final action = onSchedule;
    if (action == null) return line;
    return InkWell(
      key: ValueKey('results-schedule-${match.id}'),
      onTap: action,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: line,
      ),
    );
  }

  Widget _line(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final id = match.id;
    final court = resultsMatchCourt(match);
    final clock = resultsMatchClock(match);
    final plain = live ? court : clock;
    final badge = live ? (roundLabel ?? '') : court;
    final referee = match.refereeName?.trim() ?? '';
    if (plain.isEmpty && badge.isEmpty && referee.isEmpty) {
      return Text(
        l10n.resultsBoard_unscheduled,
        key: ValueKey('results-meta-none-$id'),
        style: _style(palette),
      );
    }
    return Wrap(
      spacing: 10,
      runSpacing: 2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (plain.isNotEmpty)
          Text(
            plain,
            key: ValueKey(
              live ? 'results-meta-court-$id' : 'results-meta-time-$id',
            ),
            style: _style(palette),
          ),
        if (badge.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              color: palette.badgeBg,
              borderRadius: BorderRadius.circular(5),
            ),
            child: Text(
              badge,
              key: ValueKey('results-meta-badge-$id'),
              style: _style(palette).copyWith(color: palette.badgeText),
            ),
          ),
        if (referee.isNotEmpty)
          Text(
            l10n.resultsBoard_referee(referee),
            key: ValueKey('results-meta-referee-$id'),
            style: _style(palette),
          ),
      ],
    );
  }

  TextStyle _style(ResultsBoardPalette palette) =>
      TextStyle(fontSize: 11.5, color: palette.muted);
}
