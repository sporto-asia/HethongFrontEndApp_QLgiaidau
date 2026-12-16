import 'package:app_quanly_giaidau/core/config/app_constants.dart';
import 'package:app_quanly_giaidau/core/di/di.dart';
import 'package:app_quanly_giaidau/domain/entities/tournament_workspace.dart';
import 'package:app_quanly_giaidau/domain/repositories/tournament_repository.dart';
import 'package:app_quanly_giaidau/features/home/widgets/home_referee_assignment_dialog.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:app_quanly_giaidau/providers/auth_provider.dart';
import 'package:app_quanly_giaidau/providers/my_tournament_workspace_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockTournamentRepository extends Mock implements ITournamentRepository {}

class _TestAuthNotifier extends AuthNotifier {
  _TestAuthNotifier(this._initial);
  final AuthState _initial;

  @override
  AuthState build() => _initial;

  void setAuth(AuthState next) {
    state = next;
  }
}

void main() {
  const sampleTournament = LatestRefereeTournament(
    refereeId: 'ref-1',
    tournamentId: 'tour-42',
    tournamentName: 'Giải Cầu Lông Mở Rộng 2026',
    tournamentStatus: 'ONGOING',
    bannerUrl: null,
    sport: AppConstants.sportBadminton,
  );

  group('HomeRefereeAssignmentDialog', () {
    testWidgets(
      'displays badge, tournament name, whistle icon button and triggers callbacks',
      (tester) async {
        var openedDesk = 0;
        var dismissed = 0;

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('vi'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: HomeRefereeAssignmentDialog(
                tournament: sampleTournament,
                onOpenRefereeDesk: () => openedDesk++,
                onDismiss: () => dismissed++,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Bạn đang làm trọng tài'), findsNothing);
        expect(find.text('Giải Cầu Lông Mở Rộng 2026'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('home-referee-popup-whistle-btn')),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.sports), findsOneWidget);
        expect(
          find.byKey(const ValueKey('home-referee-popup-go-desk')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('home-referee-popup-later')),
          findsNothing,
        );

        await tester.tap(
          find.byKey(const ValueKey('home-referee-popup-whistle-btn')),
        );
        await tester.pump();
        expect(openedDesk, 1);

        await tester.tap(
          find.byKey(const ValueKey('home-referee-popup-tap')),
        );
        await tester.pump();
        expect(openedDesk, 2);

        await tester.tap(
          find.byKey(const ValueKey('home-referee-popup-close')),
        );
        await tester.pump();
        expect(dismissed, 1);
        expect(openedDesk, 2);
      },
    );
  });

  group('latestRefereeTournamentProvider & session guard', () {
    test('returns null when unauthenticated without calling repository', () async {
      final repo = _MockTournamentRepository();
      final container = ProviderContainer(
        overrides: [
          tournamentRepositoryProvider.overrideWithValue(repo),
          authProvider.overrideWith(
            () => _TestAuthNotifier(
              const AuthState(status: AuthStatus.unauthenticated),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      final result = await container.read(
        latestRefereeTournamentProvider.future,
      );
      expect(result, isNull);
      verifyNever(() => repo.getLatestRefereeTournament());
    });

    test('fetches latest referee tournament when authenticated and resets session flag on auth change', () async {
      final repo = _MockTournamentRepository();
      when(
        () => repo.getLatestRefereeTournament(),
      ).thenAnswer((_) async => sampleTournament);

      final authNotifier = _TestAuthNotifier(
        const AuthState(
          status: AuthStatus.authenticated,
          role: UserRole.referee,
        ),
      );
      final container = ProviderContainer(
        overrides: [
          tournamentRepositoryProvider.overrideWithValue(repo),
          authProvider.overrideWith(() => authNotifier),
        ],
      );
      addTearDown(container.dispose);

      final result = await container.read(
        latestRefereeTournamentProvider.future,
      );
      expect(result?.tournamentId, 'tour-42');
      expect(container.read(homeRefereePopupShownProvider), isFalse);

      container.read(homeRefereePopupShownProvider.notifier).markShown();
      expect(container.read(homeRefereePopupShownProvider), isTrue);

      authNotifier.setAuth(
        const AuthState(status: AuthStatus.unauthenticated),
      );
      expect(container.read(homeRefereePopupShownProvider), isFalse);
    });
  });
}
