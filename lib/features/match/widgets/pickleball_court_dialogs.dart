import 'package:app_quanly_giaidau/core/participants/match_side_players.dart';
import 'package:app_quanly_giaidau/domain/services/sport_rule_service.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_notifier.dart';
import 'package:app_quanly_giaidau/features/match/notifiers/score_panel_state.dart';
import 'package:app_quanly_giaidau/features/match/widgets/pickleball_court_palette.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:app_quanly_giaidau/providers/match_control_notifier.dart';
import 'package:app_quanly_giaidau/providers/query_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Reason for an exception result. Every keystroke goes to the score panel so
/// the dialog buttons and the saved result see the same text.
class _OverrideReasonField extends ConsumerStatefulWidget {
  const _OverrideReasonField({required this.params});

  final MatchControlParams params;

  @override
  ConsumerState<_OverrideReasonField> createState() =>
      _OverrideReasonFieldState();
}

class _OverrideReasonFieldState extends ConsumerState<_OverrideReasonField> {
  late final TextEditingController _controller = TextEditingController(
    text: ref.read(scorePanelNotifierProvider(widget.params)).overrideReason,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return TextField(
      controller: _controller,
      autofocus: true,
      onChanged: (value) => ref
          .read(scorePanelNotifierProvider(widget.params).notifier)
          .setOverride(true, value),
      decoration: InputDecoration(
        hintText: l10n.officialScore_overrideReasonHint,
        isDense: true,
      ),
    );
  }
}

/// True when an exception result is on but its reason is still empty.
bool _reasonMissing(ScorePanelState state) =>
    !state.isOpenScoring &&
    state.overrideEnabled &&
    state.overrideReason.trim().isEmpty;

bool _needsReason(ScorePanelState state) =>
    !state.isOpenScoring && state.overrideEnabled;

/// Label of a pickleball scoring rule: Side-out or Rally.
String pickleballScoringLabel(AppLocalizations l10n, SportScoringModel model) =>
    model == SportScoringModel.pickleballSideOut
    ? l10n.divisionEditorSideOutScoring
    : l10n.divisionEditorRallyScoring;

/// Picks the scoring rule of a Lite pickleball match. Pops the rule tapped;
/// the one in use is ticked.
class PickleballScoringDialog extends StatelessWidget {
  const PickleballScoringDialog({super.key, required this.current});

  final SportScoringModel current;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SimpleDialog(
      title: Text(l10n.pickleballScoringMenu),
      children: [
        for (final model in const [
          SportScoringModel.pickleballSideOut,
          SportScoringModel.rallyPointSet,
        ])
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, model),
            child: Row(
              children: [
                Expanded(child: Text(pickleballScoringLabel(l10n, model))),
                if (model == current) const Icon(Icons.check_rounded, size: 18),
              ],
            ),
          ),
      ],
    );
  }
}

/// Confirms finishing the current set. Pops `true` on confirm.
class FinishSetDialog extends ConsumerWidget {
  const FinishSetDialog({
    super.key,
    required this.params,
    required this.message,
  });

  final MatchControlParams params;
  final String message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(scorePanelNotifierProvider(params));
    return AlertDialog(
      scrollable: true,
      title: Text(l10n.matchFinishSet),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(message),
          if (_needsReason(state)) ...[
            const SizedBox(height: 12),
            _OverrideReasonField(params: params),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.matchCancel),
        ),
        FilledButton(
          onPressed: _reasonMissing(state)
              ? null
              : () => Navigator.pop(context, true),
          child: Text(l10n.matchConfirm),
        ),
      ],
    );
  }
}

/// Picks the winning team. Pops the team (1 or 2) the referee taps. A team
/// that cannot win yet is locked, with a line saying why.
class PickWinnerDialog extends ConsumerWidget {
  const PickWinnerDialog({super.key, required this.params});

  final MatchControlParams params;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(scorePanelNotifierProvider(params));
    final notifier = ref.read(scorePanelNotifierProvider(params).notifier);
    final match = ref.watch(singleMatchProvider(params)).value;
    final missingReason = _reasonMissing(state);
    final canWin = {1: notifier.canCompleteAs(1), 2: notifier.canCompleteAs(2)};
    final nobodyCanWin = !canWin[1]! && !canWin[2]!;

    Widget teamButton(int team, Color color) {
      final label = match == null ? '$team' : matchSideLabel(match, team);
      return FilledButton(
        onPressed: canWin[team]! && !missingReason
            ? () => Navigator.pop(context, team)
            : null,
        style: FilledButton.styleFrom(
          backgroundColor: color,
          minimumSize: const Size.fromHeight(52),
        ),
        child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      );
    }

    return AlertDialog(
      scrollable: true,
      title: Text(l10n.pickleballCourtPickWinner),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          if (_needsReason(state)) _OverrideReasonField(params: params),
          teamButton(1, courtTeam1.accent),
          teamButton(2, courtTeam2.accent),
          if (nobodyCanWin)
            Text(
              l10n.scorePanel_matchNotReady,
              style: Theme.of(context).textTheme.bodySmall,
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.matchCancel),
        ),
      ],
    );
  }
}

