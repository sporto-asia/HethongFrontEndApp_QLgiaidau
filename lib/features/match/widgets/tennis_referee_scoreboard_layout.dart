import 'dart:async';
import 'dart:math' as math;

import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/domain/services/sport_rule_service.dart';
import 'package:app_quanly_giaidau/features/match/widgets/referee_scoreboard_layout.dart';
import 'package:app_quanly_giaidau/features/match/widgets/tennis_score_panel.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Bố cục chấm điểm 3 cột dành riêng cho môn Tennis.
class TennisRefereeScoreboardLayout extends StatelessWidget {
  const TennisRefereeScoreboardLayout({
    super.key,
    required this.team1DisplayName,
    required this.team2DisplayName,
    required this.score1Text,
    required this.score2Text,
    required this.currentSet1Text,
    required this.currentSet2Text,
    required this.finishedSets,
    required this.bestOf,
    required this.isTeam1Serving,
    required this.isTeam2Serving,
    this.serveLabel1,
    this.serveLabel2,
    this.isReadOnly = false,
    this.startedAt,
    this.onIncrement1,
    this.onDecrement1,
    this.onIncrement2,
    this.onDecrement2,
    this.increment1Tooltip,
    this.decrement1Tooltip,
    this.increment2Tooltip,
    this.decrement2Tooltip,
    this.onTapServe1,
    this.onTapServe2,
    this.onFinishSet,
    this.finishSetLabel,
    this.onPickWinner,
    this.pickWinnerLabel,
    this.moreButton,
    this.refereeTier,
    this.canChangeTier = false,
    this.onSelectTier,
  });

  /// Tên cặp VĐV (có thể chứa `\n` để xếp 2 hàng trong 1 ô).
  final String team1DisplayName;
  final String team2DisplayName;
  final String score1Text;
  final String score2Text;
  final String currentSet1Text;
  final String currentSet2Text;
  final List<SetScoreData> finishedSets;
  final int bestOf;
  final bool isTeam1Serving;
  final bool isTeam2Serving;
  final String? serveLabel1;
  final String? serveLabel2;
  final bool isReadOnly;
  final DateTime? startedAt;

  final VoidCallback? onIncrement1;
  final VoidCallback? onDecrement1;
  final VoidCallback? onIncrement2;
  final VoidCallback? onDecrement2;
  final String? increment1Tooltip;
  final String? decrement1Tooltip;
  final String? increment2Tooltip;
  final String? decrement2Tooltip;

  final VoidCallback? onTapServe1;
  final VoidCallback? onTapServe2;

  final VoidCallback? onFinishSet;
  final String? finishSetLabel;
  final VoidCallback? onPickWinner;
  final String? pickWinnerLabel;
  final Widget? moreButton;
  final RefereeScoringTier? refereeTier;
  final bool canChangeTier;
  final ValueChanged<RefereeScoringTier>? onSelectTier;

