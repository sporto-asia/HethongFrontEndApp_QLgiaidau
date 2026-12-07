import 'dart:async';

import 'package:app_quanly_giaidau/core/services/pip_service.dart';
import 'package:app_quanly_giaidau/data/models/match_playback_model.dart';
import 'package:app_quanly_giaidau/features/match/widgets/live_overlay_controls.dart';
import 'package:app_quanly_giaidau/features/match/widgets/match_replay_timeline.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

/// Phát nối các segment MP4 của trận bằng một thanh thời gian toàn cục.
class MatchReplayPlayer extends StatefulWidget {
  const MatchReplayPlayer({
    super.key,
    required this.replay,
    this.fullscreen = false,
    this.onToggleFullscreen,
    this.onControlsVisibleChanged,
    this.onPositionChanged,
    this.pipService,
  });

  final MatchReplay replay;

  /// Current fullscreen state, only used to pick the button icon.
  final bool fullscreen;

  /// Shows a fullscreen button when set (same as the live player).
  final VoidCallback? onToggleFullscreen;

  /// Reports whether the control layer is up, so overlays can make room.
  final ValueChanged<bool>? onControlsVisibleChanged;

  /// Reports the whole-match timeline second each time it changes (playing,
  /// seeking, opening a segment), so overlays can follow the picture.
  final ValueChanged<int>? onPositionChanged;

  /// Picture-in-picture bridge; defaults to the app-wide one.
  final PipService? pipService;

  @override
  State<MatchReplayPlayer> createState() => _MatchReplayPlayerState();
}

class _MatchReplayPlayerState extends State<MatchReplayPlayer> {
  static const _preloadThreshold = Duration(seconds: 10);

  /// Controls fade out after this long without a touch (same as the live player).
  static const _hideDelay = Duration(seconds: 3);

  /// Same step as the Web `REPLAY_BUTTON_SKIP_SEC`.
  static const _skipSeconds = 3;
  static const _doubleTapSkipSeconds = 10;
  static const _spinnerDebounce = Duration(milliseconds: 300);
  static const _scrubSeekThrottle = Duration(milliseconds: 180);
  static const _speeds = <double>[0.5, 1.0, 1.25, 1.5, 2.0];

  VideoPlayerController? _controller;
  VideoPlayerController? _previousController;
  VideoPlayerController? _nextController;
  int _segmentIndex = 0;
  int? _nextIndex;
  final Set<int> _failed = <int>{};
  final Map<int, int> _actualSegmentDurations = <int, int>{};
  bool _preloading = false;
  Completer<void>? _preloadCompletion;
  bool _advancing = false;
  bool _showSkipped = false;
  bool _finished = false;
  // Playback starts when the page opens, and a phone has no autoplay block
  // for sound, so the replay opens with sound on like the Web.
  bool _muted = false;
  double _playbackSpeed = 1.0;
  int _displayedSeconds = 0;
  Timer? _hideTimer;
  Timer? _spinnerTimer;
  Timer? _doubleTapFeedbackTimer;
  bool _isOpeningSegment = false;
  bool _showLoadingSpinner = false;
  bool _controlsVisible = true;
  bool _hoveringControls = false;
  bool _isScrubbing = false;
  double _scrubValue = 0;
  DateTime? _lastInSegmentScrubSeek;
  DateTime? _lastSavedPosAt;
  DateTime? _lastTapAt;
  double? _lastTapX;
  int? _doubleTapSkipDelta;
  final FocusNode _focusNode = FocusNode(debugLabel: 'match-replay-player');
  bool? _reportedVisible;
  bool _pipSupported = false;

  PipService get _pip => widget.pipService ?? PipService.instance;

  /// In the small window only the picture is left: no controls.
  bool get _controlsUp => _controlsVisible && !_pip.active.value;

  String get _resumePrefsKey => 'match_replay_pos_${widget.replay.matchId}';

  @override
  void initState() {
    super.initState();
    _scheduleHide();
    _pip.active.addListener(_onPipChanged);
    _pip.isSupported().then((supported) {
      if (mounted && supported) setState(() => _pipSupported = true);
    });
    _initWithSavedPosition();
  }

