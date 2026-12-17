import 'package:app_quanly_giaidau/features/bracket/utils/playoff_odd_entry.dart';
import 'package:flutter_test/flutter_test.dart';

/// Generated from the Backend `buildPlayoffBracket` (one leg), same table as
/// Web `test/unit/playoff-odd-entry.test.ts`: teams, groups, rank 1/rank 2
/// (K straight in, P to playoff), matches, knockout entrants, knockout size,
/// playoff-branch byes.
const _backend = <(int, int, String, int, int, int, int)>[
  (3, 1, 'KK', 4, 2, 2, 0),
  (3, 1, 'KP', 4, 2, 2, 0),
  (3, 1, 'PK', 4, 2, 2, 0),
  (3, 1, 'PP', 4, 2, 2, 0),
  (6, 2, 'KK', 9, 4, 4, 0),
  (6, 2, 'KP', 9, 3, 4, 0),
  (6, 2, 'PK', 9, 3, 4, 0),
  (6, 2, 'PP', 9, 2, 2, 0),
  (9, 1, 'KK', 13, 7, 8, 1),
  (9, 1, 'KP', 13, 6, 8, 0),
  (9, 1, 'PK', 13, 6, 8, 0),
  (9, 1, 'PP', 13, 6, 8, 1),
  (9, 3, 'KK', 14, 6, 8, 0),
  (9, 3, 'KP', 14, 5, 8, 1),
  (9, 3, 'PK', 14, 5, 8, 1),
  (9, 3, 'PP', 14, 3, 4, 0),
  (12, 2, 'KK', 18, 9, 16, 1),
  (12, 2, 'KP', 18, 8, 8, 1),
  (12, 2, 'PK', 18, 8, 8, 1),
  (12, 2, 'PP', 18, 7, 8, 1),
  (12, 4, 'KK', 19, 8, 8, 0),
  (12, 4, 'KP', 19, 6, 8, 0),
  (12, 4, 'PK', 19, 6, 8, 0),
  (12, 4, 'PP', 19, 4, 4, 0),
  (14, 2, 'KK', 21, 10, 16, 0),
  (14, 2, 'KP', 21, 9, 16, 0),
  (14, 2, 'PK', 21, 9, 16, 0),
  (14, 2, 'PP', 21, 8, 8, 0),
  (14, 4, 'KK', 22, 10, 16, 1),
  (14, 4, 'KP', 22, 8, 8, 1),
  (14, 4, 'PK', 22, 8, 8, 1),
  (14, 4, 'PP', 22, 6, 8, 1),
  (22, 2, 'KK', 33, 16, 16, 0),
  (22, 2, 'KP', 33, 15, 16, 0),
  (22, 2, 'PK', 33, 15, 16, 0),
  (22, 2, 'PP', 33, 14, 16, 0),
  (22, 4, 'KK', 34, 16, 16, 1),
  (22, 4, 'KP', 34, 14, 16, 1),
  (22, 4, 'PK', 34, 14, 16, 1),
  (22, 4, 'PP', 34, 12, 16, 1),
  (22, 6, 'KK', 35, 15, 16, 0),
  (22, 6, 'KP', 35, 12, 16, 0),
  (22, 6, 'PK', 35, 12, 16, 0),
  (22, 6, 'PP', 35, 9, 16, 0),
  (24, 2, 'KK', 36, 18, 32, 1),
  (24, 2, 'KP', 36, 17, 32, 1),
  (24, 2, 'PK', 36, 17, 32, 1),
  (24, 2, 'PP', 36, 16, 16, 1),
  (24, 4, 'KK', 37, 17, 32, 0),
  (24, 4, 'KP', 37, 15, 16, 0),
  (24, 4, 'PK', 37, 15, 16, 0),
  (24, 4, 'PP', 37, 13, 16, 0),
  (24, 6, 'KK', 38, 17, 32, 1),
  (24, 6, 'KP', 38, 14, 16, 1),
  (24, 6, 'PK', 38, 14, 16, 1),
  (24, 6, 'PP', 38, 11, 16, 1),
  (24, 8, 'KK', 39, 16, 16, 0),
  (24, 8, 'KP', 39, 12, 16, 0),
  (24, 8, 'PK', 39, 12, 16, 0),
  (24, 8, 'PP', 39, 8, 8, 0),
  (25, 1, 'KK', 37, 19, 32, 1),
  (25, 1, 'KP', 37, 18, 32, 0),
  (25, 1, 'PK', 37, 18, 32, 0),
  (25, 1, 'PP', 37, 18, 32, 1),
  (25, 3, 'KK', 38, 18, 32, 0),
  (25, 3, 'KP', 38, 17, 32, 1),
  (25, 3, 'PK', 38, 17, 32, 1),
  (25, 3, 'PP', 38, 15, 16, 0),
  (25, 5, 'KK', 39, 18, 32, 1),
  (25, 5, 'KP', 39, 15, 16, 0),
  (25, 5, 'PK', 39, 15, 16, 0),
  (25, 5, 'PP', 39, 13, 16, 1),
  (25, 7, 'KK', 40, 17, 32, 0),
  (25, 7, 'KP', 40, 14, 16, 1),
  (25, 7, 'PK', 40, 14, 16, 1),
  (25, 7, 'PP', 40, 10, 16, 0),
  (26, 2, 'KK', 39, 19, 32, 0),
  (26, 2, 'KP', 39, 18, 32, 0),
  (26, 2, 'PK', 39, 18, 32, 0),
  (26, 2, 'PP', 39, 17, 32, 0),
  (26, 4, 'KK', 40, 19, 32, 1),
  (26, 4, 'KP', 40, 17, 32, 1),
  (26, 4, 'PK', 40, 17, 32, 1),
  (26, 4, 'PP', 40, 15, 16, 1),
  (26, 6, 'KK', 41, 18, 32, 0),
  (26, 6, 'KP', 41, 15, 16, 0),
  (26, 6, 'PK', 41, 15, 16, 0),
  (26, 6, 'PP', 41, 12, 16, 0),
  (26, 8, 'KK', 42, 18, 32, 1),
  (26, 8, 'KP', 42, 14, 16, 1),
  (26, 8, 'PK', 42, 14, 16, 1),
  (26, 8, 'PP', 42, 10, 16, 1),
  (28, 2, 'KK', 42, 21, 32, 1),
  (28, 2, 'KP', 42, 20, 32, 1),
  (28, 2, 'PK', 42, 20, 32, 1),
  (28, 2, 'PP', 42, 19, 32, 1),
  (28, 4, 'KK', 43, 20, 32, 0),
  (28, 4, 'KP', 43, 18, 32, 0),
  (28, 4, 'PK', 43, 18, 32, 0),
  (28, 4, 'PP', 43, 16, 16, 0),
  (28, 6, 'KK', 44, 20, 32, 1),
  (28, 6, 'KP', 44, 17, 32, 1),
  (28, 6, 'PK', 44, 17, 32, 1),
  (28, 6, 'PP', 44, 14, 16, 1),
  (28, 8, 'KK', 45, 19, 32, 0),
  (28, 8, 'KP', 45, 15, 16, 0),
  (28, 8, 'PK', 45, 15, 16, 0),
  (28, 8, 'PP', 45, 11, 16, 0),
];

