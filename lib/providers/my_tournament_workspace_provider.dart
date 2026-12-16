import 'package:app_quanly_giaidau/core/services/app_logger.dart';
import 'package:app_quanly_giaidau/core/utils/status_helpers.dart';
import 'package:app_quanly_giaidau/domain/entities/tournament.dart';
import 'package:app_quanly_giaidau/domain/entities/tournament_workspace.dart';
import 'package:app_quanly_giaidau/providers/auth_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:app_quanly_giaidau/core/di/di.dart';

class MyTournamentWorkspaceNotifier extends AsyncNotifier<TournamentWorkspace> {
  static const _log = AppLogger('MyTournamentWorkspaceNotifier');

  @override
  Future<TournamentWorkspace> build() async {
    final authState = ref.watch(authProvider);
    if (!authState.isAuthenticated) {
      return TournamentWorkspace.empty;
    }

    final repository = ref.read(tournamentRepositoryProvider);
    return repository.getMyWorkspace();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final repository = ref.read(tournamentRepositoryProvider);
      return repository.getMyWorkspace();
    });
  }

  /// Đang tải trang tiếp theo — khoá để không bấm hai lần là gọi trùng.
  bool _isLoadingMore = false;
  bool get isLoadingMore => _isLoadingMore;

  /// Lấy trang kế tiếp bằng cursor rồi nối vào dữ liệu hiện có.
  ///
  /// Không đụng `state` khi đang tải, đã hết trang, hoặc workspace rỗng — gọi
  /// lại không gây hại.
  Future<void> loadMore() async {
    final current = state.asData?.value;
    if (current == null || !current.hasMore || current.nextCursor == null) {
      return;
    }
    if (_isLoadingMore) return;

    _isLoadingMore = true;
    try {
      final repository = ref.read(tournamentRepositoryProvider);
      final next = await repository.getMyWorkspace(cursor: current.nextCursor);
      state = AsyncValue.data(current.mergePage(next));
    } catch (e, stack) {
      // Giữ nguyên dữ liệu cũ: cuộn tới đáy thấy lỗi rồi thử lại, không mất
      // những gì đã tải được.
      _log.error('Không tải được trang giải tiếp theo', e, stack);
    } finally {
      _isLoadingMore = false;
    }
  }

  Future<void> respondToRefereeInvite({
    required String tournamentId,
    required String refereeId,
    required String action,
  }) async {
    final previous = state.asData?.value ?? TournamentWorkspace.empty;
    final repository = ref.read(tournamentRepositoryProvider);

    state = AsyncValue.data(
      _optimisticWorkspace(
        previous,
        tournamentId: tournamentId,
        refereeId: refereeId,
        action: action,
      ),
    );

    try {
      await repository.respondToRefereeInvite(
        tournamentId: tournamentId,
        refereeId: refereeId,
        action: action,
      );
      await refresh();
      _log.success('Phản hồi lời mời trọng tài thành công');
    } catch (e, stack) {
      _log.error('Lỗi phản hồi lời mời trọng tài', e, stack);
      state = AsyncValue.data(previous);
      rethrow;
    }
  }

  TournamentWorkspace _optimisticWorkspace(
    TournamentWorkspace workspace, {
    required String tournamentId,
    required String refereeId,
    required String action,
  }) {
    final nextStatus = action.toUpperCase() == 'ACCEPT' ? 'ACCEPTED' : 'DECLINED';
    final remainingInvites = workspace.refereeInvites.where((invite) {
      return !(invite.tournamentId == tournamentId && invite.refereeId == refereeId);
    }).toList();

    final acceptedInvites = [...workspace.refereeTournaments];
    if (nextStatus == 'ACCEPTED') {
      final accepted = workspace.refereeInvites.where((invite) {
        return invite.tournamentId == tournamentId && invite.refereeId == refereeId;
      }).map((invite) {
        return TournamentRefereeInvite(
          refereeId: invite.refereeId,
          tournamentId: invite.tournamentId,
          tournamentName: invite.tournamentName,
          tournamentStatus: invite.tournamentStatus,
          categoryName: invite.categoryName,
          assignedAt: invite.assignedAt,
          status: nextStatus,
        );
      });
      acceptedInvites.insertAll(0, accepted);
    }

    return TournamentWorkspace(
      organizedTournaments: workspace.organizedTournaments,
      participatingTournaments: workspace.participatingTournaments,
      coOrganizerTournaments: workspace.coOrganizerTournaments,
      refereeInvites: remainingInvites,
      refereeTournaments: acceptedInvites,
      refereeMatches: workspace.refereeMatches,
    );
  }
}

final myTournamentWorkspaceProvider =
    AsyncNotifierProvider<MyTournamentWorkspaceNotifier, TournamentWorkspace>(
  MyTournamentWorkspaceNotifier.new,
);

final myRefereeInvitesProvider = Provider<AsyncValue<List<TournamentRefereeInvite>>>((ref) {
  final workspaceAsync = ref.watch(myTournamentWorkspaceProvider);
  return workspaceAsync.whenData((workspace) => workspace.refereeInvites);
});

/// Giải đấu mới nhất mà người dùng đang làm trọng tài (`GET /tournaments/workspace/me/latest-referee`).
final latestRefereeTournamentProvider =
    FutureProvider<LatestRefereeTournament?>((ref) async {
      final authState = ref.watch(authProvider);
      if (!authState.isAuthenticated) {
        return null;
      }
      final repository = ref.read(tournamentRepositoryProvider);
      return repository.getLatestRefereeTournament();
    });