  Future<void> _initWithSavedPosition() async {
    var startSeg = 0;
    var startOffset = 0;
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getInt(_resumePrefsKey);
      if (saved != null &&
          saved > 0 &&
          saved < widget.replay.durationSec - 3) {
        final pos = matchReplayPositionAt(widget.replay.segments, saved);
        if (pos != null) {
          startSeg = pos.segmentIndex;
          startOffset = pos.offsetSec;
        }
      }
    } catch (_) {
      // Ignore storage errors (e.g. unmocked SharedPreferences in tests).
    }
    if (!mounted) return;
    await _openSegment(startSeg, offsetSec: startOffset);
  }

  void _saveResumePosition({bool force = false}) {
    if (widget.replay.matchId.isEmpty) return;
    final now = DateTime.now();
    if (!force &&
        _lastSavedPosAt != null &&
        now.difference(_lastSavedPosAt!) < const Duration(seconds: 3)) {
      return;
    }
    _lastSavedPosAt = now;
    final sec = _displayedSeconds;
    SharedPreferences.getInstance().then((prefs) {
      if (_finished || sec <= 0) {
        prefs.remove(_resumePrefsKey);
      } else {
        prefs.setInt(_resumePrefsKey, sec);
      }
    }).catchError((_) {});
  }

  void _onPipChanged() {
    if (mounted) setState(() {});
  }

  /// The button only works once a frame exists to float.
  bool get _hasFrame {
    final value = _controller?.value;
    return value != null && value.isInitialized && value.size.width > 0;
  }

  Future<void> _enterPip() async {
    _revealControls();
    await _pip.enter();
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    if (_hoveringControls || _isScrubbing) return;
    _hideTimer = Timer(_hideDelay, () {
      if (mounted && !_hoveringControls && !_isScrubbing) {
        setState(() => _controlsVisible = false);
      }
    });
  }

  void _setHoveringControls(bool hovering) {
    if (_hoveringControls == hovering) return;
    _hoveringControls = hovering;
    if (hovering) {
      _hideTimer?.cancel();
      if (!_controlsVisible) setState(() => _controlsVisible = true);
    } else {
      _scheduleHide();
    }
  }

  /// Brings the controls back and restarts the idle timer.
  void _revealControls() {
    if (!_controlsVisible) {
      setState(() => _controlsVisible = true);
    }
    _scheduleHide();
  }

  /// Tap on the picture: hide the controls when they are up, else show them.
  /// Tracks rapid consecutive taps on left/right halves for double-tap skip
  /// without delaying single-tap response.
  void _onPictureTapUp(TapUpDetails details, double width) {
    _focusNode.requestFocus();
    final now = DateTime.now();
    final prevAt = _lastTapAt;
    final prevX = _lastTapX;
    _lastTapAt = now;
    _lastTapX = details.localPosition.dx;

    if (prevAt != null &&
        prevX != null &&
        now.difference(prevAt) < const Duration(milliseconds: 300) &&
        (details.localPosition.dx - prevX).abs() < 64) {
      _lastTapAt = null;
      _lastTapX = null;
      final isLeft = details.localPosition.dx < width / 2;
      final delta = isLeft ? -_doubleTapSkipSeconds : _doubleTapSkipSeconds;
      _showDoubleTapFeedback(delta);
      unawaited(_skipBy(delta));
      return;
    }

    if (!_controlsVisible) {
      _revealControls();
      return;
    }
    _hideTimer?.cancel();
    setState(() => _controlsVisible = false);
  }

  void _showDoubleTapFeedback(int delta) {
    _doubleTapFeedbackTimer?.cancel();
    setState(() => _doubleTapSkipDelta = delta);
    _doubleTapFeedbackTimer = Timer(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _doubleTapSkipDelta = null);
    });
  }

  /// Tells the page when the controls change, so overlays can make room.
  void _reportControlsVisible(bool visible) {
    if (_reportedVisible == visible) return;
    _reportedVisible = visible;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onControlsVisibleChanged?.call(visible);
    });
  }

  @override
  void didUpdateWidget(covariant MatchReplayPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.replay.matchId != widget.replay.matchId ||
        !_sameReplay(oldWidget.replay, widget.replay)) {
      _resetAndOpen();
    }
  }

  bool _sameReplay(MatchReplay left, MatchReplay right) =>
      left.segments.length == right.segments.length &&
      left.segments.indexed.every(
        (entry) => entry.$2.url == right.segments[entry.$1].url,
      );

  Future<void> _resetAndOpen() async {
    final current = _controller;
    final previous = _previousController;
    final next = _nextController;
    _controller = null;
    _previousController = null;
    _nextController = null;
    _nextIndex = null;
    _segmentIndex = 0;
    _failed.clear();
    _actualSegmentDurations.clear();
    _showSkipped = false;
    await current?.dispose();
    await previous?.dispose();
    await next?.dispose();
    if (mounted) await _openSegment(0);
  }

  void _startSpinnerDebounce() {
    _isOpeningSegment = true;
    _spinnerTimer?.cancel();
    _spinnerTimer = Timer(_spinnerDebounce, () {
      if (mounted && _isOpeningSegment) {
        setState(() => _showLoadingSpinner = true);
      }
    });
  }

  void _stopSpinnerDebounce() {
    _isOpeningSegment = false;
    _spinnerTimer?.cancel();
    _spinnerTimer = null;
    if (_showLoadingSpinner && mounted) {
      setState(() => _showLoadingSpinner = false);
    } else {
      _showLoadingSpinner = false;
    }
  }

  void _recordActualDuration(int index, VideoPlayerController controller) {
    if (!controller.value.isInitialized) return;
    final rawSec = controller.value.duration.inSeconds;
    if (rawSec <= 0) return;
    final seg = widget.replay.segments[index];
    final playable = (rawSec - seg.clipStartSec).clamp(0, seg.durationSec);
    _actualSegmentDurations[index] = playable;
  }

  int? _nextPlayableIndex(int from) {
    for (var index = from; index < widget.replay.segments.length; index++) {
      if (!_failed.contains(index)) return index;
    }
    return null;
  }

  Future<void> _openSegment(int index, {int offsetSec = 0}) async {
    if (_preloading) await _preloadCompletion?.future;
    if (!mounted) return;
    final candidate = _nextPlayableIndex(index);
    if (candidate == null) {
      _stopSpinnerDebounce();
      final current = _controller;
      final previous = _previousController;
      _controller = null;
      _previousController = null;
      if (mounted) setState(() {});
      await current?.dispose();
      await previous?.dispose();
      await _disposeNextController();
      return;
    }

    _startSpinnerDebounce();
    // Hold the last frame of the outgoing segment on screen until the new
    // segment is initialized, seeked, and ready to draw its first frame.
    final outgoing = _controller;
    if (outgoing != null) {
      _previousController = outgoing;
      unawaited(outgoing.pause());
    }

    late final VideoPlayerController controller;
    if (_nextIndex == candidate && _nextController != null) {
      controller = _nextController!;
      _nextController = null;
      _nextIndex = null;
    } else {
      await _disposeNextController();
      controller = VideoPlayerController.networkUrl(
        Uri.parse(widget.replay.segments[candidate].url),
      );
      try {
        await controller.initialize();
        await controller.setLooping(false);
        await controller.setVolume(_muted ? 0 : 1);
        await controller.setPlaybackSpeed(_playbackSpeed);
      } catch (_) {
        await controller.dispose();
        _failed.add(candidate);
        _showSkipped = true;
        if (mounted) await _openSegment(candidate + 1);
        return;
      }
    }

    if (!mounted) {
      await controller.dispose();
      return;
    }
    _recordActualDuration(candidate, controller);
    final seg = widget.replay.segments[candidate];
    final actual = _actualSegmentDurations[candidate];
    final clampedOffset = (actual != null && actual > 0 && offsetSec >= actual)
        ? (actual - 1).clamp(0, actual).toInt()
        : offsetSec;

    try {
      await controller.seekTo(
        Duration(seconds: matchReplayMediaSeconds(seg, clampedOffset)),
      );
      await controller.setPlaybackSpeed(_playbackSpeed);
      await controller.play();
    } catch (_) {
      await controller.dispose();
      _failed.add(candidate);
      _showSkipped = true;
      if (mounted) await _openSegment(candidate + 1);
      return;
    }

    if (!mounted) {
      await controller.dispose();
      return;
    }
    final previous = _previousController;
    _previousController = null;
    _controller = controller;
    _segmentIndex = candidate;
    _finished = false;
    _displayedSeconds = seg.offsetSec + clampedOffset;
    widget.onPositionChanged?.call(_displayedSeconds);
    controller.addListener(() => _onControllerUpdate(controller));
    _stopSpinnerDebounce();
    setState(() {});
    if (previous != null && previous != controller) await previous.dispose();
  }

  void _onControllerUpdate(VideoPlayerController controller) {
    if (!mounted ||
        controller != _controller ||
        !controller.value.isInitialized) {
      return;
    }
    _recordActualDuration(_segmentIndex, controller);
    final segment = widget.replay.segments[_segmentIndex];
    final position = controller.value.position;
    final elapsed = matchReplayElapsedSeconds(segment, position.inSeconds);
    final global = matchReplayGlobalSeconds(
      MatchReplayPosition(segmentIndex: _segmentIndex, offsetSec: elapsed),
      widget.replay.segments,
    );
    if (global != _displayedSeconds) {
      final previous = _displayedSeconds;
      setState(
        () => _displayedSeconds = global
            .clamp(0, widget.replay.durationSec)
            .toInt(),
      );
      if (_displayedSeconds != previous) {
        widget.onPositionChanged?.call(_displayedSeconds);
        _saveResumePosition();
      }
    }
    if (controller.value.hasError) {
      _failed.add(_segmentIndex);
      _showSkipped = true;
      _advanceToNext();
      return;
    }
    if (controller.value.isCompleted ||
        matchReplaySegmentReachedEnd(segment, position.inSeconds)) {
      _advanceToNext();
      return;
    }
    if (Duration(seconds: segment.durationSec - elapsed) <= _preloadThreshold) {
      _preloadNext();
    }
  }

  Future<void> _preloadNext() async {
    if (_preloading || _nextController != null || _controller == null) return;
    final index = _nextPlayableIndex(_segmentIndex + 1);
    if (index == null) return;
    final preloadCompletion = Completer<void>();
    _preloadCompletion = preloadCompletion;
    _preloading = true;
    final controller = VideoPlayerController.networkUrl(
      Uri.parse(widget.replay.segments[index].url),
    );
    try {
      await controller.initialize();
      await controller.setLooping(false);
      await controller.setVolume(_muted ? 0 : 1);
      await controller.setPlaybackSpeed(_playbackSpeed);
      await controller.seekTo(
        Duration(seconds: widget.replay.segments[index].clipStartSec),
      );
      if (!mounted || index <= _segmentIndex) {
        await controller.dispose();
      } else {
        _recordActualDuration(index, controller);
        _nextController = controller;
        _nextIndex = index;
        if (mounted) setState(() {});
      }
    } catch (_) {
      _failed.add(index);
      _showSkipped = true;
      await controller.dispose();
      if (mounted) setState(() {});
    } finally {
      _preloading = false;
      preloadCompletion.complete();
      if (identical(_preloadCompletion, preloadCompletion)) {
        _preloadCompletion = null;
      }
    }
  }

  Future<void> _advanceToNext() async {
    if (_advancing) return;
    _advancing = true;
    try {
      final next = _nextPlayableIndex(_segmentIndex + 1);
      if (next == null) {
        final current = _controller;
        _controller = null;
        _finished = _failed.length < widget.replay.segments.length;
        _saveResumePosition(force: true);
        if (mounted) setState(() {});
        await current?.dispose();
        await _disposeNextController();
        return;
      }
      await _openSegment(next);
    } finally {
      _advancing = false;
    }
  }

  Future<void> _disposeNextController() async {
    final next = _nextController;
    _nextController = null;
    _nextIndex = null;
    await next?.dispose();
  }

  Future<void> _seekToPosition(MatchReplayPosition position) async {
    _finished = false;
    final seg = widget.replay.segments[position.segmentIndex];
    final newGlobal = (seg.offsetSec + position.offsetSec)
        .clamp(0, widget.replay.durationSec)
        .toInt();
    if (newGlobal != _displayedSeconds) {
      setState(() => _displayedSeconds = newGlobal);
      widget.onPositionChanged?.call(_displayedSeconds);
    }
    final controller = _controller;
    if (position.segmentIndex == _segmentIndex && controller != null) {
      // Seeking to the very end can finish the segment and drop
      // [_controller] meanwhile, so keep a local reference.
      await controller.seekTo(
        Duration(seconds: matchReplayMediaSeconds(seg, position.offsetSec)),
      );
      if (_controller == controller && !controller.value.isPlaying) {
        await controller.play();
      }
      _saveResumePosition(force: true);
      return;
    }
    _failed.remove(position.segmentIndex);
    await _openSegment(position.segmentIndex, offsetSec: position.offsetSec);
    _saveResumePosition(force: true);
  }

  Future<void> _seekGlobal(double value) async {
    final target = value.round().clamp(0, widget.replay.durationSec).toInt();
    final position = matchReplayPositionAt(widget.replay.segments, target);
    if (position == null) return;
    await _seekToPosition(position);
  }

  /// Skip by [delta] seconds on the whole-match timeline, using measured
  /// actual file durations when crossing backward into a shorter segment.
  Future<void> _skipBy(int delta) {
    _revealControls();
    final position = matchReplayPositionForSkip(
      widget.replay.segments,
      currentGlobalSec: _displayedSeconds,
      deltaSec: delta,
      durationSec: widget.replay.durationSec,
      actualDurations: _actualSegmentDurations,
    );
    if (position == null) return Future<void>.value();
    return _seekToPosition(position);
  }

  Future<void> _cycleSpeed() async {
    _revealControls();
    final nextIdx = (_speeds.indexOf(_playbackSpeed) + 1) % _speeds.length;
    setState(() => _playbackSpeed = _speeds[nextIdx]);
    await _controller?.setPlaybackSpeed(_playbackSpeed);
    await _nextController?.setPlaybackSpeed(_playbackSpeed);
  }

  Future<void> _togglePlayback() async {
    final controller = _controller;
    if (controller == null) return;
    _revealControls();
    if (controller.value.isPlaying) {
      await controller.pause();
      _saveResumePosition(force: true);
    } else {
      await controller.play();
    }
    if (mounted) setState(() {});
  }

  Future<void> _toggleMute() async {
    setState(() => _muted = !_muted);
    _scheduleHide();
    await _controller?.setVolume(_muted ? 0 : 1);
  }

  String _formatTime(int seconds) {
    final safeSeconds = seconds.clamp(0, 359999);
    final hours = safeSeconds ~/ 3600;
    final minutes = (safeSeconds % 3600) ~/ 60;
    final remaining = safeSeconds % 60;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = remaining.toString().padLeft(2, '0');
    return hours > 0 ? '$hours:$mm:$ss' : '$mm:$ss';
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.pageUp ||
        key == LogicalKeyboardKey.pageDown) {
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft) {
      unawaited(_skipBy(-5));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      unawaited(_skipBy(5));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyJ) {
      unawaited(_skipBy(-10));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyL) {
      unawaited(_skipBy(10));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.space || key == LogicalKeyboardKey.keyK) {
      if (event is KeyDownEvent) unawaited(_togglePlayback());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyM) {
      if (event is KeyDownEvent) unawaited(_toggleMute());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyF && widget.onToggleFullscreen != null) {
      if (event is KeyDownEvent) widget.onToggleFullscreen!();
      return KeyEventResult.handled;
    }
    final digit = _digitForKey(key);
    if (digit != null && widget.replay.durationSec > 0) {
      _revealControls();
      unawaited(_seekGlobal(widget.replay.durationSec * (digit / 10.0)));
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  static int? _digitForKey(LogicalKeyboardKey key) {
    if (key == LogicalKeyboardKey.digit0 || key == LogicalKeyboardKey.numpad0) return 0;
    if (key == LogicalKeyboardKey.digit1 || key == LogicalKeyboardKey.numpad1) return 1;
    if (key == LogicalKeyboardKey.digit2 || key == LogicalKeyboardKey.numpad2) return 2;
    if (key == LogicalKeyboardKey.digit3 || key == LogicalKeyboardKey.numpad3) return 3;
    if (key == LogicalKeyboardKey.digit4 || key == LogicalKeyboardKey.numpad4) return 4;
    if (key == LogicalKeyboardKey.digit5 || key == LogicalKeyboardKey.numpad5) return 5;
    if (key == LogicalKeyboardKey.digit6 || key == LogicalKeyboardKey.numpad6) return 6;
    if (key == LogicalKeyboardKey.digit7 || key == LogicalKeyboardKey.numpad7) return 7;
    if (key == LogicalKeyboardKey.digit8 || key == LogicalKeyboardKey.numpad8) return 8;
    if (key == LogicalKeyboardKey.digit9 || key == LogicalKeyboardKey.numpad9) return 9;
    return null;
  }

  @override
  void dispose() {
    _saveResumePosition(force: true);
    _pip.active.removeListener(_onPipChanged);
    _hideTimer?.cancel();
    _spinnerTimer?.cancel();
    _doubleTapFeedbackTimer?.cancel();
    _focusNode.dispose();
    _controller?.dispose();
    _previousController?.dispose();
    _nextController?.dispose();
    super.dispose();
  }

  Widget _buildVideoSurface(VideoPlayerController vc) {
    return Center(
      child: AspectRatio(
        aspectRatio: vc.value.aspectRatio > 0 ? vc.value.aspectRatio : 16 / 9,
        child: VideoPlayer(vc),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final controller = _controller;
    final previous = _previousController;
    final next = _nextController;
    final hasActiveVideo = controller != null && controller.value.isInitialized;
    final hasPreviousVideo = previous != null && previous.value.isInitialized;
    _reportControlsVisible(_controlsUp);
    return Focus(
      focusNode: _focusNode,
      onKeyEvent: _handleKeyEvent,
      child: MouseRegion(
        cursor: widget.fullscreen && !_controlsUp
            ? SystemMouseCursors.none
            : MouseCursor.defer,
        child: ColoredBox(
          key: const ValueKey<String>('match-replay-player'),
          color: Colors.black,
          // The picture is the whole player: controls float over its bottom edge
          // like the live player, instead of a black strip underneath.
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (details) =>
                      _onPictureTapUp(details, constraints.maxWidth),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (next != null && next.value.isInitialized)
                        IgnorePointer(
                          child: Opacity(
                            opacity: 0,
                            child: _buildVideoSurface(next),
                          ),
                        ),
                      if (hasPreviousVideo) _buildVideoSurface(previous),
                      if (hasActiveVideo)
                        _buildVideoSurface(controller)
                      else if (!hasPreviousVideo)
                        Center(
                          child: _failed.length >= widget.replay.segments.length
                              ? Text(
                                  l10n.matchReplayUnableToPlay,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.white70),
                                )
                              : _finished
                              ? Text(
                                  l10n.matchReplayFinished,
                                  style: const TextStyle(color: Colors.white70),
                                )
                              : (_showLoadingSpinner
                                  ? const CircularProgressIndicator()
                                  : const SizedBox.shrink()),
                        ),
                      if ((hasActiveVideo || hasPreviousVideo) &&
                          _showLoadingSpinner)
                        const Center(child: CircularProgressIndicator()),
                      if (_doubleTapSkipDelta != null)
                        Align(
                          alignment: _doubleTapSkipDelta! < 0
                              ? Alignment.centerLeft
                              : Alignment.centerRight,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 28),
                            child: DecoratedBox(
                              key: const ValueKey<String>(
                                'replay-double-tap-badge',
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black54,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                child: Text(
                                  _doubleTapSkipDelta! < 0
                                      ? '${_doubleTapSkipDelta!}s'
                                      : '+${_doubleTapSkipDelta!}s',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      Center(
                        child: MouseRegion(
                          onEnter: (_) => _setHoveringControls(true),
                          onExit: (_) => _setHoveringControls(false),
                          child: _buildCenterControls(l10n, controller),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: MouseRegion(
                          onEnter: (_) => _setHoveringControls(true),
                          onExit: (_) => _setHoveringControls(false),
                          child: _fadeWhenIdle(
                            _buildControls(l10n, controller),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  /// Fades [child] out and lets taps through while the controls are hidden.
  Widget _fadeWhenIdle(Widget child) {
    return IgnorePointer(
      ignoring: !_controlsUp,
      child: AnimatedOpacity(
        opacity: _controlsUp ? 1 : 0,
        duration: const Duration(milliseconds: 200),
        child: child,
      ),
    );
  }

  /// Small frosted pill in the middle of the picture: back 3s, play/pause,
  /// forward 3s.
  Widget _buildCenterControls(
    AppLocalizations l10n,
    VideoPlayerController? controller,
  ) {
    final playing = controller?.value.isPlaying == true;
    final ready = controller != null;
    Widget button(
      Key key,
      String tooltip,
      VoidCallback? onPressed,
      Widget icon,
    ) => IconButton(
      key: key,
      tooltip: tooltip,
      onPressed: onPressed,
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      padding: EdgeInsets.zero,
      color: Colors.white,
      icon: icon,
    );
    return _fadeWhenIdle(
      ClipRRect(
        key: const ValueKey<String>('replay-center-controls'),
        borderRadius: BorderRadius.circular(32),
        child: liveGlassBackdrop(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xFF0B1B3A).withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(32),
              border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  button(
                    const ValueKey<String>('replay-skip-back'),
                    l10n.matchReplaySkipBack,
                    ready ? () => _skipBy(-_skipSeconds) : null,
                    const _SkipIcon(Icons.replay_rounded),
                  ),
                  button(
                    const ValueKey<String>('replay-play-pause'),
                    playing ? l10n.matchReplayPause : l10n.matchReplayPlay,
                    ready ? _togglePlayback : null,
                    Icon(
                      playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      size: 34,
                    ),
                  ),
                  button(
                    const ValueKey<String>('replay-skip-forward'),
                    l10n.matchReplaySkipForward,
                    ready ? () => _skipBy(_skipSeconds) : null,
                    const _SkipIcon(Icons.refresh_rounded),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _formatSpeed(double speed) {
    if (speed == speed.roundToDouble()) return '${speed.toInt()}x';
    return '${speed}x';
  }

  Widget _buildTimelineOverlay(
    double maxDuration,
    VideoPlayerController? controller,
  ) {
    if (maxDuration <= 0) return const SizedBox.shrink();
    final bufferedRanges = <({double start, double end})>[];
    if (controller != null &&
        controller.value.isInitialized &&
        _segmentIndex < widget.replay.segments.length) {
      final seg = widget.replay.segments[_segmentIndex];
      for (final range in controller.value.buffered) {
        final s = matchReplayElapsedSeconds(seg, range.start.inSeconds);
        final e = matchReplayElapsedSeconds(seg, range.end.inSeconds);
        if (e > s) {
          bufferedRanges.add((
            start: ((seg.offsetSec + s) / maxDuration).clamp(0.0, 1.0),
            end: ((seg.offsetSec + e) / maxDuration).clamp(0.0, 1.0),
          ));
        }
      }
    }
    if (bufferedRanges.isEmpty) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: CustomPaint(
          painter: _TimelineMarkersPainter(
            buffered: bufferedRanges,
          ),
        ),
      ),
    );
  }

  Widget _buildControls(
    AppLocalizations l10n,
    VideoPlayerController? controller,
  ) {
    final maxDuration = widget.replay.durationSec.toDouble();
    final displayed = _isScrubbing
        ? _scrubValue.round().clamp(0, widget.replay.durationSec)
        : _displayedSeconds.clamp(0, widget.replay.durationSec);
    final playing = controller?.value.isPlaying == true;
    Widget button(IconData icon, String tooltip, VoidCallback? onPressed) =>
        IconButton(
          tooltip: tooltip,
          onPressed: onPressed,
          visualDensity: VisualDensity.compact,
          iconSize: 22,
          color: Colors.white,
          icon: Icon(icon),
        );

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Colors.black.withValues(alpha: 0.75)],
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_isScrubbing)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: DecoratedBox(
                key: const ValueKey<String>('replay-scrub-tooltip'),
                decoration: BoxDecoration(
                  color: Colors.black87,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  child: Text(
                    _formatTime(displayed),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          if (_showSkipped)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  l10n.matchReplaySkippedSegment,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
              ),
            ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
            ),
            child: SizedBox(
              height: 24,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _buildTimelineOverlay(maxDuration, controller),
                  Slider(
                    key: const ValueKey<String>('match-replay-timeline'),
                    value: displayed.toDouble().clamp(0, maxDuration).toDouble(),
                    max: maxDuration > 0 ? maxDuration : 1,
                    onChangeStart: maxDuration > 0
                        ? (value) {
                            _hideTimer?.cancel();
                            setState(() {
                              _isScrubbing = true;
                              _scrubValue = value;
                              _controlsVisible = true;
                            });
                          }
                        : null,
                    onChanged: maxDuration > 0
                        ? (value) {
                            setState(() {
                              _scrubValue = value;
                              _controlsVisible = true;
                            });
                            final pos = matchReplayPositionAt(
                              widget.replay.segments,
                              value.round(),
                            );
                            if (pos != null &&
                                pos.segmentIndex == _segmentIndex &&
                                controller != null) {
                              final now = DateTime.now();
                              if (_lastInSegmentScrubSeek == null ||
                                  now.difference(_lastInSegmentScrubSeek!) >=
                                      _scrubSeekThrottle) {
                                _lastInSegmentScrubSeek = now;
                                unawaited(_seekToPosition(pos));
                              }
                            }
                          }
                        : null,
                    onChangeEnd: maxDuration > 0
                        ? (value) {
                            setState(() => _isScrubbing = false);
                            _scheduleHide();
                            unawaited(_seekGlobal(value));
                          }
                        : null,
                    activeColor: Theme.of(context).colorScheme.primary,
                    inactiveColor: Colors.white24,
                  ),
                ],
              ),
            ),
          ),
          Row(
            children: [
              const SizedBox(width: 4),
              button(
                playing ? Icons.pause : Icons.play_arrow,
                playing ? l10n.matchReplayPause : l10n.matchReplayPlay,
                _togglePlayback,
              ),
              button(
                _muted ? Icons.volume_off : Icons.volume_up,
                _muted ? 'Bật tiếng' : 'Tắt tiếng',
                _toggleMute,
              ),
              Expanded(
                child: Text(
                  '${_formatTime(displayed)} / ${_formatTime(widget.replay.durationSec)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ),
              TextButton(
                key: const ValueKey<String>('replay-speed-button'),
                onPressed: _cycleSpeed,
                style: TextButton.styleFrom(
                  minimumSize: const Size(40, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  foregroundColor: Colors.white,
                ),
                child: Text(
                  _formatSpeed(_playbackSpeed),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (_pipSupported)
                button(
                  Icons.picture_in_picture_alt,
                  l10n.matchPictureInPicture,
                  _hasFrame ? _enterPip : null,
                ),
              if (widget.onToggleFullscreen != null)
                button(
                  widget.fullscreen ? Icons.fullscreen_exit : Icons.fullscreen,
                  widget.fullscreen
                      ? l10n.liveExitFullscreen
                      : l10n.liveEnterFullscreen,
                  widget.onToggleFullscreen,
                ),
              const SizedBox(width: 4),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimelineMarkersPainter extends CustomPainter {
  const _TimelineMarkersPainter({required this.buffered});

  final List<({double start, double end})> buffered;

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    const trackHeight = 3.0;
    final top = cy - trackHeight / 2;
    final bufferPaint = Paint()..color = Colors.white.withValues(alpha: 0.35);
    for (final range in buffered) {
      final left = range.start * size.width;
      final right = range.end * size.width;
      if (right > left) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(left, top, right, top + trackHeight),
            const Radius.circular(1.5),
          ),
          bufferPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TimelineMarkersPainter oldDelegate) =>
      oldDelegate.buffered.length != buffered.length;
}

/// Thin circular arrow with the skip step ("3") in its middle.
class _SkipIcon extends StatelessWidget {
  const _SkipIcon(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Icon(icon, size: 30),
        const Text(
          '3',
          style: TextStyle(
            color: Colors.white,
            fontSize: 9,
            fontWeight: FontWeight.w700,
            height: 1,
          ),
        ),
      ],
    );
  }
}
