import 'package:app_quanly_giaidau/domain/entities/playoff_bracket.dart';
import 'package:app_quanly_giaidau/features/bracket/utils/playoff_labels.dart';
import 'package:flutter_test/flutter_test.dart';

PlayoffFixture _fixture({
  String id = 'f1',
  int code = 1,
  required String phase,
  int round = 1,
  int position = 0,
  int? finalGame,
}) => PlayoffFixture(
  id: id,
  code: code,
  phase: phase,
  round: round,
  position: position,
  finalGame: finalGame,
  sources: const [
    PlayoffSource(kind: 'DRAW', label: '1'),
    PlayoffSource(kind: 'DRAW', label: '2'),
  ],
);

void main() {
  // Rule update 2026-12-17 (Web #57): group ranks read as the pairing after
  // the openings, like the organizers' sheet (11 openings → W12 / L12).
  test('playoffGroupRankLabel numbers group ranks after the openings', () {
    expect(playoffGroupRankLabel(rank: 1, group: 1, openingCount: 11), 'W12');
    expect(playoffGroupRankLabel(rank: 2, group: 1, openingCount: 11), 'L12');
    expect(playoffGroupRankLabel(rank: 2, group: 3, openingCount: 4), 'L7');
  });

  group('playoffSourceLabel', () {
    test('strips trailing (BYE) and converts W<n> to T<n>', () {
      expect(playoffSourceLabel('W16'), 'T16');
      expect(playoffSourceLabel('W16 (BYE)'), 'T16');
      expect(playoffSourceLabel('1 (BYE)'), '1');
      expect(playoffSourceLabel('T1'), 'T1');
      expect(playoffSourceLabel('B1'), 'B1');
      expect(playoffSourceLabel('TV1'), 'TV1');
      expect(playoffSourceLabel('PO1'), 'PO1');
      expect(playoffSourceLabel('12'), '12');
    });
  });

  group('playoffMatchLabel', () {
    test('formats OPENING, GROUP, PLAYOFF, and KNOCKOUT phases', () {
      expect(
        playoffMatchLabel(
          _fixture(phase: 'OPENING', code: 3),
          knockoutRounds: 4,
          finalBestOf: 1,
        ),
        'Trận 3',
      );
      expect(
        playoffMatchLabel(
          _fixture(phase: 'GROUP', code: 5),
          knockoutRounds: 4,
          finalBestOf: 1,
        ),
        'Trận 5',
      );
      expect(
        playoffMatchLabel(
          _fixture(phase: 'PLAYOFF', code: 17, position: 0),
          knockoutRounds: 4,
          finalBestOf: 1,
        ),
        'PO1',
      );
      expect(
        playoffMatchLabel(
          _fixture(phase: 'KNOCKOUT', code: 25, round: 1, position: 0),
          knockoutRounds: 5,
          finalBestOf: 1,
        ),
        'Trận 25',
      );
      expect(
        playoffMatchLabel(
          _fixture(phase: 'KNOCKOUT', code: 41, round: 3, position: 1),
          knockoutRounds: 5,
          finalBestOf: 1,
        ),
        'TK2',
      );
      expect(
        playoffMatchLabel(
          _fixture(phase: 'KNOCKOUT', code: 45, round: 4, position: 0),
          knockoutRounds: 5,
          finalBestOf: 1,
        ),
        'BK1',
      );
      expect(
        playoffMatchLabel(
          _fixture(phase: 'KNOCKOUT', code: 47, round: 5, position: 0),
          knockoutRounds: 5,
          finalBestOf: 1,
        ),
        'CK',
      );
      expect(
        playoffMatchLabel(
          _fixture(
            phase: 'KNOCKOUT',
            code: 48,
            round: 5,
            position: 0,
            finalGame: 2,
          ),
          knockoutRounds: 5,
          finalBestOf: 3,
        ),
        'CK · Ván 2',
      );
    });
  });
}
