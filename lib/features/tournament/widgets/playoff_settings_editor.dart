import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/features/bracket/utils/playoff_odd_entry.dart';
import 'package:app_quanly_giaidau/features/tournament/widgets/lavish_kit.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Choices while the field size is unknown (new division); the Backend checks
/// parity when the bracket is built (Web `ANY_GROUP_COUNTS`).
const _anyGroupCounts = [1, 2, 3, 4, 5, 6, 7, 8];

/// Settings of a PLAYOFF division: final format (Web
/// `DivisionRoundRulesSection`) and the "Đội lẻ" row (Web
/// `PlayoffOddEntryField`).
class PlayoffSettingsEditor extends StatelessWidget {
  const PlayoffSettingsEditor({
    super.key,
    required this.finalBestOf,
    required this.oddEntry,
    required this.teamCount,
    required this.enabled,
    required this.onFinalBestOfChanged,
    required this.onOddEntryChanged,
  });

  /// 1 or 3.
  final int finalBestOf;
  final OddEntryDraft oddEntry;

  /// Teams in the division now (0 = unknown).
  final int teamCount;
  final bool enabled;
  final ValueChanged<int> onFinalBestOfChanged;
  final ValueChanged<OddEntryDraft> onOddEntryChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final title = Theme.of(context).textTheme.titleSmall?.copyWith(
      fontWeight: FontWeight.w700,
      color: context.colors.textPrimary,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.bang3FinalFormat, style: title),
        const SizedBox(height: 6),
        DropdownButtonFormField<int>(
          key: const ValueKey('playoff-final-format'),
          initialValue: finalBestOf,
          isExpanded: true,
          decoration: _decoration(context, helper: l10n.bang3FinalFormatHelp),
          items: [
            DropdownMenuItem(value: 1, child: Text(l10n.bang3FinalOne)),
            DropdownMenuItem(value: 3, child: Text(l10n.bang3FinalBestOfThree)),
          ],
          onChanged: enabled
              ? (v) => onFinalBestOfChanged(v == 3 ? 3 : 1)
              : null,
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            Text(l10n.bang3OddEntry, style: title),
            Text(l10n.bang3OddHint, style: _hint(context)),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final (group, label) in [
              (false, l10n.bang3OddLegacy),
              (true, l10n.bang3OddGroup),
            ]) ...[
              if (group) const SizedBox(width: 8),
              Expanded(
                child: LavishChoiceTile(
                  key: ValueKey('odd-entry-mode-${group ? 'GROUP' : 'LEGACY'}'),
                  label: label,
                  selected: oddEntry.group == group,
                  onPressed: enabled
                      ? () => onOddEntryChanged(
                          selectOddEntryMode(
                            oddEntry,
                            group: group,
                            teams: teamCount,
                          ),
                        )
                      : null,
                ),
              ),
            ],
          ],
        ),
        if (oddEntry.group) ..._groupSettings(context, l10n),
      ],
    );
  }

  List<Widget> _groupSettings(BuildContext context, AppLocalizations l10n) {
    final valid = validGroupCounts(teamCount);
    final countFits = valid.contains(oddEntry.groups);
    final base = teamCount >= 3 ? valid : _anyGroupCounts;
    final choices = {...base, oddEntry.groups}.toList()..sort();
    final suggestion = suggestOddGroup(teamCount, oddEntry.legs);
    final isSuggested =
        suggestion != null &&
        suggestion.groups == oddEntry.groups &&
        suggestion.first == oddEntry.first &&
        suggestion.second == oddEntry.second;
    final plan = countFits
        ? planOddGroup(
            teamCount,
            oddEntry.groups,
            oddEntry.first,
            oddEntry.second,
            oddEntry.legs,
          )
        : null;
    return [
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: _select<int>(
              context,
              key: 'odd-entry-groups',
              label: l10n.bang3OddGroups,
              value: oddEntry.groups,
              items: [for (final n in choices) (n, '$n')],
              onChanged: (v) => onOddEntryChanged(oddEntry.copyWith(groups: v)),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: _secondSelect(context, l10n)),
        ],
      ),
      const SizedBox(height: 6),
      // Rank 1 always goes straight in (business rule); only rank 2 is a choice.
      Text(
        '${l10n.bang3OddFirst}: ${l10n.bang3OddKnockout}',
        style: _hint(context),
      ),
      if (isSuggested || suggestion != null) ...[
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerLeft,
          child: isSuggested
              ? _suggestedBadge(context, l10n)
              : TextButton(
                  key: const ValueKey('odd-entry-use-suggestion'),
                  onPressed: enabled
                      ? () => onOddEntryChanged(
                          oddEntry.copyWith(
                            groups: suggestion.groups,
                            first: suggestion.first,
                            second: suggestion.second,
                          ),
                        )
                      : null,
                  child: Text(l10n.bang3OddUseSuggestion),
                ),
        ),
      ],
      const SizedBox(height: 10),
      Text(l10n.bang3OddLegs, style: _hint(context)),
      const SizedBox(height: 6),
      Row(
        children: [
          for (final (legs, label) in [
            (1, l10n.bang3OddLegsOne),
            (2, l10n.bang3OddLegsTwo),
          ]) ...[
            if (legs == 2) const SizedBox(width: 8),
            Expanded(
              child: LavishChoiceTile(
                key: ValueKey('odd-entry-legs-$legs'),
                label: label,
                selected: oddEntry.legs == legs,
                onPressed: enabled
                    ? () => onOddEntryChanged(oddEntry.copyWith(legs: legs))
                    : null,
              ),
            ),
          ],
        ],
      ),
      if (plan != null) ...[
        const SizedBox(height: 8),
        Semantics(
          liveRegion: true,
          child: Text(
            l10n.bang3OddOutcome(plan.knockoutTeams, plan.matches),
            style: _hint(context),
          ),
        ),
      ],
      if (teamCount >= 3 && !countFits) ...[
        const SizedBox(height: 8),
        Semantics(
          liveRegion: true,
          child: Text(
            l10n.bang3OddGroupsInvalid(teamCount),
            style: const TextStyle(fontSize: 13, color: LavishColors.warn),
          ),
        ),
      ],
    ];
  }

  Widget _secondSelect(BuildContext context, AppLocalizations l10n) =>
      _select<OddPlace>(
        context,
        key: 'odd-entry-second',
        label: l10n.bang3OddSecond,
        value: oddEntry.second,
        items: [
          (OddPlace.knockout, l10n.bang3OddKnockout),
          (OddPlace.playoff, l10n.bang3OddPlayoff),
        ],
        onChanged: (v) => onOddEntryChanged(
          oddEntry.copyWith(first: OddPlace.knockout, second: v),
        ),
      );

  Widget _select<T>(
    BuildContext context, {
    required String key,
    required String label,
    required T value,
    required List<(T, String)> items,
    required ValueChanged<T> onChanged,
  }) => DropdownButtonFormField<T>(
    key: ValueKey('$key-$value'),
    initialValue: value,
    isExpanded: true,
    decoration: _decoration(context, label: label),
    items: [
      for (final (v, text) in items)
        DropdownMenuItem(
          value: v,
          child: Text(text, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: enabled
        ? (v) {
            if (v != null) onChanged(v);
          }
        : null,
  );

  Widget _suggestedBadge(BuildContext context, AppLocalizations l10n) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: LavishColors.accent.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          l10n.bang3OddSuggested,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: LavishColors.accent,
          ),
        ),
      );

  TextStyle _hint(BuildContext context) =>
      TextStyle(fontSize: 13, color: LavishColors.of(context).muted);

  InputDecoration _decoration(
    BuildContext context, {
    String? label,
    String? helper,
  }) {
    final colors = LavishColors.of(context);
    return InputDecoration(
      isDense: true,
      filled: true,
      fillColor: colors.surface,
      labelText: label,
      helperText: helper,
      helperMaxLines: 2,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: colors.chipLine),
      ),
    );
  }
}
