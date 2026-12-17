import 'dart:convert';
import 'dart:io';

import 'package:app_quanly_giaidau/domain/entities/playoff_bracket.dart';
import 'package:app_quanly_giaidau/features/bracket/utils/playoff_labels.dart';
import 'package:app_quanly_giaidau/features/bracket/utils/playoff_layout.dart';
import 'package:flutter_test/flutter_test.dart';

/// Brackets built and moved by the Backend (25 teams, 11 openings, one group;
/// `after` has the group moved onto pairing 11). Shared with Web
/// `test/unit/fixtures/playoff-group-move.json`.
final Map<String, dynamic> _data =
    jsonDecode(File('test/fixtures/playoff-group-move.json').readAsStringSync())
        as Map<String, dynamic>;

/// Positions recorded with Web's layout for brackets never moved.
final Map<String, dynamic> _golden =
    jsonDecode(
          File('test/fixtures/playoff-layout-main.json').readAsStringSync(),
        )
        as Map<String, dynamic>;

PlayoffBracket _load(String key) => PlayoffBracket.tryParse(_data[key])!;

PlayoffSource _rank(int rank) =>
    PlayoffSource(kind: 'GROUP_RANK', rank: rank, label: 'TV$rank');

double _center(PlayoffLayout layout, int position) => layout.nodes
    .firstWhere(
      (n) => n.fixture.phase == 'OPENING' && n.fixture.position == position,
    )
    .center;

