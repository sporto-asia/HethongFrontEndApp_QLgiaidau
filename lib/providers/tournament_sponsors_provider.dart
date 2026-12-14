import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:app_quanly_giaidau/core/di/core_di_providers.dart';
import 'package:app_quanly_giaidau/core/di/repository_providers.dart';
import 'package:app_quanly_giaidau/core/services/dio_client.dart';
import 'package:app_quanly_giaidau/domain/entities/match_overlay_config.dart';
import 'package:app_quanly_giaidau/domain/entities/tournament_sponsor.dart';

/// Fetches published sponsors for [tournamentId] (`GET /tournaments/:id/sponsors`),
/// sorted by `displayOrder` ascending.
final tournamentPublicSponsorsProvider = FutureProvider.autoDispose
    .family<List<TournamentSponsor>, String>((ref, tournamentId) async {
      final trimmed = tournamentId.trim();
      if (trimmed.isEmpty) return const [];
      try {
        final repo = ref.watch(tournamentRepositoryProvider);
        final list = await repo.getPublicSponsors(trimmed);
        final visible = list
            .where((s) => s.isShownPublicly && s.logoUrl.trim().isNotEmpty)
            .toList(growable: false);
        visible.sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
        return visible;
      } catch (_) {
        return const [];
      }
    });

/// Syncs `MatchOverlayConfig` to `PATCH /matches/:id/overlay-config`,
/// matching the Web's `matchesApi.updateOverlayConfig`.
class MatchOverlaySyncService {
  const MatchOverlaySyncService(this._dioClient);

  final DioClient _dioClient;

  Future<void> updateOverlayConfig(
    String matchId,
    MatchOverlayConfig config,
  ) async {
    await _dioClient.dio.patch(
      '/matches/$matchId/overlay-config',
      data: config.toJson(),
    );
  }
}

final matchOverlaySyncServiceProvider = Provider<MatchOverlaySyncService>((
  ref,
) {
  return MatchOverlaySyncService(ref.watch(dioClientProvider));
});
