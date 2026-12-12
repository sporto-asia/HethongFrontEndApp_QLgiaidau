import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/features/match/widgets/pickleball_court_palette.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

const _iconButtonSize = 44.0;
const _finishColor = Color(0xFF16A34A);

/// The "Scoring rule" item of the ⋯ menu (Lite pickleball only).
class CourtScoringMenu {
  const CourtScoringMenu({required this.currentLabel, this.onTap});

  /// The rule in use, shown under the item while it can be changed.
  final String currentLabel;

  /// Null while the rule cannot be changed (the match already has points).
  final VoidCallback? onTap;
}

/// Actions of the ⋯ menu; a null callback hides (or disables) its item.
class CourtMenuActions {
  const CourtMenuActions({
    this.onSwitchEnds,
    this.onUndo,
    this.onRedo,
    this.showRedo = false,
    this.onRestoreAutomatic,
    this.onToggleAutoSwitch,
    this.autoSwitchEnds = true,
    this.onToggleOverride,
    this.overrideEnabled = false,
    this.onForceWin,
    this.scoring,
    this.onPickServer,
    this.onSetDeuce,
    this.deuceAdvantage = false,
  });

  /// Tennis: the 40-40 rule (golden point or advantage); null hides it.
  final ValueChanged<bool>? onSetDeuce;

  /// The 40-40 rule in play is advantage (else golden point).
  final bool deuceAdvantage;

  /// Tennis / badminton: the next tap on a player corrects who serves.
  final VoidCallback? onPickServer;

  final VoidCallback? onSwitchEnds;
  final VoidCallback? onUndo;

  /// Badminton / tennis only: brings back what Undo took back. [showRedo]
  /// draws it (greyed while [onRedo] is null); pickleball has no redo.
  final VoidCallback? onRedo;
  final bool showRedo;
  final VoidCallback? onRestoreAutomatic;
  final VoidCallback? onToggleAutoSwitch;
  final bool autoSwitchEnds;

  /// Null in Lite: there is no exception there, so the item is not drawn.
  final VoidCallback? onToggleOverride;
  final bool overrideEnabled;

  /// Null when the caller offers no quick-win action.
  final VoidCallback? onForceWin;

  /// Null outside Lite: the item is not drawn.
  final CourtScoringMenu? scoring;

  bool get hasAny =>
      scoring != null ||
      onSwitchEnds != null ||
      onUndo != null ||
      onRestoreAutomatic != null ||
      onToggleAutoSwitch != null ||
      onToggleOverride != null ||
      onForceWin != null ||
      onPickServer != null ||
      onSetDeuce != null;
}

/// Icon controls drawn on the net: ⋯, finish set, winner cup.
class CourtNetActions {
  const CourtNetActions({
    this.menu = const CourtMenuActions(),
    this.onFinishSet,
    this.finishSetEnabled = true,
    this.onPickWinner,
    this.pickWinnerEnabled = true,
    this.onToggleTiebreak,
    this.showTiebreak = false,
    this.tiebreakOn = false,
    this.onEndMatch,
  });

  final CourtMenuActions menu;

  /// KẾT THÚC opens this one-step end of the match instead of the
  /// finish-set / pick-winner choice; null keeps that choice.
  final VoidCallback? onEndMatch;
  final VoidCallback? onFinishSet;
  final bool finishSetEnabled;
  final VoidCallback? onPickWinner;
  final bool pickWinnerEnabled;

  /// Tennis only: the Tiebreak switch on the top row. [showTiebreak] draws it
  /// (greyed while [onToggleTiebreak] is null); [tiebreakOn] fills it.
  final VoidCallback? onToggleTiebreak;
  final bool showTiebreak;
  final bool tiebreakOn;
}

enum _MenuItem {
  switchEnds,
  undo,
  redo,
  restore,
  autoSwitch,
  override,
  forceWin,
  scoring,
  pickServer,
  deuceGolden,
  deuceAdvantage,
}

/// The ⋯ button and its popup menu.
class CourtMenuButton extends StatelessWidget {
  const CourtMenuButton({super.key, required this.actions});

  final CourtMenuActions actions;

