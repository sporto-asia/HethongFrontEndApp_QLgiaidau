import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/core/widgets/app_menu_sheet.dart';
import 'package:app_quanly_giaidau/core/widgets/floating_bottom_nav.dart';
import 'package:app_quanly_giaidau/domain/entities/tournament_workspace.dart';
import 'package:app_quanly_giaidau/domain/entities/user.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:app_quanly_giaidau/providers/auth_provider.dart';
import 'package:app_quanly_giaidau/providers/my_tournament_workspace_provider.dart';
import 'package:app_quanly_giaidau/providers/user_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _TestAuthNotifier extends AuthNotifier {
  _TestAuthNotifier(this.initialState);

  final AuthState initialState;

  @override
  AuthState build() => initialState;
}

class _TestWorkspaceNotifier extends MyTournamentWorkspaceNotifier {
  _TestWorkspaceNotifier(this.initialWorkspace);

  final TournamentWorkspace initialWorkspace;

  @override
  Future<TournamentWorkspace> build() async => initialWorkspace;
}

GoRouter _testRouter() => GoRouter(
  initialLocation: '/home',
  routes: [
    GoRoute(
      path: '/home',
      builder: (context, _) => Scaffold(
        body: const Center(child: Text('home page')),
        bottomNavigationBar: FloatingBottomNav(
          currentIndex: 0,
          onTabSelected: (_) {},
          onMenuTap: () => AppMenuSheet.show(context),
        ),
      ),
    ),
    GoRoute(
      path: '/chat',
      builder: (_, _) => const Scaffold(body: Text('chat destination')),
    ),
    GoRoute(
      path: '/profile',
      builder: (_, _) => const Scaffold(body: Text('profile destination')),
    ),
    GoRoute(
      path: '/tournaments/:id/referee-desk',
      builder: (_, state) => Scaffold(
        body: Text('referee-desk:${state.pathParameters['id']}'),
      ),
    ),
    GoRoute(
      path: '/organizer/tournaments/:id/ops',
      builder: (_, state) => Scaffold(
        body: Text('organizer-ops:${state.pathParameters['id']}'),
      ),
    ),
    GoRoute(
      path: '/rankings',
      builder: (_, _) => const Scaffold(body: Text('rankings destination')),
    ),
  ],
);

Widget _testApp({
  required GoRouter router,
  required AuthState authState,
  required bool reduceMotion,
  Locale locale = const Locale('vi'),
  UserProfile? profile,
  bool profileFails = false,
  bool darkTheme = false,
  TournamentWorkspace? workspace,
}) {
  return ProviderScope(
    overrides: [
      authProvider.overrideWith(() => _TestAuthNotifier(authState)),
      userProfileProvider.overrideWith((ref) async {
        if (profileFails) throw StateError('profile unavailable');
        return profile ?? const UserProfile(id: 'user-1', fullName: 'Alex');
      }),
      if (workspace != null)
        myTournamentWorkspaceProvider.overrideWith(
          () => _TestWorkspaceNotifier(workspace),
        ),
    ],
    child: MaterialApp.router(
      routerConfig: router,
      theme: darkTheme ? AppTheme.darkTheme : AppTheme.lightTheme,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: child!,
      ),
    ),
  );
}

