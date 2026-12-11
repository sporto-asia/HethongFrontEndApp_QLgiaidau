import 'package:app_quanly_giaidau/core/di/repository_providers.dart';
import 'package:app_quanly_giaidau/data/models/match_playback_model.dart';
import 'package:app_quanly_giaidau/features/match/utils/live_embed.dart';
import 'package:app_quanly_giaidau/features/match/widgets/live_embed_player.dart';
import 'package:app_quanly_giaidau/features/match/widgets/live_video_player.dart';
import 'package:app_quanly_giaidau/features/match/widgets/match_replay_player.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// autoDispose: opening the match again asks again; a cached "no stream yet"
// answer must not outlive the screen.
final matchPlaybackProvider = FutureProvider.autoDispose
    .family<MatchPlaybackModel?, String>((ref, matchId) async {
  final repository = ref.watch(matchPlaybackRepositoryProvider);
  try {
    final playback = await repository.getMatchPlayback(matchId);
    return playback.hasStream ? playback : null;
  } on Object {
    // Trận chưa gán camera, sân chưa khai URL, hoặc backend lỗi — đều hiển thị
    // khung "chưa có tín hiệu" thay vì làm hỏng cả màn hình.
    return null;
  }
});

final matchReplayProvider = FutureProvider.autoDispose
    .family<MatchReplay?, String>((ref, matchId) async {
  final repository = ref.watch(matchPlaybackRepositoryProvider);
  // Ask again when the live stream appears or goes: an earlier "no recording
  // yet" answer must not stick once the match has moved on.
  ref.watch(
    matchPlaybackProvider(matchId).select((v) => v.asData?.value?.playbackUrl),
  );
  // A failed lookup throws on purpose: Riverpod retries it with backoff,
  // where a caught null would stick as "no recording" for the whole screen.
  final replay = await repository.getMatchReplay(matchId);
  // Files to play, or a Facebook/YouTube watch link the embed can show.
  final playable =
      replay.segments.isNotEmpty || LiveEmbed.parse(replay.externalUrl).isOk;
  return replay.available && playable ? replay : null;
});

/// Khung video của trận: phát luồng trực tiếp hoặc bản ghi khi có sẵn.
///
/// Luồng live vẫn lấy từ `playback`; bản ghi chỉ được truy vấn khi chưa có URL
/// live và được phát trực tiếp từ các URL HTTPS do Backend trả về.
class LiveVideoBox extends ConsumerStatefulWidget {
  const LiveVideoBox({
    super.key,
    required this.matchId,
    this.showStreamStats = false,
    this.fill = false,
    this.fullscreen = false,
    this.onToggleFullscreen,
    this.showLiveDot = false,
    this.onControlsVisibleChanged,
    this.onAspectRatioChanged,
    this.onReplayPositionChanged,
    this.preferReplay = false,
    this.onToggleReplay,
    this.onAutoSwitchToReplay,
    this.matchStatus,
  });

  final String matchId;

  /// The match status the screen shows. When it changes (the match starts or
  /// ends) the live and recording answers are fetched again, as on the Web.
  final String? matchStatus;

  /// Forwarded to whichever player shows: true while its control bar is up.
  final ValueChanged<bool>? onControlsVisibleChanged;

  /// Forwarded to the live player: the stream's real width / height.
  final ValueChanged<double>? onAspectRatioChanged;

  /// Forwarded to the replay player: the whole-match timeline second.
  final ValueChanged<int>? onReplayPositionChanged;

  /// With a live stream AND a recording, the viewer picks which one plays.
  final bool preferReplay;
  final VoidCallback? onToggleReplay;
  final VoidCallback? onAutoSwitchToReplay;

  /// Forwarded to the live player: red LIVE dot beside the sound button.
  final bool showLiveDot;

  /// Fill the parent's bounded height (landscape fullscreen) instead of sizing
  /// by aspect ratio.
  final bool fill;

  /// Fullscreen state and toggle, forwarded to the live player's controls.
  final bool fullscreen;
  final VoidCallback? onToggleFullscreen;

  /// Bật huy hiệu thông số luồng (chỉ owner/admin, do màn live quyết định).
  final bool showStreamStats;

  @override
  ConsumerState<LiveVideoBox> createState() => _LiveVideoBoxState();
}

class _LiveVideoBoxState extends ConsumerState<LiveVideoBox> {
  String? _resolvedFor;
  String? _url;
  bool _localPreferReplay = false;
  bool _userSelectedLive = false;
  bool _autoSwitched = false;
  bool _liveTimedOut = false;

  static bool _isMatchCompleted(String? status) => const {
    'COMPLETED',
    'FINISHED',
    'ENDED',
  }.contains((status ?? '').trim().toUpperCase());

  bool get _effectivePreferReplay =>
      widget.onToggleReplay != null ? widget.preferReplay : _localPreferReplay;

  void _handleToggleReplay(bool currentlyShowingReplay) {
    _userSelectedLive = currentlyShowingReplay;
    if (widget.onToggleReplay != null) {
      widget.onToggleReplay!();
    } else {
      setState(() => _localPreferReplay = !_localPreferReplay);
    }
  }