void main() {
  final before = _load('before');
  final after = _load('after');
  final koKo = _load('koKo');
  final twoLegs = _load('twoLegs');
  final o11 = before.fixtures.firstWhere(
    (f) => f.phase == 'OPENING' && f.position == 10,
  );

  test('TC-KEO-APP-12 a moved group keeps its own three teams', () {
    final sets = after.groupSets();
    expect(sets.single.drawNumbers, [21, 22, 23]);
    expect(
      [
        for (final n in sets.single.drawNumbers)
          after.draw.firstWhere((d) => d.number == n).participantId,
      ],
      ['p23', 'p24', 'p25'],
    );
  });

  test('TC-KEO-APP-03 labels follow the first column: the group reads W11/L11, '
      'the moved pairing W12/L12', () {
    expect(playoffPairingNumbers(before).group[1], 12);
    expect(playoffPairingNumbers(after).group[1], 11);
    expect(playoffPairingNumbers(after).opening[o11.id], 12);
    int Function(int) pairingOf(PlayoffBracket b) =>
        (group) => playoffPairingNumbers(b).group[group]!;
    expect(
      [
        _rank(1),
        _rank(2),
      ].map((s) => playoffSlotLabel(s, pairingOf: pairingOf(before))),
      ['W12', 'L12'],
    );
    expect(
      [
        _rank(1),
        _rank(2),
      ].map((s) => playoffSlotLabel(s, pairingOf: pairingOf(after))),
      ['W11', 'L11'],
    );
    final o11Sources = [
      for (final f in after.fixtures)
        for (final s in f.sources)
          if (s.matchId == o11.id) playoffSlotLabel(s),
    ]..sort();
    expect(o11Sources, ['L12', 'W12']);
    // The opening card reads as pairing 12 too, so its winner W12 points at it.
    expect(playoffMatchLabels(after)[o11.id], 'Trận 12');
    expect(playoffMatchLabels(before)[o11.id], 'Trận 11');
  });

  test('TC-LABEL-W12-01..03 slot labels as Web playoffSourceLabel', () {
    PlayoffSource rank(int r, [int? g]) => PlayoffSource(
      kind: 'GROUP_RANK',
      rank: r,
      group: g,
      label: g == null ? 'TV$r' : 'TV$r·B$g',
    );
    expect(playoffSlotLabel(rank(1), pairingOf: (_) => 12), 'W12');
    expect(playoffSlotLabel(rank(2), pairingOf: (_) => 12), 'L12');
    expect(playoffSlotLabel(rank(1, 1), pairingOf: (g) => 8 + g), 'W9');
    expect(playoffSlotLabel(rank(2, 3), pairingOf: (g) => 8 + g), 'L11');
    expect(
      playoffSlotLabel(
        const PlayoffSource(kind: 'WINNER', matchId: 'm', label: 'T4'),
      ),
      'W4',
    );
    expect(
      playoffSlotLabel(
        const PlayoffSource(kind: 'LOSER', matchId: 'm', label: 'B11 (BYE)'),
      ),
      'L11',
    );
    expect(playoffSlotLabel(rank(1)), 'TV1');
  });

  test(
    'TC-KEO-APP-04 the group card stands where pairing 11 stood, the pairing below it',
    () {
      ({double o10, double o11, double group}) centers(PlayoffBracket b) {
        final layout = layoutPlayoffBracket(b, 100);
        return (
          o10: _center(layout, 9),
          o11: _center(layout, 10),
          group: layout.groups.first.center,
        );
      }

      final was = centers(before);
      expect(was.o10 < was.o11 && was.o11 < was.group, isTrue);
      final now = centers(after);
      expect(now.o10 < now.group && now.group < now.o11, isTrue);
    },
  );

  test('TC-KEO-APP-09 a runner-up sent straight to the knockout gets one '
      '"Miễn vòng" card in the playoff column, one line from the group, none after; '
      'the winner gets none', () {
    var seen = 0;
    for (final bracket in [before, after, koKo, twoLegs]) {
      final layout = layoutPlayoffBracket(bracket, 100);
      final card = layout.groups.first;
      final rankByes = layout.byes
          .where((b) => b.source.kind == 'GROUP_RANK')
          .toList();
      final playoffColumn = rankByes
          .where((b) => b.column < layout.knockoutColumn)
          .toList();
      final runnerUpStraight = bracket.fixtures.any(
        (f) =>
            f.phase == 'KNOCKOUT' &&
            f.sources.any((s) => s.kind == 'GROUP_RANK' && s.rank == 2),
      );
      expect(
        playoffColumn.map((b) => b.source.rank),
        runnerUpStraight ? [2] : isEmpty,
      );
      seen += playoffColumn.length;
      for (final bye in playoffColumn) {
        expect(
          layout.feeds
              .where((f) => identical(f.target, bye))
              .map((f) => f.from)
              .toList(),
          [card],
          reason: 'one line from the group card',
        );
        expect(
          layout.feeds.any((f) => identical(f.from, bye)),
          isFalse,
          reason: 'no line after it',
        );
      }
      for (final bye in rankByes.where(
        (b) => b.column >= layout.knockoutColumn,
      )) {
        expect(layout.feeds.any((f) => identical(f.target, bye)), isFalse);
      }
      for (final node in layout.nodes.where(
        (n) =>
            n.fixture.phase == 'PLAYOFF' &&
            n.fixture.sources.any((s) => s.kind == 'GROUP_RANK'),
      )) {
        expect(
          layout.feeds.any(
            (f) => identical(f.from, card) && identical(f.target, node),
          ),
          isTrue,
        );
      }
      for (final bye in layout.byes.where(
        (b) => b.column < layout.knockoutColumn && b.source.kind == 'LOSER',
      )) {
        expect(
          layout.feeds.any(
            (f) =>
                identical(f.target, bye) &&
                f.from is PlayoffNode &&
                (f.from as PlayoffNode).fixture.phase == 'OPENING',
          ),
          isTrue,
        );
        expect(layout.feeds.any((f) => identical(f.from, bye)), isFalse);
      }
    }
    expect(seen, greaterThan(0));
  });

  test(
    'TC-KEO-APP-13 a bracket never moved keeps every card where Web puts it; '
    'only the runner-up playoff-column card is added',
    () {
      for (final entry in _golden.entries) {
        final layout = layoutPlayoffBracket(_load(entry.key), 100);
        compactPlayoffRounds(layout, 0, 100, gap: 16);
        final now = {
          for (final p in [...layout.nodes, ...layout.byes, ...layout.groups])
            '${p.column}:${p.measureKey}': p.center,
        };
        final golden = (entry.value as Map<String, dynamic>)
            .cast<String, num>();
        for (final g in golden.entries) {
          expect(
            now[g.key],
            g.value.toDouble(),
            reason: '${entry.key} ${g.key}',
          );
        }
        final added = layout.byes.where(
          (b) => !golden.containsKey('${b.column}:${b.measureKey}'),
        );
        expect(
          added.every(
            (b) =>
                b.source.kind == 'GROUP_RANK' &&
                b.source.rank == 2 &&
                b.column < layout.knockoutColumn,
          ),
          isTrue,
          reason: '${entry.key}: only the runner-up playoff-column card is new',
        );
      }
    },
  );

  test(
    'TC-KEO-APP-17 the runner-up "Miễn vòng" card lines up with its group card '
    'after measuring, so the line is straight',
    () {
      for (final bracket in [after, koKo]) {
        final layout = layoutPlayoffBracket(bracket, 100);
        final card = layout.groups.first;
        final bye = layout.byes
            .where(
              (b) =>
                  b.column < layout.knockoutColumn &&
                  b.source.kind == 'GROUP_RANK',
            )
            .firstOrNull;
        if (bye == null) continue;
        compactPlayoffRounds(
          layout,
          0,
          100,
          cardHeights: {card.measureKey!: 420},
          gap: 16,
        );
        expect(bye.center, card.center);
        return;
      }
      fail('a fixture with a runner-up sent straight to the knockout');
    },
  );

  test(
    'TC-KEO-APP-18 a pairing below a moved group card packs right under it',
    () {
      final layout = layoutPlayoffBracket(after, 100);
      final card = layout.groups.first;
      compactPlayoffRounds(
        layout,
        0,
        100,
        cardHeights: {card.measureKey!: 230},
      );
      final below = layout.nodes
          .where((n) => n.column == 0 && n.center > card.center)
          .reduce((a, b) => a.center <= b.center ? a : b);
      const fallback = 100 - 24;
      // Same 24 gap as between pairings, plus the 32 the column adds between
      // pairings and groups.
      expect(below.center - fallback / 2, card.center + 230 / 2 + 24 + 32);
    },
  );
}
