import 'package:app_quanly_giaidau/domain/entities/playoff_bracket.dart';

/// Port of Web `playoff-layout.ts` (group-card mode): centers of every card of
/// a PLAYOFF_KNOCKOUT diagram, in pixels of the diagram's own y axis.

/// Rows a group card reserves before it is measured.
const int kPlayoffGroupCardRows = 3;

/// Gap the first column always adds between openings and groups.
const double _kOpeningGroupGap = 32;

/// Estimated height of a "Miễn vòng" card before it is measured.
const double _kByeFallbackHeight = 76;

/// Position of one card; [center] is moved while packing.
class PlayoffPos {
  PlayoffPos({required this.column, required this.center, this.measureKey});

  final int column;
  double center;
  final String? measureKey;
}

/// A fixture card.
class PlayoffNode extends PlayoffPos {
  PlayoffNode({
    required this.fixture,
    required super.column,
    required super.center,
    super.measureKey,
  });

  final PlayoffFixture fixture;
}

/// A "Miễn vòng" card standing in for a slot that skips a column.
class PlayoffBye extends PlayoffPos {
  PlayoffBye({
    required this.target,
    required this.slot,
    required this.source,
    required super.column,
    required super.center,
    required super.measureKey,
    this.lucky = false,
  });

  final PlayoffNode target;

  /// 0 or 1: the slot of [target] this card feeds.
  final int slot;
  final PlayoffSource source;
  final bool lucky;
}

/// A group card (one per three-team group).
class PlayoffGroupPos extends PlayoffPos {
  PlayoffGroupPos({
    required this.index,
    required super.column,
    required super.center,
    required super.measureKey,
  });

  final int index;
}

/// A line between two cards. [group] lines run from a group card (drawn on
/// every view); [float] lines are ignored when packing columns.
class PlayoffFeed {
  const PlayoffFeed({
    required this.from,
    required this.target,
    this.bypass = false,
    this.matchId,
    this.group = false,
    this.float = false,
  });

  final PlayoffPos from;
  final PlayoffPos target;
  final bool bypass;
  final String? matchId;
  final bool group;
  final bool float;
}

class PlayoffLayout {
  const PlayoffLayout({
    required this.nodes,
    required this.feeds,
    required this.byes,
    required this.groups,
    required this.knockoutColumn,
    required this.columns,
  });

  final List<PlayoffNode> nodes;
  final List<PlayoffFeed> feeds;
  final List<PlayoffBye> byes;
  final List<PlayoffGroupPos> groups;
  final int knockoutColumn;
  final int columns;
}

/// Measure key of a group card.
String playoffGroupKey(int index) =>
    index == 1 ? 'playoff-group' : 'playoff-group-$index';

/// One entry of the first column: an opening pairing or a whole group.
class PlayoffFirstColumnEntry {
  const PlayoffFirstColumnEntry.opening(PlayoffFixture this.fixture, this.draws)
    : groupIndex = null;
  const PlayoffFirstColumnEntry.group(int this.groupIndex, this.draws)
    : fixture = null;

  final PlayoffFixture? fixture;
  final int? groupIndex;
  final List<int> draws;

  bool get isGroup => groupIndex != null;
  int get lowestDraw => draws.isEmpty ? 1 << 30 : draws.reduce(_min);
}

int _min(int a, int b) => a < b ? a : b;

List<int> _drawNumbers(PlayoffFixture f) => [
  for (final s in f.sources)
    if (s.kind == 'DRAW' && s.drawNumber != null) s.drawNumber!,
];

/// Openings and groups in first-column order: by lowest draw number, so a
/// group moved onto a pairing (its teams take that pairing's draw numbers)
/// stands in its place. A bracket never moved keeps openings first.
List<PlayoffFirstColumnEntry> playoffFirstColumn(PlayoffBracket bracket) {
  final entries = [
    for (final f in bracket.fixtures)
      if (f.phase == 'OPENING')
        PlayoffFirstColumnEntry.opening(f, _drawNumbers(f)),
    for (final set in bracket.groupSets())
      PlayoffFirstColumnEntry.group(set.index, set.drawNumbers),
  ];
  // Stable: equal draw numbers keep openings before groups.
  final indexed = [for (var i = 0; i < entries.length; i++) (i, entries[i])]
    ..sort((a, b) {
      final byDraw = a.$2.lowestDraw.compareTo(b.$2.lowestDraw);
      return byDraw != 0 ? byDraw : a.$1.compareTo(b.$1);
    });
  return [for (final e in indexed) e.$2];
}

