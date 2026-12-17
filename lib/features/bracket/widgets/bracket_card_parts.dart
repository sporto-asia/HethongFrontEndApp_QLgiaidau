import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/core/participants/match_side_players.dart';
import 'package:app_quanly_giaidau/core/participants/participant_display.dart';
import 'package:app_quanly_giaidau/data/models/match_model.dart';
import 'package:app_quanly_giaidau/features/bracket/widgets/group_match_sheet.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Pieces of one bracket match card, shared by the paged board in the tab and
/// the full-screen diagram so both look the same.

/// Cap for the LIVE tag + time on the card header so the code keeps its room.
const double _headerRightMaxWidth = 96;

/// Score of [side] per set. Unlike the finished-only group lines it also
/// returns the sets of a live match, so the card can show the running score.
List<String> bracketSideScores(MatchModel match, int side) {
  if (!isFootballMatch(match) && match.sets.isNotEmpty) {
    return [for (final s in match.sets) '${side == 1 ? s.score1 : s.score2}'];
  }
  return groupSideScores(match, side);
}

/// Width of one score cell; narrower once a match runs past three sets so the
/// names keep their room.
double bracketScoreCellWidth(int cells) => cells > 3 ? 16 : 20;

/// Match code, or "#number" when the backend gave none.
String bracketMatchCode(MatchModel match) {
  final code = (match.matchCode ?? '').trim();
  return code.isEmpty ? '#${match.matchNumber}' : code;
}

/// "TK01 · Sân 2" on the left, a LIVE/TRỰC TIẾP tag and "09:30 08/11" on the right.
class BracketCardHeader extends StatelessWidget {
  const BracketCardHeader({
    super.key,
    required this.match,
    this.isStreaming = false,
  });

  final MatchModel match;
  final bool isStreaming;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final status = groupMatchStatus(context, match);
    final court = (match.courtName ?? '').trim();
    final time = match.scheduledTime;
    final timeText = time == null
        ? ''
        : DateFormat('HH:mm dd/MM').format(time.toLocal());
    final muted = TextStyle(
      fontSize: 10,
      fontWeight: FontWeight.w600,
      color: colors.textMuted,
    );
    return Row(
      children: [
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: bracketMatchCode(match),
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: colors.textPrimary,
                  ),
                ),
                if (court.isNotEmpty) TextSpan(text: ' · $court'),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: muted,
          ),
        ),
        if (match.isLive || isStreaming || timeText.isNotEmpty)
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: isStreaming ? 128 : _headerRightMaxWidth,
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isStreaming) ...[
                    const SizedBox(width: 4),
                    const BracketMatchStreamBadge(compact: true),
                  ] else if (match.isLive) ...[
                    const SizedBox(width: 4),
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: status.color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 3),
                    Text(
                      status.label,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: status.color,
                      ),
                    ),
                  ],
                  if (timeText.isNotEmpty) ...[
                    const SizedBox(width: 4),
                    Text(timeText, style: muted),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// One side of a match: the team / players, then the score per set. The winner
/// of a finished match gets a soft primary tint, a bold name with a tick and a
/// primary score. An empty side reads "Miễn đấu" (BYE match) or "N/A".
class BracketSideRow extends StatelessWidget {
  const BracketSideRow({
    super.key,
    required this.match,
    required this.side,
    this.isBye = false,
    this.placeholder,
    this.eloDelta,
    this.badge,
  });

  final MatchModel match;

  /// 1 or 2.
  final int side;

  /// This side is a BYE slot even though the match carries a "BYE" name.
  final bool isBye;

  /// Shown instead of "N/A" on an empty, non-BYE side (the seed label).
  final Widget? placeholder;

  /// "+12" / "-8" rating change, shown after the name when set.
  final String? eloDelta;

  /// Small tag after the name (e.g. the Playoff LUCKY chip).
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final teamName = isBye ? null : matchSideTeamName(match, side);
    final players = isBye
        ? const <ParticipantPlayer>[]
        : matchSidePlayers(match, side);
    final won =
        match.isCompleted &&
        match.winnerId.isNotEmpty &&
        match.winnerId == (side == 1 ? match.team1Id : match.team2Id);
    final scores = bracketSideScores(match, side);
    final empty = teamName == null && players.isEmpty;
    final byeSide = match.isBye || isBye;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: won ? AppTheme.primary.withValues(alpha: 0.08) : null,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: empty
                  ? (placeholder ??
                        (byeSide
                            ? _ByeChip(label: l10n.bracketBye)
                            : Text(
                                l10n.playoff_slotNA,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: colors.textMuted,
                                ),
                              )))
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: ParticipantSideLines(
                            teamName: teamName,
                            players: players,
                            teamOnly: isFootballMatch(match),
                            won: won,
                          ),
                        ),
                        if (eloDelta != null) _EloChip(delta: eloDelta!),
                        ?badge,
                      ],
                    ),
            ),
          ),
          for (final score in scores)
            SizedBox(
              width: bracketScoreCellWidth(scores.length),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  score,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: won ? FontWeight.w900 : FontWeight.w700,
                    color: won ? AppTheme.primary : colors.textPrimary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// "Miễn đấu" tag: an amber pill so a BYE side stands out from an empty "N/A".
class _ByeChip extends StatelessWidget {
  const _ByeChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final warning = context.colors.warning;
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Plain amber is too pale as text on a light card.
    final textColor = dark ? warning : const Color(0xFFB45309);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: warning.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: warning.withValues(alpha: 0.55)),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: textColor,
        ),
      ),
    );
  }
}

class _EloChip extends StatelessWidget {
  const _EloChip({required this.delta});

