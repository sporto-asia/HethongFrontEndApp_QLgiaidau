import 'dart:async';
import 'dart:math' as math;

import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/core/participants/participant_display.dart';
import 'package:app_quanly_giaidau/core/widgets/sport_icon_widget.dart';
import 'package:app_quanly_giaidau/features/match/utils/court_drag.dart';
import 'package:app_quanly_giaidau/features/match/utils/pickleball_court.dart';
import 'package:app_quanly_giaidau/features/match/widgets/court_receive_outline.dart';
import 'package:app_quanly_giaidau/features/match/widgets/pickleball_court_controls.dart';
import 'package:app_quanly_giaidau/features/match/widgets/pickleball_court_drag_widgets.dart';
import 'package:app_quanly_giaidau/features/match/widgets/pickleball_court_palette.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

// Scoreboard look of the referee's phone held sideways: light surface, black
// ink, every cell orange except the server's, which is blue.
const _surface = Color(0xFFF7F7F9);
const _ink = Color(0xFF1B1B1F);
const _endColor = Color(0xFFE5262C);
const _tagColor = Color(0xFFE9EDF3);
const _controlSize = 44.0;
const _activeColor = Color(0xFFEA580C);

/// Below this width the top and bottom rows shrink instead of overflowing.
const _minBarWidth = 780.0;

/// Sideways phone: the bar buttons are bigger, to fill the width.
const _landscapeBarHeight = 58.0;
const _landscapeBarRowHeight = 76.0;
const _landscapePointWidth = 88.0;
const _landscapeServeWidth = 150.0;

/// Sideways phone: the switch-ends button is the biggest of the three.
const _switchEndsSize = 60.0;

/// Below this height the middle column shrinks instead of overflowing.
const _minMiddleHeight = 244.0;

/// Upright phone: the score band between the halves never gets shorter.
const _minBandHeight = 156.0;