/// Cờ theo phiên mở app để pop-up trọng tài tại Trang chủ chỉ bật 1 lần mỗi lần mở app
/// (tự đặt lại khi đăng xuất / đăng nhập lại).
class HomeRefereePopupSessionNotifier extends Notifier<bool> {
  @override
  bool build() {
    ref.watch(authProvider.select((s) => s.isAuthenticated));
    return false;
  }

  void markShown() {
    state = true;
  }
}

final homeRefereePopupShownProvider =
    NotifierProvider<HomeRefereePopupSessionNotifier, bool>(
      HomeRefereePopupSessionNotifier.new,
    );

class ManagedTournamentEntry {
  const ManagedTournamentEntry({
    required this.id,
    required this.name,
    required this.status,
    required this.isReferee,
    required this.route,
  });

  final String id;
  final String name;
  final String status;
  final bool isReferee;
  final String route;
}

bool _isActiveManagedTournamentStatus(String status) {
  return !StatusHelper.isTournamentCompleted(status) &&
      !StatusHelper.isTournamentCancelled(status);
}

/// Gom các giải đang hoạt động mà người dùng giữ vai trò BTC hoặc Trọng tài.
List<ManagedTournamentEntry> collectManagedTournaments(
  TournamentWorkspace? workspace,
) {
  if (workspace == null) return const [];
  final entries = <ManagedTournamentEntry>[];
  final seenOrganizerIds = <String>{};
  for (final tournament in [
    ...workspace.organizedTournaments,
    ...workspace.coOrganizerTournaments,
  ]) {
    if (tournament.id.isEmpty ||
        !seenOrganizerIds.add(tournament.id) ||
        !_isActiveManagedTournamentStatus(tournament.status)) {
      continue;
    }
    entries.add(
      ManagedTournamentEntry(
        id: tournament.id,
        name: tournament.name,
        status: tournament.status,
        isReferee: false,
        route: '/organizer/tournaments/${tournament.id}/ops',
      ),
    );
  }

  final seenRefereeIds = <String>{};
  for (final invite in workspace.refereeTournaments) {
    if (invite.tournamentId.isEmpty ||
        !seenRefereeIds.add(invite.tournamentId) ||
        !_isActiveManagedTournamentStatus(invite.tournamentStatus)) {
      continue;
    }
    entries.add(
      ManagedTournamentEntry(
        id: invite.tournamentId,
        name: invite.tournamentName,
        status: invite.tournamentStatus,
        isReferee: true,
        route: '/tournaments/${invite.tournamentId}/referee-desk',
      ),
    );
  }
  return entries;
}

class ManagedTournamentCardItem {
  const ManagedTournamentCardItem({
    required this.tournament,
    required this.isOrganizer,
    required this.isReferee,
  });

  final Tournament tournament;
  final bool isOrganizer;
  final bool isReferee;
}

/// Gom các giải đang hoạt động thành danh sách card đầy đủ cho Tab Điều khiển,
/// gộp vai trò BTC và Trọng tài theo từng giải.
List<ManagedTournamentCardItem> collectManagedTournamentCards(
  TournamentWorkspace? workspace, {
  List<Tournament> fallbackTournaments = const [],
}) {
  if (workspace == null) return const [];
  final fallbackById = <String, Tournament>{
    for (final t in fallbackTournaments)
      if (t.id.isNotEmpty) t.id: t,
  };
  final byId = <String, _MutableManagedCard>{};

  void addOrganizer(Tournament t) {
    if (t.id.isEmpty || !_isActiveManagedTournamentStatus(t.status)) return;
    final existing = byId[t.id];
    if (existing != null) {
      existing.isOrganizer = true;
    } else {
      byId[t.id] = _MutableManagedCard(
        tournament: t,
        isOrganizer: true,
        isReferee: false,
      );
    }
  }

  for (final t in workspace.organizedTournaments) {
    addOrganizer(t);
  }
  for (final t in workspace.coOrganizerTournaments) {
    addOrganizer(t);
  }

  final now = DateTime.now();
  for (final invite in workspace.refereeTournaments) {
    final id = invite.tournamentId;
    if (id.isEmpty ||
        !_isActiveManagedTournamentStatus(invite.tournamentStatus)) {
      continue;
    }
    final existing = byId[id];
    if (existing != null) {
      existing.isReferee = true;
      continue;
    }
    final tournament =
        fallbackById[id] ??
        Tournament(
          id: id,
          name: invite.tournamentName,
          status: StatusHelper.normalizeTournamentStatus(
            invite.tournamentStatus,
          ),
          sport: 'pickleball',
          format: 'single',
          bracketType: 'elimination',
          creatorId: '',
          adminToken: '',
          refereeToken: '',
          viewerToken: '',
          createdAt: invite.assignedAt ?? now,
          updatedAt: invite.assignedAt ?? now,
        );
    byId[id] = _MutableManagedCard(
      tournament: tournament,
      isOrganizer: false,
      isReferee: true,
    );
  }

  return [
    for (final item in byId.values)
      ManagedTournamentCardItem(
        tournament: item.tournament,
        isOrganizer: item.isOrganizer,
        isReferee: item.isReferee,
      ),
  ];
}

class _MutableManagedCard {
  _MutableManagedCard({
    required this.tournament,
    required this.isOrganizer,
    required this.isReferee,
  });

  final Tournament tournament;
  bool isOrganizer;
  bool isReferee;
}
