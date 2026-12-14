import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/domain/entities/match.dart';
import 'package:app_quanly_giaidau/domain/entities/match_overlay_config.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:app_quanly_giaidau/providers/scoreboard_overlay_prefs_provider.dart';
import 'package:app_quanly_giaidau/providers/tournament_sponsors_provider.dart';

/// Bottom sheet opened inside the live screen to adjust the scoreboard and
/// sponsor logo overlay size and corner position over the video.
class ScoreboardOverlaySettingsSheet extends ConsumerWidget {
  const ScoreboardOverlaySettingsSheet({
    super.key,
    this.match,
    this.canSyncServer = false,
  });

  final MatchModel? match;
  final bool canSyncServer;

  static Future<void> show(
    BuildContext context, {
    MatchModel? match,
    bool canSyncServer = false,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ScoreboardOverlaySettingsSheet(
        match: match,
        canSyncServer: canSyncServer,
      ),
    );
  }

  void _syncToServerIfAllowed(WidgetRef ref, ScoreboardOverlayPrefs next) {
    final targetMatch = match;
    if (!canSyncServer || targetMatch == null) return;
    final currentConfig = targetMatch.overlayConfig ?? const MatchOverlayConfig();
    final currentSponsor =
        currentConfig.sponsor ?? const SponsorOverlayConfig();
    final updated = currentConfig.copyWith(
      position: next.position.wireValue,
      scale: next.scale,
      sponsor: currentSponsor.copyWith(
        enabled: next.sponsorEnabled,
        position: next.sponsorPosition.wireValue,
        scale: next.sponsorScale,
        pinnedSponsorId: next.pinnedSponsorId,
        clearPinnedSponsor: next.pinnedSponsorId == null,
      ),
    );
    unawaited(
      ref
          .read(matchOverlaySyncServiceProvider)
          .updateOverlayConfig(targetMatch.id, updated)
          .catchError((_) {}),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final prefs = ref.watch(scoreboardOverlayPrefsProvider);
    final notifier = ref.read(scoreboardOverlayPrefsProvider.notifier);
    final percent = (prefs.scale * 100).round();
    final sponsorPercent = (prefs.sponsorScale * 100).round();

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      decoration: BoxDecoration(
        color: colors.bgCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        16 + MediaQuery.of(context).padding.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: colors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.liveScoreboardLayoutSettings,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              TextButton(
                onPressed: notifier.reset,
                child: Text(l10n.liveScoreboardReset),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                l10n.liveScoreboardSizeLabel,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: colors.textSecondary,
                ),
              ),
              const Spacer(),
              Text(
                '$percent%',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.primary,
                ),
              ),
            ],
          ),
          Slider(
            value: prefs.scale,
            min: ScoreboardOverlayPrefs.minScale,
            max: ScoreboardOverlayPrefs.maxScale,
            divisions: 8,
            label: '$percent%',
            onChanged: notifier.setScale,
          ),
          Row(
            children: [
              _PresetButton(
                label: '${l10n.liveScoreboardSizeSmall} (70%)',
                selected: (prefs.scale - 0.7).abs() < 0.03,
                onTap: () => notifier.setScale(0.7),
              ),
              const SizedBox(width: 8),
              _PresetButton(
                label: '${l10n.liveScoreboardSizeMedium} (85%)',
                selected: (prefs.scale - 0.85).abs() < 0.03,
                onTap: () => notifier.setScale(0.85),
              ),
              const SizedBox(width: 8),
              _PresetButton(
                label: '${l10n.liveScoreboardSizeDefault} (100%)',
                selected: (prefs.scale - 1.0).abs() < 0.03,
                onTap: () => notifier.setScale(1.0),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            l10n.liveScoreboardPositionLabel,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 3.1,
            children: [
              _PositionTile(
                key: const ValueKey('scoreboard-pos-topLeft'),
                label: l10n.liveScoreboardPosTopLeft,
                selected: prefs.position == ScoreboardOverlayPosition.topLeft,
                onTap: () =>
                    notifier.setPosition(ScoreboardOverlayPosition.topLeft),
              ),
              _PositionTile(
                key: const ValueKey('scoreboard-pos-topRight'),
                label: l10n.liveScoreboardPosTopRight,
                selected: prefs.position == ScoreboardOverlayPosition.topRight,
                onTap: () =>
                    notifier.setPosition(ScoreboardOverlayPosition.topRight),
              ),
              _PositionTile(
                key: const ValueKey('scoreboard-pos-bottomLeft'),
                label: l10n.liveScoreboardPosBottomLeft,
                selected: prefs.position == ScoreboardOverlayPosition.bottomLeft,
                onTap: () =>
                    notifier.setPosition(ScoreboardOverlayPosition.bottomLeft),
              ),
              _PositionTile(
                key: const ValueKey('scoreboard-pos-bottomRight'),
                label: l10n.liveScoreboardPosBottomRight,
                selected:
                    prefs.position == ScoreboardOverlayPosition.bottomRight,
                onTap: () async {
                  await notifier.setPosition(
                    ScoreboardOverlayPosition.bottomRight,
                  );
                  _syncToServerIfAllowed(
                    ref,
                    prefs.copyWith(
                      position: ScoreboardOverlayPosition.bottomRight,
                    ),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(height: 1, color: colors.border),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.liveSponsorOverlayToggle,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              Switch.adaptive(
                key: const ValueKey('sponsor-overlay-toggle'),
                value: prefs.sponsorEnabled,
                activeTrackColor: AppTheme.primary,
                onChanged: (value) async {
                  await notifier.setSponsorEnabled(value);
                  _syncToServerIfAllowed(
                    ref,
                    prefs.copyWith(sponsorEnabled: value),
                  );
                },
              ),
            ],
          ),
          if (prefs.sponsorEnabled) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Text(
                  l10n.liveSponsorSizeLabel,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: colors.textSecondary,
                  ),
                ),
                const Spacer(),
                Text(
                  '$sponsorPercent%',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.primary,
                  ),
                ),
              ],
            ),
            Slider(
              value: prefs.sponsorScale,
              min: ScoreboardOverlayPrefs.minSponsorScale,
              max: ScoreboardOverlayPrefs.maxSponsorScale,
              divisions: 9,
              label: '$sponsorPercent%',
              onChanged: (value) async {
                await notifier.setSponsorScale(value);
                _syncToServerIfAllowed(
                  ref,
                  prefs.copyWith(sponsorScale: value),
                );
              },
            ),
            const SizedBox(height: 4),
            Text(
              l10n.liveSponsorPositionLabel,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 3.1,
              children: [
                _PositionTile(
                  key: const ValueKey('sponsor-pos-topLeft'),
                  label: l10n.liveScoreboardPosTopLeft,
                  selected:
                      prefs.sponsorPosition ==
                      ScoreboardOverlayPosition.topLeft,
                  onTap: () async {
                    await notifier.setSponsorPosition(
                      ScoreboardOverlayPosition.topLeft,
                    );
                    _syncToServerIfAllowed(
                      ref,
                      prefs.copyWith(
                        sponsorPosition: ScoreboardOverlayPosition.topLeft,
                      ),
                    );
                  },
                ),
                _PositionTile(
                  key: const ValueKey('sponsor-pos-topRight'),
                  label: l10n.liveScoreboardPosTopRight,
                  selected:
                      prefs.sponsorPosition ==
                      ScoreboardOverlayPosition.topRight,
                  onTap: () async {
                    await notifier.setSponsorPosition(
                      ScoreboardOverlayPosition.topRight,
                    );
                    _syncToServerIfAllowed(
                      ref,
                      prefs.copyWith(
                        sponsorPosition: ScoreboardOverlayPosition.topRight,
                      ),
                    );
                  },
                ),
                _PositionTile(
                  key: const ValueKey('sponsor-pos-bottomLeft'),
                  label: l10n.liveScoreboardPosBottomLeft,
                  selected:
                      prefs.sponsorPosition ==
                      ScoreboardOverlayPosition.bottomLeft,
                  onTap: () async {
                    await notifier.setSponsorPosition(
                      ScoreboardOverlayPosition.bottomLeft,
                    );
                    _syncToServerIfAllowed(
                      ref,
                      prefs.copyWith(
                        sponsorPosition: ScoreboardOverlayPosition.bottomLeft,
                      ),
                    );
                  },
                ),
                _PositionTile(
                  key: const ValueKey('sponsor-pos-bottomRight'),
                  label: l10n.liveScoreboardPosBottomRight,
                  selected:
                      prefs.sponsorPosition ==
                      ScoreboardOverlayPosition.bottomRight,
                  onTap: () async {
                    await notifier.setSponsorPosition(
                      ScoreboardOverlayPosition.bottomRight,
                    );
                    _syncToServerIfAllowed(
                      ref,
                      prefs.copyWith(
                        sponsorPosition: ScoreboardOverlayPosition.bottomRight,
                      ),
                    );
                  },
                ),
              ],
            ),
          ],
        ],
        ),
      ),
    );
  }
}

class _PresetButton extends StatelessWidget {
  const _PresetButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? AppTheme.primary.withValues(alpha: 0.14)
                : colors.bgDark,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? AppTheme.primary : colors.border,
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? AppTheme.primary : colors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _PositionTile extends StatelessWidget {
  const _PositionTile({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? AppTheme.primary.withValues(alpha: 0.14)
              : colors.bgDark,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppTheme.primary : colors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? AppTheme.primary : colors.textPrimary,
          ),
        ),
      ),
    );
  }
}