bool _isDark(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

/// Ink, surface and middle colours follow the app's light or dark theme.
Color _inkOf(BuildContext context) =>
    _isDark(context) ? const Color(0xFFE5E7EB) : _ink;
Color _surfaceOf(BuildContext context) =>
    _isDark(context) ? const Color(0xFF0B1220) : _surface;
Color _middleOf(BuildContext context) =>
    _isDark(context) ? const Color(0xFF111827) : Colors.white;
Color _mutedOf(BuildContext context) =>
    _isDark(context) ? const Color(0xFF94A3B8) : const Color(0xFF6B7280);

// Washed towards white (dark theme: towards black) so names and photos stand
// out on the court.
final _cellColor = Color.lerp(courtTeam1.court, Colors.white, 0.35)!;
final _servingCellColor = Color.lerp(courtTeam2.court, Colors.white, 0.35)!;
final _darkCellColor = Color.lerp(courtTeam1.court, Colors.black, 0.6)!;
final _darkServingCellColor = Color.lerp(courtTeam2.court, Colors.black, 0.55)!;

Color _cellColorOf(BuildContext context, {required bool serving}) {
  if (_isDark(context)) return serving ? _darkServingCellColor : _darkCellColor;
  return serving ? _servingCellColor : _cellColor;
}

/// One set as drawn small in the middle of the court: games (tennis) or
/// points (badminton, pickleball). [current] marks the set being played.
class CourtSetScore {
  const CourtSetScore(this.team1, this.team2, {this.current = false});

  final int team1;
  final int team2;
  final bool current;
}

/// The horizontal court drawn as a scoreboard: END and ⋯ on top, a 3-column
/// court (left half, call and scores, right half) and a bar with the clock and
/// the plus/minus buttons of each team. Every action is a callback of the
/// court view: null hides the matching control.
class CourtScoreboard extends StatelessWidget {
  const CourtScoreboard({
    super.key,
    this.axis = Axis.horizontal,
    required this.layout,
    required this.team1Players,
    required this.team2Players,
    required this.scoreOf,
    required this.lockReceiverPlus,
    required this.onScoreChange,
    required this.onLoseServe,
    required this.loseServeChangesHand,
    required this.callText,
    required this.net,
    required this.onSwitchEnds,
    required this.overrideEnabled,
    required this.startedAt,
    required this.setNumber,
    required this.motion,
    required this.dragEnabled,
    required this.resolve,
    required this.onDrop,
    this.scoreTextOf,
    this.canRemovePoint,
    this.onPlayerTap,
    this.setText,
    this.sportIcon = 'pickleball',
    this.avatarOf,
    this.sets = const [],
    this.note,
    this.topTrailing,
  });

  /// Set scores drawn small in the middle instead of the call; empty keeps
  /// the call there.
  final List<CourtSetScore> sets;

  /// Short note under the scores (set point, break, ...); replaces "Set n".
  final String? note;

  /// Drawn at the right end of the top row (the screen's tabs and close).
  final Widget? topTrailing;

  /// Photo of a player (null or empty: the person icon shows).
  final String? Function(int team, int playerIndex)? avatarOf;

  /// Text shown instead of the number (tennis game points: 15, 30, 40, Ad).
  final String Function(int team)? scoreTextOf;

  /// Whether the minus of a team is enabled; null means "the score is above 0".
  final bool Function(int team)? canRemovePoint;

  /// A tap on a player handled by the caller (choose the first server); null
  /// keeps the tap for the actions dialog.
  final void Function(int team, int playerIndex)? onPlayerTap;

  /// Replaces "Set n" under the scores (tennis: games and sets won).
  final String? setText;

  /// Mark drawn in the corner of the top row.
  final String sportIcon;

  /// Horizontal: halves side by side. Vertical (upright phone): halves stacked,
  /// the first team on top, the scores in a band between them.
  final Axis axis;
  final CourtLayout layout;
  final List<String> team1Players;
  final List<String> team2Players;
  final int Function(int team) scoreOf;
  final bool lockReceiverPlus;
  final void Function(int team, bool increment)? onScoreChange;
  final VoidCallback? onLoseServe;
  final bool loseServeChangesHand;
  final String? callText;
  final CourtNetActions net;
  final VoidCallback? onSwitchEnds;
  final bool overrideEnabled;
  final DateTime? startedAt;
  final int? setNumber;
  final Duration motion;
  final bool dragEnabled;
  final ResolveCourtDrop resolve;
  final void Function(CourtDropAction action) onDrop;

  int get _leftTeam => layout.team1First ? 1 : 2;

  @override
  Widget build(BuildContext context) {
    final left = _leftTeam;
    final right = 3 - left;
    final upright = axis == Axis.vertical;
    // The court may run under a camera cutout on either side; the control
    // rows keep clear of it.
    final inset = MediaQuery.paddingOf(context);
    final clearOfCutout = EdgeInsets.only(left: inset.left, right: inset.right);
    // The score buttons get the same margin on both sides, so they stay
    // centred on the court instead of sliding away from a one-sided cutout.
    final centredClearOfCutout = EdgeInsets.symmetric(
      horizontal: math.max(inset.left, inset.right),
    );
    return ColoredBox(
      color: _surfaceOf(context),
      child: Column(
        children: [
          Padding(
            padding: clearOfCutout,
            child: _TopRow(
              net: net,
              overrideEnabled: overrideEnabled,
              interactive: onScoreChange != null,
              // Sideways, undo and redo sit at the two ends of the bottom bar.
              showUndo: upright && onScoreChange != null,
              trailing: topTrailing,
              // Upright: no room in the bar, the clock moves to the top row.
              clockStart: upright ? startedAt : null,
              sportIcon: sportIcon,
            ),
          ),
          Expanded(
            child: _CourtBlock(
              scoreboard: this,
              leftTeam: left,
              rightTeam: right,
            ),
          ),
          Padding(
            padding: centredClearOfCutout,
            child: _BottomBar(
              leftTeam: left,
              rightTeam: right,
              scoreOf: scoreOf,
              canRemovePoint: canRemovePoint,
              lockReceiverPlus: lockReceiverPlus,
              servingTeam: layout.servingTeam,
              onScoreChange: onScoreChange,
              onLoseServe: onLoseServe,
              loseServeChangesHand: loseServeChangesHand,
              startedAt: upright ? null : startedAt,
              upright: upright,
            ),
          ),
        ],
      ),
    );
  }
}

class _TopRow extends StatelessWidget {
  const _TopRow({
    required this.net,
    required this.overrideEnabled,
    required this.interactive,
    required this.showUndo,
    required this.sportIcon,
    this.clockStart,
    this.trailing,
  });

  final CourtNetActions net;
  final bool overrideEnabled;
  final String sportIcon;

  /// False for a viewer: no Tiebreak switch.
  final bool interactive;

  /// Drawn at the right end (the screen's tabs and close button).
  final Widget? trailing;

  /// Draws UNDO at the top centre; greyed while there is nothing to take back.
  final bool showUndo;

  /// Shows the elapsed clock at the right end when set.
  final DateTime? clockStart;

  Future<void> _showEndDialog(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final finish = net.onFinishSet;
    final pick = net.onPickWinner;
    Widget option(
      BuildContext dialog, {
      required IconData icon,
      required String label,
      required Color background,
      required Color foreground,
      required VoidCallback? action,
    }) {
      return FilledButton.icon(
        onPressed: action == null
            ? null
            : () {
                Navigator.pop(dialog);
                action();
              },
        icon: Icon(icon),
        label: Text(label),
        style: FilledButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          minimumSize: const Size.fromHeight(52),
        ),
      );
    }

    return showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Text(l10n.pickleballCourtEnd),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            if (finish != null)
              option(
                dialog,
                icon: Icons.check_rounded,
                label: l10n.pickleballCourtFinishSet,
                background: context.colors.success,
                foreground: Colors.white,
                action: net.finishSetEnabled ? finish : null,
              ),
            if (pick != null)
              option(
                dialog,
                icon: Icons.emoji_events_rounded,
                label: l10n.pickleballCourtPickWinner,
                background: courtBallColor,
                foreground: courtNavy,
                action: net.pickWinnerEnabled ? pick : null,
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text(l10n.close),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final endMatch = net.onEndMatch;
    final canEnd =
        endMatch != null || net.onFinishSet != null || net.onPickWinner != null;
    final items = <Widget>[
      if (overrideEnabled) _OverridePill(label: l10n.matchOverrideLabel),
      if (canEnd)
        FilledButton(
          onPressed: endMatch ?? () => unawaited(_showEndDialog(context)),
          style: FilledButton.styleFrom(
            backgroundColor: _endColor,
            foregroundColor: Colors.white,
            minimumSize: const Size(128, _controlSize),
            textStyle: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
          child: Text(l10n.pickleballCourtEnd.toUpperCase()),
        ),
      if (interactive && net.showTiebreak)
        _TiebreakPill(
          label: l10n.tennisTiebreakLabel,
          on: net.tiebreakOn,
          onPressed: net.onToggleTiebreak,
        ),
      // Upright only: sideways, undo and redo sit in the middle of the court.
      if (showUndo)
        _RoundControl(
          icon: Icons.undo_rounded,
          tooltip: l10n.pickleballCourtUndo,
          onPressed: net.menu.onUndo,
        ),
      if (showUndo && net.menu.showRedo)
        _RoundControl(
          icon: Icons.redo_rounded,
          tooltip: l10n.courtRedo,
          onPressed: net.menu.onRedo,
        ),
      if (net.menu.hasAny) CourtMenuButton(actions: net.menu),
    ];
    final clock = clockStart;
    final trailing = this.trailing;
    if (items.isEmpty && clock == null && trailing == null) {
      return const SizedBox(height: 8);
    }
    if (trailing == null) return _topRowCentred(sportIcon, items, clock);
    // With the screen's tabs: one row, nothing floats, so no control can
    // hide another.
    return SizedBox(
      height: 56,
      child: Row(
        children: [
          const SizedBox(width: 12),
          SportIconWidget(iconData: sportIcon, size: 32),
          Expanded(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 12,
                  children: items,
                ),
              ),
            ),
          ),
          if (clock != null)
            SizedBox(
              width: 92,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: _ElapsedClock(startedAt: clock),
              ),
            ),
          trailing,
          const SizedBox(width: 8),
        ],
      ),
    );
  }
}

