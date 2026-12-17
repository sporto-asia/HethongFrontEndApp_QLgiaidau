import 'package:app_quanly_giaidau/data/models/match_model.dart';

/// Origin of one participant slot in a Playoff fixture.
class PlayoffSource {
  const PlayoffSource({
    required this.kind,
    required this.label,
    this.drawNumber,
    this.matchId,
    this.rank,
    this.group,
    this.bypass = const [],
  });

  final String kind;
  final String label;
  final int? drawNumber;
  final String? matchId;

  /// `GROUP_RANK` only: the group rank that fills this slot.
  final int? rank;

  /// `GROUP_RANK` only, set when the bracket has several groups (absent = 1).
  final int? group;

  /// Phases this slot skips (`PLAYOFF`, `KNOCKOUT`).
  final List<String> bypass;

  static PlayoffSource? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final kind = raw['kind'];
    final label = raw['label'];
    if (kind is! String || kind.trim().isEmpty) return null;
    if (label is! String || label.trim().isEmpty) return null;
    final drawNumber = raw['drawNumber'];
    final matchId = raw['matchId'];
    return PlayoffSource(
      kind: kind.trim(),
      label: label,
      drawNumber: drawNumber is num ? drawNumber.toInt() : null,
      matchId: matchId is String && matchId.isNotEmpty ? matchId : null,
      rank: _intOrNull(raw['rank']),
      group: _intOrNull(raw['group']),
      bypass: raw['bypass'] is List
          ? List.unmodifiable([
              for (final b in raw['bypass'] as List) b.toString(),
            ])
          : const [],
    );
  }
}

/// One fixture inside `roundConfig.playoff.fixtures`.
class PlayoffFixture {
  const PlayoffFixture({
    required this.id,
    required this.code,
    required this.phase,
    required this.round,
    required this.position,
    required this.sources,
    this.finalGame,
    this.group,
  });

  final String id;
  final int code;
  final String phase;
  final int round;
  final int position;
  final List<PlayoffSource> sources;
  final int? finalGame;

  /// GROUP fixtures of a bracket with several groups: 1-based group index.
  final int? group;

  static PlayoffFixture? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final code = raw['code'];
    final phase = raw['phase'];
    final round = raw['round'];
    final position = raw['position'];
    final rawSources = raw['sources'];
    if (id is! String || id.isEmpty) return null;
    if (code is! num || round is! num || position is! num) return null;
    if (phase is! String || phase.trim().isEmpty) return null;
    if (rawSources is! List || rawSources.length != 2) return null;

    final sources = <PlayoffSource>[];
    for (final item in rawSources) {
      final parsed = PlayoffSource.tryParse(item);
      if (parsed == null) return null;
      sources.add(parsed);
    }

    final finalGame = raw['finalGame'];
    return PlayoffFixture(
      id: id,
      code: code.toInt(),
      phase: phase.trim(),
      round: round.toInt(),
      position: position.toInt(),
      sources: List.unmodifiable(sources),
      finalGame: finalGame is num ? finalGame.toInt() : null,
      group: _intOrNull(raw['group']),
    );
  }
}

int? _intOrNull(Object? value) => value is num ? value.toInt() : null;

/// One row of a group's read-time standings (`groups[].table`).
class PlayoffGroupTableRow {
  const PlayoffGroupTableRow({
    required this.participantId,
    this.played = 0,
    this.wins = 0,
    this.losses = 0,
    this.setDiff,
    this.gameDiff = 0,
    this.gamesWon = 0,
    this.rank,
    this.decidedBy,
  });

  final String participantId;
  final int played;
  final int wins;
  final int losses;

  /// Null while every group match was a single set.
  final int? setDiff;
  final int gameDiff;
  final int gamesWon;
  final int? rank;

  /// Tie-break step that separated this team from its neighbour
  /// (`WINS`, `SET_DIFF`, `GAME_DIFF`, `GAMES_WON`, `HEAD_TO_HEAD`, `ORGANIZER`).
  final String? decidedBy;

  static PlayoffGroupTableRow? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['participantId'];
    if (id is! String || id.isEmpty) return null;
    final decidedBy = raw['decidedBy'];
    return PlayoffGroupTableRow(
      participantId: id,
      played: _intOrNull(raw['played']) ?? 0,
      wins: _intOrNull(raw['wins']) ?? 0,
      losses: _intOrNull(raw['losses']) ?? 0,
      setDiff: _intOrNull(raw['setDiff']),
      gameDiff: _intOrNull(raw['gameDiff']) ?? 0,
      gamesWon: _intOrNull(raw['gamesWon']) ?? 0,
      rank: _intOrNull(raw['rank']),
      decidedBy: decidedBy is String ? decidedBy : null,
    );
  }
}

