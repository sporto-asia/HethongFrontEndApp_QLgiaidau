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

/// One card of the KẾT THÚC dialog: what it does, or why it cannot.
typedef CourtEndCard = ({String text, bool enabled});

/// KẾT THÚC: three cards side by side, end the game, end the set (the next
/// one starts) or end the match. A card that cannot act says why and has no
/// button; ending the match takes a second tap. Pops [pickGame], [pickSet],
/// the winning team (1 or 2) or null.
class CourtEndDialog extends StatefulWidget {
  const CourtEndDialog({
    super.key,
    required this.names,
    this.game,
    required this.set,
    required this.match,
    this.offerTiebreak = false,
  });

  static const pickGame = -1;
  static const pickSet = 0;
  static const pickTiebreak = -2;

  /// The set is tied: its card offers a tie-break to decide it.
  final bool offerTiebreak;

  final List<String> names;

  /// Null hides the card (the sport has no games).
  final CourtEndCard? game;
  final ({int number, String text, bool enabled}) set;

  /// [winner] 0 while enabled: one button per team.
  final ({String text, bool enabled, int winner}) match;

  @override
  State<CourtEndDialog> createState() => _CourtEndDialogState();
}

class _CourtEndDialogState extends State<CourtEndDialog> {
  /// Team whose match button was tapped once; a second tap confirms.
  int? _armed;

  void _tapMatch(int team) {
    if (_armed == team) return Navigator.pop(context, team);
    setState(() => _armed = team);
  }

  List<Widget> _matchButtons(AppLocalizations l10n) {
    final match = widget.match;
    if (!match.enabled) return const [];
    return [
      for (final team in match.winner == 0 ? const [1, 2] : [match.winner])
        _CardButton(
          id: 'court-end-match-$team',
          label: _armed == team
              ? l10n.courtEndTapAgain
              : (match.winner == 0
                    ? widget.names[team - 1]
                    : l10n.courtEndMatchConfirm),
          color: _armed == team
              ? const Color(0xFFB91C1C)
              : (match.winner == 0
                    ? courtPaletteOf(team).accent
                    : const Color(0xFF16A34A)),
          onTap: () => _tapMatch(team),
        ),
    ];
  }

  List<Widget> _cards(AppLocalizations l10n) {
    final game = widget.game;
    final set = widget.set;
    return [
      if (game != null)
        _EndCard(
          title: l10n.courtEndGame,
          card: game,
          button: _CardButton(
            id: 'court-end-game',
            label: l10n.courtEndMatchConfirm,
            color: const Color(0xFF0F766E),
            onTap: () => Navigator.pop(context, CourtEndDialog.pickGame),
          ),
        ),
      _EndCard(
        title: l10n.courtEndSet(set.number),
        card: (text: set.text, enabled: set.enabled),
        button: _CardButton(
          id: 'court-end-set',
          label: l10n.courtEndMatchConfirm,
          color: const Color(0xFF334155),
          onTap: () => Navigator.pop(context, CourtEndDialog.pickSet),
        ),
        fallback: widget.offerTiebreak
            ? _CardButton(
                id: 'court-end-tiebreak',
                label: l10n.courtEndPlayTiebreak,
                color: const Color(0xFFB45309),
                onTap: () =>
                    Navigator.pop(context, CourtEndDialog.pickTiebreak),
              )
            : null,
      ),
      _EndCard(
        title: l10n.courtEndMatch,
        card: (text: widget.match.text, enabled: widget.match.enabled),
        buttons: _matchButtons(l10n),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cards = _cards(l10n);
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 4, 4, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.courtEndTitle,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.close,
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: LayoutBuilder(
                  builder: (context, box) => box.maxWidth >= 520
                      ? IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: 10,
                            children: [
                              for (final card in cards) Expanded(child: card),
                            ],
                          ),
                        )
                      : Column(spacing: 8, children: cards),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A card: title, what it does (or why it cannot), its buttons at the
/// bottom. Disabled: greyed, no button.
class _EndCard extends StatelessWidget {
  const _EndCard({
    required this.title,
    required this.card,
    this.button,
    this.buttons = const [],
    this.fallback,
  });

  final String title;
  final CourtEndCard card;
  final Widget? button;
  final List<Widget> buttons;

  /// Shown instead when the card cannot act (a way to unblock it).
  final Widget? fallback;

  @override
  Widget build(BuildContext context) {
    final button = this.button;
    final actions = card.enabled ? [?button, ...buttons] : [?fallback];
    final grey = Theme.of(context).disabledColor;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        border: Border.all(
          color: card.enabled ? Colors.black26 : Colors.black12,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            spacing: 4,
            children: [
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: card.enabled ? null : grey,
                ),
              ),
              Text(
                card.text,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: card.enabled ? null : grey,
                ),
              ),
            ],
          ),
          if (actions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Column(spacing: 6, children: actions),
            ),
        ],
      ),
    );
  }
}

class _CardButton extends StatelessWidget {
  const _CardButton({
    required this.id,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String id;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      key: ValueKey(id),
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
      ),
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
