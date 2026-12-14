import 'dart:async';

import 'package:flutter/material.dart';

import 'package:app_quanly_giaidau/domain/entities/tournament_sponsor.dart';
import 'package:app_quanly_giaidau/features/match/widgets/live_overlay_controls.dart';

/// Compact broadcast-style sponsor logo overlay rendered over the live/replay
/// video frame. Automatically rotates through active sponsors and skips any
/// broken image URLs without disrupting playback.
class LiveSponsorOverlay extends StatefulWidget {
  const LiveSponsorOverlay({
    super.key,
    required this.sponsors,
    this.scale = 1.0,
    this.intervalSeconds = 8,
    this.sponsorIds = const [],
    this.pinnedSponsorId,
    this.maxWidth = 104,
    this.maxHeight = 36,
  });

  final List<TournamentSponsor> sponsors;
  final double scale;
  final int intervalSeconds;
  final List<String> sponsorIds;
  final String? pinnedSponsorId;
  final double maxWidth;
  final double maxHeight;

  @override
  State<LiveSponsorOverlay> createState() => _LiveSponsorOverlayState();
}

class _LiveSponsorOverlayState extends State<LiveSponsorOverlay> {
  final Set<String> _failedIds = {};
  Timer? _timer;
  int _index = 0;

  List<TournamentSponsor> get _activeSponsors {
    final allowed = widget.sponsorIds.toSet();
    final filtered = widget.sponsors
        .where((s) {
          if (_failedIds.contains(s.id)) return false;
          if (!s.isShownPublicly || s.logoUrl.trim().isEmpty) return false;
          if (allowed.isNotEmpty && !allowed.contains(s.id)) return false;
          return true;
        })
        .toList(growable: false);

    final pinned = widget.pinnedSponsorId;
    if (pinned != null && pinned.isNotEmpty) {
      final match = filtered.where((s) => s.id == pinned).toList();
      if (match.isNotEmpty) return match;
    }
    return filtered;
  }

  @override
  void initState() {
    super.initState();
    _restartTimer();
  }

  @override
  void didUpdateWidget(covariant LiveSponsorOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.intervalSeconds != widget.intervalSeconds ||
        oldWidget.sponsors.length != widget.sponsors.length ||
        oldWidget.pinnedSponsorId != widget.pinnedSponsorId) {
      _restartTimer();
    }
  }

  void _restartTimer() {
    _timer?.cancel();
    final active = _activeSponsors;
    if (active.length <= 1) return;
    final seconds = widget.intervalSeconds.clamp(3, 60);
    _timer = Timer.periodic(Duration(seconds: seconds), (_) {
      if (!mounted) return;
      final current = _activeSponsors;
      if (current.length <= 1) return;
      setState(() {
        _index = (_index + 1) % current.length;
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = _activeSponsors;
    if (active.isEmpty) return const SizedBox.shrink();

    final safeIndex = _index % active.length;
    final current = active[safeIndex];

    return Transform.scale(
      scale: widget.scale,
      child: AnimatedSwitcher(
        duration: liveOverlayMotionDuration(context),
        reverseDuration: liveOverlayReverseDuration(context),
        switchInCurve: liveOverlayMotionCurve,
        switchOutCurve: liveOverlayMotionCurve,
        child: Container(
          key: ValueKey('sponsor-${current.id}'),
          constraints: BoxConstraints(
            maxWidth: widget.maxWidth,
            maxHeight: widget.maxHeight,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0x990F172A),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.16),
              width: 0.8,
            ),
          ),
          child: Image.network(
            current.logoUrl,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted || _failedIds.contains(current.id)) return;
                setState(() {
                  _failedIds.add(current.id);
                });
              });
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
  }
}
