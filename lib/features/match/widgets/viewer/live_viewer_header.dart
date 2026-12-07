import 'dart:math' as math;

import 'package:app_quanly_giaidau/core/participants/participant_display.dart';
import 'package:app_quanly_giaidau/features/match/widgets/viewer/live_side_avatars.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// One side (left or right) of the head-to-head title block in [LiveViewerHeader].
class LiveViewerSideData {
  const LiveViewerSideData({required this.players});

  /// Up to 2 players (doubles) shown as stacked rows, or 1 row for singles /
  /// named team / undetermined.
  final List<LiveAvatarData> players;
}

/// Block under the video on the viewer live screen: top info line (tournament
/// link · round · "Details" link + live eye viewer count), player-vs-player
/// header with avatars below it, and pill actions (scoring, cheer, share).
class LiveViewerHeader extends StatelessWidget {
  const LiveViewerHeader({
    super.key,
    required this.title,
    required this.cheerCount,
    required this.onCheer,
    required this.onShare,
    required this.onMore,
    this.leftSide,
    this.rightSide,
    this.viewersLabel,
    this.roundLabel,
    this.tournamentLabel,
    this.onOpenTournament,
    this.scoringLabel,
    this.scoringIcon,
    this.onOpenScoring,
  });

  final String title;
  final LiveViewerSideData? leftSide;
  final LiveViewerSideData? rightSide;
  final int cheerCount;
  final VoidCallback onCheer;
  final VoidCallback onShare;
  final VoidCallback onMore;
  final String? viewersLabel;
  final String? roundLabel;
  final String? tournamentLabel;
  final VoidCallback? onOpenTournament;
  final String? scoringLabel;
  final IconData? scoringIcon;
  final VoidCallback? onOpenScoring;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final muted = scheme.onSurface.withValues(alpha: 0.6);
    final infoStyle = TextStyle(fontSize: 13, color: muted);
    final linkStyle = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w700,
      color: scheme.primary,
    );
    final tournament = tournamentLabel?.trim() ?? '';
    final viewers = viewersLabel?.trim() ?? '';
    final round = roundLabel?.trim() ?? '';

    // Parts are joined with " · "; empty parts are skipped.
    final parts = <Widget>[
      if (tournament.isNotEmpty)
        _InfoLink(
          label: tournament,
          style: linkStyle,
          onTap: onOpenTournament,
        ),
      if (round.isNotEmpty) Text(round, style: infoStyle),
      _InfoLink(label: l10n.liveViewerMore, style: linkStyle, onTap: onMore),
    ];

    final hasSides =
        leftSide != null &&
        rightSide != null &&
        (leftSide!.players.isNotEmpty || rightSide!.players.isNotEmpty);

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (var i = 0; i < parts.length; i++) ...[
                      if (i > 0) Text(' · ', style: infoStyle),
                      parts[i],
                    ],
                  ],
                ),
              ),
              if (viewers.isNotEmpty) ...[
                const SizedBox(width: 8),
                _ViewerCountBadge(label: viewers, color: muted),
              ],
            ],
          ),
          const SizedBox(height: 8),
          if (hasSides)
            _MatchupHeader(
              left: leftSide!,
              right: rightSide!,
              vsLabel: l10n.matchVsLabel,
            )
          else
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (onOpenScoring != null &&
                  scoringLabel != null &&
                  scoringLabel!.trim().isNotEmpty)
                _Pill(
                  icon: scoringIcon ?? Icons.scoreboard_rounded,
                  label: scoringLabel!,
                  highlighted: true,
                  onTap: onOpenScoring!,
                ),
              _Pill(
                icon: Icons.favorite_border,
                label: l10n.liveCheerLabel,
                highlighted: true,
                onTap: onCheer,
              ),
              _Pill(
                icon: Icons.share_outlined,
                label: l10n.liveShareAction,
                onTap: onShare,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ViewerCountBadge extends StatelessWidget {
  const _ViewerCountBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: scheme.onSurface.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.visibility_outlined, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Tappable text in the info line; plain text when [onTap] is null.
class _InfoLink extends StatelessWidget {
  const _InfoLink({required this.label, required this.style, this.onTap});

  final String label;
  final TextStyle style;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: onTap == null ? style.copyWith(fontWeight: FontWeight.w500) : style,
    );
    if (onTap == null) return text;
    return InkWell(
      onTap: onTap,
      child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: text),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.icon,
    required this.label,
    required this.onTap,
    this.highlighted = false,
  });

  final IconData icon;
  final String label;
  final bool highlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = highlighted ? scheme.primary : scheme.onSurface;
    return Material(
      color: highlighted
          ? scheme.primary.withValues(alpha: 0.14)
          : scheme.onSurface.withValues(alpha: 0.08),
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: fg),
              const SizedBox(width: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MatchupHeader extends StatelessWidget {
  const _MatchupHeader({
    required this.left,
    required this.right,
    required this.vsLabel,
  });

  final LiveViewerSideData left;
  final LiveViewerSideData right;
  final String vsLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = scheme.onSurface.withValues(alpha: 0.55);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: _SideColumn(side: left, alignRight: false),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            vsLabel.toUpperCase(),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
              color: muted,
            ),
          ),
        ),
        Expanded(
          child: _SideColumn(side: right, alignRight: true),
        ),
      ],
    );
  }
}

class _SideColumn extends StatelessWidget {
  const _SideColumn({required this.side, required this.alignRight});

  final LiveViewerSideData side;
  final bool alignRight;

  @override
  Widget build(BuildContext context) {
    final rows = side.players.take(LiveSideAvatars.maxShown).toList();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: alignRight
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const SizedBox(height: 6),
          _PlayerRow(player: rows[i], alignRight: alignRight),
        ],
      ],
    );
  }
}

class _PlayerRow extends StatelessWidget {
  const _PlayerRow({required this.player, required this.alignRight});

  final LiveAvatarData player;
  final bool alignRight;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const avatarDiameter = 30.0;
    const gap = 8.0;
    final style = TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w700,
      color: scheme.onSurface,
    );
    final avatar = LiveSideAvatars(
      avatars: [player],
      diameter: avatarDiameter,
      rankRing: true,
      borderWidth: 1.5,
      borderColor: scheme.outline.withValues(alpha: 0.35),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableTextWidth =
            (constraints.maxWidth - avatarDiameter - gap).clamp(0.0, 1000.0);
        final displayName = _fitOrAbbreviate(
          context,
          player.name,
          style,
          availableTextWidth,
        );
        final name = Expanded(
          child: Text(
            displayName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: alignRight ? TextAlign.right : TextAlign.left,
            style: style,
          ),
        );
        return Row(
          children: alignRight
              ? [name, const SizedBox(width: gap), avatar]
              : [avatar, const SizedBox(width: gap), name],
        );
      },
    );
  }

  String _fitOrAbbreviate(
    BuildContext context,
    String fullName,
    TextStyle style,
    double maxWidth,
  ) {
    final safeWidth = math.max(0.0, maxWidth - 2.0);
    if (safeWidth <= 0) return abbreviateName(fullName);
    final effectiveStyle = DefaultTextStyle.of(context).style.merge(style);
    final painter = TextPainter(
      text: TextSpan(text: fullName, style: effectiveStyle),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: safeWidth);
    if (!painter.didExceedMaxLines) return fullName;
    final shortened = abbreviateName(fullName);
    return shortened.isEmpty ? fullName : shortened;
  }
}
