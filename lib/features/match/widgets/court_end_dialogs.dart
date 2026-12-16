import 'package:app_quanly_giaidau/features/match/widgets/pickleball_court_palette.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Height of the big choice buttons: hard to miss, far apart.
const _bigButtonHeight = 64.0;

/// 40-40 in tennis: the referee picks how the point just won counts. Pops
/// false (golden point: the game ends), true (advantage) or null (cancel).
class DeuceChoiceDialog extends StatelessWidget {
  const DeuceChoiceDialog({
    super.key,
    required this.team,
    required this.teamName,
  });

  /// Team (1 or 2) that won the point; its colour fills "End game".
  final int team;
  final String teamName;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      scrollable: true,
      title: Text(l10n.courtDeuceTitle(teamName), textAlign: TextAlign.center),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Text(l10n.courtDeucePick),
          Row(
            spacing: 16,
            children: [
              _BigChoice(
                label: l10n.courtDeuceGolden,
                hint: l10n.courtDeuceGoldenHint(teamName),
                color: courtPaletteOf(team).accent,
                onTap: () => Navigator.pop(context, false),
              ),
              _BigChoice(
                label: l10n.courtDeuceAdvantage,
                hint: l10n.courtDeuceAdvantageHint,
                color: const Color(0xFF334155),
                onTap: () => Navigator.pop(context, true),
              ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.courtCancelNoPoint),
        ),
      ],
    );
  }
}

/// KẾT THÚC: end the set being played and go on to the next one, or end the
/// whole match at the score shown (one confirm; tied sets: a button per team).
/// Pops 0 for "end the set", the winning team, or null.
class EndMatchDialog extends StatelessWidget {
  const EndMatchDialog({
    super.key,
    required this.winner,
    required this.names,
    required this.setsWon,
    required this.setScores,
    this.canFinishSet = false,
    this.setNumber = 1,
  });

  /// Team ahead in sets, 0 when tied.
  final int winner;
  final List<String> names;

  /// "2-1" from the winner's side (tied: either side).
  final String setsWon;

  /// "6-3, 4-6, 6-4"; empty when no set has a score yet.
  final String setScores;
  final bool canFinishSet;

  /// Number of the set being played.
  final int setNumber;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final detail = setScores.isEmpty ? '' : ' ($setScores)';
    final choices = winner == 0
        ? [
            for (final team in const [1, 2])
              _BigChoice(
                label: names[team - 1],
                color: courtPaletteOf(team).accent,
                onTap: () => Navigator.pop(context, team),
              ),
          ]
        : [
            _BigChoice(
              label: l10n.courtEndMatchConfirm,
              color: const Color(0xFF16A34A),
              onTap: () => Navigator.pop(context, winner),
            ),
          ];
    // No game yet: there is no result to save, so no winner can be picked.
    final noScore = setScores.isEmpty;
    return AlertDialog(
      scrollable: true,
      title: Text(l10n.courtEndChooseTitle, textAlign: TextAlign.center),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          FilledButton(
            onPressed: canFinishSet ? () => Navigator.pop(context, 0) : null,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF334155),
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              l10n.courtEndSetNext(setNumber, setNumber + 1),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
          ),
          if (!canFinishSet && !noScore)
            Text(l10n.courtEndSetNeedsGame, textAlign: TextAlign.center),
          const Divider(height: 8),
          Text(
            l10n.courtEndMatchTitle,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          if (noScore)
            Text(l10n.courtEndMatchNoScore, textAlign: TextAlign.center)
          else ...[
            Text(
              winner == 0
                  ? l10n.courtEndMatchTied(setsWon) + detail
                  : l10n.courtEndMatchWinner(names[winner - 1], setsWon) +
                        detail,
              textAlign: TextAlign.center,
            ),
            Row(spacing: 16, children: choices),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.close),
        ),
      ],
    );
  }
}

/// A tie-break just won: end the set and start the next one, or only the
/// game (play goes on in this set). Pops true for the next set.
class TiebreakDoneDialog extends StatelessWidget {
  const TiebreakDoneDialog({
    super.key,
    required this.teamName,
    required this.setNumber,
  });

  final String teamName;

  /// Number of the set being played.
  final int setNumber;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(
        l10n.courtTiebreakWon(teamName),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.courtTiebreakKeepSet),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(l10n.courtEndSetNext(setNumber, setNumber + 1)),
        ),
      ],
    );
  }
}

class _BigChoice extends StatelessWidget {
  const _BigChoice({
    required this.label,
    required this.color,
    required this.onTap,
    this.hint,
  });

  final String label;
  final String? hint;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hint = this.hint;
    return Expanded(
      child: FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(_bigButtonHeight),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
            if (hint != null)
              Text(
                hint,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11),
              ),
          ],
        ),
      ),
    );
  }
}
