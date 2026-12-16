import 'dart:io' show Platform;

import 'package:app_quanly_giaidau/core/config/app_constants.dart';
import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/core/widgets/blurred_banner_image.dart';
import 'package:app_quanly_giaidau/domain/entities/tournament_workspace.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Pop-up thông báo ở Trang chủ khi người dùng đang được phân quyền trọng tài
/// cho một giải đấu đang hoạt động.
class HomeRefereeAssignmentDialog extends StatelessWidget {
  const HomeRefereeAssignmentDialog({
    super.key,
    required this.tournament,
    required this.onOpenRefereeDesk,
    required this.onDismiss,
  });

  final LatestRefereeTournament tournament;
  final VoidCallback onOpenRefereeDesk;
  final VoidCallback onDismiss;

  static String resolveBannerUrl(String? url) {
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
    final normalizedPath = firstUrl.startsWith('/') ? firstUrl : '/$firstUrl';
    return '${apiBase.replaceAll('/api/v1', '')}$normalizedPath';
  }

  IconData _sportIcon(String? sport) {
    return switch (sport?.toUpperCase()) {
      AppConstants.sportBadminton => Icons.sports_tennis_rounded,
      AppConstants.sportTableTennis => Icons.sports_tennis_rounded,
      AppConstants.sportFootball => Icons.sports_soccer_rounded,
      AppConstants.sportTennis => Icons.sports_tennis_rounded,
      AppConstants.sportPickleball => Icons.sports_tennis_rounded,
      _ => Icons.emoji_events_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final resolvedBanner = resolveBannerUrl(tournament.bannerUrl);

    return Dialog(
      key: const ValueKey('home-referee-assignment-dialog'),
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: InkWell(
          key: const ValueKey('home-referee-popup-tap'),
          onTap: onOpenRefereeDesk,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 168,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (resolvedBanner.isNotEmpty)
                      BlurredBannerImage(
                        image: NetworkImage(resolvedBanner),
                        errorBuilder: (_, _, _) =>
                            _BannerFallback(icon: _sportIcon(tournament.sport)),
                      )
                    else
                      _BannerFallback(icon: _sportIcon(tournament.sport)),
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Semantics(
                        button: true,
                        label: l10n.homeRefereePopupGoDesk,
                        child: Material(
                          key: const ValueKey('home-referee-popup-whistle-btn'),
                          color: Colors.transparent,
                          elevation: 4,
                          shadowColor: Colors.black.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(12),
                          clipBehavior: Clip.antiAlias,
                          child: Ink(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0xFF10B981), Color(0xFF059669)],
                              ),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.9),
                                width: 1.5,
                              ),
                            ),
                            child: InkWell(
                              onTap: onOpenRefereeDesk,
                              child: const Center(
                                child: Icon(
                                  Icons.sports,
                                  color: Colors.white,
                                  size: 22,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Material(
                        color: Colors.black.withValues(alpha: 0.45),
                        shape: const CircleBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: IconButton(
                          key: const ValueKey('home-referee-popup-close'),
                          onPressed: onDismiss,
                          icon: const Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                          tooltip: l10n.homeRefereePopupLater,
                          constraints: const BoxConstraints(
                            minWidth: 34,
                            minHeight: 34,
                          ),
                          padding: EdgeInsets.zero,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            tournament.tournamentName,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: colors.textPrimary,
                              height: 1.25,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: colors.textSecondary,
                          size: 22,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l10n.homeRefereePopupDesc,
                      style: TextStyle(
                        fontSize: 13,
                        color: colors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BannerFallback extends StatelessWidget {
  const _BannerFallback({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0F172A), Color(0xFF065F46)],
        ),
      ),
      child: Center(
        child: Icon(
          icon,
          size: 48,
          color: Colors.white.withValues(alpha: 0.72),
        ),
      ),
    );
  }
}
