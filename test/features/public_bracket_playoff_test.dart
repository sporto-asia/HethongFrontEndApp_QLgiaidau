import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/core/di/repository_providers.dart';
import 'package:app_quanly_giaidau/data/models/match_model.dart';
import 'package:app_quanly_giaidau/domain/entities/playoff_bracket.dart';
import 'package:app_quanly_giaidau/domain/repositories/tournament_repository.dart';
import 'package:app_quanly_giaidau/features/bracket/widgets/playoff_double_elim_view.dart';
import 'package:app_quanly_giaidau/features/bracket/widgets/playoff_stage_view.dart';
import 'package:app_quanly_giaidau/features/bracket/widgets/public_bracket_view.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockTournamentRepository extends Mock implements ITournamentRepository {}

MatchModel _playoffMatch() => MatchModel(
  id: 'm-po',
  tournamentId: 't-1',
  round: 1,
  matchNumber: 1,
  bracketPosition: BracketPosition(round: 1, position: 0),
  stageType: 'PLAYOFF_KNOCKOUT',
  status: 'scheduled',
  updatedAt: DateTime.utc(2026, 1, 1),
);

void main() {
  testWidgets('PublicBracketView renders PlayoffStageView when PLAYOFF_KNOCKOUT data exists', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const bracket = PlayoffBracket(
      version: 1,
      finalBestOf: 1,
      knockoutRounds: 1,
      fixtures: [
        PlayoffFixture(
          id: 'm-po',
          code: 1,
          phase: 'KNOCKOUT',
          round: 1,
          position: 0,
          sources: [
            PlayoffSource(kind: 'DRAW', label: '1'),
            PlayoffSource(kind: 'DRAW', label: '2'),
          ],
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          playoffBracketProvider((
            tournamentId: 't-1',
            divisionId: 'd-1',
          )).overrideWith((ref) async => bracket),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          locale: const Locale('vi'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: PublicBracketView(
              tournamentId: 't-1',
              divisionId: 'd-1',
              matches: [_playoffMatch()],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(PlayoffStageView), findsOneWidget);
    expect(find.byType(PlayoffDoubleElimView), findsNothing);
  });

  testWidgets('PublicBracketView falls back to old view when playoffBracketProvider returns null', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _MockTournamentRepository();
    when(
      () => repo.getDivisionStages('t-1', divisionId: 'd-1'),
    ).thenAnswer((_) async => const []);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tournamentRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          locale: const Locale('vi'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: PublicBracketView(
              tournamentId: 't-1',
              divisionId: 'd-1',
              matches: [_playoffMatch()],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(PlayoffStageView), findsNothing);
    expect(find.byType(PlayoffDoubleElimView), findsOneWidget);
  });
}