/// The top row without the screen's tabs: the controls centred on the full
/// width, the sport mark and the clock in the corners.
Widget _topRowCentred(String sportIcon, List<Widget> items, DateTime? clock) {
  return SizedBox(
    height: 56,
    child: Stack(
      children: [
        Positioned(
          left: 12,
          top: 0,
          bottom: 0,
          child: Center(child: SportIconWidget(iconData: sportIcon, size: 32)),
        ),
        Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 12,
              children: items,
            ),
          ),
        ),
        if (clock != null)
          Positioned(
            right: 12,
            top: 0,
            bottom: 0,
            child: Center(
              child: SizedBox(
                width: 92,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: _ElapsedClock(startedAt: clock),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// The Tiebreak switch: a pill with the word in small letters, filled
/// orange while the game is played as a tie-break.
class _TiebreakPill extends StatelessWidget {
  const _TiebreakPill({
    required this.label,
    required this.on,
    required this.onPressed,
  });

  final String label;
  final bool on;

  /// Null greys it out (the game already has points).
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final ink = _inkOf(context);
    return Tooltip(
      message: label,
      child: Semantics(
        toggled: on,
        child: Opacity(
          opacity: onPressed == null ? 0.4 : 1,
          child: Material(
            color: on ? _activeColor : Colors.transparent,
            shape: StadiumBorder(
              side: BorderSide(color: on ? _activeColor : ink, width: 1.5),
            ),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: onPressed,
              child: SizedBox(
                height: _controlSize,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Center(
                    child: Text(
                      label,
                      style: TextStyle(
                        color: on ? Colors.white : ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OverridePill extends StatelessWidget {
  const _OverridePill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFFDE8E8),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label.toUpperCase(),
        style: const TextStyle(
          color: Color(0xFFB42318),
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// The three columns. Holds the court's semantics, like the portrait court.
class _CourtBlock extends StatelessWidget {
  const _CourtBlock({
    required this.scoreboard,
    required this.leftTeam,
    required this.rightTeam,
  });

  final CourtScoreboard scoreboard;
  final int leftTeam;
  final int rightTeam;

  /// Screen-reader replacement for dragging a player across the net.
  Map<CustomSemanticsAction, VoidCallback> _switchEndsAction(
    AppLocalizations l10n,
  ) {
    if (!scoreboard.dragEnabled) return const {};
    final action = scoreboard.resolve(
      CourtDragSource(
        kind: CourtDragKind.player,
        team: leftTeam,
        playerIndex: 0,
      ),
      CourtDropTarget.half(team: rightTeam),
    );
    if (action == null) return const {};
    return {
      CustomSemanticsAction(label: l10n.pickleballCourtActionSwitchEnds): () =>
          scoreboard.onDrop(action),
    };
  }

  Widget _half(int team, {required bool isLeft}) {
    return _ScoreboardHalf(
      axis: scoreboard.axis,
      team: team,
      isLeft: isLeft,
      layout: scoreboard.layout,
      players: team == 1 ? scoreboard.team1Players : scoreboard.team2Players,
      dragEnabled: scoreboard.dragEnabled,
      resolve: scoreboard.resolve,
      onDrop: scoreboard.onDrop,
      onPlayerTap: scoreboard.onPlayerTap,
      avatarOf: scoreboard.avatarOf,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final upright = scoreboard.axis == Axis.vertical;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: l10n.pickleballCourtLabel,
      customSemanticsActions: _switchEndsAction(l10n),
      child: Container(
        key: courtSurfaceKey,
        decoration: BoxDecoration(
          border: Border.all(color: _inkOf(context), width: 2),
        ),
        clipBehavior: Clip.antiAlias,
        // Horizontal court: a Row of columns. Upright court: a Column of rows.
        child: Flex(
          direction: scoreboard.axis,
          children: [
            Expanded(
              flex: upright ? 38 : 35,
              child: _half(leftTeam, isLeft: true),
            ),
            Expanded(
              flex: upright ? 24 : 30,
              child: upright
                  ? _MiddleBand(
                      scoreboard: scoreboard,
                      firstTeam: leftTeam,
                      secondTeam: rightTeam,
                    )
                  : _MiddleColumn(
                      scoreboard: scoreboard,
                      leftTeam: leftTeam,
                      rightTeam: rightTeam,
                    ),
            ),
            Expanded(
              flex: upright ? 38 : 35,
              child: _half(rightTeam, isLeft: false),
            ),
          ],
        ),
      ),
    );
  }
}

/// Round control (↶, ⇄, ↷): 44dp, a comfortable touch target.
class _RoundControl extends StatelessWidget {
  const _RoundControl({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size = _controlSize,
    this.iconSize = 26,
  });

  final IconData icon;
  final String tooltip;

  /// Null greys the button out.
  final VoidCallback? onPressed;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Opacity(
        opacity: onPressed == null ? 0.4 : 1,
        child: Material(
          color: _inkOf(context),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onPressed,
            child: SizedBox.square(
              dimension: size,
              child: Icon(icon, color: _middleOf(context), size: iconSize),
            ),
          ),
        ),
      ),
    );
  }
}

/// One half: two cells and the ↕ button that swaps its players.
class _ScoreboardHalf extends StatefulWidget {
  const _ScoreboardHalf({
    required this.axis,
    required this.team,
    required this.isLeft,
    required this.layout,
    required this.players,
    required this.dragEnabled,
    required this.resolve,
    required this.onDrop,
    this.onPlayerTap,
    this.avatarOf,
  });

  final String? Function(int team, int playerIndex)? avatarOf;
  final Axis axis;
  final int team;

  /// First half of the court: the left one, or the top one when upright.
  final bool isLeft;
  final CourtLayout layout;
  final List<String> players;
  final bool dragEnabled;
  final ResolveCourtDrop resolve;
  final void Function(CourtDropAction action) onDrop;
  final void Function(int team, int playerIndex)? onPlayerTap;

  @override
  State<_ScoreboardHalf> createState() => _ScoreboardHalfState();
}

class _ScoreboardHalfState extends State<_ScoreboardHalf> {
  /// A drag that would switch ends is hovering over a player of this half.
  bool _switchHover = false;

  void _setSwitchHover(bool value) {
    if (_switchHover == value || !mounted) return;
    setState(() => _switchHover = value);
  }

  CourtDropTarget get _halfTarget => CourtDropTarget.half(team: widget.team);

  /// Horizontal court: left half has its left cell on top, right half its
  /// right cell on top. Upright court: the top half has its right cell on the
  /// screen's left, the bottom half its left cell. Both cells face the net.
  List<CourtCell> get _cellOrder {
    final rightFirst = widget.axis == Axis.vertical
        ? widget.isLeft
        : !widget.isLeft;
    return rightFirst
        ? const [CourtCell.right, CourtCell.left]
        : const [CourtCell.left, CourtCell.right];
  }

  Widget _cell(CourtCell cell) {
    final l10n = AppLocalizations.of(context)!;
    final layout = widget.layout;
    final tap = widget.onPlayerTap;
    final index = layout.slotsOf(widget.team).playerIn(cell);
    final isServing =
        index != null &&
        layout.servingTeam == widget.team &&
        layout.serverPlayerIndex == index;
    // The receiver stands diagonally from the server, on the other team.
    final isReceiving =
        index != null &&
        layout.servingTeam != null &&
        layout.servingTeam != widget.team &&
        layout.receiverCell == cell &&
        layout.receiverPlayerIndex == index;
    final tile = _ScoreboardCell(
      cell: cell,
      team: widget.team,
      playerIndex: index,
      playerName: index == null
          ? null
          : courtPlayerDisplayName(widget.players, index, l10n),
      avatarUrl: index == null
          ? null
          : widget.avatarOf?.call(widget.team, index),
      isServing: isServing,
      isReceiving: isReceiving,
      serverNumber: layout.callServerNumber,
      dragEnabled: widget.dragEnabled,
      onPick: tap == null || index == null || !widget.dragEnabled
          ? null
          : () => tap(widget.team, index),
      actions: index == null || !widget.dragEnabled
          ? const {}
          : courtPlayerActions(
              l10n: l10n,
              layout: layout,
              team: widget.team,
              playerIndex: index,
              resolve: widget.resolve,
              onDrop: widget.onDrop,
            ),
    );
    if (!widget.dragEnabled || index == null) return Expanded(child: tile);
    final target = CourtDropTarget.player(
      team: widget.team,
      playerIndex: index,
    );
    return Expanded(
      child: DragTarget<CourtDragSource>(
        // Always accept so a drop on a player never falls through to the half
        // (dropping a player on himself must do nothing); resolve decides.
        onWillAcceptWithDetails: (_) => true,
        onMove: (details) =>
            _setSwitchHover(widget.resolve(details.data, target) is SwitchEnds),
        onLeave: (_) => _setSwitchHover(false),
        onAcceptWithDetails: (details) {
          _setSwitchHover(false);
          final action = widget.resolve(details.data, target);
          if (action != null) widget.onDrop(action);
        },
        builder: (context, candidates, _) {
          final source = candidates.isEmpty ? null : candidates.first;
          final action = source == null ? null : widget.resolve(source, target);
          return CourtDropOutline(
            active: action != null && action is! SwitchEnds,
            radius: 0,
            child: tile,
          );
        },
      ),
    );
  }

  Widget? _swapButton(AppLocalizations l10n) {
    if (!widget.dragEnabled) return null;
    final action = widget.resolve(
      CourtDragSource(
        kind: CourtDragKind.player,
        team: widget.team,
        playerIndex: 0,
      ),
      _halfTarget,
    );
    if (action == null) return null;
    return _RoundControl(
      icon: widget.axis == Axis.vertical
          ? Icons.swap_horiz_rounded
          : Icons.swap_vert_rounded,
      tooltip: l10n.pickleballCourtActionSwapPlaces,
      onPressed: () => widget.onDrop(action),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cells = _cellOrder;
    final swap = _swapButton(l10n);
    final upright = widget.axis == Axis.vertical;
    final body = Stack(
      children: [
        Flex(
          // Cells sit side by side when upright, stacked when sideways.
          direction: upright ? Axis.horizontal : Axis.vertical,
          // Stretch so each cell's colour fills the box, not just its label.
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _cell(cells[0]),
            upright
                ? const SizedBox(width: 2, child: ColoredBox(color: _ink))
                : const SizedBox(height: 2, child: ColoredBox(color: _ink)),
            _cell(cells[1]),
          ],
        ),
        ?(swap == null ? null : Center(child: swap)),
      ],
    );
    if (!widget.dragEnabled) return body;
    return DragTarget<CourtDragSource>(
      onWillAcceptWithDetails: (details) =>
          widget.resolve(details.data, _halfTarget) != null,
      onAcceptWithDetails: (details) {
        final action = widget.resolve(details.data, _halfTarget);
        if (action != null) widget.onDrop(action);
      },
      builder: (context, candidates, _) => CourtDropOutline(
        active: candidates.isNotEmpty || _switchHover,
        radius: 0,
        thick: true,
        child: body,
      ),
    );
  }
}

class _ScoreboardCell extends StatelessWidget {
  const _ScoreboardCell({
    required this.cell,
    required this.team,
    required this.playerIndex,
    required this.playerName,
    required this.isServing,
    required this.isReceiving,
    required this.serverNumber,
    required this.dragEnabled,
    required this.actions,
    this.onPick,
    this.avatarUrl,
  });

  final String? avatarUrl;
  final CourtCell cell;
  final int team;
  final int? playerIndex;
  final String? playerName;
  final bool isServing;
  final bool isReceiving;
  final int? serverNumber;
  final bool dragEnabled;

  /// A tap handled by the caller (choose the first server); wins over [actions].
  final VoidCallback? onPick;

  /// What a tap offers (swap, give the serve); empty hides the tap.
  final Map<String, VoidCallback> actions;

  Future<void> _showActions(BuildContext context, String name) {
    final l10n = AppLocalizations.of(context)!;
    return showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Text(name),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            for (final entry in actions.entries)
              FilledButton(
                onPressed: () {
                  Navigator.pop(dialog);
                  entry.value();
                },
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                child: Text(entry.key),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text(l10n.close),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cellLabel = cell == CourtCell.right
        ? l10n.pickleballCourtRightCell
        : l10n.pickleballCourtLeftCell;
    final color = _cellColorOf(context, serving: isServing);
    // The serve moves smoothly between the two players; reduced motion snaps.
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200);
    final name = playerName;
    final index = playerIndex;
    if (name == null || index == null) {
      return Semantics(
        label: cellLabel,
        child: ColoredBox(color: color, child: const SizedBox.expand()),
      );
    }
    final shortName = abbreviateName(name);
    final person = _PersonLabel(name: shortName, avatarUrl: avatarUrl);
    final source = CourtDragSource(
      kind: CourtDragKind.player,
      team: team,
      playerIndex: index,
    );
    return Semantics(
      label: isServing
          ? '$cellLabel: $name, ${l10n.pickleballServing}'
          : isReceiving
          ? '$cellLabel: $name, ${l10n.racketReceive}'
          : '$cellLabel: $name',
      customSemanticsActions: {
        for (final entry in actions.entries)
          CustomSemanticsAction(label: entry.key): entry.value,
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap:
            onPick ??
            (actions.isEmpty ? null : () => _showActions(context, name)),
        child: AnimatedContainer(
          duration: motion,
          color: color,
          child: Stack(
            alignment: Alignment.center,
            children: [
              dragEnabled
                  ? CourtDraggable(
                      source: source,
                      feedback: Material(
                        type: MaterialType.transparency,
                        child: _PersonLabel(
                          name: shortName,
                          avatarUrl: avatarUrl,
                        ),
                      ),
                      // The whole cell is the grab area, not only the name.
                      child: SizedBox.expand(child: Center(child: person)),
                    )
                  : person,
              Positioned(
                // Clear of the screen edge, where a camera hole may sit.
                top: 0,
                right: 20,
                child: AnimatedSwitcher(
                  duration: motion,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(
                      scale: Tween<double>(
                        begin: 0.8,
                        end: 1,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: isServing
                      ? _ServeTag(
                          key: const ValueKey('serve-tag'),
                          team: team,
                          playerIndex: index,
                          serverNumber: serverNumber,
                          dragEnabled: dragEnabled,
                        )
                      : isReceiving
                      ? CourtCellTag(
                          key: const ValueKey('receive-tag'),
                          text: l10n.racketReceive,
                        )
                      : const SizedBox.shrink(key: ValueKey('no-serve-tag')),
                ),
              ),
              // Dashed outline around the receiver's cell.
              if (isReceiving)
                const Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(painter: CourtReceiveOutline()),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PersonLabel extends StatelessWidget {
  const _PersonLabel({required this.name, this.avatarUrl});

  final String name;

  /// Photo of the player; null or empty keeps the person icon.
  final String? avatarUrl;

  @override
  Widget build(BuildContext context) {
    final url = avatarUrl?.trim();
    final photo = url == null || url.isEmpty ? null : url;
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          DecoratedBox(
            // White ring keeps the photo sharp against the court colour.
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: CircleAvatar(
                radius: 20,
                backgroundColor: const Color(0xFFE9EEF7),
                foregroundImage: photo == null ? null : NetworkImage(photo),
                onForegroundImageError: photo == null ? null : (_, _) {},
                child: const Icon(Icons.person_rounded, color: courtNavy),
              ),
            ),
          ),
          Flexible(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: _inkOf(context),
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "SERVE n" tag of the server's cell. Long-press and drag it to hand the
/// ball to another player, like the ball of the portrait court.
class _ServeTag extends StatelessWidget {
  const _ServeTag({
    super.key,
    required this.team,
    required this.playerIndex,
    required this.serverNumber,
    required this.dragEnabled,
  });

  static const _feedbackSize = Size(144, 36);

  /// Hit area around the tag, like the ball of the portrait court.
  static const _hitSize = 48.0;

  final int team;
  final int playerIndex;
  final int? serverNumber;
  final bool dragEnabled;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final number = serverNumber;
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: _tagColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          const Icon(Icons.directions_run_rounded, size: 16, color: _ink),
          Text(
            number == null
                ? l10n.pickleballCourtServeTag
                : '${l10n.pickleballCourtServeTag} $number',
            style: const TextStyle(
              color: _ink,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
    final hit = ColoredBox(
      key: serveBallHitKey,
      color: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: _hitSize,
          minHeight: _hitSize,
        ),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Center(child: pill),
        ),
      ),
    );
    return Semantics(
      label: l10n.pickleballCourtBall,
      excludeSemantics: true,
      child: dragEnabled
          ? CourtDraggable(
              source: CourtDragSource(
                kind: CourtDragKind.ball,
                team: team,
                playerIndex: playerIndex,
              ),
              feedback: pill,
              feedbackSize: _feedbackSize,
              child: hit,
            )
          : hit,
    );
  }
}

/// Call, the two scores, ⇄ and "Set n". Shrinks as a whole when
/// the court is short.
class _MiddleColumn extends StatelessWidget {
  const _MiddleColumn({
    required this.scoreboard,
    required this.leftTeam,
    required this.rightTeam,
  });

  final CourtScoreboard scoreboard;
  final int leftTeam;
  final int rightTeam;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final call = scoreboard.callText;
    final setNumber = scoreboard.setNumber;
    final label =
        scoreboard.note ??
        scoreboard.setText ??
        (setNumber == null ? null : l10n.pickleballCourtSetNumber(setNumber));
    return ColoredBox(
      color: _middleOf(context),
      child: LayoutBuilder(
        builder: (context, constraints) => FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: constraints.maxWidth,
            height: math.max(constraints.maxHeight, _minMiddleHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _SetStrip(sets: scoreboard.sets, leftTeam: leftTeam),
                  ),
                  if (call != null) _CallText(call: call),
                  Row(
                    children: [
                      for (final (team, align) in [
                        (leftTeam, Alignment.centerLeft),
                        (rightTeam, Alignment.centerRight),
                      ])
                        Expanded(
                          child: Align(
                            alignment: align,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: _ScoreChip(
                                score: scoreboard.scoreOf(team),
                                text: scoreboard.scoreTextOf?.call(team),
                                isServing:
                                    scoreboard.layout.servingTeam == team,
                                motion: scoreboard.motion,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  _NoteText(text: label),
                  // A narrow middle shrinks the buttons rather than cut them.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _CourtControls(scoreboard: scoreboard),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The call read out before each serve (pickleball "4-2-1").
class _CallText extends StatelessWidget {
  const _CallText({required this.call});

  final String call;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Semantics(
      label: '${l10n.pickleballCourtCallLabel}: $call',
      excludeSemantics: true,
      child: Text(
        call,
        maxLines: 1,
        style: TextStyle(
          color: _inkOf(context),
          fontSize: 28,
          fontWeight: FontWeight.w800,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _NoteText extends StatelessWidget {
  const _NoteText({required this.text});

  final String? text;

  @override
  Widget build(BuildContext context) {
    final text = this.text;
    if (text == null) return const SizedBox(height: 18);
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(color: _mutedOf(context), fontSize: 13),
    );
  }
}

/// Sets in small boxes, the left team's number first: grey for a finished
/// set, black for the set being played.
class _SetStrip extends StatelessWidget {
  const _SetStrip({required this.sets, required this.leftTeam});

  final List<CourtSetScore> sets;
  final int leftTeam;

  @override
  Widget build(BuildContext context) {
    if (sets.isEmpty) return const SizedBox(height: 22);
    final dark = _isDark(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        for (final set in sets)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: set.current
                  ? (dark ? const Color(0xFFE5E7EB) : _ink)
                  : (dark ? const Color(0xFF1F2937) : _tagColor),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              leftTeam == 1
                  ? '${set.team1}-${set.team2}'
                  : '${set.team2}-${set.team1}',
              style: TextStyle(
                color: set.current
                    ? (dark ? _ink : Colors.white)
                    : _mutedOf(context),
                fontSize: 13,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
      ],
    );
  }
}

/// Undo, switch ends and redo under the scores (sideways court).
class _CourtControls extends StatelessWidget {
  const _CourtControls({required this.scoreboard});

  final CourtScoreboard scoreboard;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final menu = scoreboard.net.menu;
    final interactive = scoreboard.onScoreChange != null;
    final switchEnds = scoreboard.onSwitchEnds;
    final items = [
      if (interactive)
        _RoundControl(
          icon: Icons.undo_rounded,
          tooltip: l10n.pickleballCourtUndo,
          onPressed: menu.onUndo,
        ),
      if (switchEnds != null)
        _RoundControl(
          icon: Icons.swap_horiz_rounded,
          tooltip: l10n.pickleballCourtActionSwitchEnds,
          onPressed: switchEnds,
          size: _switchEndsSize,
          iconSize: 34,
        ),
      if (interactive && menu.showRedo)
        _RoundControl(
          icon: Icons.redo_rounded,
          tooltip: l10n.courtRedo,
          onPressed: menu.onRedo,
        ),
    ];
    if (items.isEmpty) return const SizedBox(height: _controlSize);
    return Row(mainAxisSize: MainAxisSize.min, spacing: 10, children: items);
  }
}

/// Upright phone: first team's score, the call with ⇅ and the set number, the
/// second team's score. Shrinks as a whole when the court is short.
class _MiddleBand extends StatelessWidget {
  const _MiddleBand({
    required this.scoreboard,
    required this.firstTeam,
    required this.secondTeam,
  });

  final CourtScoreboard scoreboard;
  final int firstTeam;
  final int secondTeam;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final call = scoreboard.callText;
    final setNumber = scoreboard.setNumber;
    final label =
        scoreboard.note ??
        scoreboard.setText ??
        (setNumber == null ? null : l10n.pickleballCourtSetNumber(setNumber));
    final switchEnds = scoreboard.onSwitchEnds;
    Widget score(int team, Alignment align) => Expanded(
      child: Align(
        alignment: align,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: _ScoreChip(
            score: scoreboard.scoreOf(team),
            text: scoreboard.scoreTextOf?.call(team),
            isServing: scoreboard.layout.servingTeam == team,
            motion: scoreboard.motion,
          ),
        ),
      ),
    );
    return ColoredBox(
      color: _middleOf(context),
      child: LayoutBuilder(
        builder: (context, constraints) => FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: constraints.maxWidth,
            height: math.max(constraints.maxHeight, _minBandHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                children: [
                  score(firstTeam, Alignment.centerLeft),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 4,
                    children: [
                      if (scoreboard.sets.isNotEmpty)
                        _SetStrip(sets: scoreboard.sets, leftTeam: firstTeam),
                      if (call != null) _CallText(call: call),
                      if (switchEnds != null)
                        _RoundControl(
                          icon: Icons.swap_vert_rounded,
                          tooltip: l10n.pickleballCourtActionSwitchEnds,
                          onPressed: switchEnds,
                        ),
                      if (label != null) _NoteText(text: label),
                    ],
                  ),
                  score(secondTeam, Alignment.centerRight),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScoreChip extends StatelessWidget {
  const _ScoreChip({
    required this.score,
    required this.isServing,
    required this.motion,
    this.text,
  });

  final int score;

  /// Shown instead of [score] when set (tennis game points).
  final String? text;
  final bool isServing;
  final Duration motion;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: isServing ? courtServingChipColor : null,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isServing ? courtBallColor : Colors.transparent,
          width: 2.5,
        ),
      ),
      child: AnimatedSwitcher(
        duration: motion,
        switchInCurve: Curves.easeOutBack,
        transitionBuilder: (child, animation) =>
            ScaleTransition(scale: animation, child: child),
        child: Text(
          text ?? '$score',
          key: ValueKey<String>(text ?? '$score'),
          style: TextStyle(
            color: context.colors.success,
            fontSize: 52,
            height: 1.1,
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

/// Clock, then + − of the left team, the serve button, and − + of the right
/// team. The serve button sits on the middle of the bar.
class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.leftTeam,
    required this.rightTeam,
    required this.scoreOf,
    required this.canRemovePoint,
    required this.lockReceiverPlus,
    required this.servingTeam,
    required this.onScoreChange,
    required this.onLoseServe,
    required this.loseServeChangesHand,
    required this.startedAt,
    required this.upright,
  });

  final int leftTeam;
  final int rightTeam;
  final int Function(int team) scoreOf;
  final bool Function(int team)? canRemovePoint;
  final bool lockReceiverPlus;
  final int? servingTeam;
  final void Function(int team, bool increment)? onScoreChange;
  final VoidCallback? onLoseServe;
  final bool loseServeChangesHand;
  final DateTime? startedAt;

  /// Upright phone: the buttons share the width instead of a fixed row.
  final bool upright;

  List<Widget> _teamButtons(
    AppLocalizations l10n,
    int team, {
    required bool plusFirst,
    double buttonWidth = 56,
    double buttonHeight = _controlSize,
    double iconSize = 28,
  }) {
    final change = onScoreChange;
    if (change == null) return const [];
    final accent = courtPaletteOf(team).accent;
    final plusEnabled = !lockReceiverPlus || servingTeam == team;
    final plus = _BarButton(
      tooltip: l10n.pickleballCourtAddPoint(team),
      color: accent,
      minWidth: buttonWidth,
      height: buttonHeight,
      onPressed: plusEnabled ? () => change(team, true) : null,
      child: Icon(Icons.add_rounded, color: Colors.white, size: iconSize),
    );
    final minus = _BarButton(
      tooltip: l10n.pickleballCourtRemovePoint(team),
      color: Color.lerp(accent, Colors.white, 0.3)!,
      minWidth: buttonWidth,
      height: buttonHeight,
      onPressed: (canRemovePoint?.call(team) ?? scoreOf(team) > 0)
          ? () => change(team, false)
          : null,
      child: Icon(Icons.remove_rounded, color: Colors.white, size: iconSize),
    );
    return plusFirst ? [plus, minus] : [minus, plus];
  }

  /// One button for the serving side losing the rally. Its name is its next
  /// step: "Switch server" (serve 1 -> 2) or "Change serve" (hand it over).
  /// Hidden for a viewer, who has no score buttons either.
  Widget? _serveButton(
    AppLocalizations l10n,
    double buttonWidth, {
    double buttonHeight = _controlSize,
    double fontSize = 15,
  }) {
    final lose = onLoseServe;
    if (lose == null || onScoreChange == null) return null;
    final label = loseServeChangesHand
        ? l10n.pickleballCourtSwitchServer
        : l10n.pickleballCourtChangeServe;
    return _BarButton(
      tooltip: label,
      color: _ink,
      minWidth: buttonWidth,
      height: buttonHeight,
      onPressed: lose,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Text(
          label,
          maxLines: 1,
          style: TextStyle(
            color: Colors.white,
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  /// Upright row: the two +/- pairs sit at the two edges, the serve button
  /// between them. Both pairs are as wide as each other, so it is centred.
  Widget _uprightRow(AppLocalizations l10n) {
    final serve = _serveButton(l10n, 48);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        spacing: 6,
        children: [
          ..._teamButtons(l10n, leftTeam, plusFirst: true, buttonWidth: 48),
          if (serve == null)
            const Spacer()
          else
            Expanded(
              child: Center(
                child: FittedBox(fit: BoxFit.scaleDown, child: serve),
              ),
            ),
          ..._teamButtons(l10n, rightTeam, plusFirst: false, buttonWidth: 48),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // Sideways phone: big buttons. The two +/- pairs are as wide as each
    // other, so the serve button sits in the middle of the bar.
    List<Widget> pair(int team, {required bool plusFirst}) {
      final buttons = _teamButtons(
        l10n,
        team,
        plusFirst: plusFirst,
        buttonWidth: _landscapePointWidth,
        buttonHeight: _landscapeBarHeight,
        iconSize: 36,
      );
      if (buttons.isEmpty) return const [];
      return [
        Row(mainAxisSize: MainAxisSize.min, spacing: 10, children: buttons),
      ];
    }

    final controls = <Widget>[
      ...pair(leftTeam, plusFirst: true),
      if (onScoreChange != null)
        _serveButton(
              l10n,
              _landscapeServeWidth,
              buttonHeight: _landscapeBarHeight,
              fontSize: 20,
            ) ??
            const SizedBox(width: 24),
      ...pair(rightTeam, plusFirst: false),
    ];
    final start = startedAt;
    if (controls.isEmpty && start == null) return const SizedBox(height: 8);
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 28,
      children: controls,
    );
    if (upright) {
      return SizedBox(height: 64, child: _uprightRow(l10n));
    }
    return SizedBox(
      height: _landscapeBarRowHeight,
      child: LayoutBuilder(
        builder: (context, constraints) => FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: math.max(constraints.maxWidth, _minBarWidth),
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 16),
                      child: start == null
                          ? null
                          : FittedBox(
                              fit: BoxFit.scaleDown,
                              child: _ElapsedClock(startedAt: start),
                            ),
                    ),
                  ),
                ),
                row,
                const Expanded(child: SizedBox.shrink()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Rectangular bar button: 44dp tall, drawn on a [Material] so the ripple shows.
class _BarButton extends StatelessWidget {
  const _BarButton({
    required this.tooltip,
    required this.color,
    required this.onPressed,
    required this.child,
    this.minWidth = 56,
    this.height = _controlSize,
  });

  final String tooltip;
  final Color color;
  final VoidCallback? onPressed;
  final Widget child;
  final double minWidth;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: onPressed == null ? color.withValues(alpha: 0.3) : color,
        borderRadius: BorderRadius.circular(6),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: minWidth, minHeight: height),
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}

/// Time since the match started, ticking once a second.
class _ElapsedClock extends StatefulWidget {
  const _ElapsedClock({required this.startedAt});

  final DateTime startedAt;

  @override
  State<_ElapsedClock> createState() => _ElapsedClockState();
}

class _ElapsedClockState extends State<_ElapsedClock> {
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

  static String _two(int value) => value.toString().padLeft(2, '0');

  String get _text {
    final elapsed = DateTime.now().difference(widget.startedAt);
    final safe = elapsed.isNegative ? Duration.zero : elapsed;
    final minutes = _two(safe.inMinutes % 60);
    final seconds = _two(safe.inSeconds % 60);
    return safe.inHours > 0
        ? '${safe.inHours}:$minutes:$seconds'
        : '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        const Icon(Icons.timer_outlined, color: _ink, size: 26),
        Text(
          _text,
          style: const TextStyle(
            color: _ink,
            fontSize: 22,
            fontWeight: FontWeight.w800,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