/// Pairing number (1-based first-column row) of every opening (by fixture id)
/// and group (by index).
({Map<String, int> opening, Map<int, int> group}) playoffPairingNumbers(
  PlayoffBracket bracket,
) {
  final opening = <String, int>{};
  final group = <int, int>{};
  final column = playoffFirstColumn(bracket);
  for (var i = 0; i < column.length; i++) {
    final entry = column[i];
    if (entry.isGroup) {
      group[entry.groupIndex!] = i + 1;
    } else {
      opening[entry.fixture!.id] = i + 1;
    }
  }
  return (opening: opening, group: group);
}

/// First-column centers: an opening takes one row, a group card
/// [kPlayoffGroupCardRows]; each switch between openings and groups adds the
/// gap the column always had.
({Map<String, double> opening, List<(int, double)> groups}) _placeFirstColumn(
  PlayoffBracket bracket,
  double rowPitch,
) {
  var row = 0;
  var gap = 0.0;
  bool? previousGroup;
  final opening = <String, double>{};
  final groups = <(int, double)>[];
  for (final entry in playoffFirstColumn(bracket)) {
    if (previousGroup != null && previousGroup != entry.isGroup) {
      gap += _kOpeningGroupGap;
    }
    previousGroup = entry.isGroup;
    if (entry.isGroup) {
      groups.add((
        entry.groupIndex!,
        (row + (kPlayoffGroupCardRows - 1) / 2 + 0.5) * rowPitch + gap,
      ));
      row += kPlayoffGroupCardRows;
    } else {
      opening[entry.fixture!.id] = (row++ + 0.5) * rowPitch + gap;
    }
  }
  return (opening: opening, groups: groups);
}

List<T> _sortedByPosition<T extends PlayoffPos>(Iterable<T> items) {
  final indexed = [for (final item in items) item];
  final order = {for (var i = 0; i < indexed.length; i++) indexed[i]: i};
  return indexed..sort((a, b) {
    final byColumn = a.column.compareTo(b.column);
    if (byColumn != 0) return byColumn;
    final byCenter = a.center.compareTo(b.center);
    return byCenter != 0 ? byCenter : order[a]!.compareTo(order[b]!);
  });
}

