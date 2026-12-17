// Port of Web `src/features/tournaments/playoff-odd-entry.ts`: the "Đội lẻ"
// setting of a PLAYOFF division (three-team groups or the legacy layout).

/// Where a group rank goes: straight into the knockout or down to the playoff.
enum OddPlace {
  knockout('KNOCKOUT'),
  playoff('PLAYOFF');

  const OddPlace(this.api);

  final String api;

  static OddPlace? fromApi(Object? value) => switch (value) {
    'KNOCKOUT' => OddPlace.knockout,
    'PLAYOFF' => OddPlace.playoff,
    _ => null,
  };
}

/// Form state of the "Đội lẻ" row; group, rank and leg choices are kept while
/// "Như cũ" is picked.
class OddEntryDraft {
  const OddEntryDraft({
    required this.group,
    required this.groups,
    required this.first,
    required this.second,
    required this.legs,
  });

  /// "Như cũ" (no three-team groups).
  static const legacy = OddEntryDraft(
    group: false,
    groups: 1,
    first: OddPlace.knockout,
    second: OddPlace.playoff,
    legs: 1,
  );

  /// true = "Bảng 3", false = "Như cũ".
  final bool group;
  final int groups;
  final OddPlace first;
  final OddPlace second;

  /// 1 or 2.
  final int legs;

  OddEntryDraft copyWith({
    bool? group,
    int? groups,
    OddPlace? first,
    OddPlace? second,
    int? legs,
  }) => OddEntryDraft(
    group: group ?? this.group,
    groups: groups ?? this.groups,
    first: first ?? this.first,
    second: second ?? this.second,
    legs: legs ?? this.legs,
  );

  @override
  bool operator ==(Object other) =>
      other is OddEntryDraft &&
      other.group == group &&
      other.groups == groups &&
      other.first == first &&
      other.second == second &&
      other.legs == legs;

  @override
  int get hashCode => Object.hash(group, groups, first, second, legs);
}

/// Same cap as the Backend validation.
const int _maxGroups = 64;

/// A stored LUCKY setting is retired and reads back as "Như cũ"; rank 1
/// always goes straight in (an older PLAYOFF value reads back KNOCKOUT).
OddEntryDraft oddEntryDraftFromRoundConfig(Map<String, dynamic>? roundConfig) {
  final entry = roundConfig?['playoffOddEntry'];
  if (entry is! Map || entry['mode'] != 'GROUP') return OddEntryDraft.legacy;
  final first = OddPlace.fromApi(entry['first']);
  final second = OddPlace.fromApi(entry['second']);
  if (first == null || second == null) return OddEntryDraft.legacy;
  final groups = entry['groups'];
  return OddEntryDraft(
    group: true,
    groups: groups is int && groups >= 1 && groups <= _maxGroups ? groups : 1,
    first: OddPlace.knockout,
    second: second,
    legs: entry['legs'] == 2 ? 2 : 1,
  );
}

/// null tells the Backend to drop the setting ("Như cũ"); one group and one
/// leg are defaults and are not sent.
Map<String, dynamic>? oddEntryDraftToRoundConfig(OddEntryDraft draft) {
  if (!draft.group) return null;
  return {
    'mode': 'GROUP',
    if (draft.groups > 1) 'groups': draft.groups,
    'first': draft.first.api,
    'second': draft.second.api,
    if (draft.legs == 2) 'legs': 2,
  };
}

/// Group counts a field can play: same parity as the field, three teams each.
List<int> validGroupCounts(int teams) {
  if (teams < 3) return const [];
  return [
    for (
      var groups = teams.isOdd ? 1 : 2;
      groups * 3 <= teams && groups <= _maxGroups;
      groups += 2
    )
      groups,
  ];
}

/// Match and knockout counts of one setting (see Web `OddGroupPlan`).
typedef OddGroupPlan = ({
  int matches,
  int knockoutTeams,
  int entrants,
  int byes,
});

int _ceilPow2(int n) => n <= 1 ? 1 : 1 << (n - 1).bitLength;
int _floorPow2(int n) => n <= 1 ? 1 : 1 << (n.bitLength - 1);

/// Port of the Backend `buildPlayoffBracket` counts (valid group count only).
OddGroupPlan planOddGroup(
  int teams,
  int groups,
  OddPlace first,
  OddPlace second,
  int legs,
) {
  final openings = (teams - 3 * groups) ~/ 2;
  // A single group with no opening match keeps both ranks in the knockout.
  final perGroup = [first, second].where((p) => p == OddPlace.playoff).length;
  final toPlayoff = openings > 0 || groups > 1 ? groups * perGroup : 0;
  final losers = openings + toPlayoff;
  final playoffs = losers ~/ 2;
  final entrants = openings + (2 * groups - toPlayoff) + (losers + 1) ~/ 2;
  return (
    matches: openings + 3 * groups * legs + playoffs + entrants - 1,
    knockoutTeams: _floorPow2(entrants),
    entrants: entrants,
    byes: _ceilPow2(entrants) - entrants + losers % 2,
  );
}

/// Rank 1 always goes straight in; on a tie rank 2 goes to the playoff.
const _combinations = [
  (OddPlace.knockout, OddPlace.playoff),
  (OddPlace.knockout, OddPlace.knockout),
];

typedef OddGroupSuggestion = ({int groups, OddPlace first, OddPlace second});

/// Fewest teams eliminated in the group stage first (rank 3 of each
/// three-team group, so fewer groups), then fewest byes, then fewest matches;
/// null when no group count fits the field.
OddGroupSuggestion? suggestOddGroup(int teams, int legs, [int? onlyGroups]) {
  OddGroupSuggestion? best;
  OddGroupPlan? bestPlan;
  for (final groups in validGroupCounts(teams)) {
    if (onlyGroups != null && groups != onlyGroups) continue;
    for (final (first, second) in _combinations) {
      final plan = planOddGroup(teams, groups, first, second, legs);
      if (bestPlan != null && best != null) {
        final order = [
          groups.compareTo(best.groups),
          plan.byes.compareTo(bestPlan.byes),
          plan.matches.compareTo(bestPlan.matches),
        ].firstWhere((c) => c != 0, orElse: () => 0);
        if (order >= 0) continue;
      }
      best = (groups: groups, first: first, second: second);
      bestPlan = plan;
    }
  }
  return best;
}

/// Switching to "Bảng 3" preselects the suggestion; other choices are kept.
OddEntryDraft selectOddEntryMode(
  OddEntryDraft draft, {
  required bool group,
  required int teams,
}) {
  final suggestion = group && !draft.group
      ? suggestOddGroup(teams, draft.legs)
      : null;
  return draft.copyWith(
    group: group,
    groups: suggestion?.groups,
    first: suggestion?.first,
    second: suggestion?.second,
  );
}