/// State of one Playoff group (`roundConfig.playoff.groups[]`, or the legacy
/// single `group`). Unknown fields are ignored so larger groups still parse.
class PlayoffGroupState {
  const PlayoffGroupState({
    required this.status,
    required this.order,
    this.index = 1,
    this.resolution,
    this.table = const [],
    this.playedCount,
    this.totalCount,
  });

  /// `WAITING`, `TIED` or `RANKED`.
  final String status;
  final List<String> order;

  /// 1-based group number.
  final int index;

  /// `DRAW` or `MINI_ROUND_ROBIN` after an organizer settled a tie.
  final String? resolution;
  final List<PlayoffGroupTableRow> table;
  final int? playedCount;
  final int? totalCount;

  static PlayoffGroupState? tryParse(Object? raw, {int index = 1}) {
    if (raw is! Map) return null;
    final status = raw['status'];
    if (status is! String || status.trim().isEmpty) return null;
    final rawOrder = raw['order'];
    final order = rawOrder is List
        ? [for (final item in rawOrder) item.toString()]
        : const <String>[];
    final rawTable = raw['table'];
    final table = rawTable is List
        ? [for (final row in rawTable) ?PlayoffGroupTableRow.tryParse(row)]
        : const <PlayoffGroupTableRow>[];
    final resolution = raw['resolution'];
    return PlayoffGroupState(
      status: status.trim().toUpperCase(),
      order: List.unmodifiable(order),
      index: _intOrNull(raw['index']) ?? index,
      resolution: resolution is String ? resolution : null,
      table: List.unmodifiable(table),
      playedCount: _intOrNull(raw['playedCount']),
      totalCount: _intOrNull(raw['totalCount']),
    );
  }
}

/// One drawn slot (`roundConfig.playoff.draw[]`).
typedef PlayoffDrawEntry = ({int number, String? participantId});

/// GROUP fixtures of one group with the draw numbers they use.
typedef PlayoffGroupSet = ({
  int index,
  List<PlayoffFixture> fixtures,
  List<int> drawNumbers,
});

/// Podium participant IDs for a finished Playoff stage (`roundConfig.playoff.final`).
class PlayoffFinalResult {
  const PlayoffFinalResult({
    this.winnerId,
    this.runnerUpId,
    this.bronzeIds = const [],
  });

  final String? winnerId;
  final String? runnerUpId;
  final List<String> bronzeIds;

  bool get hasAny =>
      (winnerId != null && winnerId!.isNotEmpty) ||
      (runnerUpId != null && runnerUpId!.isNotEmpty) ||
      bronzeIds.isNotEmpty;

  static PlayoffFinalResult? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final winnerId = raw['winnerId']?.toString();
    final runnerUpId = raw['runnerUpId']?.toString();
    final rawBronze = raw['bronzeIds'];
    final bronzeIds = rawBronze is List
        ? [
            for (final id in rawBronze)
              if (id != null && id.toString().isNotEmpty) id.toString(),
          ]
        : const <String>[];
    return PlayoffFinalResult(
      winnerId: winnerId != null && winnerId.isNotEmpty ? winnerId : null,
      runnerUpId: runnerUpId != null && runnerUpId.isNotEmpty
          ? runnerUpId
          : null,
      bronzeIds: List.unmodifiable(bronzeIds),
    );
  }
}

/// Read-only model of a `PLAYOFF_KNOCKOUT` stage (`version == 1`).
class PlayoffBracket {
  const PlayoffBracket({
    required this.version,
    required this.finalBestOf,
    required this.knockoutRounds,
    required this.fixtures,
    this.group,
    this.groups = const [],
    this.draw = const [],
    this.seedingPolicy,
    this.oddEntryMode,
    this.finalResult,
    this.matches = const [],
  });

  final int version;
  final int finalBestOf;
  final int knockoutRounds;
  final List<PlayoffFixture> fixtures;
  final PlayoffGroupState? group;

  /// Every group in index order; older servers send only [group] (read as
  /// group 1).
  final List<PlayoffGroupState> groups;
  final List<PlayoffDrawEntry> draw;

  /// `CROSS_V1` / `STANDARD_V1`; absent on older brackets.
  final String? seedingPolicy;

  /// `oddEntry.mode` (`GROUP`, `LUCKY`, …); absent when the bracket has no odd team.
  final String? oddEntryMode;
  final PlayoffFinalResult? finalResult;
  final List<MatchModel> matches;