/// Lays the bracket out: first column (openings and group cards in draw
/// order), playoff column, knockout rounds, and the "Miễn vòng" cards of
/// slots that skip a column.
PlayoffLayout layoutPlayoffBracket(PlayoffBracket bracket, double rowPitch) {
  final fixtures = bracket.fixtures;
  final qualifiers = [
    for (final f in fixtures)
      if (f.phase == 'PLAYOFF') f,
  ];
  final byId = {for (final f in fixtures) f.id: f};
  final nodes = <PlayoffNode>[];
  final byes = <PlayoffBye>[];
  final feeds = <PlayoffFeed>[];
  final knockoutColumn = qualifiers.isNotEmpty ? 2 : 1;
  double centerInRow(double row) => (row + 0.5) * rowPitch;
  final first = _placeFirstColumn(bracket, rowPitch);
  final openingNodes = [
    for (final f in fixtures)
      if (f.phase == 'OPENING')
        PlayoffNode(
          fixture: f,
          column: 0,
          center: first.opening[f.id]!,
          measureKey: f.id,
        ),
  ];
  nodes.addAll(openingNodes);
  final groups = [
    for (final (index, center) in first.groups)
      PlayoffGroupPos(
        index: index,
        column: 0,
        center: center,
        measureKey: playoffGroupKey(index),
      ),
  ];
  final qualifierNodes = [
    for (var i = 0; i < qualifiers.length; i++)
      PlayoffNode(
        fixture: qualifiers[i],
        column: 1,
        center: centerInRow(2.0 * i + 0.5),
        measureKey: qualifiers[i].id,
      ),
  ];
  nodes.addAll(qualifierNodes);
  final openingById = {for (final n in openingNodes) n.fixture.id: n};
  PlayoffGroupPos? cardOf(PlayoffSource s) => s.kind == 'GROUP_RANK'
      ? groups.where((g) => g.index == (s.group ?? 1)).firstOrNull
      : null;
  for (final target in qualifierNodes) {
    for (final s in target.fixture.sources) {
      final opening = s.kind == 'LOSER' ? openingById[s.matchId] : null;
      if (opening != null) {
        feeds.add(
          PlayoffFeed(
            from: opening,
            target: target,
            matchId: opening.fixture.id,
          ),
        );
      }
      // A group card's line only; it must not pull the playoff match away
      // from its opening feeders.
      final card = cardOf(s);
      if (card != null) {
        feeds.add(
          PlayoffFeed(from: card, target: target, group: true, float: true),
        );
      }
    }
  }

  var leaf = 0.0;
  PlayoffNode placeKnockout(PlayoffFixture fixture) {
    final column = knockoutColumn + fixture.round - 1;
    final entrants = <({PlayoffNode? from, double center})>[];
    for (final s in fixture.sources) {
      final feeder = s.matchId == null ? null : byId[s.matchId];
      final from = feeder?.phase == 'KNOCKOUT' ? placeKnockout(feeder!) : null;
      entrants.add((
        from: from,
        center: fixture.round > 1 ? from?.center ?? centerInRow(leaf++) : 0,
      ));
    }
    final center = fixture.round > 1
        ? (entrants[0].center + entrants[1].center) / 2
        : centerInRow(leaf++);
    final node = PlayoffNode(
      fixture: fixture,
      column: column,
      center: center,
      measureKey: fixture.id,
    );
    nodes.add(node);
    for (var slot = 0; slot < 2; slot++) {
      _wireSlot(
        slot: slot,
        node: node,
        entrant: entrants[slot],
        bracket: bracket,
        byId: byId,
        knockoutColumn: knockoutColumn,
        openingById: openingById,
        cardOf: cardOf,
        byes: byes,
        feeds: feeds,
      );
    }
    return node;
  }

  // Older servers may omit `finalGame`: the last knockout round is the final.
  final final0 =
      fixtures.where((f) => f.finalGame == 1).firstOrNull ??
      fixtures
          .where((f) => f.phase == 'KNOCKOUT')
          .fold<PlayoffFixture?>(
            null,
            (last, f) => last == null || f.round > last.round ? f : last,
          );
  if (final0 != null) {
    final finalNode = placeKnockout(final0);
    final others = [
      for (final f in fixtures)
        if (f.finalGame != null && f.finalGame! > 1) f,
    ];
    for (var i = 0; i < others.length; i++) {
      nodes.add(
        PlayoffNode(
          fixture: others[i],
          measureKey: others[i].id,
          column: finalNode.column,
          center: finalNode.center + (i + 1) * rowPitch,
        ),
      );
    }
  }
  return PlayoffLayout(
    nodes: _sortedByPosition(nodes),
    feeds: feeds,
    byes: byes,
    groups: groups,
    knockoutColumn: knockoutColumn,
    columns: knockoutColumn + bracket.knockoutRounds,
  );
}

