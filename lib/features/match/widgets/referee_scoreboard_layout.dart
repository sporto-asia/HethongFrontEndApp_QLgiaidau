import 'dart:async';
import 'dart:math' as math;

import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/domain/services/sport_rule_service.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Cung cấp khoảng trống phía trên cột giữa khi modal đặt thanh chuyển tab
/// (`Tính điểm | Phạm lỗi`) đè vào đỉnh cột giữa ở chế độ ngang.
class RefereeCenterHeaderScope extends InheritedWidget {
  const RefereeCenterHeaderScope({
    super.key,
    required this.topInset,
    required super.child,
  });

  final double topInset;

  static double of(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<RefereeCenterHeaderScope>()
            ?.topInset ??
        0;
  }

  @override
  bool updateShouldNotify(RefereeCenterHeaderScope oldWidget) {
    return oldWidget.topInset != topInset;
  }
}

/// Kích thước responsive cho bảng điểm trọng tài 3 cột.
class RefereeScoreboardMetrics {
  const RefereeScoreboardMetrics({
    required this.horizontalPadding,
    required this.headerVerticalPadding,
    required this.rowVerticalPadding,
    required this.cellVerticalPadding,
    required this.accentBarHeight,
    required this.setColumnWidth,
    required this.pointColumnWidth,
    required this.headerLabelFontSize,
    required this.headerColFontSize,
    required this.teamNameFontSize,
    required this.setScoreFontSize,
    required this.pointScoreFontSize,
    required this.timerFontSize,
    required this.actionButtonHeight,
    required this.actionButtonFontSize,
    required this.sidePanelBottomPadding,
    required this.sideTeamNameFontSize,
    required this.sideServeFontSize,
  });

  final double horizontalPadding;
  final double headerVerticalPadding;
  final double rowVerticalPadding;
  final double cellVerticalPadding;
  final double accentBarHeight;
  final double setColumnWidth;
  final double pointColumnWidth;
  final double headerLabelFontSize;
  final double headerColFontSize;
  final double teamNameFontSize;
  final double setScoreFontSize;
  final double pointScoreFontSize;
  final double timerFontSize;
  final double actionButtonHeight;
  final double actionButtonFontSize;
  final double sidePanelBottomPadding;
  final double sideTeamNameFontSize;
  final double sideServeFontSize;

  factory RefereeScoreboardMetrics.fromConstraints({
    required double availableWidth,
    required double availableHeight,
    required int totalSetColumns,
    required bool compact,
  }) {
    final setCountScale = switch (totalSetColumns) {
      <= 1 => 1.0,
      2 => 0.94,
      3 => 0.82,
      4 => 0.72,
      _ => 0.64,
    };

    final viewportScale = compact
        ? (availableWidth / 375).clamp(0.82, 1.08)
        : math.min(
            (availableWidth / 390).clamp(0.72, 1.12),
            (availableHeight / 320).clamp(0.78, 1.12),
          );

    final tableScale = (setCountScale * viewportScale).clamp(0.56, 1.10);
    final hPad = ((compact ? 10.0 : 14.0) * viewportScale).clamp(7.0, 16.0);

    final rawSetColWidth =
        ((compact ? 44.0 : 58.0) * tableScale).clamp(26.0, 60.0);
    final rawPointColWidth = ((compact ? 54.0 : 72.0) *
            (0.45 + 0.55 * setCountScale) *
            viewportScale)
        .clamp(38.0, 74.0);

    final minNameWidth = (availableWidth * 0.30).clamp(78.0, 140.0);
    final numericBudget =
        math.max(120.0, availableWidth - hPad * 2 - minNameWidth - 16.0);
    final rawTotalNumeric =
        totalSetColumns * rawSetColWidth + rawPointColWidth + totalSetColumns * 2.0;
    final fitFactor =
        rawTotalNumeric > numericBudget ? numericBudget / rawTotalNumeric : 1.0;

    final setColWidth = (rawSetColWidth * fitFactor).floorToDouble();
    final pointColWidth = (rawPointColWidth * fitFactor).floorToDouble();
    final fontFactor = (tableScale * fitFactor).clamp(0.56, 1.12);

    return RefereeScoreboardMetrics(
      horizontalPadding: hPad,
      headerVerticalPadding:
          ((compact ? 7.0 : 10.0) * fontFactor).clamp(4.5, 12.0),
      rowVerticalPadding:
          ((compact ? 7.0 : 12.0) * fontFactor).clamp(5.0, 14.0),
      cellVerticalPadding:
          ((compact ? 5.5 : 8.5) * fontFactor).clamp(3.5, 10.0),
      accentBarHeight:
          ((compact ? 24.0 : 34.0) * fontFactor).clamp(18.0, 38.0),
      setColumnWidth: setColWidth,
      pointColumnWidth: pointColWidth,
      headerLabelFontSize:
          ((compact ? 11.5 : 13.5) * (0.35 + 0.65 * fontFactor))
              .clamp(9.5, 14.5),
      headerColFontSize:
          ((compact ? 11.5 : 14.0) * fontFactor).clamp(8.5, 15.0),
      teamNameFontSize:
          ((compact ? 13.0 : 16.0) * (0.30 + 0.70 * fontFactor))
              .clamp(10.5, 17.0),
      setScoreFontSize:
          ((compact ? 16.5 : 22.0) * fontFactor).clamp(12.0, 23.0),
      pointScoreFontSize:
          ((compact ? 18.0 : 23.5) * (0.25 + 0.75 * fontFactor))
              .clamp(13.5, 24.5),
      timerFontSize: ((compact ? 15.0 : 18.0) * viewportScale).clamp(13.0, 19.0),
      actionButtonHeight:
          compact ? 42.0 : (46.0 * viewportScale).clamp(38.0, 48.0),
      actionButtonFontSize:
          ((compact ? 11.5 : 13.0) * viewportScale).clamp(10.0, 14.0),
      sidePanelBottomPadding: 10.0,
      sideTeamNameFontSize:
          ((compact ? 14.5 : 15.5) * viewportScale).clamp(12.5, 16.5),
      sideServeFontSize:
          ((compact ? 10.5 : 11.0) * viewportScale).clamp(9.5, 11.5),
    );
  }
}

