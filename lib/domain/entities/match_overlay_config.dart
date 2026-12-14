/// Configuration for sponsor logo overlay inside `MatchModel.overlayConfig`,
/// matching the Web/Backend `SponsorOverlayConfig` JSON contract.
class SponsorOverlayConfig {
  const SponsorOverlayConfig({
    this.enabled = false,
    this.position,
    this.layout = 'rotate',
    this.gap = 16,
    this.scale = 1.0,
    this.animation = 'fade',
    this.intervalSeconds = 8,
    this.sponsorIds = const [],
    this.pinnedSponsorId,
  });

  final bool enabled;
  final String? position;
  final String layout;
  final int gap;
  final double scale;
  final String animation;
  final int intervalSeconds;
  final List<String> sponsorIds;
  final String? pinnedSponsorId;

  factory SponsorOverlayConfig.fromJson(Map<String, dynamic> json) {
    final rawIds = json['sponsorIds'];
    final sponsorIds = rawIds is List
        ? rawIds
              .map((e) => e?.toString() ?? '')
              .where((e) => e.isNotEmpty)
              .toList(growable: false)
        : const <String>[];

    final rawScale = json['scale'];
    final scale = rawScale is num
        ? rawScale.toDouble().clamp(0.6, 2.2)
        : 1.0;

    final rawGap = json['gap'];
    final gap = rawGap is num ? rawGap.toInt().clamp(0, 48) : 16;

    final rawInterval = json['intervalSeconds'];
    final intervalSeconds = rawInterval is num
        ? rawInterval.toInt().clamp(3, 60)
        : 8;

    return SponsorOverlayConfig(
      enabled: json['enabled'] == true,
      position: json['position']?.toString(),
      layout: json['layout']?.toString() ?? 'rotate',
      gap: gap,
      scale: scale,
      animation: json['animation']?.toString() ?? 'fade',
      intervalSeconds: intervalSeconds,
      sponsorIds: sponsorIds,
      pinnedSponsorId: json['pinnedSponsorId']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    if (position != null) 'position': position,
    'layout': layout,
    'gap': gap,
    'scale': scale,
    'animation': animation,
    'intervalSeconds': intervalSeconds,
    'sponsorIds': sponsorIds,
    if (pinnedSponsorId != null) 'pinnedSponsorId': pinnedSponsorId,
  };

  SponsorOverlayConfig copyWith({
    bool? enabled,
    String? position,
    String? layout,
    int? gap,
    double? scale,
    String? animation,
    int? intervalSeconds,
    List<String>? sponsorIds,
    String? pinnedSponsorId,
    bool clearPinnedSponsor = false,
  }) => SponsorOverlayConfig(
    enabled: enabled ?? this.enabled,
    position: position ?? this.position,
    layout: layout ?? this.layout,
    gap: gap ?? this.gap,
    scale: scale ?? this.scale,
    animation: animation ?? this.animation,
    intervalSeconds: intervalSeconds ?? this.intervalSeconds,
    sponsorIds: sponsorIds ?? this.sponsorIds,
    pinnedSponsorId: clearPinnedSponsor
        ? null
        : (pinnedSponsorId ?? this.pinnedSponsorId),
  );
}

/// Per-match overlay customization stored in `MatchModel.overlayConfig`,
/// matching the Web/Backend `OverlayConfig` JSON contract.
class MatchOverlayConfig {
  const MatchOverlayConfig({
    this.position,
    this.scale,
    this.theme,
    this.sponsor,
    this.sportoScoreboardVisible,
    this.obsScoreboardVisible,
  });

  final String? position;
  final double? scale;
  final String? theme;
  final SponsorOverlayConfig? sponsor;
  final bool? sportoScoreboardVisible;
  final bool? obsScoreboardVisible;

  factory MatchOverlayConfig.fromJson(Map<String, dynamic> json) {
    final rawSponsor = json['sponsor'];
    final rawScale = json['scale'];
    return MatchOverlayConfig(
      position: json['position']?.toString(),
      scale: rawScale is num ? rawScale.toDouble() : null,
      theme: json['theme']?.toString(),
      sponsor: rawSponsor is Map
          ? SponsorOverlayConfig.fromJson(Map<String, dynamic>.from(rawSponsor))
          : null,
      sportoScoreboardVisible: json['sportoScoreboardVisible'] is bool
          ? json['sportoScoreboardVisible'] as bool
          : null,
      obsScoreboardVisible: json['obsScoreboardVisible'] is bool
          ? json['obsScoreboardVisible'] as bool
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
    if (position != null) 'position': position,
    if (scale != null) 'scale': scale,
    if (theme != null) 'theme': theme,
    if (sponsor != null) 'sponsor': sponsor!.toJson(),
    if (sportoScoreboardVisible != null)
      'sportoScoreboardVisible': sportoScoreboardVisible,
    if (obsScoreboardVisible != null)
      'obsScoreboardVisible': obsScoreboardVisible,
  };

  MatchOverlayConfig copyWith({
    String? position,
    double? scale,
    String? theme,
    SponsorOverlayConfig? sponsor,
    bool? sportoScoreboardVisible,
    bool? obsScoreboardVisible,
  }) => MatchOverlayConfig(
    position: position ?? this.position,
    scale: scale ?? this.scale,
    theme: theme ?? this.theme,
    sponsor: sponsor ?? this.sponsor,
    sportoScoreboardVisible:
        sportoScoreboardVisible ?? this.sportoScoreboardVisible,
    obsScoreboardVisible: obsScoreboardVisible ?? this.obsScoreboardVisible,
  );
}
