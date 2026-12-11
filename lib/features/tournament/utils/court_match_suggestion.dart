import 'package:app_quanly_giaidau/core/utils/upcoming_match_sort.dart';
import 'package:app_quanly_giaidau/data/models/match_model.dart';

enum CourtSuggestionReason {
  /// Same group as the previous/active match on this court (1 group per court).
  sameGroup,

  /// Previous group on this court has no queued matches; picked another group.
  otherGroup,

  /// Knockout stage: earliest pending round with ready/checked-in athletes.
  knockoutEarliestRound,
}

class CourtMatchSuggestion {
  const CourtMatchSuggestion({
    required this.match,
    required this.reason,
    required this.readyCount,
    this.groupName,
  });

  final MatchModel match;
  final CourtSuggestionReason reason;

  /// Number of sides (0, 1, or 2) whose participants are marked present.
  final int readyCount;
  final String? groupName;
}

bool _isGroupMatch(MatchModel m) {
  final stage = (m.stageType ?? '').trim().toUpperCase();
  if (stage == 'GROUP_STAGE' || stage == 'ROUND_ROBIN') return true;
  return (m.groupName ?? '').trim().isNotEmpty;
}

int _readinessScore(MatchModel m, Set<String> presentIds) {
  if (presentIds.isEmpty) return 0;
  var count = 0;
  if (m.team1Id.isNotEmpty && presentIds.contains(m.team1Id)) count++;
  if (m.team2Id.isNotEmpty && presentIds.contains(m.team2Id)) count++;
  return count;
}

int _compareScheduledAndNumber(MatchModel a, MatchModel b) {
  final at = a.scheduledTime;
  final bt = b.scheduledTime;
  if (at != null && bt != null) {
    final cmp = at.compareTo(bt);
    if (cmp != 0) return cmp;
  } else if (at != null) {
    return -1;
  } else if (bt != null) {
    return 1;
  }
  final roundCmp = a.round.compareTo(b.round);
  if (roundCmp != 0) return roundCmp;
  return a.matchNumber.compareTo(b.matchNumber);
}

DateTime _matchRecency(MatchModel m) => m.updatedAt;

/// Suggests the best queued match to place onto a free [courtId].
///
/// - In **Group Stage** (when the court's most recent match is a group match, or
///   all queued matches are group matches), prefers matches from the **same
///   group** (preserving 1-group-per-court), prioritizing matches where both
///   sides are checked in. If that group has no queued matches left, falls back
///   to the group with the most queued matches.
/// - In **Knockout**, prioritizes the **earliest pending round**, then checked-in
///   readiness, then scheduled time / match number.
CourtMatchSuggestion? suggestNextMatchForCourt({
  required String courtId,
  required List<MatchModel> allMatches,
  Set<String> presentParticipantIds = const {},
}) {
  final queued = allMatches
      .where(
        (m) =>
            !m.isCompleted &&
            !m.isBye &&
            !hasAssignedCourt(m) &&
            m.team1Id.isNotEmpty &&
            m.team2Id.isNotEmpty,
      )
      .toList();
  if (queued.isEmpty) return null;

  // Determine the most recent match associated with this court.
  final courtHistory =
      allMatches
          .where((m) => (m.courtId ?? '').trim() == courtId.trim())
          .toList()
        ..sort((a, b) => _matchRecency(b).compareTo(_matchRecency(a)));

  final lastOnCourt = courtHistory.isNotEmpty ? courtHistory.first : null;
  final useGroupRule =
      (lastOnCourt != null && _isGroupMatch(lastOnCourt)) ||
      queued.every(_isGroupMatch);

  if (useGroupRule) {
    final targetGroup = lastOnCourt != null
        ? (lastOnCourt.groupName ?? '').trim()
        : '';

    if (targetGroup.isNotEmpty) {
      final sameGroupMatches =
          queued
              .where(
                (m) =>
                    (m.groupName ?? '').trim().toLowerCase() ==
                    targetGroup.toLowerCase(),
              )
              .toList()
            ..sort((a, b) {
              final readyCmp = _readinessScore(
                b,
                presentParticipantIds,
              ).compareTo(_readinessScore(a, presentParticipantIds));
              if (readyCmp != 0) return readyCmp;
              return _compareScheduledAndNumber(a, b);
            });

      if (sameGroupMatches.isNotEmpty) {
        final picked = sameGroupMatches.first;
        return CourtMatchSuggestion(
          match: picked,
          reason: CourtSuggestionReason.sameGroup,
          readyCount: _readinessScore(picked, presentParticipantIds),
          groupName: (picked.groupName ?? '').trim(),
        );
      }
    }

    // Fallback: pick from the group with the most queued matches (or any queued).
    final groupCounts = <String, int>{};
    for (final m in queued) {
      final g = (m.groupName ?? '').trim();
      if (g.isNotEmpty) {
        groupCounts[g] = (groupCounts[g] ?? 0) + 1;
      }
    }
    final fallbackSorted = List<MatchModel>.from(queued)
      ..sort((a, b) {
        final readyCmp = _readinessScore(
          b,
          presentParticipantIds,
        ).compareTo(_readinessScore(a, presentParticipantIds));
        if (readyCmp != 0) return readyCmp;
        final ga = groupCounts[(a.groupName ?? '').trim()] ?? 0;
        final gb = groupCounts[(b.groupName ?? '').trim()] ?? 0;
        if (gb != ga) return gb.compareTo(ga);
        return _compareScheduledAndNumber(a, b);
      });
    final picked = fallbackSorted.first;
    final pickedGroup = (picked.groupName ?? '').trim();
    return CourtMatchSuggestion(
      match: picked,
      reason: pickedGroup.isNotEmpty
          ? CourtSuggestionReason.otherGroup
          : CourtSuggestionReason.knockoutEarliestRound,
      readyCount: _readinessScore(picked, presentParticipantIds),
      groupName: pickedGroup.isEmpty ? null : pickedGroup,
    );
  }

  // Knockout rule: earliest round first -> checked-in readiness -> schedule/order.
  final koSorted = List<MatchModel>.from(queued)
    ..sort((a, b) {
      final roundCmp = a.round.compareTo(b.round);
      if (roundCmp != 0) return roundCmp;
      final readyCmp = _readinessScore(
        b,
        presentParticipantIds,
      ).compareTo(_readinessScore(a, presentParticipantIds));
      if (readyCmp != 0) return readyCmp;
      return _compareScheduledAndNumber(a, b);
    });
  final picked = koSorted.first;
  return CourtMatchSuggestion(
    match: picked,
    reason: CourtSuggestionReason.knockoutEarliestRound,
    readyCount: _readinessScore(picked, presentParticipantIds),
    groupName: null,
  );
}
