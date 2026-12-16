import 'dart:async';

import 'package:app_quanly_giaidau/core/di/repository_providers.dart';
import 'package:app_quanly_giaidau/core/di/socket_providers.dart';
import 'package:app_quanly_giaidau/core/services/match_socket_service.dart';
import 'package:app_quanly_giaidau/providers/match_recording_catalog_provider.dart';
import 'package:app_quanly_giaidau/core/services/app_logger.dart';
import 'package:app_quanly_giaidau/core/utils/cursor_pagination.dart';
import 'package:app_quanly_giaidau/core/utils/match_status_filter.dart';
import 'package:app_quanly_giaidau/core/utils/match_visibility.dart';
import 'package:app_quanly_giaidau/core/utils/upcoming_match_sort.dart';
import 'package:app_quanly_giaidau/data/models/match_recording_catalog_model.dart';
import 'package:app_quanly_giaidau/domain/entities/match.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum FeedPageStatus { loading, ready, empty, error }

/// Trang đầu (4 trận) của một giải trong feed trang chủ.
class FeedPage {
  final FeedPageStatus status;
  final List<MatchModel> items;
  final String? nextCursor;
  final Map<String, MatchLivestreamSummary>? livestreams;

  const FeedPage(
    this.status, {
    this.items = const [],
    this.nextCursor,
    this.livestreams,
  });
}

/// Khóa của feed: bộ lọc trạng thái và danh sách id giải (đã lọc môn) theo thứ
/// tự hiển thị. Hai khóa bằng nhau thì dùng chung dữ liệu đã tải.
class HomeMatchFeedQuery {
  final MatchStatusFilter status;
  final List<String> tournamentIds;

  const HomeMatchFeedQuery({required this.status, required this.tournamentIds});

  @override
  bool operator ==(Object other) =>
      other is HomeMatchFeedQuery &&
      other.status == status &&
      listEquals(other.tournamentIds, tournamentIds);

  @override
  int get hashCode => Object.hash(status, Object.hashAll(tournamentIds));
}

class HomeMatchFeedState {
  /// Id giải đã mở, theo thứ tự.
  final List<String> opened;
  final Map<String, FeedPage> pages;
  final int total;

  /// Đang có một bước quét chạy (kể cả bước tự nối tiếp).
  final bool isScanning;

  const HomeMatchFeedState({
    this.opened = const [],
    this.pages = const {},
    this.total = 0,
    this.isScanning = false,
  });

  bool get hasMore => opened.length < total;

  List<String> get visibleIds => [
    for (final id in opened)
      if (pages[id]?.status == FeedPageStatus.ready) id,
  ];

  /// Id được vẽ ra. Khi đang quét, một card chỉ hiện sau khi mọi giải đứng
  /// trước nó đã trả lời, để câu trả lời đến muộn không chèn card lên trên card
  /// đã hiện (làm danh sách nhảy).
  List<String> get revealedIds {
    if (!isScanning) return visibleIds;
    final ids = <String>[];
    for (final id in opened) {
      final status = pages[id]?.status;
      if (status == FeedPageStatus.loading) break;
      if (status == FeedPageStatus.ready) ids.add(id);
    }
    return ids;
  }

  bool get hasVisible => visibleIds.isNotEmpty;

  bool get hasError =>
      pages.values.any((page) => page.status == FeedPageStatus.error);

  HomeMatchFeedState copyWith({
    List<String>? opened,
    Map<String, FeedPage>? pages,
    bool? isScanning,
  }) => HomeMatchFeedState(
    opened: opened ?? this.opened,
    pages: pages ?? this.pages,
    total: total,
    isScanning: isScanning ?? this.isScanning,
  );
}

/// Nguồn dữ liệu duy nhất của tab Trận đấu ở trang chủ: mỗi giải đúng một lần
/// gọi lấy trang đầu, có trần số giải mỗi bước và số request cùng lúc; chưa có
/// card nào thì tự quét tiếp tới khi thấy hoặc hết giải; không socket và không
/// timer theo từng giải.
final homeMatchFeedProvider = NotifierProvider.autoDispose
    .family<HomeMatchFeedNotifier, HomeMatchFeedState, HomeMatchFeedQuery>(
      HomeMatchFeedNotifier.new,
    );

class HomeMatchFeedNotifier extends Notifier<HomeMatchFeedState> {
  static const _log = AppLogger('HomeMatchFeed');

  static const _batchSize = 6;
  static const _maxConcurrent = 3;
  static const _firstPageSize = 4;

