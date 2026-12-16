import 'package:app_quanly_giaidau/data/models/match_recording_catalog_model.dart';
import 'package:app_quanly_giaidau/domain/entities/match.dart';

final RegExp _naturalChunkPattern = RegExp(r'\d+|\D+');

bool hasAssignedCourt(MatchModel match) =>
    (match.courtId?.trim().isNotEmpty ?? false) ||
    (match.courtName?.trim().isNotEmpty ?? false);

String? normalizedCourtName(MatchModel match) {
  final name = match.courtName?.trim();
  if (name != null && name.isNotEmpty) return name;
  return null;
}

/// Natural comparator for court names so "Sân 2" comes before "Sân 10".
int compareNaturalCourtNames(String a, String b) {
  final chunksA = _naturalChunkPattern
      .allMatches(a.trim())
      .map((m) => m.group(0)!)
      .toList();
  final chunksB = _naturalChunkPattern
      .allMatches(b.trim())
      .map((m) => m.group(0)!)
      .toList();
  final minLen = chunksA.length < chunksB.length
      ? chunksA.length
      : chunksB.length;
  for (var i = 0; i < minLen; i++) {
    final ca = chunksA[i];
    final cb = chunksB[i];
    final na = int.tryParse(ca);
    final nb = int.tryParse(cb);
    if (na != null && nb != null) {
      final numCmp = na.compareTo(nb);
      if (numCmp != 0) return numCmp;
      final lenCmp = ca.length.compareTo(cb.length);
      if (lenCmp != 0) return lenCmp;
    } else {
      final strCmp = ca.toLowerCase().compareTo(cb.toLowerCase());
      if (strCmp != 0) return strCmp;
    }
  }
  final countCmp = chunksA.length.compareTo(chunksB.length);
  if (countCmp != 0) return countCmp;
  return a.toLowerCase().compareTo(b.toLowerCase());
}

int _upcomingMatchTier(MatchModel match) {
  if (!hasAssignedCourt(match)) return 3;
  final slot = match.operationsSlot?.trim().toUpperCase();
  return switch (slot) {
    'PRIMARY' => 0,
    'PREPARED' => 1,
    _ => 2,
  };
}

int _compareNullableDateAsc(DateTime? a, DateTime? b) {
  if (a == null && b == null) return 0;
  if (a == null) return 1;
  if (b == null) return -1;
  return a.compareTo(b);
}

int _effectiveRoundNumber(MatchModel m) =>
    m.bracketPosition.round > 0 ? m.bracketPosition.round : m.round;

int _effectiveMatchOrder(MatchModel m) =>
    m.bracketPosition.position > 0 ? m.bracketPosition.position : m.matchNumber;

/// Sorts upcoming matches across 4 priority tiers:
/// 1) Assigned court + `PRIMARY`, 2) Assigned court + `PREPARED`,
/// 3) Assigned court without operations slot, 4) Unassigned court.
int compareUpcomingRefereeMatches(MatchModel a, MatchModel b) {
  final tierA = _upcomingMatchTier(a);
  final tierB = _upcomingMatchTier(b);
  if (tierA != tierB) return tierA.compareTo(tierB);

  if (tierA <= 2) {
    final courtA = normalizedCourtName(a) ?? a.courtId?.trim() ?? '';
    final courtB = normalizedCourtName(b) ?? b.courtId?.trim() ?? '';
    if (courtA.isEmpty != courtB.isEmpty) {
      return courtA.isEmpty ? 1 : -1;
    }
    final courtCmp = compareNaturalCourtNames(courtA, courtB);
    if (courtCmp != 0) return courtCmp;

    final timeCmp = _compareNullableDateAsc(a.scheduledTime, b.scheduledTime);
    if (timeCmp != 0) return timeCmp;

    final orderCmp = _effectiveMatchOrder(a).compareTo(_effectiveMatchOrder(b));
    if (orderCmp != 0) return orderCmp;
    return a.id.compareTo(b.id);
  }

  final timeCmp = _compareNullableDateAsc(a.scheduledTime, b.scheduledTime);
  if (timeCmp != 0) return timeCmp;

  final roundCmp = _effectiveRoundNumber(a).compareTo(_effectiveRoundNumber(b));
  if (roundCmp != 0) return roundCmp;

  final orderCmp = _effectiveMatchOrder(a).compareTo(_effectiveMatchOrder(b));
  if (orderCmp != 0) return orderCmp;
  return a.id.compareTo(b.id);
}