  void _triggerAutoSwitchToReplay() {
    if (_autoSwitched || _userSelectedLive || _effectivePreferReplay) return;
    _autoSwitched = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.onAutoSwitchToReplay != null) {
        widget.onAutoSwitchToReplay!();
      } else if (widget.onToggleReplay != null) {
        if (!widget.preferReplay) widget.onToggleReplay!();
      } else {
        setState(() => _localPreferReplay = true);
      }
    });
  }

  @override
  void didUpdateWidget(covariant LiveVideoBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.matchStatus == widget.matchStatus) return;
    if (!_isMatchCompleted(oldWidget.matchStatus) &&
        _isMatchCompleted(widget.matchStatus)) {
      _userSelectedLive = false;
      _autoSwitched = false;
    }
    // Providers must not change while the tree builds: refresh right after.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.invalidate(matchPlaybackProvider(widget.matchId));
      ref.invalidate(matchReplayProvider(widget.matchId));
    });
  }

  @override
  Widget build(BuildContext context) {
    final playback = ref.watch(matchPlaybackProvider(widget.matchId));
    final livePlayback = playback.asData?.value;
    final url = livePlayback?.playbackUrl;
    final replay = ref.watch(matchReplayProvider(widget.matchId)).asData?.value;

    final shouldAutoSwitch =
        replay != null &&
        (_isMatchCompleted(widget.matchStatus) || _liveTimedOut);
    if (shouldAutoSwitch) {
      _triggerAutoSwitchToReplay();
    }

    final canToggle = url != null && replay != null;
    if (url != null && !(canToggle && _effectivePreferReplay)) {
      // Chỉ dựng lại player khi URL thật sự đổi, tránh hủy và tạo lại
      // controller ở mỗi lần dựng lại giao diện.
      if (url != _resolvedFor) {
        _resolvedFor = url;
        _url = url;
        _liveTimedOut = false;
      }
      // Link YouTube/Facebook (camera nguồn "Live YouTube / Facebook") phát bằng
      // WebView; mọi URL còn lại đi đường video_player như cũ.
      final embed = LiveEmbed.parse(_url);
      final Widget live = embed.isOk
          ? LiveEmbedPlayer(
              key: ValueKey<String>('live-embed-${embed.embedUrl}'),
              embed: embed,
              fill: widget.fill,
            )
          : LiveVideoPlayer(
              url: _url!,
              label: livePlayback?.cameraName,
              showStreamStats: widget.showStreamStats,
              fill: widget.fill,
              fullscreen: widget.fullscreen,
              onToggleFullscreen: widget.onToggleFullscreen,
              showLiveDot: widget.showLiveDot,
              onControlsVisibleChanged: widget.onControlsVisibleChanged,
              onAspectRatioChanged: widget.onAspectRatioChanged,
              onConnectionTimeout: () {
                if (!mounted) return;
                setState(() => _liveTimedOut = true);
              },
            );
      return canToggle ? _withToggle(live, replayShown: false) : live;
    }

    _resolvedFor = null;
    _url = null;
    if (url == null && !playback.hasValue) return const _NoSignalBox();
    if (replay == null) return const _NoSignalBox();
    final linkEmbed = LiveEmbed.parse(replay.externalUrl);
    final Widget player = replay.segments.isEmpty && linkEmbed.isOk
        // No recording files: replay the live from its own watch link.
        ? LiveEmbedPlayer(
            key: ValueKey<String>('match-replay-embed-${linkEmbed.embedUrl}'),
            embed: linkEmbed,
            fill: widget.fill,
          )
        : MatchReplayPlayer(
            key: ValueKey<String>('match-replay-${replay.matchId}'),
            replay: replay,
            fullscreen: widget.fullscreen,
            onToggleFullscreen: widget.onToggleFullscreen,
            onControlsVisibleChanged: widget.onControlsVisibleChanged,
            onPositionChanged: widget.onReplayPositionChanged,
          );
    // The player keeps its own 16:9 shape; the page aligns it.
    return canToggle ? _withToggle(player, replayShown: true) : player;
  }

  Widget _withToggle(Widget child, {required bool replayShown}) {
    final l10n = AppLocalizations.of(context)!;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        child,
        Positioned(
          // Below the page's top bar (back / share / more), which is drawn
          // over the top of the video; at 8 the share button covered this pill.
          top: 44,
          right: 8,
          child: Material(
            color: Colors.black54,
            shape: const StadiumBorder(),
            child: InkWell(
              key: const ValueKey<String>('live-replay-toggle'),
              customBorder: const StadiumBorder(),
              onTap: () => _handleToggleReplay(replayShown),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Text(
                  replayShown ? l10n.liveBackToLive : l10n.liveWatchRecording,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _NoSignalBox extends StatelessWidget {
  const _NoSignalBox();

  @override
  Widget build(BuildContext context) {
    // Cùng tỉ lệ dự phòng với LiveVideoPlayer: không có khung tỉ lệ thì khung
    // chỉ cao vừa icon + chữ, bảng điểm và nhãn camera đè lên nhau.
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Container(
        color: Colors.black,
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.videocam_outlined,
              color: Colors.white24,
              size: 36,
            ),
            const SizedBox(height: 10),
            Text(
              AppLocalizations.of(context)!.liveNoSignalLabel,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
