import 'package:app_quanly_giaidau/domain/entities/playoff_bracket.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _draw(int n) => {
  'kind': 'DRAW',
  'drawNumber': n,
  'label': '$n',
};

Map<String, dynamic> _groupFixture(
  String id,
  int code,
  int a,
  int b, {
  int? group,
  int round = 1,
}) => {
  'id': id,
  'code': code,
  'phase': 'GROUP',
  'round': round,
  'position': 0,
  'sources': [_draw(a), _draw(b)],
  'group': ?group,
};

void main() {
  // TC-APP-BANG3-01
  test('parses groups[], draw, fixture.group and GROUP_RANK sources', () {
    final bracket = PlayoffBracket.tryParse({
      'version': 1,
      'knockoutRounds': 2,
      'seedingPolicy': 'CROSS_V1',
      'draw': [
        for (var n = 1; n <= 6; n++) {'number': n, 'participantId': 'p$n'},
      ],
      'fixtures': [
        _groupFixture('g1', 1, 1, 2, group: 1),
        _groupFixture('g2', 2, 4, 5, group: 2),
        {
          'id': 'k1',
          'code': 3,
          'phase': 'KNOCKOUT',
          'round': 1,
          'position': 0,
          'sources': [
            {
              'kind': 'GROUP_RANK',
              'rank': 1,
              'group': 2,
              'label': 'TV1·B2',
              'bypass': ['PLAYOFF'],
            },
            {'kind': 'GROUP_RANK', 'rank': 2, 'label': 'TV2·B1'},
          ],
        },
      ],
      'group': null,
      'groups': [
        {
          'index': 1,
          'status': 'WAITING',
          'order': [],
          'playedCount': 0,
          'totalCount': 3,
        },
        {
          'index': 2,
          'status': 'RANKED',
          'order': ['p5', 'p4', 'p6'],
          'resolution': 'DRAW',
          'size': 3,
          'somethingNew': {'x': 1},
          'playedCount': 6,
          'totalCount': 6,
          'table': [
            {
              'participantId': 'p5',
              'played': 4,
              'wins': 3,
              'losses': 1,
              'setDiff': null,
              'gameDiff': 7,
              'gamesWon': 24,
              'rank': 1,
              'decidedBy': 'ORGANIZER',
            },
          ],
        },
      ],
    });

    expect(bracket, isNotNull);
    expect(bracket!.draw.map((e) => e.participantId), [
      'p1',
      'p2',
      'p3',
      'p4',
      'p5',
      'p6',
    ]);
    expect(bracket.fixtures.first.group, 1);
    final rank = bracket.fixtures.last.sources.first;
    expect(
      (rank.kind, rank.rank, rank.group, rank.label),
      ('GROUP_RANK', 1, 2, 'TV1·B2'),
    );
    expect(bracket.fixtures.last.sources.last.group, isNull);
    expect(rank.bypass, ['PLAYOFF']);
    expect(bracket.seedingPolicy, 'CROSS_V1');

    expect(bracket.groups.map((g) => g.index), [1, 2]);
    final second = bracket.groups[1];
    expect(second.status, 'RANKED');
    expect(second.resolution, 'DRAW');
    expect((second.playedCount, second.totalCount), (6, 6));
    final row = second.table.single;
    expect(
      (
        row.participantId,
        row.wins,
        row.losses,
        row.setDiff,
        row.gameDiff,
        row.gamesWon,
        row.rank,
        row.decidedBy,
      ),
      ('p5', 3, 1, null, 7, 24, 1, 'ORGANIZER'),
    );
    expect(bracket.groups.first.table, isEmpty);
  });

  test('older servers: the single group reads as group 1', () {
    final bracket = PlayoffBracket.tryParse({
      'version': 1,
      'knockoutRounds': 1,
      'fixtures': [_groupFixture('g1', 1, 1, 2)],
      'group': {'status': 'TIED', 'order': []},
    })!;
    expect(bracket.groups.single.index, 1);
    expect(bracket.groups.single.status, 'TIED');
  });

  test(
    'groupSets splits GROUP fixtures by fixture.group, else by shared draw numbers',
    () {
      PlayoffBracket parse(List<Map<String, dynamic>> fixtures) =>
          PlayoffBracket.tryParse({
            'version': 1,
            'knockoutRounds': 1,
            'fixtures': fixtures,
          })!;

      final byField = parse([
        _groupFixture('a', 1, 4, 5, group: 2),
        _groupFixture('b', 2, 1, 2, group: 1),
        _groupFixture('c', 3, 2, 3, group: 1),
      ]).groupSets();
      expect(byField.map((s) => s.index), [1, 2]);
      expect(byField.first.fixtures.map((f) => f.id), ['b', 'c']);
      expect(byField.first.drawNumbers, [1, 2, 3]);

      // A four-team group without `group` still lands in one set.
      final byDraw = parse([
        _groupFixture('a', 1, 1, 2),
        _groupFixture('b', 2, 5, 6),
        _groupFixture('c', 3, 3, 4),
        _groupFixture('d', 4, 2, 3),
      ]).groupSets();
      expect(byDraw.map((s) => s.drawNumbers), [
        [1, 2, 3, 4],
        [5, 6],
      ]);
    },
  );
}
