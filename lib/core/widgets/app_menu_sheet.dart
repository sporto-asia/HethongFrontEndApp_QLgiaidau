import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/domain/entities/ranking.dart';
import 'package:app_quanly_giaidau/domain/entities/tournament_workspace.dart';
import 'package:app_quanly_giaidau/domain/entities/user.dart';
import 'package:app_quanly_giaidau/features/social/screens/create_social_screen.dart';
import 'package:app_quanly_giaidau/data/models/social_session_model.dart';
import 'package:app_quanly_giaidau/features/rankings/widgets/rank_avatar.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:app_quanly_giaidau/providers/auth_provider.dart';
import 'package:app_quanly_giaidau/providers/my_tournament_workspace_provider.dart';
import 'package:app_quanly_giaidau/providers/user_provider.dart';

class AppMenuSheet extends ConsumerStatefulWidget {
  const AppMenuSheet({super.key, required this.onNavigate});

  final ValueChanged<String> onNavigate;

  static Future<void> show(BuildContext context) {
    final router = GoRouter.of(context);
    final screenSize = MediaQuery.sizeOf(context);
    final drawerWidth = (screenSize.width * 0.82)
        .clamp(280.0, 360.0)
        .toDouble();
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      transitionDuration: reduceMotion
          ? Duration.zero
          : _AppMenuSheetState.cardEntranceDuration,
      pageBuilder: (dialogContext, _, _) => Align(
        alignment: Alignment.centerRight,
        child: SizedBox(
          width: drawerWidth,
          height: screenSize.height,
          child: AppMenuSheet(onNavigate: router.push),
        ),
      ),
      transitionBuilder: (context, animation, _, child) {
        if (reduceMotion) return child;
        final slide =
            Tween<Offset>(
              begin: const Offset(1.0, 0.0),
              end: Offset.zero,
            ).animate(
              CurvedAnimation(
                parent: animation,
                curve: _AppMenuSheetState.decelerate,
              ),
            );
        return SlideTransition(position: slide, child: child);
      },
    );
  }

  @override
  ConsumerState<AppMenuSheet> createState() => _AppMenuSheetState();
}

