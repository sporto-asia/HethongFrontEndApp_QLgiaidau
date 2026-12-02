import 'package:app_quanly_giaidau/core/participants/participant_display.dart';
import 'package:app_quanly_giaidau/domain/entities/organizer_ops.dart';
import 'package:flutter_test/flutter_test.dart';

OrganizerOpsParticipant _doublesParticipant({
  bool isPresent = false,
  List<OrganizerOpsMember>? members,
  Map<String, dynamic> customResponses = const {},
}) => OrganizerOpsParticipant(
  id: 'part-1',
  teamStatus: 'COMPLETE',
  isPaid: true,
  isPresent: isPresent,
  customResponses: customResponses,
  members:
      members ??
      const [
        OrganizerOpsMember(id: 'm1', userId: 'u1', fullName: 'Nguyen A'),
        OrganizerOpsMember(id: 'm2', userId: 'u2', fullName: 'Tran B'),
      ],
  players: const [
    ParticipantPlayer(slot: 1, userId: 'u1', fullName: 'Nguyen A'),
    ParticipantPlayer(slot: 2, userId: 'u2', fullName: 'Tran B'),
  ],
);

void main() {
  group('Per-member presence helpers', () {
    test('resolveParticipantPresence counts individual members', () {
      final p = _doublesParticipant(
        members: const [
          OrganizerOpsMember(
            id: 'm1',
            userId: 'u1',
            fullName: 'Nguyen A',
            isPresent: true,
          ),
          OrganizerOpsMember(
            id: 'm2',
            userId: 'u2',
            fullName: 'Tran B',
            isPresent: false,
          ),
        ],
      );
      final summary = resolveParticipantPresence(p);
      expect(summary.present, 1);
      expect(summary.total, 2);
      expect(summary.isFull, isFalse);
      expect(summary.isPartial, isTrue);
    });

    test('withMemberPresence updates member & recomputes isPresent', () {
      final initial = _doublesParticipant();
      final afterFirst = withMemberPresence(initial, 'm1', true);
      expect(afterFirst.isPresent, isFalse);
      expect(resolveParticipantPresence(afterFirst).present, 1);

      final afterSecond = withMemberPresence(afterFirst, 'm2', true);
      expect(afterSecond.isPresent, isTrue);
      expect(resolveParticipantPresence(afterSecond).isFull, isTrue);

      final afterClear = withMemberPresence(afterSecond, 'm1', false);
      expect(afterClear.isPresent, isFalse);
      expect(resolveParticipantPresence(afterClear).present, 1);
    });
  });
}