  /// Chờ một nhịp ngắn trước khi quét để đổi bộ lọc liên tục chỉ quét bộ lọc cuối.
  static const _startDelay = Duration(milliseconds: 50);
  static const _tick = Duration(seconds: 30);
  static const _idleTicksBeforeRefresh = 4;
  static const _refreshGate = Duration(milliseconds: 1500);
  static const _keepAfterLastListener = Duration(seconds: 60);
  static const _publicMatchesLiveTopic = 'matches-live';

  final HomeMatchFeedQuery query;

  HomeMatchFeedNotifier(this.query);

  final _inFlight = <String>{};
  var _stepRunning = false;
  var _started = false;
  var _idleTicks = 0;
  var _gated = false;
  var _joinedPublicTopic = false;
  MatchSocketService? _socket;
  Timer? _startTimer;
  Timer? _tickTimer;
  Timer? _gateTimer;
  Timer? _dropTimer;
  StreamSubscription<Map<String, dynamic>>? _liveChangedSub;

  @override
  HomeMatchFeedState build() {
    final link = ref.keepAlive();
    _socket = ref.read(matchSocketServiceProvider);
    ref.onCancel(() {
      _startTimer?.cancel();
      _startTimer = null;
      _tickTimer?.cancel();
      _unsubscribePublicLiveTopic();
      _dropTimer = Timer(_keepAfterLastListener, link.close);
    });
    ref.onResume(() {
      _dropTimer?.cancel();
      _startTicking();
      if (query.tournamentIds.isNotEmpty) _subscribePublicLiveTopic();
      if (!_started) _scheduleStart();
    });
    ref.onDispose(() {
      _startTimer?.cancel();
      _tickTimer?.cancel();
      _gateTimer?.cancel();
      _dropTimer?.cancel();
      _unsubscribePublicLiveTopic();
    });

    final hasTournaments = query.tournamentIds.isNotEmpty;
    _startTicking();
    if (hasTournaments) {
      _subscribePublicLiveTopic();
      _scheduleStart();
    }
    return HomeMatchFeedState(
      total: query.tournamentIds.length,
      isScanning: hasTournaments,
    );
  }

  void _subscribePublicLiveTopic() {
    final socket = _socket;
    if (socket == null) return;
    if (!_joinedPublicTopic) {
      _joinedPublicTopic = true;
      socket.joinPublicTopic(_publicMatchesLiveTopic);
      unawaited(socket.connect(null, joinMatch: false));
    }
    _liveChangedSub ??= socket.onMatchesLiveChanged.listen(
      _onMatchesLiveChanged,
    );
  }

  void _unsubscribePublicLiveTopic() {
    _liveChangedSub?.cancel();
    _liveChangedSub = null;
    if (_joinedPublicTopic) {
      _joinedPublicTopic = false;
      _socket?.leavePublicTopic(_publicMatchesLiveTopic);
    }
  }

  void _onMatchesLiveChanged(Map<String, dynamic> payload) {
    if (!ref.mounted) return;
    final tournamentId = payload['tournamentId']?.toString().trim() ?? '';
    if (tournamentId.isEmpty || !query.tournamentIds.contains(tournamentId)) {
      return;
    }
    if (!state.opened.contains(tournamentId)) {
      final action = payload['action']?.toString().trim().toUpperCase();
      final shouldOpen =
          (query.status == MatchStatusFilter.live && action == 'STARTED') ||
          (query.status == MatchStatusFilter.completed && action == 'FINISHED');
      if (!shouldOpen) return;
      state = state.copyWith(
        opened: [...state.opened, tournamentId],
        pages: {
          ...state.pages,
          tournamentId: const FeedPage(FeedPageStatus.loading),
        },
      );
    }
    unawaited(_load(tournamentId));
  }

  void _startTicking() {
    _tickTimer?.cancel();
    _tickTimer = Timer.periodic(_tick, (_) => _onTick());
  }

  void _scheduleStart() {
    _startTimer?.cancel();
    _startTimer = Timer(_startDelay, () {
      _startTimer = null;
      _started = true;
      unawaited(loadMore());
    });
  }

  void _onTick() {
    _idleTicks++;
    final liveCardShown =
        query.status == MatchStatusFilter.live && state.hasVisible;
    if (liveCardShown || _idleTicks >= _idleTicksBeforeRefresh) {
      unawaited(refresh());
    }
  }

  /// Mở thêm tối đa 6 giải. Khi chưa có card nào thì tự nối tiếp tới khi thấy
  /// card hoặc hết giải, để không báo "không có" khi giải có trận nằm phía sau.
  Future<void> loadMore() async {
    if (_stepRunning || !state.hasMore) return;
    _stepRunning = true;
    final ids = query.tournamentIds
        .skip(state.opened.length)
        .take(_batchSize)
        .toList();
    state = state.copyWith(
      opened: [...state.opened, ...ids],
      isScanning: true,
      pages: {
        ...state.pages,
        for (final id in ids) id: const FeedPage(FeedPageStatus.loading),
      },
    );
    try {
      await _runPool(ids);
    } finally {
      _stepRunning = false;
    }
    if (!ref.mounted) return;

    if ((query.status == MatchStatusFilter.scheduled || !state.hasVisible) &&
        state.hasMore) {
      await loadMore();
      return;
    }
    state = state.copyWith(isScanning: false);
  }