/// Bố cục chấm điểm 3 cột cho trọng tài (Đội 1 Xanh dương | Bảng SET & ĐIỂM | Đội 2 Vàng chanh).
class RefereeScoreboardLayout extends StatelessWidget {
  const RefereeScoreboardLayout({
    super.key,
    required this.team1Name,
    required this.team2Name,
    required this.score1Text,
    required this.score2Text,
    required this.finishedSets,
    required this.bestOf,
    required this.isTeam1Serving,
    required this.isTeam2Serving,
    this.serveLabel1,
    this.serveLabel2,
    this.showServeLine = true,
    this.isReadOnly = false,
    this.startedAt,
    this.breakNote,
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
    this.onUndo,
    this.undoTooltip,
    this.onLoseServe,
    this.loseServeLabel,
    this.loseServeTooltip,
    this.onFinishSet,
    this.finishSetLabel,
    this.onPickWinner,
    this.pickWinnerLabel,
    this.moreButton,
    this.extraHeaderWidget,
    this.currentSet1Text,
    this.currentSet2Text,
  });

  final String team1Name;
  final String team2Name;
  final String score1Text;
  final String score2Text;
  final List<SetScoreData> finishedSets;
  final int bestOf;
  final bool isTeam1Serving;
  final bool isTeam2Serving;
  final String? serveLabel1;
  final String? serveLabel2;
  final bool showServeLine;
  final bool isReadOnly;
  final DateTime? startedAt;
  final String? breakNote;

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

  final VoidCallback? onUndo;
  final String? undoTooltip;
  final VoidCallback? onLoseServe;
  final String? loseServeLabel;
  final String? loseServeTooltip;
  final VoidCallback? onFinishSet;
  final String? finishSetLabel;
  final VoidCallback? onPickWinner;
  final String? pickWinnerLabel;
  final Widget? moreButton;
  final Widget? extraHeaderWidget;