void main() {
  testWidgets('fifth tab opens a floating menu over the current page', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final router = _testRouter();
    addTearDown(router.dispose);
    await tester.pumpWidget(
      _testApp(
        router: router,
        authState: const AuthState(),
        reduceMotion: true,
      ),
    );
    await tester.pumpAndSettle();

    final context = tester.element(find.text('home page'));
    final l10n = AppLocalizations.of(context)!;
    await tester.tap(find.text(l10n.navProfile).first);
    await tester.pumpAndSettle();

    expect(find.byType(AppMenuSheet), findsOneWidget);
    expect(find.text('home page'), findsOneWidget);
    expect(router.routeInformationProvider.value.uri.path, '/home');
    expect(
      tester.getSize(find.byType(AppMenuSheet)).width,
      closeTo(390 * 0.82, 1),
    );
    // Side drawer anchored to the right edge of the viewport.
    expect(
      tester.getRect(find.byType(AppMenuSheet)).right,
      closeTo(390, 1),
    );
    expect(find.byKey(const ValueKey('app-menu-/login')), findsOneWidget);
    expect(find.text(l10n.profileLoginButton), findsNWidgets(2));
  });

  testWidgets('member shortcuts navigate to existing routes', (tester) async {
    final router = _testRouter();
    addTearDown(router.dispose);
    const authState = AuthState(
      status: AuthStatus.authenticated,
      role: UserRole.viewer,
    );
    await tester.pumpWidget(
      _testApp(
        router: router,
        authState: authState,
        profile: const UserProfile(id: 'u1', fullName: 'Alex Player'),
        reduceMotion: true,
      ),
    );
    await tester.pumpAndSettle();

    final context = tester.element(find.text('home page'));
    final l10n = AppLocalizations.of(context)!;
    await tester.tap(find.text(l10n.navProfile).first);
    await tester.pumpAndSettle();
    expect(find.text(l10n.menuProfile), findsOneWidget);
    expect(find.text(l10n.menuMessages), findsOneWidget);
    expect(find.bySemanticsLabel(l10n.menuMessages), findsOneWidget);
    expect(find.text(l10n.settingsNotifications), findsOneWidget);
    expect(find.byKey(const ValueKey('app-menu-/series')), findsOneWidget);
    expect(find.byKey(const ValueKey('app-menu-/club-invites')), findsOneWidget);
    expect(find.text(l10n.menuSeries), findsOneWidget);
    expect(find.text(l10n.menuClubInvites), findsOneWidget);

    await tester.tap(find.text(l10n.menuMessages));
    await tester.pumpAndSettle();
    expect(find.text('chat destination'), findsOneWidget);
    expect(find.byType(AppMenuSheet), findsNothing);
  });

  testWidgets('profile card keeps the existing profile route reachable', (
    tester,
  ) async {
    final router = _testRouter();
    addTearDown(router.dispose);
    const authState = AuthState(
      status: AuthStatus.authenticated,
      role: UserRole.viewer,
    );
    await tester.pumpWidget(
      _testApp(
        router: router,
        authState: authState,
        profile: const UserProfile(id: 'u1', fullName: 'Alex Player'),
        reduceMotion: true,
      ),
    );
    await tester.pumpAndSettle();

    final context = tester.element(find.text('home page'));
    final l10n = AppLocalizations.of(context)!;
    await tester.tap(find.text(l10n.navProfile).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.menuProfile));
    await tester.pumpAndSettle();

    expect(find.text('profile destination'), findsOneWidget);
  });

  testWidgets('guest menu exposes public routes but not member actions', (
    tester,
  ) async {
    final router = _testRouter();
    addTearDown(router.dispose);
    await tester.pumpWidget(
      _testApp(
        router: router,
        authState: const AuthState(),
        reduceMotion: true,
      ),
    );
    await tester.pumpAndSettle();

    final context = tester.element(find.text('home page'));
    final l10n = AppLocalizations.of(context)!;
    await tester.tap(find.text(l10n.navProfile).first);
    await tester.pumpAndSettle();

    expect(find.text(l10n.profileLoginButton), findsNWidgets(2));
    expect(find.byKey(const ValueKey('app-menu-/login')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('app-menu-/profile/settings')),
      findsOneWidget,
    );
    expect(find.text(l10n.menuMessages), findsNothing);
    expect(find.text(l10n.settingsPaymentHistory), findsNothing);
  });

  testWidgets('profile request failure falls back without hiding navigation', (
    tester,
  ) async {
    final router = _testRouter();
    addTearDown(router.dispose);
    const authState = AuthState(
      status: AuthStatus.authenticated,
      role: UserRole.viewer,
    );
    await tester.pumpWidget(
      _testApp(
        router: router,
        authState: authState,
        profileFails: true,
        reduceMotion: true,
      ),
    );
    await tester.pumpAndSettle();

    final context = tester.element(find.text('home page'));
    final l10n = AppLocalizations.of(context)!;
    await tester.tap(find.text(l10n.navProfile).first);
    await tester.pumpAndSettle();

    expect(find.text(l10n.routerDefaultUser), findsOneWidget);
    expect(find.text(l10n.menuMessages), findsOneWidget);
  });

  testWidgets('reduced motion renders menu rows without entrance transitions', (
    tester,
  ) async {
    final router = _testRouter();
    addTearDown(router.dispose);
    const authState = AuthState(
      status: AuthStatus.authenticated,
      role: UserRole.viewer,
    );
    await tester.pumpWidget(
      _testApp(router: router, authState: authState, reduceMotion: true),
    );
    await tester.pumpAndSettle();

    final context = tester.element(find.text('home page'));
    final l10n = AppLocalizations.of(context)!;
    await tester.tap(find.text(l10n.navProfile).first);
    await tester.pumpAndSettle();

    final row = find.text(l10n.menuMessages);
    expect(
      find.ancestor(of: row, matching: find.byType(FadeTransition)),
      findsNothing,
    );
  });

  testWidgets('menu labels resolve in English', (tester) async {
    final router = _testRouter();
    addTearDown(router.dispose);
    const authState = AuthState(
      status: AuthStatus.authenticated,
      role: UserRole.viewer,
    );
    await tester.pumpWidget(
      _testApp(
        router: router,
        authState: authState,
        reduceMotion: true,
        locale: const Locale('en'),
      ),
    );
    await tester.pumpAndSettle();

    final context = tester.element(find.text('home page'));
    final l10n = AppLocalizations.of(context)!;
    await tester.tap(find.text(l10n.navProfile).first);
    await tester.pumpAndSettle();

    expect(find.text('Messages'), findsOneWidget);
    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
  });
  testWidgets(
    'member sheet scrolls and inherits dark theme on compact screens',
    (tester) async {
      tester.view.physicalSize = const Size(390, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final router = _testRouter();
      addTearDown(router.dispose);
      const authState = AuthState(
        status: AuthStatus.authenticated,
        role: UserRole.viewer,
      );
      await tester.pumpWidget(
        _testApp(
          router: router,
          authState: authState,
          reduceMotion: true,
          darkTheme: true,
          profile: const UserProfile(id: 'u1', fullName: 'Alex Player'),
        ),
      );
      await tester.pumpAndSettle();

      final context = tester.element(find.text('home page'));
      final l10n = AppLocalizations.of(context)!;
      await tester.tap(find.text(l10n.navProfile).first);
      await tester.pumpAndSettle();

      expect(
        Theme.of(tester.element(find.byType(AppMenuSheet))).brightness,
        Brightness.dark,
      );
      await tester.ensureVisible(find.text(l10n.settingsTitle));
      expect(find.text(l10n.settingsTitle), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('invalid avatar falls back without hiding menu actions', (
    tester,
  ) async {
    final router = _testRouter();
    addTearDown(router.dispose);
    const authState = AuthState(
      status: AuthStatus.authenticated,
      role: UserRole.viewer,
    );
    await tester.pumpWidget(
      _testApp(
        router: router,
        authState: authState,
        reduceMotion: true,
        profile: const UserProfile(
          id: 'u1',
          fullName: 'Alex Player',
          avatarUrl: 'https://avatar.invalid/menu.png',
        ),
      ),
    );
    await tester.pumpAndSettle();

    final context = tester.element(find.text('home page'));
    final l10n = AppLocalizations.of(context)!;
    await tester.tap(find.text(l10n.navProfile).first);
    await tester.pumpAndSettle();

    // Signed-in avatar is the shared RankAvatar; a broken image falls back
    // to the name initial inside the tier ring.
    expect(
      find.descendant(
        of: find.byType(AppMenuSheet),
        matching: find.text('A'),
      ),
      findsOneWidget,
    );
    expect(find.text(l10n.menuMessages), findsOneWidget);
  });
  testWidgets('bottom navigation labels use the selected locale', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final router = _testRouter();
    addTearDown(router.dispose);
    await tester.pumpWidget(
      _testApp(
        router: router,
        authState: const AuthState(),
        reduceMotion: true,
        locale: const Locale('en'),
      ),
    );

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Explore'), findsOneWidget);
    expect(find.text('Tourneys'), findsOneWidget);
    expect(find.text('Control'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
  });

  testWidgets('member menu renders 2-column action grid', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final router = _testRouter();
    addTearDown(router.dispose);

    await tester.pumpWidget(
      _testApp(
        router: router,
        authState: const AuthState(
          status: AuthStatus.authenticated,
          role: UserRole.viewer,
        ),
        reduceMotion: true,
        workspace: TournamentWorkspace.empty,
      ),
    );
    await tester.pumpAndSettle();

    final context = tester.element(find.text('home page'));
    final l10n = AppLocalizations.of(context)!;
    await tester.tap(find.text(l10n.navProfile).first);
    await tester.pumpAndSettle();

    final socialRect = tester.getRect(
      find.byKey(const ValueKey('app-menu-/home?tab=3')),
    );
    final chatRect = tester.getRect(find.byKey(const ValueKey('app-menu-/chat')));
    final notifRect = tester.getRect(
      find.byKey(const ValueKey('app-menu-/notifications')),
    );

    expect(socialRect.top, closeTo(chatRect.top, 1));
    expect(chatRect.left, greaterThan(socialRect.right));
    expect(notifRect.top, greaterThan(socialRect.bottom));
  });

  testWidgets(
    'AppMenuSheet hides dashboard/managed sections and navigates to rankings',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final router = _testRouter();
      addTearDown(router.dispose);

      await tester.pumpWidget(
        _testApp(
          router: router,
          authState: const AuthState(
            status: AuthStatus.authenticated,
            role: UserRole.viewer,
          ),
          reduceMotion: true,
        ),
      );
      await tester.pumpAndSettle();

      final context = tester.element(find.text('home page'));
      final l10n = AppLocalizations.of(context)!;
      await tester.tap(find.text(l10n.navProfile).first);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('app-menu-/dashboard')), findsNothing);
      expect(
        find.byKey(const ValueKey('app-menu-managed-tournaments')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('app-menu-/rankings')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('app-menu-/rankings')));
      await tester.pumpAndSettle();
      expect(find.text('rankings destination'), findsOneWidget);
    },
  );
}