class _AppMenuSheetState extends ConsumerState<AppMenuSheet>
    with TickerProviderStateMixin {
  /// Total budget for the sheet scale-in. Rows are staggered inside it, so it
  /// must outlast the last row's start or late rows get cut off mid-flight.
  static const Duration sheetEntranceDuration = Duration(milliseconds: 420);

  /// The card's own scale-in. Deliberately shorter than the cascade: the
  /// card should be present quickly, then the rows arrive on top of it.
  static const Duration cardEntranceDuration = Duration(milliseconds: 280);

  /// Deceleration curve for anything that arrives on screen. Spring curves
  /// (easeOutBack) overshoot; on scale that reads as bounce, and on opacity it
  /// drags the value past 1 and back, which flickers. Keep it monotonic.
  static const Curve decelerate = Cubic(0.16, 1.0, 0.3, 1.0);
  static const Curve _rowEntrance = Cubic(0.2, 0.9, 0.2, 1.0);

  /// Share of the sheet timeline one element spends travelling and fading.
  /// The fade is kept shorter than the rise so an item is already readable
  /// while it is still moving, instead of the wave reading as a wipe.
  static const double _riseFraction = 0.6;
  static const double _fadeFraction = 0.46;

  late final AnimationController _entranceController;
  late final AnimationController _dismissController;
  bool _entranceStarted = false;
  bool _isNavigating = false;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: sheetEntranceDuration,
    );
    _dismissController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 160),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_entranceStarted) return;
    _entranceStarted = true;
    if (MediaQuery.of(context).disableAnimations) {
      _entranceController.value = 1;
    } else {
      _entranceController.forward();
    }
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _dismissController.dispose();
    super.dispose();
  }

  /// Runs the exit animation, then pops. Dismissal must be faster than the
  /// entrance: a symmetric duration makes a tap feel like it did nothing.
  Future<void> _dismissThenPop() async {
    if (MediaQuery.of(context).disableAnimations) {
      Navigator.of(context).pop();
      return;
    }
    await _dismissController.forward();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _navigate(String route) async {
    if (_isNavigating) return;
    _isNavigating = true;
    HapticFeedback.selectionClick();
    // Dismiss first: pushing the destination while the sheet is still on
    // top leaves the new screen stuck behind it for the whole exit.
    // `onNavigate` is captured before the await because the pop disposes
    // this State, so `widget` must not be read afterwards.
    final onNavigate = widget.onNavigate;
    await _dismissThenPop();
    onNavigate(route);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final isAuthenticated = ref.watch(authProvider).isAuthenticated;
    final profile = ref.watch(userProfileProvider).asData?.value;
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final name = profile?.fullName?.trim();
    final displayName = name == null || name.isEmpty
        ? l10n.routerDefaultUser
        : name;
    final avatarUrl = profile?.avatarUrl?.trim();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final actions = isAuthenticated
        ? <_MenuAction>[
            const _MenuAction(
              'Social & Kèo đấu',
              Icons.dynamic_feed_rounded,
              '/home?tab=3',
            ),
            _MenuAction(
              l10n.menuMessages,
              Icons.chat_bubble_outline_rounded,
              '/chat',
            ),
            _MenuAction(
              l10n.settingsNotifications,
              Icons.notifications_none_rounded,
              '/notifications',
            ),
            _MenuAction(
              l10n.settingsEloHistory,
              Icons.insights_outlined,
              '/profile/elo',
            ),
          ]
        : <_MenuAction>[
            const _MenuAction(
              'Social & Kèo đấu',
              Icons.dynamic_feed_rounded,
              '/home?tab=3',
            ),
            _MenuAction(l10n.profileLoginButton, Icons.login_rounded, '/login'),
          ];
    final settingsAction = _MenuAction(
      l10n.settingsTitle,
      Icons.tune_rounded,
      '/profile/settings',
    );
    final rankings = isAuthenticated
        ? ref.watch(userRankingsProvider).asData?.value
        : null;
    final workspace = isAuthenticated
        ? ref.watch(myTournamentWorkspaceProvider).asData?.value
        : null;

    return GestureDetector(
      onHorizontalDragEnd: (details) {
        if ((details.primaryVelocity ?? 0) > 250) {
          _dismissThenPop();
        }
      },
      child: AnimatedBuilder(
        animation: _dismissController,
        builder: (context, child) {
          if (_dismissController.isDismissed) return child!;
          return SlideTransition(
            position: Tween<Offset>(
              begin: Offset.zero,
              end: const Offset(1.0, 0.0),
            ).animate(_dismissController),
            child: child,
          );
        },
        child: Material(
          color: colors.bgElevated,
          borderRadius: const BorderRadius.horizontal(
            left: Radius.circular(20),
          ),
          clipBehavior: Clip.antiAlias,
          elevation: 16,
          shadowColor: Colors.black.withValues(alpha: isDark ? 0.6 : 0.25),
          child: SafeArea(
            left: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                  child: Container(
                    decoration: BoxDecoration(
                      color: colors.bgCard,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: colors.border),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: _buildIdentityHeader(
                      context,
                      isAuthenticated: isAuthenticated,
                      name: displayName,
                      avatarUrl: avatarUrl,
                      profile: profile,
                      l10n: l10n,
                    ),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (isAuthenticated) ...[
                          _buildDashboardCard(
                            context,
                            l10n: l10n,
                            profile: profile,
                            rankings: rankings,
                            workspace: workspace,
                          ),
                          const SizedBox(height: 10),
                        ],
                        Container(
                          decoration: BoxDecoration(
                            color: colors.bgCard,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: colors.border),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (var i = 0; i < actions.length; i++) ...[
                                if (i > 0)
                                  Divider(
                                    height: 1,
                                    indent: 48,
                                    color: colors.border,
                                  ),
                                _buildAction(
                                  actions[i],
                                  i,
                                  totalCount: actions.length + 1,
                                  reduceMotion: reduceMotion,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Divider(height: 1, color: colors.border),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                  child: _buildAction(
                    settingsAction,
                    actions.length,
                    totalCount: actions.length + 1,
                    reduceMotion: reduceMotion,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showQuickCreateMenu(BuildContext context) {
    final colors = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      transitionDuration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 260),
      pageBuilder: (dialogContext, _, _) {
        return Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: 310,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                color: colors.bgCard,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isDark
                      ? Colors.white12
                      : Colors.black.withValues(alpha: 0.06),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.6 : 0.18),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildQuickCreateItem(
                    dialogContext,
                    icon: Icons.sports_tennis_rounded,
                    iconBg: const Color(0xFF10B981).withValues(alpha: 0.14),
                    iconColor: const Color(0xFF10B981),
                    title: 'Tạo kèo giao lưu',
                    onTap: () async {
                      Navigator.of(dialogContext).pop();
                      if (!ref.read(authProvider).isAuthenticated) {
                        _navigate('/login');
                        return;
                      }
                      Navigator.of(context).pop();
                      final createdSession =
                          await showModalBottomSheet<SocialSessionModel>(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (_) => const CreateSocialScreen(
                              clubId: '',
                              clubName: '',
                            ),
                          );
                      if (createdSession != null && context.mounted) {
                        widget.onNavigate(
                          '/social/${createdSession.id}?isHost=true',
                        );
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  _buildQuickCreateItem(
                    dialogContext,
                    icon: Icons.emoji_events_rounded,
                    iconBg: AppTheme.primary.withValues(alpha: 0.14),
                    iconColor: AppTheme.primary,
                    title: 'Tạo giải nhanh',
                    onTap: () {
                      Navigator.of(dialogContext).pop();
                      _navigate('/tournaments/create');
                    },
                  ),
                  const SizedBox(height: 8),
                  _buildQuickCreateItem(
                    dialogContext,
                    icon: Icons.groups_rounded,
                    iconBg: const Color(0xFF8B5CF6).withValues(alpha: 0.14),
                    iconColor: const Color(0xFF8B5CF6),
                    title: 'Tạo Câu Lạc Bộ',
                    onTap: () {
                      Navigator.of(dialogContext).pop();
                      final auth = ref.read(authProvider);
                      _navigate(
                        auth.isAuthenticated ? '/club-create' : '/login',
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
      transitionBuilder: (context, anim, _, child) {
        if (reduceMotion) return child;
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
        return FadeTransition(
          opacity: anim,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.85, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  Widget _buildQuickCreateItem(
    BuildContext dialogContext, {
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required VoidCallback onTap,
  }) {
    final colors = context.colors;
    return Material(
      color: colors.bgElevated,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: colors.textMuted.withValues(alpha: 0.6),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildIdentityHeader(
    BuildContext context, {
    required bool isAuthenticated,
    required String name,
    required String? avatarUrl,
    required UserProfile? profile,
    required AppLocalizations l10n,
  }) {
    final colors = context.colors;
    final roleLabel = !isAuthenticated || profile == null
        ? null
        : profile.hasRole('ADMIN')
        ? l10n.profLvRoleAdmin
        : (profile.hasRole('ORGANIZER')
              ? l10n.profLvRoleOrganizer
              : l10n.profLvRoleAthlete);
    final address = profile?.address?.trim();
    final metaParts = <String>[
      ?roleLabel,
      if (address != null && address.isNotEmpty) address,
    ];

    return Material(
      color: colors.bgCard,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => _navigate(isAuthenticated ? '/profile' : '/login'),
              child: isAuthenticated
                  ? _buildRankedAvatar(name, avatarUrl)
                  : _buildAvatar(avatarUrl, colors.textMuted),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => _navigate(isAuthenticated ? '/profile' : '/login'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (metaParts.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        metaParts.join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    const SizedBox(height: 3),
                    Text(
                      isAuthenticated
                          ? l10n.menuProfile
                          : l10n.profileLoginButton,
                      style: const TextStyle(
                        color: AppTheme.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Sleek circular '+' quick-creation button
            Material(
              color: AppTheme.primary,
              shape: const CircleBorder(),
              elevation: 1,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => _showQuickCreateMenu(context),
                child: const SizedBox(
                  width: 32,
                  height: 32,
                  child: Center(
                    child: Icon(
                      Icons.add_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Card "Bảng điều khiển" lấy số liệu từ trang Profile (số trận, tỉ lệ thắng, ELO)
  /// và hiển thị lối tắt tương ứng cho BTC / Trọng tài / BLV.
  Widget _buildDashboardCard(
    BuildContext context, {
    required AppLocalizations l10n,
    required UserProfile? profile,
    required List<PlayerRanking>? rankings,
    required TournamentWorkspace? workspace,
  }) {
    final colors = context.colors;
    final list = rankings ?? const <PlayerRanking>[];
    final totalPlayed = list.fold<int>(0, (sum, r) => sum + r.matchesPlayed);
    final totalWon = list.fold<int>(0, (sum, r) => sum + r.matchesWon);
    final winRate = totalPlayed > 0
        ? (totalWon / totalPlayed * 100).round()
        : 0;
    final bestElo = list.isNotEmpty
        ? list.map((r) => r.eloPoints).reduce((a, b) => a > b ? a : b)
        : (profile?.eloPoints ?? 0);

    final organizedCount =
        (workspace?.organizedTournaments.length ?? 0) +
        (workspace?.coOrganizerTournaments.length ?? 0);
    final isOrganizer =
        organizedCount > 0 ||
        (profile?.hasRole('ORGANIZER') ?? false) ||
        (profile?.hasRole('ADMIN') ?? false);
    final pendingInvites = workspace?.pendingInviteCount ?? 0;
    final isReferee =
        pendingInvites > 0 ||
        (workspace?.refereeTournaments.isNotEmpty ?? false) ||
        (workspace?.refereeMatches.isNotEmpty ?? false);

    return Container(
      decoration: BoxDecoration(
        color: colors.bgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: const ValueKey('app-menu-/dashboard'),
            onTap: () => _navigate('/dashboard'),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 10),
              child: Row(
                children: [
                  const Icon(
                    Icons.dashboard_rounded,
                    size: 18,
                    color: AppTheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.menuDashboard,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: colors.textMuted.withValues(alpha: 0.7),
                  ),
                ],
              ),
            ),
          ),
          Divider(height: 1, color: colors.border),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Column(
              children: [
                _statLine(
                  context,
                  label: l10n.menuMatchesPlayed,
                  value: rankings == null ? '—' : '$totalPlayed',
                ),
                const SizedBox(height: 6),
                _statLine(
                  context,
                  label: l10n.menuWinRate,
                  value: rankings == null ? '—' : '$winRate%',
                ),
                if (bestElo > 0) ...[
                  const SizedBox(height: 6),
                  _statLine(
                    context,
                    label: l10n.menuBestElo,
                    value: '$bestElo',
                  ),
                ],
              ],
            ),
          ),
          if (isOrganizer || isReferee) ...[
            Divider(height: 1, color: colors.border),
            if (isOrganizer)
              _roleShortcutRow(
                context,
                icon: Icons.emoji_events_outlined,
                label: l10n.profLvRoleOrganizer,
                badge: organizedCount > 0 ? '$organizedCount' : null,
                onTap: () => _navigate('/dashboard'),
              ),
            if (isReferee) ...[
              if (isOrganizer) Divider(height: 1, color: colors.border),
              _roleShortcutRow(
                context,
                icon: Icons.sports_outlined,
                label: l10n.menuRefereeDesk,
                badge: pendingInvites > 0 ? '$pendingInvites' : null,
                onTap: () => _navigate('/referee/invites'),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _statLine(
    BuildContext context, {
    required String label,
    required String value,
  }) {
    final colors = context.colors;
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(color: colors.textSecondary, fontSize: 12.5),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: AppTheme.primary,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _roleShortcutRow(
    BuildContext context, {
    required IconData icon,
    required String label,
    String? badge,
    required VoidCallback onTap,
  }) {
    final colors = context.colors;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Icon(icon, size: 17, color: AppTheme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (badge != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badge,
                  style: const TextStyle(
                    color: AppTheme.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 4),
            ],
            Icon(
              Icons.chevron_right_rounded,
              size: 16,
              color: colors.textMuted.withValues(alpha: 0.7),
            ),
          ],
        ),
      ),
    );
  }

  /// Same tier ring as the profile tab avatar (best ranking of the viewer).
  Widget _buildRankedAvatar(String name, String? avatarUrl) {
    final rank = ref.watch(myBestRankingProvider);
    return RankAvatar(
      imageUrl: avatarUrl,
      name: name,
      elo: rank?.eloPoints ?? 0,
      tierName: rank?.tierName,
      tierSource: rank?.tierSource,
      tierAvailable: rank?.tierAvailable,
      matchesPlayed: rank?.matchesPlayed ?? 0,
      size: 38,
    );
  }

  Widget _buildAvatar(String? avatarUrl, Color fallbackColor) {
    final hasAvatar = avatarUrl != null && avatarUrl.isNotEmpty;
    return CircleAvatar(
      radius: 19,
      backgroundColor: context.colors.bgCard,
      child: ClipOval(
        child: SizedBox(
          width: 38,
          height: 38,
          child: hasAvatar
              ? Image.network(
                  avatarUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => _avatarFallback(fallbackColor),
                )
              : _avatarFallback(fallbackColor),
        ),
      ),
    );
  }

  Widget _avatarFallback(Color color) =>
      Icon(Icons.person_rounded, color: color, size: 22);

  Widget _buildAction(
    _MenuAction action,
    int index, {
    required int totalCount,
    required bool reduceMotion,
  }) {
    final colors = context.colors;
    final row = Semantics(
      button: true,
      label: action.title,
      child: ExcludeSemantics(
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            key: ValueKey('app-menu-${action.route}'),
            borderRadius: BorderRadius.circular(10),
            onTap: () => _navigate(action.route),
            child: SizedBox(
              height: 42,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: AppTheme.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        action.icon,
                        color: AppTheme.primary,
                        size: 17,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        action.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: colors.textMuted.withValues(alpha: 0.6),
                      size: 18,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    if (reduceMotion) return row;

    // One controller drives every row; each row reads only its own slice of
    // it. The stagger is a per-row delay, not a per-row controller, so the
    // menu stays on one timeline and rows cannot drift out of order.
    final rise = CurvedAnimation(
      parent: _entranceController,
      curve: _rowInterval(index, totalCount, _riseFraction, _rowEntrance),
    );
    final fade = CurvedAnimation(
      parent: _entranceController,
      curve: _rowInterval(index, totalCount, _fadeFraction, Curves.easeOut),
    );

    return RepaintBoundary(
      child: FadeTransition(
        opacity: fade,
        child: SlideTransition(
          // Rows rise from their own resting place, so they do not look like
          // they are being dragged across the sheet by a shared origin.
          position: Tween<Offset>(
            begin: const Offset(0, 0.35),
            end: Offset.zero,
          ).animate(rise),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.96, end: 1.0).animate(rise),
            alignment: Alignment.center,
            child: row,
          ),
        ),
      ),
    );
  }

  /// Maps row [index] onto a window of [span] on the shared timeline.
  ///
  /// Every row travels for the same [span] and the step between rows is
  /// whatever is left over, so a five-row menu and a three-row guest menu
  /// both finish together and neither row can be clipped by the end of the
  /// controller.
  Curve _rowInterval(int index, int totalCount, double span, Curve curve) {
    return Interval(
      _rowStep(totalCount) * index,
      _rowStep(totalCount) * index + span,
      curve: curve,
    );
  }

  /// Spacing between rows, derived from the rise span alone so that every
  /// channel of a row starts at the same instant and only differs in length.
  double _rowStep(int totalCount) =>
      totalCount > 1 ? (1.0 - _riseFraction) / (totalCount - 1) : 0.0;
}

class _MenuAction {
  const _MenuAction(this.title, this.icon, this.route);

  final String title;
  final IconData icon;
  final String route;
}