  static const _team1Blue = Color(0xFF1E88E5);
  static const _team2Lime = Color(0xFFC6D81E);
  static const _boardDark = Color(0xFF0F172A);
  static const _boardCellDark = Color(0xFF1E293B);
  static const _boardActiveSet = Color(0xFF172554);
  static const _pointLime = Color(0xFFB8D41F);
  static const _serveGreen = Color(0xFF16A34A);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: OrientationBuilder(
        builder: (context, orientation) {
          final isLandscape = orientation == Orientation.landscape;
          final centerTopInset =
              isLandscape ? RefereeCenterHeaderScope.of(context) : 0.0;
          final activeSetIndex = finishedSets.length;
          final maxSets = bestOf.clamp(1, 5);
          final totalSetColumns = math.max(
            finishedSets.length,
            math.min(activeSetIndex + 1, maxSets),
          ).clamp(1, 5);

          return LayoutBuilder(
            builder: (context, outerConstraints) {
              final centerWidth = isLandscape
                  ? math.max(180.0, (outerConstraints.maxWidth - 16) * 0.48)
                  : outerConstraints.maxWidth;
              final centerHeight = isLandscape
                  ? math.max(180.0, outerConstraints.maxHeight - centerTopInset)
                  : outerConstraints.maxHeight;
              final metrics = RefereeScoreboardMetrics.fromConstraints(
                availableWidth: centerWidth,
                availableHeight: centerHeight,
                totalSetColumns: totalSetColumns,
                compact: !isLandscape,
              );

              final team1Panel = _buildTeamPanel(
                isTeam1: true,
                scoreText: score1Text,
                teamName: team1DisplayName,
                serveLabel: serveLabel1,
                isServing: isTeam1Serving,
                mirrorButtons: false,
                onIncrement: onIncrement1,
                onDecrement: onDecrement1,
                incrementTooltip: increment1Tooltip,
                decrementTooltip: decrement1Tooltip,
                onTapServe: onTapServe1,
                metrics: metrics,
              );

              final team2Panel = _buildTeamPanel(
                isTeam1: false,
                scoreText: score2Text,
                teamName: team2DisplayName,
                serveLabel: serveLabel2,
                isServing: isTeam2Serving,
                mirrorButtons: isLandscape,
                onIncrement: onIncrement2,
                onDecrement: onDecrement2,
                incrementTooltip: increment2Tooltip,
                decrementTooltip: decrement2Tooltip,
                onTapServe: onTapServe2,
                metrics: metrics,
              );

              final scoreboard = _buildScoreboardTable(
                colors: colors,
                l10n: l10n,
                metrics: metrics,
              );

              final topControls = _buildCenterTopBar(
                colors,
                metrics: metrics,
              );
              final actionButtons = _buildActionRow(
                colors,
                metrics: metrics,
              );

              if (isLandscape) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(flex: 26, child: team1Panel),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 48,
                      child: Column(
                        children: [
                          if (centerTopInset > 0)
                            SizedBox(height: centerTopInset),
                          Expanded(
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                return SingleChildScrollView(
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      minHeight: constraints.maxHeight,
                                    ),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        if (topControls != null) ...[
                                          topControls,
                                        ] else
                                          const SizedBox.shrink(),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 2,
                                          ),
                                          child: scoreboard,
                                        ),
                                        if (actionButtons != null)
                                          Padding(
                                            padding: EdgeInsets.only(
                                              bottom:
                                                  metrics.sidePanelBottomPadding,
                                            ),
                                            child: actionButtons,
                                          )
                                        else
                                          SizedBox(
                                            height:
                                                metrics.sidePanelBottomPadding,
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(flex: 26, child: team2Panel),
                  ],
                );
              }

              return Column(
                children: [
                  if (topControls != null) ...[
                    topControls,
                    const SizedBox(height: 4),
                  ],
                  scoreboard,
                  if (actionButtons != null) ...[
                    const SizedBox(height: 6),
                    actionButtons,
                  ],
                  const SizedBox(height: 6),
                  Expanded(child: team1Panel),
                  const SizedBox(height: 6),
                  Expanded(child: team2Panel),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget? _buildCenterTopBar(
    AppColorsExtension colors, {
    required RefereeScoreboardMetrics metrics,
  }) {
    final hasTimer = startedAt != null;
    final hasMore = moreButton != null;
    final hasTier = !isReadOnly && refereeTier != null && onSelectTier != null;
    if (!hasTimer && !hasMore && !hasTier) return null;

    final topRow = (hasTimer || hasMore)
        ? Row(
            children: [
              const SizedBox(width: 32),
              Expanded(
                child: hasTimer
                    ? Center(
                        child: _TennisElapsedTimer(
                          startedAt: startedAt!,
                          fontSize: metrics.timerFontSize,
                          color: colors.textPrimary,
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              if (hasMore)
                IconButtonTheme(
                  data: IconButtonThemeData(
                    style: IconButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                    ),
                  ),
                  child: moreButton!,
                )
              else
                const SizedBox(width: 32),
            ],
          )
        : null;

    if (!hasTier) return topRow;
    final tierBar = RefereeTierToggle(
      tier: refereeTier!,
      canChange: canChangeTier,
      colors: colors,
      onSelect: onSelectTier!,
    );
    if (topRow == null) return tierBar;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [tierBar, topRow],
    );
  }

  Widget? _buildActionRow(
    AppColorsExtension colors, {
    required RefereeScoreboardMetrics metrics,
  }) {
    final buttons = <Widget>[];
    if (onFinishSet != null) {
      buttons.add(
        Expanded(
          child: SizedBox(
            height: metrics.actionButtonHeight,
            child: ElevatedButton(
              onPressed: onFinishSet,
              style: ElevatedButton.styleFrom(
                backgroundColor: _pointLime,
                foregroundColor: const Color(0xFF0F172A),
                elevation: 0,
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                (finishSetLabel ?? 'CHỐT SET').toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: metrics.actionButtonFontSize,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
        ),
      );
    }
    if (onPickWinner != null) {
      if (buttons.isNotEmpty) buttons.add(const SizedBox(width: 8));
      buttons.add(
        Expanded(
          child: SizedBox(
            height: metrics.actionButtonHeight,
            child: OutlinedButton(
              onPressed: onPickWinner,
              style: OutlinedButton.styleFrom(
                foregroundColor: colors.textPrimary,
                side: BorderSide(color: colors.border),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                (pickWinnerLabel ?? 'KẾT THÚC').toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: metrics.actionButtonFontSize,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      );
    }
    if (buttons.isEmpty) return null;
    return Row(children: buttons);
  }

  Widget _buildScoreboardTable({
    required AppColorsExtension colors,
    required AppLocalizations l10n,
    required RefereeScoreboardMetrics metrics,
  }) {
    final activeSetIndex = finishedSets.length;
    final maxSets = bestOf.clamp(1, 5);
    final totalSetColumns = math.max(
      finishedSets.length,
      math.min(activeSetIndex + 1, maxSets),
    ).clamp(1, 5);

    return Container(
      decoration: BoxDecoration(
        color: _boardDark,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: colors.border.withValues(alpha: 0.25),
          width: 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            color: _boardCellDark,
            padding: EdgeInsets.symmetric(
              horizontal: metrics.horizontalPadding,
              vertical: metrics.headerVerticalPadding,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Vận Động Viên',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: metrics.headerLabelFontSize,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF94A3B8),
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
                for (int i = 0; i < totalSetColumns; i++)
                  SizedBox(
                    width: metrics.setColumnWidth,
                    child: Text(
                      'SET ${i + 1}',
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: metrics.headerColFontSize,
                        fontWeight: FontWeight.w800,
                        color: i == activeSetIndex
                            ? Colors.white
                            : const Color(0xFF94A3B8),
                      ),
                    ),
                  ),
                const SizedBox(width: 6),
                Container(
                  width: metrics.pointColumnWidth,
                  padding: EdgeInsets.symmetric(
                    vertical: (metrics.headerVerticalPadding * 0.5).clamp(2.5, 6.0),
                  ),
                  decoration: BoxDecoration(
                    color: _pointLime,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    l10n.standings_points.toUpperCase(),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: metrics.headerColFontSize,
                      fontWeight: FontWeight.w900,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                ),
              ],
            ),
          ),
          _buildScoreboardRow(
            teamName: team1DisplayName,
            accentColor: _team1Blue,
            isServing: isTeam1Serving,
            activeSetIndex: activeSetIndex,
            totalSetColumns: totalSetColumns,
            currentPointText: score1Text,
            currentSetText: currentSet1Text,
            isTeam1: true,
            metrics: metrics,
          ),
          const Divider(height: 1, thickness: 1, color: Color(0xFF1E293B)),
          _buildScoreboardRow(
            teamName: team2DisplayName,
            accentColor: _team2Lime,
            isServing: isTeam2Serving,
            activeSetIndex: activeSetIndex,
            totalSetColumns: totalSetColumns,
            currentPointText: score2Text,
            currentSetText: currentSet2Text,
            isTeam1: false,
            metrics: metrics,
          ),
        ],
      ),
    );
  }

  Widget _buildScoreboardRow({
    required String teamName,
    required Color accentColor,
    required bool isServing,
    required int activeSetIndex,
    required int totalSetColumns,
    required String currentPointText,
    required String currentSetText,
    required bool isTeam1,
    required RefereeScoreboardMetrics metrics,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: metrics.horizontalPadding,
        vertical: metrics.rowVerticalPadding,
      ),
      child: Row(
        children: [
          Container(
            width: 4,
            height: metrics.accentBarHeight,
            decoration: BoxDecoration(
              color: accentColor,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    teamName,
                    maxLines: 2,
                    softWrap: true,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: metrics.teamNameFontSize,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      height: 1.2,
                    ),
                  ),
                ),
                if (isServing) ...[
                  const SizedBox(width: 5),
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: Color(0xFF84CC16),
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ],
            ),
          ),
          for (int i = 0; i < totalSetColumns; i++)
            Container(
              width: metrics.setColumnWidth,
              padding: EdgeInsets.symmetric(vertical: metrics.cellVerticalPadding),
              margin: const EdgeInsets.symmetric(horizontal: 0.5),
              decoration: BoxDecoration(
                color: i == activeSetIndex
                    ? _boardActiveSet
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                _setCellText(
                  setIndex: i,
                  activeSetIndex: activeSetIndex,
                  currentSetText: currentSetText,
                  isTeam1: isTeam1,
                ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: metrics.setScoreFontSize,
                  fontWeight: FontWeight.w800,
                  color: i <= activeSetIndex
                      ? Colors.white
                      : const Color(0xFF64748B),
                ),
              ),
            ),
          const SizedBox(width: 6),
          Container(
            width: metrics.pointColumnWidth,
            padding: EdgeInsets.symmetric(vertical: metrics.cellVerticalPadding),
            decoration: BoxDecoration(
              color: _pointLime,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              currentPointText,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: metrics.pointScoreFontSize,
                fontWeight: FontWeight.w900,
                color: const Color(0xFF0F172A),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _setCellText({
    required int setIndex,
    required int activeSetIndex,
    required String currentSetText,
    required bool isTeam1,
  }) {
    if (setIndex < finishedSets.length) {
      final s = finishedSets[setIndex];
      return '${isTeam1 ? s.score1 : s.score2}';
    }
    if (setIndex == activeSetIndex) {
      return currentSetText;
    }
    return '-';
  }

  Widget _buildTeamPanel({
    required bool isTeam1,
    required String scoreText,
    required String teamName,
    required String? serveLabel,
    required bool isServing,
    required bool mirrorButtons,
    required VoidCallback? onIncrement,
    required VoidCallback? onDecrement,
    required String? incrementTooltip,
    required String? decrementTooltip,
    required VoidCallback? onTapServe,
    required RefereeScoreboardMetrics metrics,
  }) {
    final bgColor = isTeam1 ? _team1Blue : _team2Lime;
    final titleColor = isTeam1 ? Colors.white : const Color(0xFF0F172A);

    final decrementBtn = _buildScoreActionButton(
      icon: Icons.remove_rounded,
      onTap: onDecrement,
      tooltip: decrementTooltip,
      height: metrics.actionButtonHeight,
    );
    final incrementBtn = _buildScoreActionButton(
      icon: Icons.add_rounded,
      onTap: onIncrement,
      tooltip: incrementTooltip,
      height: metrics.actionButtonHeight,
    );

    final pillText = serveLabel ?? (isServing ? '● GIAO BÓNG' : null);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: 12,
        vertical: metrics.sidePanelBottomPadding,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(AppTheme.radiusXL),
        boxShadow: [
          BoxShadow(
            color: bgColor.withValues(alpha: 0.25),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          GestureDetector(
            onTap: onTapServe,
            behavior: HitTestBehavior.opaque,
            child: Column(
              children: [
                Text(
                  teamName,
                  maxLines: 2,
                  softWrap: true,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: metrics.sideTeamNameFontSize,
                    fontWeight: FontWeight.w800,
                    color: titleColor,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 26,
                  child: pillText != null
                      ? Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              pillText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: metrics.sideServeFontSize,
                                fontWeight: FontWeight.w800,
                                color: _serveGreen,
                              ),
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
          Expanded(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    scoreText,
                    style: const TextStyle(
                      fontSize: 92,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF0F172A),
                      height: 1.0,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ),
          if (!isReadOnly)
            Row(
              children: [
                Expanded(child: mirrorButtons ? incrementBtn : decrementBtn),
                const SizedBox(width: 8),
                Expanded(child: mirrorButtons ? decrementBtn : incrementBtn),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildScoreActionButton({
    required IconData icon,
    required VoidCallback? onTap,
    required double height,
    String? tooltip,
  }) {
    final btn = Material(
      color: Colors.white.withValues(alpha: onTap == null ? 0.45 : 0.92),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          height: height,
          child: Center(
            child: Icon(
              icon,
              size: (height * 0.58).clamp(22.0, 28.0),
              color: const Color(0xFF0F172A).withValues(
                alpha: onTap == null ? 0.4 : 1,
              ),
            ),
          ),
        ),
      ),
    );
    return tooltip != null ? Tooltip(message: tooltip, child: btn) : btn;
  }
}

class _TennisElapsedTimer extends StatefulWidget {
  const _TennisElapsedTimer({
    required this.startedAt,
    required this.fontSize,
    required this.color,
  });

  final DateTime startedAt;
  final double fontSize;
  final Color color;

  @override
  State<_TennisElapsedTimer> createState() => _TennisElapsedTimerState();
}

class _TennisElapsedTimerState extends State<_TennisElapsedTimer> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final elapsed = DateTime.now().difference(widget.startedAt);
    final totalSeconds = math.max(0, elapsed.inSeconds);
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return Text(
      '$minutes:$seconds',
      style: TextStyle(
        fontSize: widget.fontSize,
        fontWeight: FontWeight.w900,
        color: widget.color,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}