  PopupMenuItem<_MenuItem> _item(
    _MenuItem value,
    IconData icon,
    String label, {
    required bool enabled,
    bool? checked,
    Color? color,
    String? subtitle,
  }) {
    return PopupMenuItem<_MenuItem>(
      value: value,
      enabled: enabled,
      child: Row(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: subtitle == null
                ? Text(label, style: TextStyle(color: color))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: TextStyle(color: color)),
                      Text(subtitle, style: const TextStyle(fontSize: 12)),
                    ],
                  ),
          ),
          if (checked ?? false)
            const Icon(Icons.check_rounded, size: 18, color: _finishColor),
        ],
      ),
    );
  }

  void _run(_MenuItem item) {
    switch (item) {
      case _MenuItem.switchEnds:
        actions.onSwitchEnds?.call();
      case _MenuItem.undo:
        actions.onUndo?.call();
      case _MenuItem.redo:
        actions.onRedo?.call();
      case _MenuItem.restore:
        actions.onRestoreAutomatic?.call();
      case _MenuItem.autoSwitch:
        actions.onToggleAutoSwitch?.call();
      case _MenuItem.override:
        actions.onToggleOverride?.call();
      case _MenuItem.forceWin:
        actions.onForceWin?.call();
      case _MenuItem.scoring:
        actions.scoring?.onTap?.call();
      case _MenuItem.pickServer:
        actions.onPickServer?.call();
      case _MenuItem.deuceGolden:
        actions.onSetDeuce?.call(false);
      case _MenuItem.deuceAdvantage:
        actions.onSetDeuce?.call(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return PopupMenuButton<_MenuItem>(
      tooltip: l10n.pickleballCourtMenu,
      padding: EdgeInsets.zero,
      onSelected: _run,
      itemBuilder: (_) => [
        _item(
          _MenuItem.switchEnds,
          Icons.swap_vert_rounded,
          l10n.pickleballCourtActionSwitchEnds,
          enabled: actions.onSwitchEnds != null,
        ),
        _item(
          _MenuItem.undo,
          Icons.undo_rounded,
          l10n.pickleballCourtUndo,
          enabled: actions.onUndo != null,
        ),
        if (actions.showRedo)
          _item(
            _MenuItem.redo,
            Icons.redo_rounded,
            l10n.courtRedo,
            enabled: actions.onRedo != null,
          ),
        _item(
          _MenuItem.restore,
          Icons.restart_alt_rounded,
          l10n.pickleballCourtRestoreAutomatic,
          enabled: actions.onRestoreAutomatic != null,
        ),
        _item(
          _MenuItem.autoSwitch,
          Icons.swap_horiz_rounded,
          l10n.pickleballCourtAutoSwitch,
          enabled: actions.onToggleAutoSwitch != null,
          checked: actions.autoSwitchEnds,
        ),
        if (actions.onPickServer != null)
          _item(
            _MenuItem.pickServer,
            Icons.sports_tennis_rounded,
            l10n.racketPickServer,
            enabled: true,
          ),
        if (actions.onToggleOverride != null)
          _item(
            _MenuItem.override,
            Icons.rule_rounded,
            l10n.matchOverrideLabel,
            enabled: true,
            checked: actions.overrideEnabled,
          ),
        if (actions.scoring case final scoring?)
          _item(
            _MenuItem.scoring,
            Icons.sports_score_rounded,
            l10n.pickleballScoringMenu,
            enabled: scoring.onTap != null,
            subtitle: scoring.onTap == null
                ? l10n.pickleballScoringLocked
                : scoring.currentLabel,
          ),
        if (actions.onSetDeuce != null) ...[
          const PopupMenuDivider(),
          PopupMenuItem<_MenuItem>(
            enabled: false,
            height: 32,
            child: Text(l10n.liveDeuceRuleTitle),
          ),
          _item(
            _MenuItem.deuceGolden,
            Icons.bolt_rounded,
            l10n.liveDeuceRuleGolden,
            enabled: true,
            checked: !actions.deuceAdvantage,
          ),
          _item(
            _MenuItem.deuceAdvantage,
            Icons.balance_rounded,
            l10n.liveDeuceRuleAdvantage,
            enabled: true,
            checked: actions.deuceAdvantage,
          ),
        ],
        if (actions.onForceWin != null)
          _item(
            _MenuItem.forceWin,
            Icons.flag_rounded,
            l10n.matchForceWin,
            enabled: true,
            color: context.colors.error,
          ),
      ],
      child: Container(
        width: _iconButtonSize,
        height: _iconButtonSize,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: const [
            BoxShadow(
              color: Colors.black38,
              blurRadius: 3,
              offset: Offset(0, 1),
            ),
          ],
        ),
        child: const Icon(Icons.more_horiz_rounded, color: courtNavy),
      ),
    );
  }
}
