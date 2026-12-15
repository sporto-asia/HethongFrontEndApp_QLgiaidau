import 'dart:convert';
import 'dart:io';

import 'package:app_quanly_giaidau/domain/entities/playoff_bracket.dart';
import 'package:app_quanly_giaidau/features/bracket/utils/playoff_stage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses real production fixture playoff_knockout_bracket.json', () {
    final raw = File('test/fixtures/playoff_knockout_bracket.json')
        .readAsStringSync();
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final stages = [
      for (final s in (json['data']['stages'] as List))
        Map<String, dynamic>.from(s as Map),
    ];

    final stage = findPlayoffStage(stages);
    expect(stage, isNotNull);

    final bracket = PlayoffBracket.fromStage(stage!);
    expect(bracket, isNotNull);
    expect(bracket!.version, 1);
    expect(bracket.finalBestOf, 1);
    expect(bracket.knockoutRounds, 5);
    expect(bracket.fixtures, hasLength(47));
    expect(bracket.matches, isNotEmpty);
    expect(bracket.finalResult, isNull);
  });

  test('tryParse returns null on malformed payloads', () {
    expect(PlayoffBracket.tryParse(null), isNull);
    expect(PlayoffBracket.tryParse('invalid'), isNull);
    expect(PlayoffBracket.tryParse({'version': 2}), isNull);
    expect(
      PlayoffBracket.tryParse({
        'version': 1,
        'knockoutRounds': 0,
        'fixtures': [],
      }),
      isNull,
    );
    expect(
      PlayoffBracket.tryParse({
        'version': 1,
        'knockoutRounds': 2,
        'fixtures': [
          {'id': 'f1'}, // missing code, phase, sources
        ],
      }),
      isNull,
    );
  });

  test('findPlayoffStage returns null when stages is empty or has no PLAYOFF_KNOCKOUT', () {
    expect(findPlayoffStage(const []), isNull);
    expect(
      findPlayoffStage([
        {'id': 's1', 'type': 'ROUND_ROBIN'},
      ]),
      isNull,
    );
  });
}