  /// Cho phép Tennis hiển thị số game ở cột SET đang đấu thay cho điểm 0/15/30/40.
  final String? currentSet1Text;
  final String? currentSet2Text;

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
                teamName: team1Name,
                serveLabel: serveLabel1,
                isServing: isTeam1Serving,
                showServeLine: showServeLine,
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
                teamName: team2Name,
                serveLabel: serveLabel2,
                isServing: isTeam2Serving,
                showServeLine: showServeLine,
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
                compact: !isLandscape,
                metrics: metrics,
              );
              final actionButtons = _buildActionRow(
                colors,
                compact: !isLandscape,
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
                                        Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (topControls != null) ...[
                                              topControls,
                                              const SizedBox(height: 2),
                                            ],
                                            if (breakNote != null)
                                              _buildBreakBanner(breakNote!),
                                          ],
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 2,
                                          ),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              scoreboard,
                                              if (extraHeaderWidget != null) ...[
                                                const SizedBox(height: 4),
                                                extraHeaderWidget!,
                                              ],
                                            ],
                                          ),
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
                  if (breakNote != null) _buildBreakBanner(breakNote!),
                  scoreboard,
                  if (extraHeaderWidget != null) ...[
                    const SizedBox(height: 4),
                    extraHeaderWidget!,
                  ],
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
    required bool compact,
    required RefereeScoreboardMetrics metrics,
  }) {
    final hasUndo = onUndo != null;
    final hasTimer = startedAt != null;
    final hasMore = moreButton != null;
    if (!hasUndo && !hasTimer && !hasMore) return null;

    return Row(
      children: [
        if (hasUndo)
          Tooltip(
            message: undoTooltip ?? 'Hoàn tác',
            child: InkWell(
              onTap: onUndo,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.replay_rounded,
                      size: compact ? 16 : 18,
                      color: colors.textPrimary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      undoTooltip ?? 'Hoàn tác',
                      style: TextStyle(
                        fontSize: compact ? 11 : 12,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          const SizedBox(width: 8),
        Expanded(
          child: hasTimer
              ? Center(
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: compact ? 10 : 12,
                      vertical: compact ? 3 : 4,
                    ),
                    decoration: BoxDecoration(
                      color: colors.bgSurface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: colors.border.withValues(alpha: 0.7),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.timer_outlined,
                          size: compact ? 14 : 16,
                          color: colors.textMuted,
                        ),
                        const SizedBox(width: 5),
                        _MatchElapsedTimer(
                          startedAt: startedAt!,
                          fontSize: metrics.timerFontSize,
                          color: colors.textPrimary,
                        ),
                      ],
                    ),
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
          const SizedBox(width: 8),
      ],
    );
  }

  Widget? _buildActionRow(
    AppColorsExtension colors, {
    required bool compact,
    required RefereeScoreboardMetrics metrics,
  }) {
    final buttons = <Widget>[];
    if (onLoseServe != null) {
      final btn = SizedBox(
        height: metrics.actionButtonHeight,
        child: ElevatedButton(
          onPressed: onLoseServe,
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
            (loseServeLabel ?? 'ĐỔI GIAO').toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: (metrics.actionButtonFontSize - 1).clamp(9.5, 13.0),
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      );
      buttons.add(
        Expanded(
          child: loseServeTooltip != null
              ? Tooltip(message: loseServeTooltip!, child: btn)
              : btn,
        ),
      );
    }
    if (onFinishSet != null) {
      if (buttons.isNotEmpty) buttons.add(const SizedBox(width: 8));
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
                (finishSetLabel ?? 'CHỐT SET ${finishedSets.length + 1}')
                    .toUpperCase(),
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
                (pickWinnerLabel ?? 'CHỐT ĐỘI THẮNG').toUpperCase(),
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

  Widget _buildBreakBanner(String text) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFF7A00), Color(0xFFFF4500)],
        ),
        borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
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
        borderRadius: BorderRadius.circular(16),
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
                    color: const Color(0xFF334155),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    l10n.standings_points.toUpperCase(),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: metrics.headerColFontSize,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          _buildScoreboardRow(
            teamName: team1Name,
            accentColor: _team1Blue,
            isServing: isTeam1Serving,
            activeSetIndex: activeSetIndex,
            totalSetColumns: totalSetColumns,
            currentPointText: score1Text,
            currentSetText: currentSet1Text ?? score1Text,
            isTeam1: true,
            metrics: metrics,
          ),
          const Divider(height: 1, thickness: 1, color: Color(0xFF1E293B)),
          _buildScoreboardRow(
            teamName: team2Name,
            accentColor: _team2Lime,
            isServing: isTeam2Serving,
            activeSetIndex: activeSetIndex,
            totalSetColumns: totalSetColumns,
            currentPointText: score2Text,
            currentSetText: currentSet2Text ?? score2Text,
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
              margin: const EdgeInsets.symmetric(horizontal: 1),
              decoration: BoxDecoration(
                color: i == activeSetIndex
                    ? _boardActiveSet
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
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
              color: isTeam1 ? _team1Blue : _pointLime,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              currentPointText,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: metrics.pointScoreFontSize,
                fontWeight: FontWeight.w900,
                color: isTeam1 ? Colors.white : const Color(0xFF0F172A),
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
    required bool showServeLine,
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
    final scoreColor = isTeam1 ? Colors.white : const Color(0xFF0F172A);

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
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: metrics.sideTeamNameFontSize,
                    fontWeight: FontWeight.w800,
                    color: titleColor,
                    height: 1.15,
                  ),
                ),
                if (showServeLine) ...[
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 26,
                    child: pillText != null
                        ? Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.94),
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
                        : (onTapServe != null
                            ? Center(
                                child: Text(
                                  'Chạm để chọn giao bóng',
                                  style: TextStyle(
                                    fontSize: metrics.sideServeFontSize - 0.5,
                                    fontWeight: FontWeight.w600,
                                    color: titleColor.withValues(alpha: 0.7),
                                  ),
                                ),
                              )
                            : const SizedBox.shrink()),
                  ),
                ],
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
                    style: TextStyle(
                      fontSize: 96,
                      fontWeight: FontWeight.w900,
                      color: scoreColor,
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
                Expanded(
                  flex: mirrorButtons ? 2 : 1,
                  child: mirrorButtons ? incrementBtn : decrementBtn,
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: mirrorButtons ? 1 : 2,
                  child: mirrorButtons ? decrementBtn : incrementBtn,
                ),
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
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          height: height,
          child: Center(
            child: Icon(
              icon,
              size: (height * 0.56).clamp(22.0, 28.0),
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

class _MatchElapsedTimer extends StatefulWidget {
  const _MatchElapsedTimer({
    required this.startedAt,
    required this.fontSize,
    required this.color,
  });

  final DateTime startedAt;
  final double fontSize;
  final Color color;

  @override
  State<_MatchElapsedTimer> createState() => _MatchElapsedTimerState();
}

class _MatchElapsedTimerState extends State<_MatchElapsedTimer> {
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
