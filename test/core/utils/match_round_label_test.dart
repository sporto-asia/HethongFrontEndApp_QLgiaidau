import 'dart:ui';

import 'package:app_quanly_giaidau/core/utils/match_round_label.dart';
import 'package:app_quanly_giaidau/domain/entities/match.dart';
import 'package:app_quanly_giaidau/domain/entities/tournament.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

MatchModel _match(int round, int number) => MatchModel(
  id: 'm-$round-$number',
  round: round,
  matchNumber: number,
  team1Name: 'A$number',
  team2Name: 'B$number',
  status: 'scheduled',
  bracketPosition: BracketPosition(round: round, position: number),
  updatedAt: DateTime.utc(2026, 1, 1),
);

void main() {
  final vi = lookupAppLocalizations(const Locale('vi'));
  final en = lookupAppLocalizations(const Locale('en'));

  // Quy ước như web: vòng có N trận = "Vòng 1/N" (16 VĐV → 8 trận → Vòng 1/8).
  group('knockout round names follow the 1/N-matches convention', () {
    test('knockoutRoundName counts matches from the final', () {
      expect(MatchRoundLabel.knockoutRoundName(1, 4, l10n: vi), 'Vòng 1/8');
      expect(MatchRoundLabel.knockoutRoundName(1, 5, l10n: vi), 'Vòng 1/16');
      expect(MatchRoundLabel.knockoutRoundName(2, 4, l10n: vi), 'Tứ kết');
      // Tiếng Anh dùng số VĐV theo quy ước quốc tế.
      expect(MatchRoundLabel.knockoutRoundName(1, 4, l10n: en), 'Round of 16');
    });

    test('same-round match count: 8 matches is Vòng 1/8', () {
      final round1 = [for (var n = 1; n <= 8; n++) _match(1, n)];
      expect(
        MatchRoundLabel.formatRound(
          match: round1.first,
          allMatches: round1,
          l10n: vi,
        ),
        'Vòng 1/8',
      );
    });

    test('irregular round falls back to distance from the final', () {
      // Vòng 1 thiếu trận (BYE) nên không đủ 8 trận; nhánh có 4 vòng.
      final matches = [
        for (var n = 1; n <= 6; n++) _match(1, n),
        for (var n = 1; n <= 4; n++) _match(2, n),
        for (var n = 1; n <= 2; n++) _match(3, n),
        _match(4, 1),
      ];
      expect(
        MatchRoundLabel.formatRound(
          match: matches.first,
          allMatches: matches,
          l10n: vi,
        ),
        'Vòng 1/8',
      );
    });

    test('bracket size fallback: 16 slots in round 1 is Vòng 1/8', () {
      expect(
        MatchRoundLabel.formatRound(
          match: _match(1, 1),
          bracketSize: 16,
          l10n: vi,
        ),
        'Vòng 1/8',
      );
      expect(
        MatchRoundLabel.formatRound(
          match: _match(1, 1),
          bracketSize: 32,
          l10n: vi,
        ),
        'Vòng 1/16',
      );
      expect(
        MatchRoundLabel.formatRound(
          match: _match(2, 1),
          bracketSize: 16,
          l10n: vi,
        ),
        'Tứ kết',
      );
    });
  });

  test('swiss stage is labelled "Vòng N", not a knockout round', () {
    final match = MatchModel(
      id: 'swiss-1',
      round: 3,
      matchNumber: 1,
      stageType: 'SWISS',
      bracketPosition: const BracketPosition(round: 3, position: 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    );
    expect(
      MatchRoundLabel.formatRound(match: match, bracketSize: 4, l10n: vi),
      'Vòng 3',
    );
    expect(MatchRoundLabel.isGroupOrRoundRobin(match, 'round_robin'), isFalse);
  });
  // Như Web: bảng chỉ có ký hiệu thì ghi "Bảng X • Lượt n"; thẻ hẹp "Bảng X".
  group('group stage label matches the web', () {
    MatchModel groupMatch(String groupName, {int? leg}) => _match(3, 12)
        .copyWith(
          groupName: groupName,
          stageName: 'Vòng bảng',
          stageType: 'ROUND_ROBIN',
          leg: leg,
        );

    test('a bare letter becomes Bảng B with its leg', () {
      expect(
        MatchRoundLabel.formatRound(match: groupMatch('B'), l10n: vi),
        'Bảng B • Lượt 1',
      );
      expect(
        MatchRoundLabel.formatRound(
          match: groupMatch('B'),
          l10n: vi,
          short: true,
        ),
        'Bảng B',
      );
      expect(
        MatchRoundLabel.formatRound(match: groupMatch('B'), l10n: en),
        'Group B • Leg 1',
      );
    });

    test('a name that already says Bảng is not doubled', () {
      expect(
        MatchRoundLabel.formatRound(match: groupMatch('Bảng a'), l10n: vi),
        'Bảng A • Lượt 1',
      );
    });

    test('the return leg keeps its number', () {
      expect(
        MatchRoundLabel.formatRound(match: groupMatch('B', leg: 2), l10n: vi),
        'Bảng B • Lượt 2',
      );
    });
  });

  group('tournament / division fallback without allMatches', () {
    Tournament tournamentWith({
      String bracketType = 'SINGLE_ELIMINATION',
      int maxTeams = 16,
      List<TournamentDivision> divisions = const [],
    }) => Tournament(
      id: 't1',
      name: 'Test',
      sport: 'pickleball',
      format: bracketType.toLowerCase(),
      bracketType: bracketType,
      maxTeams: maxTeams,
      divisions: divisions,
      status: 'ongoing',
      adminToken: '',
      refereeToken: '',
      viewerToken: '',
      creatorId: 'user-1',
      startDate: DateTime.utc(2026, 1, 1),
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    );

    test('match tournamentConfig.bracketSize overrides tournament.maxTeams', () {
      final t = tournamentWith(maxTeams: 16);
      final m = _match(1, 1).copyWith(tournamentConfig: {'bracketSize': 8});
      expect(
        MatchRoundLabel.formatRound(match: m, tournament: t, l10n: vi),
        'Tứ kết',
      );
    });

    test('explicit stageName round overrides tournament.maxTeams', () {
      final t = tournamentWith(maxTeams: 16);
      final m = _match(1, 1).copyWith(stageName: 'Bán kết');
      expect(
        MatchRoundLabel.formatRound(match: m, tournament: t, l10n: vi),
        'Bán kết',
      );
    });

    test('matching division maxParticipants and bracketType are used', () {
      final t = tournamentWith(
        maxTeams: 16,
        divisions: const [
          TournamentDivision(
            id: 'div-32',
            name: 'Đôi nam',
            matchType: 'DOUBLES',
            bracketType: 'single_elimination',
            maxParticipants: 32,
          ),
          TournamentDivision(
            id: 'div-rr',
            name: 'Đôi nữ',
            matchType: 'DOUBLES',
            bracketType: 'round_robin',
            maxParticipants: 8,
          ),
        ],
      );
      expect(
        MatchRoundLabel.formatRound(
          match: _match(1, 1).copyWith(divisionId: 'div-32'),
          tournament: t,
          l10n: vi,
        ),
        'Vòng 1/16',
      );
      expect(
        MatchRoundLabel.formatRound(
          match: _match(2, 1).copyWith(divisionId: 'div-rr', groupName: 'A'),
          tournament: t,
          short: true,
          l10n: vi,
        ),
        'Bảng A',
      );
    });

    test('hybrid knockout without bracketSize falls back to Vòng N', () {
      final t = tournamentWith(bracketType: 'HYBRID', maxTeams: 16);
      expect(
        MatchRoundLabel.formatRound(
          match: _match(1, 1).copyWith(stageType: 'SINGLE_ELIMINATION'),
          tournament: t,
          l10n: vi,
        ),
        'Vòng 1',
      );
    });

    test('backend roundKind, roundSize, totalRounds override maxTeams', () {
      final t32 = tournamentWith(maxTeams: 32);
      final qf = MatchModel.fromJson({
        'id': 'm-qf',
        'round': 1,
        'matchNumber': 1,
        'status': 'ONGOING',
        'bracketBranch': 'MAIN',
        'roundName': 'Tứ kết',
        'totalRounds': 3,
        'roundKind': 'QUARTERFINAL',
        'roundSize': null,
        'stage': {'name': 'Vòng loại trực tiếp', 'type': 'SINGLE_ELIMINATION'},
        'updatedAt': '2026-12-15T12:40:00.000Z',
      }, 'm-qf');
      expect(
        MatchRoundLabel.formatRound(match: qf, tournament: t32, l10n: vi),
        'Tứ kết',
      );
      expect(
        MatchRoundLabel.formatRound(match: qf, tournament: t32, l10n: en),
        'Quarterfinal',
      );

      final r16 = qf.copyWith(
        roundKind: 'ROUND_OF',
        roundSize: 16,
        totalRounds: 4,
      );
      expect(
        MatchRoundLabel.formatRound(match: r16, tournament: t32, l10n: vi),
        'Vòng 1/8',
      );
      expect(
        MatchRoundLabel.formatRound(match: r16, tournament: t32, l10n: en),
        'Round of 16',
      );

      final thirdPlace = qf.copyWith(
        roundKind: 'THIRD_PLACE',
        roundName: 'Tranh hạng 3',
      );
      expect(
        MatchRoundLabel.formatRound(
          match: thirdPlace,
          tournament: t32,
          l10n: vi,
        ),
        'Tranh hạng 3',
      );

      final losersFinal = qf.copyWith(
        roundKind: 'FINAL',
        bracketPosition: const BracketPosition(
          bracket: 'losers',
          round: 3,
          position: 1,
        ),
      );
      expect(
        MatchRoundLabel.formatRound(
          match: losersFinal,
          tournament: t32,
          short: true,
          l10n: vi,
        ),
        'Chung kết (NT)',
      );
    });
  });

  group('playoff phases and division isolation', () {
    test('playoff phase branches render their phase name instead of Chung kết', () {
      MatchModel playoffMatch(String bracket, {int round = 1, String? code}) =>
          _match(round, 1).copyWith(
            matchCode: code,
            stageType: 'PLAYOFF_KNOCKOUT',
            bracketPosition: BracketPosition(
              bracket: bracket,
              round: round,
              position: 1,
            ),
          );

      final opening = playoffMatch('playoff_opening', code: 'PO-1');
      final subGroup = playoffMatch('playoff_group');
      final playoff = playoffMatch('playoff_playoff');
      final tiebreakPlayoff = playoffMatch('playoff');

      expect(
        MatchRoundLabel.formatRound(
          match: opening,
          allMatches: [opening],
          l10n: vi,
        ),
        'Vòng 1 - #PO-1',
      );
      expect(
        MatchRoundLabel.formatRound(
          match: opening,
          allMatches: [opening],
          l10n: en,
        ),
        'Round 1 - #PO-1',
      );
      expect(
        MatchRoundLabel.formatRound(
          match: subGroup,
          allMatches: [subGroup],
          l10n: vi,
        ),
        'Nhóm vòng tròn ba đội',
      );
      expect(
        MatchRoundLabel.formatRound(
          match: subGroup,
          allMatches: [subGroup],
          l10n: en,
        ),
        'Three-team round robin',
      );
      expect(
        MatchRoundLabel.formatRound(
          match: playoff,
          allMatches: [playoff],
          l10n: vi,
        ),
        'PLAYOFF',
      );
      expect(
        MatchRoundLabel.formatRound(
          match: tiebreakPlayoff,
          allMatches: [tiebreakPlayoff],
          l10n: vi,
        ),
        'PLAYOFF',
      );
    });

    test('playoff knockout uses division-scoped allMatches for round naming', () {
      MatchModel koMatch(String divId, int round, int pos) =>
          _match(round, pos).copyWith(
            divisionId: divId,
            stageType: 'PLAYOFF_KNOCKOUT',
            bracketPosition: BracketPosition(
              bracket: 'playoff_knockout',
              round: round,
              position: pos,
            ),
          );

      final divA = [
        for (var i = 1; i <= 8; i++) koMatch('div-a', 2, i),
        for (var i = 1; i <= 4; i++) koMatch('div-a', 3, i),
        for (var i = 1; i <= 2; i++) koMatch('div-a', 4, i),
        koMatch('div-a', 5, 1),
      ];
      final divB = [koMatch('div-b', 2, 1)];
      final combined = [...divA, ...divB];

      expect(
        MatchRoundLabel.formatRound(
          match: divA.first,
          allMatches: combined,
          l10n: vi,
        ),
        'Vòng 2',
      );
      expect(
        MatchRoundLabel.formatRound(
          match: divA[8],
          allMatches: combined,
          l10n: vi,
        ),
        'Tứ kết',
      );
      expect(
        MatchRoundLabel.formatRound(
          match: divB.first,
          allMatches: combined,
          l10n: vi,
        ),
        'Chung kết',
      );
    });
  });
}