OddPlace _place(String letter) =>
    letter == 'K' ? OddPlace.knockout : OddPlace.playoff;

void main() {
  // TC-APP-BANG3-07
  test(
    '"Như cũ" saves null; empty or retired LUCKY config reads as "Như cũ"',
    () {
      expect(oddEntryDraftToRoundConfig(OddEntryDraft.legacy), isNull);
      expect(oddEntryDraftFromRoundConfig(null), OddEntryDraft.legacy);
      expect(
        oddEntryDraftFromRoundConfig({
          'playoffOddEntry': {'mode': 'LUCKY'},
        }),
        OddEntryDraft.legacy,
      );
    },
  );

  test('GROUP round-trips; one group and one leg are defaults not sent', () {
    const draft = OddEntryDraft(
      group: true,
      groups: 3,
      first: OddPlace.knockout,
      second: OddPlace.knockout,
      legs: 2,
    );
    final saved = oddEntryDraftToRoundConfig(draft);
    expect(saved, {
      'mode': 'GROUP',
      'groups': 3,
      'first': 'KNOCKOUT',
      'second': 'KNOCKOUT',
      'legs': 2,
    });
    expect(oddEntryDraftFromRoundConfig({'playoffOddEntry': saved}), draft);
    expect(oddEntryDraftToRoundConfig(draft.copyWith(groups: 1, legs: 1)), {
      'mode': 'GROUP',
      'first': 'KNOCKOUT',
      'second': 'KNOCKOUT',
    });
  });

  test(
    'plan matches the Backend bracket for every group count and placement',
    () {
      for (final (teams, groups, combo, matches, entrants, size, poByes)
          in _backend) {
        for (final legs in const [1, 2]) {
          final plan = planOddGroup(
            teams,
            groups,
            _place(combo[0]),
            _place(combo[1]),
            legs,
          );
          expect(
            (plan.matches, plan.byes),
            (matches + 3 * groups * (legs - 1), size - entrants + poByes),
            reason: '$teams teams $groups groups $combo $legs legs',
          );
        }
      }
    },
  );

  // Rule update 2026-12-17 (user): fewest teams eliminated in the group
  // stage first (one per three-team group), then fewest byes, then fewest
  // matches. 25 teams stay on one three-team group like the live CCTV event.
  test('suggestion: fewest eliminated, then fewest byes, then fewest matches', () {
    expect(suggestOddGroup(25, 1), (
      groups: 1,
      first: OddPlace.knockout,
      second: OddPlace.playoff,
    ));
    expect(suggestOddGroup(23, 1), (
      groups: 1,
      first: OddPlace.knockout,
      second: OddPlace.knockout,
    ));
    expect(suggestOddGroup(27, 1), (
      groups: 1,
      first: OddPlace.knockout,
      second: OddPlace.knockout,
    ));
    expect(suggestOddGroup(22, 1), (
      groups: 2,
      first: OddPlace.knockout,
      second: OddPlace.knockout,
    ));
    expect(suggestOddGroup(0, 1), isNull);
    expect(suggestOddGroup(4, 1), isNull);
    // 25 teams, one group, rank 2 to the playoff: 11 openings, 37 matches.
    final plan = planOddGroup(25, 1, OddPlace.knockout, OddPlace.playoff, 1);
    expect((plan.matches, plan.entrants, plan.byes), (37, 18, 14));
  });

  // Rule update 2026-12-17 (Backend #31, Web #57): rank 1 always goes straight in.
  test('an older "rank 1 to the playoff" setting reads back straight in', () {
    expect(
      oddEntryDraftFromRoundConfig({
        'playoffOddEntry': {
          'mode': 'GROUP',
          'groups': 3,
          'first': 'PLAYOFF',
          'second': 'PLAYOFF',
        },
      }),
      const OddEntryDraft(
        group: true,
        groups: 3,
        first: OddPlace.knockout,
        second: OddPlace.playoff,
        legs: 1,
      ),
    );
  });

  test('the suggestion never sends rank 1 to the playoff', () {
    for (var teams = 3; teams <= 80; teams++) {
      for (final legs in const [1, 2]) {
        expect(
          suggestOddGroup(teams, legs)?.first,
          isNot(OddPlace.playoff),
          reason: '$teams teams',
        );
      }
    }
    expect(suggestOddGroup(28, 1), (
      groups: 2,
      first: OddPlace.knockout,
      second: OddPlace.knockout,
    ));
  });

  test('valid group counts share the field parity', () {
    expect(validGroupCounts(25), [1, 3, 5, 7]);
    expect(validGroupCounts(24), [2, 4, 6, 8]);
    expect(validGroupCounts(4), isEmpty);
  });

  test('switching to Bảng 3 preselects the suggestion', () {
    final next = selectOddEntryMode(
      OddEntryDraft.legacy,
      group: true,
      teams: 22,
    );
    expect(
      (next.group, next.groups, next.first, next.second),
      (true, 2, OddPlace.knockout, OddPlace.knockout),
    );
  });
}
