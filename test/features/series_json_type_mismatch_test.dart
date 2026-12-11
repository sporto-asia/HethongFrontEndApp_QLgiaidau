// Chuỗi giải: Backend trả lệch kiểu không được làm màn hình lỗi.
// Change: ep-kieu-json-an-toan.

import 'package:app_quanly_giaidau/features/series/screens/series_detail_screen.dart';
import 'package:app_quanly_giaidau/features/series/screens/series_screen.dart';
import 'package:app_quanly_giaidau/providers/category_provider.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SeriesItem.fromJson', () {
    test('reads counts from _count and keeps local dates', () {
      final item = SeriesItem.fromJson({
        'id': 1,
        'name': 'Tour',
        'slug': 'tour',
        '_count': {'legs': '3', 'participants': 20.0},
        'startDate': '2026-12-10T07:00:00Z',
      });

      expect(item.id, '1');
      expect(item.legCount, 3);
      expect(item.participantCount, 20);
      expect(item.startDate, DateTime.utc(2026, 12, 10, 7).toLocal());
      expect(item.startDate!.isUtc, isFalse);
    });

    test('does not throw on invalid dates or non-map _count', () {
      final item = SeriesItem.fromJson({
        '_count': 'n/a',
        'legCount': 2,
        'startDate': 'not-a-date',
        'endDate': 5,
      });

      expect(item.id, '');
      expect(item.status, 'UPCOMING');
      expect(item.legCount, 2);
      expect(item.startDate, isNull);
      expect(item.endDate, isNull);
    });
  });

  group('SeriesDetail.fromJson', () {
    test('reads nested series, legs and rankings with loose types', () {
      final detail = SeriesDetail.fromJson({
        'series': {'id': 'S1', 'name': 'Tour', 'slug': 'tour'},
        'legs': [
          {'id': 10, 'title': 'Leg 1', '_count': {'participants': '8'}},
          'bad',
        ],
        'rankings': [
          {'rank': '1', 'fullName': 'An', 'totalPoints': 12.0, 'wins': '4'},
        ],
      });

      expect(detail.id, 'S1');
      expect(detail.legCount, 1);
      expect(detail.legs.single.id, '10');
      expect(detail.legs.single.name, 'Leg 1');
      expect(detail.legs.single.participantCount, 8);
      expect(detail.rankings.single.position, 1);
      expect(detail.rankings.single.points, 12);
      expect(detail.rankings.single.totalWins, 4);
    });

    test('uses defaults for empty payload', () {
      final detail = SeriesDetail.fromJson({});

      expect(detail.name, '');
      expect(detail.status, 'UPCOMING');
      expect(detail.legs, isEmpty);
      expect(detail.rankings, isEmpty);
    });
  });

  group('CategoryModel.fromJson', () {
    test('reads numeric id as text', () {
      final c = CategoryModel.fromJson({'id': 4, 'name': 'Tennis', 'isActive': true});

      expect(c.id, '4');
      expect(c.name, 'Tennis');
      expect(c.isActive, isTrue);
    });

    test('uses defaults for unreadable values', () {
      final c = CategoryModel.fromJson({'name': ['x']});

      expect(c.id, '');
      expect(c.name, '');
      expect(c.isActive, isFalse);
    });
  });
}