int _compareCourtAndScheduleTieBreaker(MatchModel a, MatchModel b) {
  final courtA = normalizedCourtName(a) ?? a.courtId?.trim() ?? '';
  final courtB = normalizedCourtName(b) ?? b.courtId?.trim() ?? '';
  if (courtA.isEmpty != courtB.isEmpty) {
    return courtA.isEmpty ? 1 : -1;
  }
  if (courtA.isNotEmpty) {
    final courtCmp = compareNaturalCourtNames(courtA, courtB);
    if (courtCmp != 0) return courtCmp;
  }

  final timeCmp = _compareNullableDateAsc(a.scheduledTime, b.scheduledTime);
  if (timeCmp != 0) return timeCmp;

  final roundCmp = _effectiveRoundNumber(a).compareTo(_effectiveRoundNumber(b));
  if (roundCmp != 0) return roundCmp;

  final orderCmp = _effectiveMatchOrder(a).compareTo(_effectiveMatchOrder(b));
  if (orderCmp != 0) return orderCmp;
  return a.id.compareTo(b.id);
}

bool _isLiveWithStream(
  MatchModel match,
  Map<String, MatchLivestreamSummary>? livestreams,
) =>
    match.isLive && !match.isCompleted && (livestreams?[match.id]?.isLive == true);

/// Sorts in-progress referee desk matches, prioritizing matches that currently
/// have an active livestream (`streamStatus == LIVE`) at the top.
int compareLiveRefereeMatches(
  MatchModel a,
  MatchModel b, {
  Map<String, MatchLivestreamSummary>? livestreams,
}) {
  final streamA = _isLiveWithStream(a, livestreams);
  final streamB = _isLiveWithStream(b, livestreams);
  if (streamA != streamB) return streamA ? -1 : 1;
  return _compareCourtAndScheduleTieBreaker(a, b);
}

int _allRefereeMatchTier(
  MatchModel match,
  Map<String, MatchLivestreamSummary>? livestreams,
) {
  if (_isLiveWithStream(match, livestreams)) return 0;
  if (match.isLive && !match.isCompleted) return 1;
  if (!match.isCompleted) return 2;
  return 3;
}

/// Sorts the "All" tab on the referee desk:
/// 1) Live + actively streaming, 2) Other live matches,
/// 3) Upcoming matches (via [compareUpcomingRefereeMatches]), 4) Completed.
int compareAllRefereeMatches(
  MatchModel a,
  MatchModel b, {
  Map<String, MatchLivestreamSummary>? livestreams,
}) {
  final tierA = _allRefereeMatchTier(a, livestreams);
  final tierB = _allRefereeMatchTier(b, livestreams);
  if (tierA != tierB) return tierA.compareTo(tierB);
  if (tierA == 2) return compareUpcomingRefereeMatches(a, b);
  return _compareCourtAndScheduleTieBreaker(a, b);
}

int _operatingWithinCourtTier(MatchModel match) {
  if (match.isLive && !match.isCompleted) return 0;
  final slot = match.operationsSlot?.trim().toUpperCase();
  return switch (slot) {
    'PRIMARY' => 1,
    'PREPARED' => 3,
    _ => 2,
  };
}

/// Sorts the "Operating" (Đang vận hành) tab on the referee desk:
/// 1) Live + actively streaming at the very top,
/// 2) Natural court order ("Sân 1", "Sân 2", "Sân 10"...; unassigned last),
/// 3) Within the same court: ongoing / PRIMARY first, then others, then PREPARED,
/// 4) Scheduled time, round, match order, id.
int compareOperatingRefereeMatches(
  MatchModel a,
  MatchModel b, {
  Map<String, MatchLivestreamSummary>? livestreams,
}) {
  final streamA = _isLiveWithStream(a, livestreams);
  final streamB = _isLiveWithStream(b, livestreams);
  if (streamA != streamB) return streamA ? -1 : 1;

  final courtA = normalizedCourtName(a) ?? a.courtId?.trim() ?? '';
  final courtB = normalizedCourtName(b) ?? b.courtId?.trim() ?? '';
  if (courtA.isEmpty != courtB.isEmpty) {
    return courtA.isEmpty ? 1 : -1;
  }
  if (courtA.isNotEmpty) {
    final courtCmp = compareNaturalCourtNames(courtA, courtB);
    if (courtCmp != 0) return courtCmp;
  }

  final withinA = _operatingWithinCourtTier(a);
  final withinB = _operatingWithinCourtTier(b);
  if (withinA != withinB) return withinA.compareTo(withinB);

  final timeCmp = _compareNullableDateAsc(a.scheduledTime, b.scheduledTime);
  if (timeCmp != 0) return timeCmp;

  final roundCmp = _effectiveRoundNumber(a).compareTo(_effectiveRoundNumber(b));
  if (roundCmp != 0) return roundCmp;

  final orderCmp = _effectiveMatchOrder(a).compareTo(_effectiveMatchOrder(b));
  if (orderCmp != 0) return orderCmp;
  return a.id.compareTo(b.id);
}