/// Adds the "Miễn vòng" cards and lines of one knockout slot.
void _wireSlot({
  required int slot,
  required PlayoffNode node,
  required ({PlayoffNode? from, double center}) entrant,
  required PlayoffBracket bracket,
  required Map<String, PlayoffFixture> byId,
  required int knockoutColumn,
  required Map<String, PlayoffNode> openingById,
  required PlayoffGroupPos? Function(PlayoffSource) cardOf,
  required List<PlayoffBye> byes,
  required List<PlayoffFeed> feeds,
}) {
  final source = node.fixture.sources[slot];
  final feeder = entrant.from;
  PlayoffPos? from = feeder;
  PlayoffBye newBye(int column, double center, {bool lucky = false}) =>
      PlayoffBye(
        column: column,
        center: center,
        target: node,
        slot: slot,
        source: source,
        lucky: lucky,
        measureKey: '${node.fixture.id}:bye:$column:$slot',
      );
  if (knockoutColumn > 1 &&
      source.kind == 'LOSER' &&
      source.bypass.contains('PLAYOFF')) {
    final opening = openingById[source.matchId];
    if (opening != null) {
      final bye = newBye(1, opening.center);
      byes.add(bye);
      feeds.add(
        PlayoffFeed(from: opening, target: bye, matchId: opening.fixture.id),
      );
      from = bye;
    }
  }
  // Like a pairing loser with a playoff bye, a runner-up sent straight to the
  // knockout gets one "Miễn vòng" card in the playoff column, wired from its
  // group card only; nothing is drawn after it.
  final card = cardOf(source);
  if (card != null &&
      knockoutColumn > 1 &&
      source.kind == 'GROUP_RANK' &&
      source.rank == 2) {
    final bye = newBye(1, card.center);
    byes.add(bye);
    feeds.add(PlayoffFeed(from: card, target: bye, group: true, float: true));
  }
  final sourceFixture = source.kind == 'WINNER' ? byId[source.matchId] : null;
  final column = node.column;
  final firstSkipped = from == null
      ? knockoutColumn
      : (from.column + 1 > knockoutColumn ? from.column + 1 : knockoutColumn);
  for (var skipped = firstSkipped; skipped < column; skipped++) {
    // The odd-entry LUCKY entrant is a drawn team seeded straight into the
    // knockout; an opening winner or a group rank that skips the first
    // knockout round gets the same chip.
    final lucky =
        sourceFixture?.phase == 'PLAYOFF' ||
        (source.kind == 'DRAW' && bracket.oddEntryMode == 'LUCKY') ||
        (bracket.seedingPolicy != null &&
            skipped == knockoutColumn &&
            (sourceFixture?.phase == 'OPENING' ||
                source.kind == 'GROUP_RANK') &&
            source.bypass.contains('KNOCKOUT'));
    final bye = newBye(skipped, entrant.center, lucky: lucky);
    byes.add(bye);
    if (from != null && from.column >= knockoutColumn) {
      feeds.add(PlayoffFeed(from: from, target: bye, bypass: true));
    }
    from = bye;
  }
  if (from != null && from.column >= knockoutColumn) {
    feeds.add(
      PlayoffFeed(
        from: from,
        target: node,
        bypass: !identical(from, feeder),
        matchId: feeder?.fixture.id,
      ),
    );
  }
}