  /// GROUP fixtures split into groups: by `fixture.group` when present, else
  /// by shared draw numbers. Numbered 1..k in draw order.
  List<PlayoffGroupSet> groupSets() {
    final pool = fixtures.where((f) => f.phase == 'GROUP').toList();
    List<int> numbersOf(PlayoffFixture f) => [
      for (final s in f.sources)
        if (s.kind == 'DRAW' && s.drawNumber != null) s.drawNumber!,
    ];
    final buckets = <List<PlayoffFixture>>[];
    if (pool.any((f) => f.group != null)) {
      final byIndex = <int, List<PlayoffFixture>>{};
      for (final f in pool) {
        (byIndex[f.group ?? 1] ??= []).add(f);
      }
      final keys = byIndex.keys.toList()..sort();
      buckets.addAll([for (final k in keys) byIndex[k]!]);
    } else {
      for (final f in pool) {
        final numbers = numbersOf(f).toSet();
        final linked = buckets
            .where((b) => b.any((o) => numbersOf(o).any(numbers.contains)))
            .toList();
        final merged = [for (final b in linked) ...b, f];
        buckets
          ..removeWhere(linked.contains)
          ..add(merged);
      }
    }
    final sets = [
      for (final b in buckets)
        (
          fixtures: b,
          numbers: ({for (final f in b) ...numbersOf(f)}.toList()..sort()),
        ),
    ];
    if (!pool.any((f) => f.group != null)) {
      sets.sort(
        (a, b) =>
            (a.numbers.firstOrNull ?? 0).compareTo(b.numbers.firstOrNull ?? 0),
      );
    }
    return [
      for (var i = 0; i < sets.length; i++)
        (
          index: i + 1,
          fixtures: sets[i].fixtures,
          drawNumbers: sets[i].numbers,
        ),
    ];
  }

  /// Parses `roundConfig.playoff`. Returns `null` when [raw] is malformed.
  static PlayoffBracket? tryParse(
    Object? raw, {
    List<MatchModel> matches = const [],
  }) {
    if (raw is! Map) return null;
    final version = raw['version'];
    final knockoutRounds = raw['knockoutRounds'];
    final rawFixtures = raw['fixtures'];
    if (version is! num || version.toInt() != 1) return null;
    if (knockoutRounds is! num || knockoutRounds.toInt() < 1) return null;
    if (rawFixtures is! List) return null;

    final fixtures = <PlayoffFixture>[];
    for (final item in rawFixtures) {
      final parsed = PlayoffFixture.tryParse(item);
      if (parsed == null) return null;
      fixtures.add(parsed);
    }

    final rawBestOf = raw['finalBestOf'];
    final finalBestOf = rawBestOf is num && rawBestOf.toInt() == 3 ? 3 : 1;

    final group = raw['group'] == null
        ? null
        : PlayoffGroupState.tryParse(raw['group']);
    final rawGroups = raw['groups'];
    final groups = rawGroups is List && rawGroups.isNotEmpty
        ? [
            for (var i = 0; i < rawGroups.length; i++)
              ?PlayoffGroupState.tryParse(rawGroups[i], index: i + 1),
          ]
        : [?group];
    final rawDraw = raw['draw'];
    final draw = rawDraw is List
        ? [
            for (final entry in rawDraw)
              if (entry is Map && entry['number'] is num)
                (
                  number: (entry['number'] as num).toInt(),
                  participantId: entry['participantId']?.toString(),
                ),
          ]
        : const <PlayoffDrawEntry>[];
    final rawOddEntry = raw['oddEntry'];
    final oddEntryMode = rawOddEntry is Map && rawOddEntry['mode'] is String
        ? rawOddEntry['mode'] as String
        : null;
    final finalResult = raw['final'] == null
        ? null
        : PlayoffFinalResult.tryParse(raw['final']);

    return PlayoffBracket(
      version: version.toInt(),
      finalBestOf: finalBestOf,
      knockoutRounds: knockoutRounds.toInt(),
      fixtures: List.unmodifiable(fixtures),
      group: group,
      groups: List.unmodifiable(groups),
      draw: List.unmodifiable(draw),
      seedingPolicy: raw['seedingPolicy'] is String
          ? raw['seedingPolicy'] as String
          : null,
      oddEntryMode: oddEntryMode,
      finalResult: finalResult,
      matches: List.unmodifiable(matches),
    );
  }

  /// Parses a single `PLAYOFF_KNOCKOUT` stage object from `GET /tournaments/:id/bracket`.
  static PlayoffBracket? fromStage(Map<String, dynamic> stage) {
    if (stage['type'] != 'PLAYOFF_KNOCKOUT') return null;
    final roundConfig = stage['roundConfig'];
    if (roundConfig is! Map) return null;
    final rawPlayoff = roundConfig['playoff'];
    final rawGroups = stage['groups'];
    final matches = <MatchModel>[];
    if (rawGroups is List) {
      for (final group in rawGroups) {
        if (group is! Map) continue;
        final rawMatches = group['matches'];
        if (rawMatches is! List) continue;
        for (final m in rawMatches) {
          if (m is Map<String, dynamic>) {
            matches.add(MatchModel.fromJson(m, m['id']?.toString() ?? ''));
          } else if (m is Map) {
            final map = Map<String, dynamic>.from(m);
            matches.add(MatchModel.fromJson(map, map['id']?.toString() ?? ''));
          }
        }
      }
    }
    return tryParse(rawPlayoff, matches: matches);
  }
}
