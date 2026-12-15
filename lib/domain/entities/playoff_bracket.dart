import 'package:app_quanly_giaidau/data/models/match_model.dart';

/// Origin of one participant slot in a Playoff fixture.
class PlayoffSource {
  const PlayoffSource({
    required this.kind,
    required this.label,
    this.drawNumber,
    this.matchId,
  });

  final String kind;
  final String label;
  final int? drawNumber;
  final String? matchId;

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
  });

  final String id;
  final int code;
  final String phase;
  final int round;
  final int position;
  final List<PlayoffSource> sources;
  final int? finalGame;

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
    );
  }
}

/// Status of the Playoff sub-group (`roundConfig.playoff.group`).
class PlayoffGroupState {
  const PlayoffGroupState({required this.status, required this.order});

  final String status;
  final List<String> order;

  static PlayoffGroupState? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final status = raw['status'];
    if (status is! String || status.trim().isEmpty) return null;
    final rawOrder = raw['order'];
    final order = rawOrder is List
        ? [for (final item in rawOrder) item.toString()]
        : const <String>[];
    return PlayoffGroupState(
      status: status.trim().toUpperCase(),
      order: List.unmodifiable(order),
    );
  }
}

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
      runnerUpId:
          runnerUpId != null && runnerUpId.isNotEmpty ? runnerUpId : null,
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
    this.finalResult,
    this.matches = const [],
  });

  final int version;
  final int finalBestOf;
  final int knockoutRounds;
  final List<PlayoffFixture> fixtures;
  final PlayoffGroupState? group;
  final PlayoffFinalResult? finalResult;
  final List<MatchModel> matches;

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
    final finalResult = raw['final'] == null
        ? null
        : PlayoffFinalResult.tryParse(raw['final']);

    return PlayoffBracket(
      version: version.toInt(),
      finalBestOf: finalBestOf,
      knockoutRounds: knockoutRounds.toInt(),
      fixtures: List.unmodifiable(fixtures),
      group: group,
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
