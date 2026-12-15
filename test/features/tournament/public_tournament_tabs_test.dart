import 'package:app_quanly_giaidau/features/tournament/utils/public_tournament_tabs.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('publicTournamentTabIds without sponsors always ends with results', () {
    expect(publicTournamentTabIds(hasSponsors: false), const [
      'overview',
      'intro',
      'bracket',
      'teams',
      'results',
    ]);
  });

  test('publicTournamentTabIds with sponsors includes sponsors before results', () {
    expect(publicTournamentTabIds(hasSponsors: true), const [
      'overview',
      'intro',
      'bracket',
      'teams',
      'sponsors',
      'results',
    ]);
  });
}
