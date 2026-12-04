import 'dart:io' show Platform;

import 'package:app_quanly_giaidau/core/config/app_constants.dart';
import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/core/widgets/app_responsive.dart';
import 'package:app_quanly_giaidau/core/widgets/blurred_banner_image.dart';
import 'package:app_quanly_giaidau/data/models/home_projection.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:app_quanly_giaidau/core/widgets/sport_choice_tile.dart';

class FeaturedTournamentBannerCard extends StatelessWidget {
  final HomeFeaturedTournament tournament;
  final VoidCallback onTap;
  final VoidCallback? onRefereeDeskTap;
  final double? height;
  final Widget? footer;

  const FeaturedTournamentBannerCard({
    super.key,
    required this.tournament,
    required this.onTap,
    this.onRefereeDeskTap,
    this.height,
    this.footer,
  });

  String _resolveImageUrl(String? url) {
    if (url == null || url.trim().isEmpty) return '';
    final firstUrl = url.split(',').first.trim();
    if (firstUrl.startsWith('http')) return firstUrl;

    var apiBase = 'http://localhost:3000/api/v1';
    try {
      apiBase = dotenv.env['API_BASE_URL'] ?? apiBase;
      if (Platform.isAndroid && apiBase.contains('localhost')) {
        apiBase = apiBase.replaceAll('localhost', '10.0.2.2');
      }
    } catch (_) {}
    return '${apiBase.replaceAll('/api/v1', '')}$firstUrl';
  }

  String _sportLabel(AppLocalizations l10n) {
    switch (tournament.sport?.toUpperCase()) {
      case AppConstants.sportBadminton:
        return l10n.createClubTournament_sportBadminton;
      case AppConstants.sportTableTennis:
        return l10n.createClubTournament_sportTableTennis;
      case AppConstants.sportFootball:
        return l10n.createClubTournament_sportFootball;
      case AppConstants.sportPickleball:
        return l10n.createClubTournament_sportPickleball;
      case AppConstants.sportTennis:
        return l10n.createClubTournament_sportTennis;
      default:
        return tournament.sport ?? '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final bannerUrl = _resolveImageUrl(tournament.bannerUrl);
    final hasBanner = bannerUrl.isNotEmpty;
    final sport = tournament.sport;
    final registrationStatus = tournament.registrationStatus;
    final showTitle = !tournament.hideFeaturedCardText;
    final viewportSize = MediaQuery.sizeOf(context);
    final bannerHeight =
        height ??
        AppResponsive.bannerHeight(
          viewportSize.height,
          viewportWidth: viewportSize.width,
        );

    final bannerStack = SizedBox(
      width: double.infinity,
      height: bannerHeight,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (hasBanner)
            BlurredBannerImage(
              image: NetworkImage(bannerUrl),
              errorBuilder: (_, _, _) => _FallbackBanner(colors: colors),
            )
          else
            _FallbackBanner(colors: colors),
          ...[
            // The dark scrim only exists to keep the title readable.
            if (showTitle)
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.3),
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.75),
                      ],
                      stops: const [0.0, 0.45, 1.0],
                    ),
                  ),
                ),
              ),
            // Sport and status chips hide together with the title: a card whose
            // text is hidden shows only the picture.
            if (showTitle)
              Positioned(
                left: 10,
                right: onRefereeDeskTap != null ? 62 : 10,
                top: 8,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (sport != null)
                      Flexible(
                        child: _CompactTopSportBadge(
                          label: _sportLabel(l10n),
                          sportKey: sport,
                        ),
                      )
                    else
                      const Spacer(),
                    if (sport != null && registrationStatus != null)
                      const SizedBox(width: 8),
                    if (registrationStatus != null)
                      Flexible(
                        child: _CompactTopStatusBadge(
                          label: registrationStatus == 'OPEN'
                              ? l10n.registrationOpenTag
                              : l10n.registrationClosedTag,
                          color: registrationStatus == 'OPEN'
                              ? AppTheme.primary
                              : Colors.blueGrey,
                        ),
                      ),
                  ],
                ),
              ),
            if (showTitle)
              Positioned(
                left: 14,
                right: 14,
                bottom: 12,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      tournament.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: AppResponsive.bannerFontSize(
                          viewportSize.height,
                          viewportWidth: viewportSize.width,
                          ratio: AppResponsive.bannerTitleRatio * 0.95,
                        ),
                        height: 1.2,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                        shadows: const [
                          Shadow(
                            color: Colors.black,
                            blurRadius: 10,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
          if (onRefereeDeskTap != null)
            Positioned(
              right: 10,
              top: 10,
              child: Semantics(
                button: true,
                label: l10n.menuRefereeDesk,
                child: Material(
                  key: ValueKey('carousel-referee-desk-${tournament.id}'),
                  color: Colors.transparent,
                  elevation: 6,
                  shadowColor: Colors.black.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(14),
                  clipBehavior: Clip.antiAlias,
                  child: Ink(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF10B981), Color(0xFF059669)],
                      ),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.9),
                        width: 1.5,
                      ),
                    ),
                    child: InkWell(
                      onTap: onRefereeDeskTap,
                      child: const Center(
                        child: Icon(
                          Icons.sports,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: colors.bgCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colors.border.withValues(alpha: 0.6)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: footer == null
            ? bannerStack
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [bannerStack, footer!],
              ),
      ),
    );
  }
}

class _FallbackBanner extends StatelessWidget {
  final AppColorsExtension colors;

  const _FallbackBanner({required this.colors});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF0F172A), Color(0xFF1E293B), Color(0xFF0F172A)]
              : const [Color(0xFFF8FAFC), Color(0xFFEFF6FF), Color(0xFFE0E7FF)],
        ),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
          child: SvgPicture.asset(
            AppConstants.logoFullSvg,
            width: 175,
            fit: BoxFit.contain,
          ),
        ),
      ),
    );
  }
}

class _CompactTopSportBadge extends StatelessWidget {
  final String label;
  final String sportKey;

  const _CompactTopSportBadge({required this.label, required this.sportKey});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.25),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SportChoiceTile.buildSportIcon(sportKey, 15, Colors.white),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              softWrap: false,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactTopStatusBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _CompactTopStatusBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        softWrap: false,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
