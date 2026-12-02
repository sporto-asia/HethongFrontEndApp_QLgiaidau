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
          );

          final scoreboard = _buildScoreboardTable(
            colors: colors,
            l10n: l10n,
            compact: !isLandscape,
          );

          final topControls = _buildCenterTopBar(colors, compact: !isLandscape);
          final actionButtons = _buildActionRow(colors, compact: !isLandscape);

          if (isLandscape) {
            final centerTopInset = RefereeCenterHeaderScope.of(context);
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 28, child: team1Panel),
                const SizedBox(width: 8),
                Expanded(
                  flex: 44,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      return SingleChildScrollView(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: constraints.maxHeight,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (centerTopInset > 0)
                                    SizedBox(height: centerTopInset),
                                  if (topControls != null) ...[
                                    topControls,
                                    const SizedBox(height: 6),
                                  ],
                                  if (breakNote != null)
                                    _buildBreakBanner(breakNote!),
                                ],
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    scoreboard,
                                    if (extraHeaderWidget != null) ...[
                                      const SizedBox(height: 6),
                                      extraHeaderWidget!,
                                    ],
                                  ],
                                ),
                              ),
                              if (actionButtons != null)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: actionButtons,
                                )
                              else
                                const SizedBox(height: 4),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(flex: 28, child: team2Panel),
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
      ),
    );
  }

  Widget? _buildCenterTopBar(AppColorsExtension colors, {required bool compact}) {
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
                          fontSize: compact ? 16 : 19,
                          color: colors.textPrimary,
                        ),
                      ],
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
        if (hasMore) moreButton! else const SizedBox(width: 8),
      ],
    );
  }

  Widget? _buildActionRow(AppColorsExtension colors, {required bool compact}) {
    final buttons = <Widget>[];
    if (onLoseServe != null) {
      final btn = ElevatedButton(
        onPressed: onLoseServe,
        style: ElevatedButton.styleFrom(
          backgroundColor: _pointLime,
          foregroundColor: const Color(0xFF0F172A),
          elevation: 0,
          padding: EdgeInsets.symmetric(
            horizontal: 10,
            vertical: compact ? 8 : 10,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: Text(
          (loseServeLabel ?? 'ĐỔI GIAO').toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: compact ? 11 : 12,
            fontWeight: FontWeight.w900,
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
          child: ElevatedButton(
            onPressed: onFinishSet,
            style: ElevatedButton.styleFrom(
              backgroundColor: _pointLime,
              foregroundColor: const Color(0xFF0F172A),
              elevation: 0,
              padding: EdgeInsets.symmetric(
                horizontal: 10,
                vertical: compact ? 10 : 13,
              ),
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
                fontSize: compact ? 11.5 : 12.5,
                fontWeight: FontWeight.w900,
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
          child: OutlinedButton(
            onPressed: onPickWinner,
            style: OutlinedButton.styleFrom(
              foregroundColor: colors.textPrimary,
              side: BorderSide(color: colors.border),
              padding: EdgeInsets.symmetric(
                horizontal: 10,
                vertical: compact ? 10 : 13,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              (pickWinnerLabel ?? 'CHỐT ĐỘI THẮNG').toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 11.5 : 12.5,
                fontWeight: FontWeight.w800,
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
    required bool compact,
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
              horizontal: compact ? 10 : 14,
              vertical: compact ? 7 : 10,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'SET ${math.min(activeSetIndex + 1, maxSets)}/$maxSets',
                    style: TextStyle(
                      fontSize: compact ? 10.5 : 11.5,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF94A3B8),
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
                for (int i = 0; i < totalSetColumns; i++)
                  SizedBox(
                    width: compact ? 38 : 46,
                    child: Text(
                      'SET ${i + 1}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: compact ? 10 : 11,
                        fontWeight: FontWeight.w700,
                        color: i == activeSetIndex
                            ? Colors.white
                            : const Color(0xFF94A3B8),
                      ),
                    ),
                  ),
                const SizedBox(width: 6),
                Container(
                  width: compact ? 48 : 56,
                  padding: EdgeInsets.symmetric(vertical: compact ? 3 : 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF334155),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    l10n.standings_points.toUpperCase(),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: compact ? 10 : 11,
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
            compact: compact,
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
            compact: compact,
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
    required bool compact,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 14,
        vertical: compact ? 8 : 12,
      ),
      child: Row(
        children: [
          Container(
            width: 4,
            height: compact ? 22 : 28,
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
                      fontSize: compact ? 13 : 14.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      height: 1.25,
                    ),
                  ),
                ),
                if (isServing) ...[
                  const SizedBox(width: 6),
                  Container(
                    width: 8,
                    height: 8,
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
              width: compact ? 38 : 46,
              padding: EdgeInsets.symmetric(vertical: compact ? 5 : 6),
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
                  fontSize: compact ? 14 : 16,
                  fontWeight: FontWeight.w800,
                  color: i <= activeSetIndex
                      ? Colors.white
                      : const Color(0xFF64748B),
                ),
              ),
            ),
          const SizedBox(width: 6),
          Container(
            width: compact ? 48 : 56,
            padding: EdgeInsets.symmetric(vertical: compact ? 5 : 6),
            decoration: BoxDecoration(
              color: isTeam1 ? _team1Blue : _pointLime,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              currentPointText,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: compact ? 14.5 : 16.5,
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
  }) {
    final bgColor = isTeam1 ? _team1Blue : _team2Lime;
    final titleColor = isTeam1 ? Colors.white : const Color(0xFF0F172A);
    final scoreColor = isTeam1 ? Colors.white : const Color(0xFF0F172A);

    final decrementBtn = _buildScoreActionButton(
      icon: Icons.remove_rounded,
      onTap: onDecrement,
      tooltip: decrementTooltip,
    );
    final incrementBtn = _buildScoreActionButton(
      icon: Icons.add_rounded,
      onTap: onIncrement,
      tooltip: incrementTooltip,
    );

    final pillText = serveLabel ?? (isServing ? '● GIAO BÓNG' : null);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
                    fontSize: 16,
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
                                style: const TextStyle(
                                  fontSize: 11,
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
                                    fontSize: 10.5,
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
    String? tooltip,
  }) {
    final btn = Material(
      color: Colors.white.withValues(alpha: onTap == null ? 0.45 : 0.92),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          height: 50,
          child: Center(
            child: Icon(
              icon,
              size: 28,
              color: Color(0xFF0F172A).withValues(alpha: onTap == null ? 0.4 : 1),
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