  final String delta;

  @override
  Widget build(BuildContext context) {
    final negative = delta.startsWith('-');
    final color = negative ? const Color(0xFFDC2626) : const Color(0xFF059669);
    return Padding(
      padding: const EdgeInsets.only(left: 3),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 0.5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(3),
          border: Border.all(color: color.withValues(alpha: 0.28), width: 0.6),
        ),
        child: Text(
          delta,
          style: TextStyle(
            fontSize: 8.5,
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
            color: color,
            height: 1.1,
          ),
        ),
      ),
    );
  }
}

/// Pill badge shown when a match is actively livestreaming (`streamStatus == LIVE`),
/// matching the Home screen's live badge style.
class BracketMatchStreamBadge extends StatelessWidget {
  const BracketMatchStreamBadge({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const red = Color(0xFFEF4444);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 5 : 7,
        vertical: compact ? 1.5 : 2.5,
      ),
      decoration: BoxDecoration(
        color: isDark
            ? red.withValues(alpha: 0.16)
            : const Color(0xFFFEF2F2).withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(compact ? 5 : 6),
        border: Border.all(
          color: red.withValues(alpha: 0.45),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: compact ? 5 : 6,
            height: compact ? 5 : 6,
            decoration: const BoxDecoration(color: red, shape: BoxShape.circle),
          ),
          SizedBox(width: compact ? 3 : 4),
          Icon(
            Icons.sensors_rounded,
            size: compact ? 10 : 11.5,
            color: red,
          ),
          SizedBox(width: compact ? 2.5 : 3.5),
          Text(
            l10n.liveTag,
            style: TextStyle(
              fontSize: compact ? 8.5 : 10,
              fontWeight: FontWeight.w800,
              color: red,
              letterSpacing: 0.25,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

/// Card surface & border decoration shared across bracket match cards so
/// ongoing matches and ongoing-with-livestream matches stand out consistently.
BoxDecoration bracketMatchCardDecoration(
  BuildContext context, {
  required bool isLive,
  required bool isStreaming,
  double radius = 10,
}) {
  final colors = context.colors;
  final isDark = Theme.of(context).brightness == Brightness.dark;
  const streamRed = Color(0xFFEF4444);

  if (isStreaming) {
    return BoxDecoration(
      color: isDark
          ? Color.alphaBlend(streamRed.withValues(alpha: 0.08), colors.bgCard)
          : Color.alphaBlend(
              const Color(0xFFFEF2F2).withValues(alpha: 0.65),
              colors.bgCard,
            ),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: streamRed.withValues(alpha: 0.85), width: 1.5),
      boxShadow: [
        BoxShadow(
          color: streamRed.withValues(alpha: isDark ? 0.18 : 0.10),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
      ],
    );
  }

  if (isLive) {
    return BoxDecoration(
      color: colors.bgCard,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: colors.error.withValues(alpha: 0.7),
        width: 1.5,
      ),
      boxShadow: [
        BoxShadow(
          color: colors.error.withValues(alpha: 0.06),
          blurRadius: 6,
          offset: const Offset(0, 1.5),
        ),
      ],
    );
  }

  return BoxDecoration(
    color: colors.bgCard,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: colors.border),
  );
}

/// Highlighted round navigation stepper: framed prev/next buttons and a crisp
/// round title + position pill in the center.
class BracketRoundStepper extends StatelessWidget {
  const BracketRoundStepper({
    super.key,
    required this.label,
    required this.position,
    required this.prevTooltip,
    required this.nextTooltip,
    required this.onPrev,
    required this.onNext,
    this.prevKey,
    this.nextKey,
    this.onExpand,
    this.expandTooltip,
    this.expandKey,
  });

  final String label;
  final String position;
  final String prevTooltip;
  final String nextTooltip;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final Key? prevKey;
  final Key? nextKey;
  final VoidCallback? onExpand;
  final String? expandTooltip;
  final Key? expandKey;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    Widget navButton(
      IconData icon,
      String tooltip,
      VoidCallback? onTap, {
      Key? key,
    }) {
      final enabled = onTap != null;
      return Tooltip(
        message: tooltip,
        child: Material(
          color: enabled
              ? AppTheme.primary.withValues(alpha: 0.12)
              : colors.chipBackground.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            key: key,
            onTap: onTap,
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 34,
              height: 34,
              child: Icon(
                icon,
                size: 20,
                color: enabled
                    ? AppTheme.primary
                    : colors.textMuted.withValues(alpha: 0.35),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      decoration: BoxDecoration(
        color: colors.bgSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border.withValues(alpha: 0.85)),
      ),
      child: Row(
        children: [
          navButton(
            Icons.chevron_left_rounded,
            prevTooltip,
            onPrev,
            key: prevKey,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    position,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.primary,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          navButton(
            Icons.chevron_right_rounded,
            nextTooltip,
            onNext,
            key: nextKey,
          ),
          if (onExpand != null) ...[
            const SizedBox(width: 6),
            navButton(
              Icons.open_in_full_rounded,
              expandTooltip ?? '',
              onExpand,
              key: expandKey,
            ),
          ],
        ],
      ),
    );
  }
}

/// Polished round pill used below [BracketRoundStepper] to highlight the active
/// round column.
class BracketRoundPill extends StatelessWidget {
  const BracketRoundPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          color: selected ? AppTheme.primary : colors.bgSurface,
          border: Border.all(
            color: selected
                ? AppTheme.primary
                : colors.border.withValues(alpha: 0.85),
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppTheme.primary.withValues(alpha: 0.25),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: selected ? Colors.white : colors.textSecondary,
          ),
        ),
      ),
    );
  }
}