/// Packs measured cards in knockout tree order so adjacent feeders share a
/// branch. Cards without a measured height use an estimate.
void compactPlayoffRounds(
  PlayoffLayout layout,
  int firstColumn,
  double rowPitch, {
  Map<String, double> cardHeights = const {},
  double gap = 24,
}) {
  final positions = _sortedByPosition<PlayoffPos>([
    ...layout.nodes,
    ...layout.byes,
    ...layout.groups,
  ]);
  final feedersByTarget = <PlayoffPos, List<PlayoffPos>>{};
  final openingFeedersByTarget = <PlayoffPos, List<PlayoffPos>>{};
  // A group card's "Miễn vòng" card follows the card (straight line) without
  // pulling any branch.
  final groupAnchorOf = <PlayoffPos, PlayoffPos>{};
  for (final feed in layout.feeds) {
    final from = feed.from;
    final target = feed.target;
    if (feed.float && from is PlayoffGroupPos && target is PlayoffBye) {
      groupAnchorOf[target] = from;
    }
    if (from.column < firstColumn || feed.float) continue;
    final bucket = from.column == 0 && target.column == 1
        ? openingFeedersByTarget
        : feedersByTarget;
    (bucket[target] ??= []).add(from);
  }
  void shiftBranch(PlayoffPos p, double distance, Set<PlayoffPos> visited) {
    if (!visited.add(p)) return;
    p.center += distance;
    for (final f in feedersByTarget[p] ?? const <PlayoffPos>[]) {
      shiftBranch(f, distance, visited);
    }
  }

  double mean(List<PlayoffPos> l) =>
      l.fold(0.0, (sum, p) => sum + p.center) / l.length;
  var column = -1;
  var previousBottom = 0.0;
  var previousWasOpening = false;
  var previousWasGroup = false;
  var groupSeen = false;
  for (final position in positions) {
    if (position.column < firstColumn) continue;
    if (position.column != column) {
      column = position.column;
      previousBottom = 0;
      previousWasOpening = false;
      previousWasGroup = false;
      groupSeen = false;
    }
    final isBye = position is PlayoffBye;
    final isGroupCard = position is PlayoffGroupPos;
    final fallback = isBye
        ? _kByeFallbackHeight
        : isGroupCard
        ? kPlayoffGroupCardRows * rowPitch - gap
        : rowPitch - gap;
    final height = cardHeights[position.measureKey ?? ''] ?? fallback;
    final feeders = feedersByTarget[position];
    final openingFeeders = openingFeedersByTarget[position];
    final phase = position is PlayoffNode ? position.fixture.phase : null;
    final isGroup = isGroupCard || phase == 'GROUP';
    final isOpening = phase == 'OPENING';
    final minTop =
        previousBottom +
        (previousBottom != 0 ? gap : 0) +
        ((isGroup && previousWasOpening) || (isOpening && previousWasGroup)
            ? _kOpeningGroupGap
            : 0);
    final anchor = groupAnchorOf[position];
    // Later windows pack cards without a visible feeder from the column top;
    // a pairing below a group card packs under it like the cards above it.
    final double desired;
    if (openingFeeders != null) {
      desired = mean(openingFeeders);
    } else if (feeders != null) {
      desired = mean(feeders);
    } else if (anchor != null && anchor.column >= firstColumn) {
      desired = anchor.center;
    } else if (firstColumn > 0 || isGroupCard || (isOpening && groupSeen)) {
      desired = minTop + height / 2;
    } else {
      desired = position.center;
    }
    final displacement = (minTop - (desired - height / 2)).clamp(0.0, 1e12);
    if (feeders != null && displacement > 0) {
      final visited = <PlayoffPos>{};
      for (final f in feeders) {
        shiftBranch(f, displacement, visited);
      }
    }
    final top = desired - height / 2 > minTop ? desired - height / 2 : minTop;
    position.center = top + height / 2;
    previousBottom = top + height;
    previousWasOpening = isOpening;
    previousWasGroup = isGroup;
    groupSeen = groupSeen || isGroup;
  }
}

/// Reuse a vertical lane only when it cannot touch a line to another target.
/// Returns, per feed, the fraction of the gap where its vertical segment sits.
Map<PlayoffFeed, double> playoffConnectorBends(List<PlayoffFeed> feeds) {
  final gaps = <int, Map<PlayoffPos, List<PlayoffFeed>>>{};
  for (final feed in feeds) {
    final targets = gaps[feed.from.column] ??= {};
    (targets[feed.target] ??= []).add(feed);
  }
  final bends = <PlayoffFeed, double>{};
  for (final targets in gaps.values) {
    final spans =
        [
          for (final e in targets.entries)
            (
              incoming: e.value,
              top: [
                e.key.center,
                ...e.value.map((f) => f.from.center),
              ].reduce((a, b) => a < b ? a : b),
              bottom: [
                e.key.center,
                ...e.value.map((f) => f.from.center),
              ].reduce((a, b) => a > b ? a : b),
            ),
        ]..sort(
          (a, b) => a.top != b.top
              ? a.top.compareTo(b.top)
              : a.bottom.compareTo(b.bottom),
        );
    final laneEnds = <double>[];
    final routes = <({List<PlayoffFeed> incoming, int lane})>[];
    for (final span in spans) {
      final available = laneEnds.indexWhere((end) => end + 2 < span.top);
      final lane = available == -1 ? laneEnds.length : available;
      if (lane == laneEnds.length) {
        laneEnds.add(span.bottom);
      } else {
        laneEnds[lane] = span.bottom;
      }
      routes.add((incoming: span.incoming, lane: lane));
    }
    final lanes = laneEnds.length;
    final step = 0.7 / (lanes > 1 ? lanes - 1 : 1);
    final stride = step < 0.2 ? step : 0.2;
    for (final route in routes) {
      final bend = 0.5 + (route.lane - (lanes - 1) / 2) * stride;
      for (final feed in route.incoming) {
        bends[feed] = bend;
      }
    }
  }
  return bends;
}