  /// Tải lại trang đầu của các giải đã mở, giữ dữ liệu cũ khi lỗi. Các lệnh
  /// không `force` cách nhau dưới 1,5 giây gộp thành một lần.
  Future<void> refresh({bool force = false}) async {
    if (_gated && !force) return;
    _gated = true;
    _gateTimer?.cancel();
    _gateTimer = Timer(_refreshGate, () => _gated = false);
    _idleTicks = 0;
    if (_stepRunning) return;
    final ids = [
      for (final id in state.opened)
        if (state.pages[id]?.status != FeedPageStatus.loading) id,
    ];
    await _runPool(ids);
  }

  Future<void> retry(String tournamentId) async {
    if (_inFlight.contains(tournamentId)) return;
    _setPage(tournamentId, const FeedPage(FeedPageStatus.loading));
    await _load(tournamentId);
  }

  Future<void> _runPool(List<String> ids) async {
    var next = 0;
    Future<void> worker() async {
      while (next < ids.length) {
        await _load(ids[next++]);
      }
    }

    final workers = ids.length < _maxConcurrent ? ids.length : _maxConcurrent;
    await Future.wait([for (var i = 0; i < workers; i++) worker()]);
  }

  Future<void> _load(String id) async {
    if (!_inFlight.add(id)) return;
    try {
      final page = await _fetchFirstPage(id);
      if (ref.mounted) _setPage(id, page);
    } catch (error, stack) {
      _log.error('Không tải được trận của giải $id', error, stack);
      if (!ref.mounted) return;
      final current = state.pages[id]?.status;
      final hasOlderResult =
          current == FeedPageStatus.ready || current == FeedPageStatus.empty;
      if (!hasOlderResult) _setPage(id, const FeedPage(FeedPageStatus.error));
    } finally {
      _inFlight.remove(id);
    }
  }

  void _setPage(String id, FeedPage page) {
    if (!ref.mounted) return;
    state = state.copyWith(pages: {...state.pages, id: page});
  }

  Future<Map<String, MatchLivestreamSummary>?> _tryLoadLivestreams(
    String tournamentId,
  ) async {
    try {
      final rows = await ref
          .read(matchRecordingCatalogRepositoryProvider)
          .listTournamentMatchLivestreams(tournamentId);
      return {for (final row in rows) row.matchId: row};
    } on Object catch (error) {
      _log.debug(
        'Không đọc được livestream summary của giải $tournamentId, fallback lọc theo status: $error',
      );
      return null;
    }
  }

  Future<FeedPage> _fetchFirstPage(String id) async {
    final repo = ref.read(matchRepositoryProvider);
    final filter = query.status;
    // Chạy song song livestream summary và trang trận đầu tiên để giảm một nửa độ trễ.
    final livestreamsFuture = _tryLoadLivestreams(id);
    Map<String, MatchLivestreamSummary>? livestreams;
    var livestreamsResolved = false;
    final page = await fetchCursorPageWhere<MatchModel>(
      startCursor: null,
      maxExtraPages: filter == MatchStatusFilter.scheduled ? 10 : 5,
      accept: (match) =>
          isRenderablePublicMatch(match) &&
          filter.acceptsWithLivestream(match, livestreams),
      fetchPage: (cursor) async {
        final result = await repo.getTournamentMatchesPaged(
          tournamentId: id,
          status: filter.toServerParam(),
          cursor: cursor,
          // Khi sắp diễn ra chỉ lấy trận đã thêm vào sân, lấy lô lớn hơn để
          // tránh bị trang đầu toàn trận chưa gán sân che mất.
          limit: filter == MatchStatusFilter.scheduled ? 50 : _firstPageSize,
          trigger: 'home_feed',
        );
        if (!livestreamsResolved) {
          livestreams = await livestreamsFuture;
          livestreamsResolved = true;
        }
        return (items: result.matches, nextCursor: result.nextCursor);
      },
    );
    final items = filter == MatchStatusFilter.scheduled
        ? ([...page.items]..sort(compareUpcomingRefereeMatches))
        : page.items;
    return items.isEmpty
        ? const FeedPage(FeedPageStatus.empty)
        : FeedPage(
            FeedPageStatus.ready,
            items: items,
            nextCursor: page.nextCursor,
            livestreams: livestreams,
          );
  }
}