/// KẾT THÚC for pickleball: an END SET card and an END MATCH card side by
/// side (stacked on a narrow screen). A card that cannot be used yet is greyed
/// with a short reason. Pops 0 to end the set, or the winning team (1 or 2).
class PickleballEndDialog extends ConsumerWidget {
  const PickleballEndDialog({super.key, required this.params});

  final MatchControlParams params;

  /// Below this screen width the two cards stack.
  static const _sideBySideWidth = 560.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(scorePanelNotifierProvider(params));
    final notifier = ref.read(scorePanelNotifierProvider(params).notifier);
    final match = ref.watch(singleMatchProvider(params)).value;
    final locked = state.isSubmitting || _reasonMissing(state);
    final rally = state.rally ?? const RallySetState();
    final setNumber = state.finishedSets.length + 1;
    final setBlocked = rally.currentP1 == 0 && rally.currentP2 == 0
        ? l10n.pickleballEndNoPoints
        : rally.currentP1 == rally.currentP2
        ? l10n.pickleballEndTied
        : notifier.finishSetConfirmMessage() == null
        ? l10n.scorePanel_matchNotReady
        : null;
    final winners = [
      for (final team in const [1, 2])
        if (notifier.canCompleteAs(team)) team,
    ];

    final setCard = _EndCard(
      title: l10n.pickleballEndSetTitle(setNumber),
      line: l10n.pickleballEndSetScore(
        setNumber,
        rally.currentP1,
        rally.currentP2,
      ),
      blockedBy: setBlocked,
      buttons: [
        _EndButton(
          label: l10n.courtEndMatchConfirm,
          color: const Color(0xFF16A34A),
          onPressed: locked ? null : () => Navigator.pop(context, 0),
        ),
      ],
    );
    final matchCard = _EndCard(
      title: l10n.pickleballEndMatchTitle,
      line: [
        for (final set in state.finishedSets)
          if (set.isFinished) '${set.score1}-${set.score2}',
      ].join(', '),
      blockedBy: winners.isEmpty ? l10n.scorePanel_matchNotReady : null,
      buttons: [
        for (final team in winners)
          _EndButton(
            label: match == null ? '$team' : matchSideLabel(match, team),
            color: courtPaletteOf(team).accent,
            onPressed: locked ? null : () => Navigator.pop(context, team),
          ),
      ],
    );

    return AlertDialog(
      scrollable: true,
      titlePadding: const EdgeInsets.fromLTRB(24, 12, 8, 0),
      title: Row(
        children: [
          const SizedBox(width: 40),
          Expanded(
            child: Text(
              l10n.pickleballCourtEnd.toUpperCase(),
              textAlign: TextAlign.center,
            ),
          ),
          IconButton(
            tooltip: l10n.close,
            icon: const Icon(Icons.close_rounded),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
      // AlertDialog sizes its content by intrinsic width, so the screen width
      // (not a LayoutBuilder) decides side by side or stacked.
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          if (_needsReason(state)) _OverrideReasonField(params: params),
          if (MediaQuery.sizeOf(context).width >= _sideBySideWidth)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  Expanded(child: setCard),
                  Expanded(child: matchCard),
                ],
              ),
            )
          else ...[
            setCard,
            matchCard,
          ],
        ],
      ),
    );
  }
}

/// One card of the END popup: what the action does, then its buttons, or a
/// greyed card with the reason it cannot be used yet.
class _EndCard extends StatelessWidget {
  const _EndCard({
    required this.title,
    required this.line,
    required this.blockedBy,
    required this.buttons,
  });

  final String title;
  final String line;

  /// Why the card is greyed; null when it can be used.
  final String? blockedBy;
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final blockedBy = this.blockedBy;
    return Opacity(
      opacity: blockedBy == null ? 1 : 0.5,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: theme.dividerColor),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
              if (line.isNotEmpty) Text(line, textAlign: TextAlign.center),
              if (blockedBy != null)
                Text(
                  blockedBy,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                )
              else
                Row(
                  spacing: 8,
                  children: [for (final b in buttons) Expanded(child: b)],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EndButton extends StatelessWidget {
  const _EndButton({
    required this.label,
    required this.color,
    required this.onPressed,
  });

  final String label;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
    );
  }
}

/// Asks for the reason right when the exception switch is turned on, so the
/// referee is never left with a switch on and nowhere to type. Pops `true` on
/// confirm; the caller switches override back off otherwise.
class OverrideReasonDialog extends ConsumerWidget {
  const OverrideReasonDialog({super.key, required this.params});

  final MatchControlParams params;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(scorePanelNotifierProvider(params));
    return AlertDialog(
      scrollable: true,
      title: Text(l10n.matchOverrideLabel),
      content: _OverrideReasonField(params: params),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.matchCancel),
        ),
        FilledButton(
          onPressed: state.overrideReason.trim().isEmpty
              ? null
              : () => Navigator.pop(context, true),
          child: Text(l10n.matchConfirm),
        ),
      ],
    );
  }
}
