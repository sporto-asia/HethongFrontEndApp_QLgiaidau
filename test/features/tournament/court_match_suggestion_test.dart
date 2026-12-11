import 'package:app_quanly_giaidau/data/models/match_model.dart';
import 'package:app_quanly_giaidau/features/tournament/utils/court_match_suggestion.dart';
import 'package:flutter_test/flutter_test.dart';

MatchModel _match({
  required String id,
  required int round,
  required int matchNumber,
  String team1Id = 't1',
  String team2Id = 't2',
  String status = 'SCHEDULED',
  String? courtId,
  String? courtName,
  String? groupName,
  String? stageType,
  DateTime? scheduledTime,
  DateTime? updatedAt,
}) {
  return MatchModel(
    id: id,
    round: round,
    matchNumber: matchNumber,
    team1Id: team1Id,
    team2Id: team2Id,
    team1Name: team1Id,
    team2Name: team2Id,
    status: status,
    bracketPosition: BracketPosition(round: round, position: matchNumber),
    courtId: courtId,
    courtName: courtName,
    groupName: groupName,
    stageType: stageType,
    scheduledTime: scheduledTime,
    updatedAt: updatedAt ?? DateTime(2026, 12, 8, 9),
  );
}

void main() {
  group('suggestNextMatchForCourt', () {
    test('group stage prefers same group as court history and checked-in players', () {
      final matches = [
        _match(
          id: 'done-a1',
          round: 1,
          matchNumber: 1,
          status: 'COMPLETED',
          courtId: 'c1',
          courtName: 'Sân 1',
          groupName: 'A',
          stageType: 'GROUP_STAGE',
          updatedAt: DateTime(2026, 12, 8, 9, 30),
        ),
        _match(
          id: 'q-b1',
          round: 1,
          matchNumber: 1,
          team1Id: 'b1',
          team2Id: 'b2',
          groupName: 'B',
          stageType: 'GROUP_STAGE',
        ),
        _match(
          id: 'q-a2',
          round: 1,
          matchNumber: 2,
          team1Id: 'a3',
          team2Id: 'a4',
          groupName: 'A',
          stageType: 'GROUP_STAGE',
        ),
        _match(
          id: 'q-a3',
          round: 1,
          matchNumber: 3,
          team1Id: 'a5',
          team2Id: 'a6',
          groupName: 'A',
          stageType: 'GROUP_STAGE',
        ),
      ];

      final suggestion = suggestNextMatchForCourt(
        courtId: 'c1',
        allMatches: matches,
        presentParticipantIds: {'a5', 'a6'},
      );

      expect(suggestion, isNotNull);
      expect(suggestion!.match.id, 'q-a3');
      expect(suggestion.reason, CourtSuggestionReason.sameGroup);
      expect(suggestion.groupName, 'A');
      expect(suggestion.readyCount, 2);
    });

    test('group stage falls back to other group when same group has no queued matches', () {
      final matches = [
        _match(
          id: 'done-a1',
          round: 1,
          matchNumber: 1,
          status: 'COMPLETED',
          courtId: 'c1',
          courtName: 'Sân 1',
          groupName: 'A',
          stageType: 'GROUP_STAGE',
        ),
        _match(
          id: 'q-b1',
          round: 1,
          matchNumber: 1,
          team1Id: 'b1',
          team2Id: 'b2',
          groupName: 'B',
          stageType: 'GROUP_STAGE',
        ),
      ];

      final suggestion = suggestNextMatchForCourt(
        courtId: 'c1',
        allMatches: matches,
        presentParticipantIds: {'b1', 'b2'},
      );

      expect(suggestion, isNotNull);
      expect(suggestion!.match.id, 'q-b1');
      expect(suggestion.reason, CourtSuggestionReason.otherGroup);
      expect(suggestion.groupName, 'B');
    });

    test('knockout prioritizes earliest round then checked-in readiness', () {
      final matches = [
        _match(
          id: 'done-ko',
          round: 1,
          matchNumber: 1,
          status: 'COMPLETED',
          courtId: 'c1',
          courtName: 'Sân 1',
          stageType: 'KNOCKOUT',
        ),
        _match(
          id: 'qf-1',
          round: 2,
          matchNumber: 1,
          team1Id: 'p1',
          team2Id: 'p2',
          stageType: 'KNOCKOUT',
        ),
        _match(
          id: 'r1-2',
          round: 1,
          matchNumber: 2,
          team1Id: 'p3',
          team2Id: 'p4',
          stageType: 'KNOCKOUT',
        ),
        _match(
          id: 'r1-3',
          round: 1,
          matchNumber: 3,
          team1Id: 'p5',
          team2Id: 'p6',
          stageType: 'KNOCKOUT',
        ),
      ];

      final suggestion = suggestNextMatchForCourt(
        courtId: 'c1',
        allMatches: matches,
        presentParticipantIds: {'p1', 'p2', 'p5', 'p6'},
      );

      expect(suggestion, isNotNull);
      expect(suggestion!.match.id, 'r1-3');
      expect(suggestion.reason, CourtSuggestionReason.knockoutEarliestRound);
      expect(suggestion.readyCount, 2);
    });
  });
}
