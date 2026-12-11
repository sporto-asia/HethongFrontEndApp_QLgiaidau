// Backend trả lệch kiểu (id dạng số, số dạng 3.0 hoặc "3", bool dạng "true")
// không được làm fromJson ném TypeError. Change: ep-kieu-json-an-toan.

import 'package:app_quanly_giaidau/domain/entities/app_notification.dart';
import 'package:app_quanly_giaidau/domain/entities/community.dart';
import 'package:app_quanly_giaidau/domain/entities/match.dart';
import 'package:app_quanly_giaidau/domain/entities/standing.dart';
import 'package:app_quanly_giaidau/domain/entities/team.dart';
import 'package:app_quanly_giaidau/domain/entities/token.dart';
import 'package:app_quanly_giaidau/domain/entities/tournament.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Standing.fromJson', () {
    test('keeps values when types are correct', () {
      final s = Standing.fromJson({
        'group': 'A',
        'played': 3,
        'won': 2,
        'buchholz': 4.5,
      }, 's1');

      expect(s.group, 'A');
      expect(s.played, 3);
      expect(s.won, 2);
      expect(s.buchholz, 4.5);
    });

    test('reads doubles and numeric strings', () {
      final s = Standing.fromJson({
        'played': 3.0,
        'won': '2',
        'totalPoints': '6',
        'rank': 1.0,
        'buchholz': '4.5',
      }, 's1');

      expect(s.played, 3);
      expect(s.won, 2);
      expect(s.totalPoints, 6);
      expect(s.rank, 1);
      expect(s.buchholz, 4.5);
    });

    test('falls back to defaults for unreadable values', () {
      final s = Standing.fromJson({
        'group': {'name': 'A'},
        'played': 'abc',
        'rank': 'x',
      }, 's1');

      expect(s.group, '');
      expect(s.played, 0);
      expect(s.rank, isNull);
    });
  });

  group('TokenModel.fromJson', () {
    test('reads numeric ids and text bools', () {
      final t = TokenModel.fromJson({
        'code': 'ABC',
        'tournamentId': 15,
        'isActive': 'false',
      }, 'tk1');

      expect(t.tournamentId, '15');
      expect(t.isActive, isFalse);
    });

    test('uses defaults when keys are missing', () {
      final t = TokenModel.fromJson({}, 'tk1');

      expect(t.code, '');
      expect(t.tournamentId, '');
      expect(t.isActive, isTrue);
    });
  });

  group('AppNotification.fromJson', () {
    test('reads numeric id, is_read as 1 and snake_case date', () {
      final n = AppNotification.fromJson({
        'id': 42,
        'title': 'T',
        'is_read': 1,
        'created_at': '2026-12-10T07:00:00Z',
      });

      expect(n.id, '42');
      expect(n.isRead, isTrue);
      expect(n.createdAt, DateTime.utc(2026, 12, 10, 7));
    });

    test('uses defaults for empty payload', () {
      final n = AppNotification.fromJson({});

      expect(n.id, '');
      expect(n.type, 'SYSTEM');
      expect(n.isRead, isFalse);
      expect(n.body, isNull);
    });
  });

  group('Team.fromJson', () {
    test('reads seed as text and ignores non-map user', () {
      final team = Team.fromJson({
        'name': 'Team A',
        'seed': '3',
        'group': 'B',
        'user': 'user-1',
        'createdAt': '2026-01-01T00:00:00Z',
      }, 'team1');

      expect(team.seed, 3);
      expect(team.group, 'B');
    });

    test('uses defaults for unreadable seed and group', () {
      final team = Team.fromJson({
        'seed': 'x',
        'group': 7,
        'createdAt': '2026-01-01T00:00:00Z',
      }, 'team1');

      expect(team.seed, 0);
      expect(team.group, '7');
    });
  });

  group('Tournament.fromJson', () {
    Map<String, dynamic> json(Map<String, dynamic> extra) => {
      'name': 'Cup',
      'sport': 'pickleball',
      'status': 'REGISTRATION',
      'createdAt': '2026-01-01T00:00:00Z',
      'updatedAt': '2026-01-01T00:00:00Z',
      ...extra,
    };

    test('reads numeric creator id and max players', () {
      final t = Tournament.fromJson(
        json({
          'creator': {'id': 9, 'fullName': 'Org'},
          'maxPlayersPerTeam': 2.0,
          'roundCount': '2',
          'inviteCode': 'INV1',
        }),
        't1',
      );

      expect(t.creatorId, '9');
      expect(t.creatorFullName, 'Org');
      expect(t.maxPlayersPerTeam, 2);
      expect(t.adminToken, 'INV1');
    });

    test('tolerates non-map creator and community', () {
      final t = Tournament.fromJson(
        json({
          'creator': 'someone',
          'community': 'club-1',
          'description': 5,
        }),
        't1',
      );

      expect(t.creatorId, '');
      expect(t.creatorFullName, isNull);
      expect(t.description, '5');
    });
  });

  group('MatchModel.fromJson', () {
    Map<String, dynamic> json(Map<String, dynamic> extra) => {
      'status': 'SCHEDULED',
      'updatedAt': '2026-11-01T10:00:00.000Z',
      ...extra,
    };

    test('reads numeric ids, text bools and double limits', () {
      final m = MatchModel.fromJson(
        json({
          'winnerId': 5,
          'nextMatchId': 6,
          'isBye': 'true',
          'maxScore': 21.0,
          'winByTwo': 0,
          'refereeName': 'Ref',
          'tournament': {'name': 'Cup'},
        }),
        'm1',
      );

      expect(m.winnerId, '5');
      expect(m.nextMatchId, '6');
      expect(m.isBye, isTrue);
      expect(m.maxScore, 21);
      expect(m.winByTwo, isFalse);
      expect(m.tournamentName, 'Cup');
    });

    test('falls back when bracketPosition or tournament is not a map', () {
      final m = MatchModel.fromJson(
        json({
          'bracketPosition': 'winners',
          'tournament': 'cup-1',
          'roundNumber': 2,
        }),
        'm1',
      );

      expect(m.bracketPosition.round, 2);
      expect(m.tournamentName, isNull);
      expect(m.winnerId, '');
      expect(m.isBye, isFalse);
    });

    test('SetScore and BracketPosition read numeric strings', () {
      final set = SetScore.fromJson({'score1': '11', 'score2': 9.0});
      final pos = BracketPosition.fromJson({'round': '3', 'position': 'x'});

      expect(set.score1, 11);
      expect(set.score2, 9);
      expect(pos.round, 3);
      expect(pos.position, 0);
    });
  });

  group('Community.fromJson', () {
    test('reads numeric role, codes and max members', () {
      final c = Community.fromJson({
        'id': 'c1',
        'name': 'Club',
        'role': 1,
        'provinceCode': 79,
        'maxMembers': '50',
      });

      expect(c.myRole, '1');
      expect(c.provinceCode, '79');
      expect(c.maxMembers, 50);
    });

    test('leaves optional fields null when unreadable', () {
      final c = Community.fromJson({
        'id': 'c1',
        'name': 'Club',
        'maxMembers': 'many',
        'rules': {'text': 'x'},
      });

      expect(c.maxMembers, isNull);
      expect(c.rules, isNull);
      expect(c.myRole, isNull);
    });
  });
}
