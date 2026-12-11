import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/core/di/repository_providers.dart';
import 'package:app_quanly_giaidau/core/participants/match_side_players.dart';
import 'package:app_quanly_giaidau/core/participants/participant_display.dart';
import 'package:app_quanly_giaidau/core/utils/error_parser.dart';
import 'package:app_quanly_giaidau/data/models/match_model.dart';
import 'package:app_quanly_giaidau/domain/entities/match_schedule.dart';
import 'package:app_quanly_giaidau/features/match/utils/tennis_near_end.dart';
import 'package:app_quanly_giaidau/features/tournament/utils/court_match_suggestion.dart';
import 'package:app_quanly_giaidau/features/tournament/widgets/tournament_schedule_court_grid.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:app_quanly_giaidau/providers/step_summary_provider.dart';

enum CourtOpsStatus { free, ready, live }

class _PendingPlacement {
  const _PendingPlacement({
    this.courtId,
    this.operationsSlot,
    this.cleared = false,
  });

  final String? courtId;
  final String? operationsSlot;
  final bool cleared;
}

class _CourtDragPayload {
  const _CourtDragPayload({
    required this.match,
    this.sourceCourtId,
    this.sourceSlot,
  });

  final MatchModel match;
  final String? sourceCourtId;
  final String? sourceSlot; // 'PRIMARY' | 'PREPARED' | null (queue)
}

class _CourtMatches {
  const _CourtMatches({
    required this.court,
    required this.live,
    required this.waitingMatch,
    required this.prepared,
    required this.primary,
    required this.status,
  });

  final ScheduleCourt court;
  final MatchModel? live;
  final MatchModel? waitingMatch;
  final MatchModel? prepared;
  final MatchModel? primary;
  final CourtOpsStatus status;
}

/// Bảng điều phối Sân & Trận đấu theo thiết kế `CourtOperationsBoard.tsx` trên Web.
class CourtOperationsBoard extends ConsumerStatefulWidget {
  const CourtOperationsBoard({
    super.key,
    required this.tournamentId,
    required this.courts,
    required this.matches,
    this.selectedDivisionId,
    this.canOperate = false,
    this.canDecide = false,
    this.canEditCourts = false,
    this.onConfigureCourts,
    this.onOpenScoreboard,
    this.onWithdrawMatch,
    this.onChanged,
  });

  final String tournamentId;
  final List<ScheduleCourt> courts;
  final List<MatchModel> matches;
  final String? selectedDivisionId;

  /// Quyền gọi trận lên sân, bắt đầu trận, trả về hàng đợi.
  final bool canOperate;

  /// Quyền `result.editFinished`: chuyển/hoán đổi sân giữa các sân và mở dialog rút lui.
  final bool canDecide;

  /// Quyền `court.edit`: hiển thị nút cấu hình/thêm sân.
  final bool canEditCourts;

  final VoidCallback? onConfigureCourts;
  final ValueChanged<MatchModel>? onOpenScoreboard;
  final ValueChanged<MatchModel>? onWithdrawMatch;
  final Future<void> Function()? onChanged;

  @override
  ConsumerState<CourtOperationsBoard> createState() =>
      _CourtOperationsBoardState();
}

class _CourtOperationsBoardState extends ConsumerState<CourtOperationsBoard> {
  static const int _queuePageSize = 5;

  final TextEditingController _courtSearchCtrl = TextEditingController();
  final TextEditingController _queueSearchCtrl = TextEditingController();

  String _courtSearch = '';
  String _courtStatusFilter = 'all'; // all | free | ready | live
  String _queueSearch = '';
  int _queuePage = 1;

  bool _writeInFlight = false;
  bool _placementCheckInFlight = false;
  String? _busyMatchId;
  final Map<String, _PendingPlacement> _pendingPlacement = {};

  @override
  void dispose() {
    _courtSearchCtrl.dispose();
    _queueSearchCtrl.dispose();
    super.dispose();
  }

  bool get _isLocked => _writeInFlight || _placementCheckInFlight;

  String _normalizeCode(String input) {
    return input.toLowerCase().replaceAllMapped(
      RegExp(r'([a-z]+)0+(\d+)'),
      (m) => '${m[1]}${m[2]}',
    );
  }

  String _matchCodeLabel(MatchModel match) {
    final code = match.matchCode?.trim();
    if (code != null && code.isNotEmpty) return code;
    return '#${match.matchNumber}';
  }

  String _sideLabel(MatchModel match, int side) {
    return participantLabel(
      teamName: matchSideTeamName(match, side),
      players: matchSidePlayers(match, side),
    );
  }

  bool _isEligibleMatch(MatchModel match) {
    if (match.isBye) return false;
    if (match.team1Id.isEmpty || match.team2Id.isEmpty) return false;
    final st = match.normalizedStatus;
    return st == 'SCHEDULED' || match.isLive;
  }

  bool _isScheduledStatus(MatchModel match) =>
      match.normalizedStatus == 'SCHEDULED';

  List<MatchModel> _effectiveMatches() {
    if (_pendingPlacement.isEmpty) return widget.matches;
    return widget.matches.map((match) {
      final pending = _pendingPlacement[match.id];
      if (pending == null) return match;
      if (pending.cleared) {
        return match.copyWith(clearOperationsSlot: true);
      }
      return match.copyWith(
        courtId: pending.courtId ?? match.courtId,
        operationsSlot: pending.operationsSlot,
      );
    }).toList();
  }

  List<MatchModel> _waitingMatches(List<MatchModel> allMatches) {
    final div = widget.selectedDivisionId;
    return allMatches.where((match) {
      if (!_isEligibleMatch(match)) return false;
      if (!_isScheduledStatus(match)) return false;
      final slot = match.operationsSlot?.trim();
      if (slot != null && slot.isNotEmpty) return false;
      if (div != null && div.isNotEmpty && div != 'all') {
        return match.divisionId == div;
      }
      return true;
    }).toList();
  }

  _CourtMatches _classifyCourt(
    ScheduleCourt court,
    List<MatchModel> allMatches,
  ) {
    MatchModel? live;
    MatchModel? waitingMatch;
    MatchModel? prepared;

    for (final match in allMatches) {
      if (!_isEligibleMatch(match)) continue;
      if (match.courtId != court.id) continue;
      if (match.isLive) {
        live ??= match;
      } else if (_isScheduledStatus(match)) {
        final slot = match.operationsSlot?.trim().toUpperCase();
        if (slot == 'PRIMARY') {
          waitingMatch ??= match;
        } else if (slot == 'PREPARED') {
          prepared ??= match;
        }
      }
    }

    final primary = live ?? waitingMatch ?? prepared;
    final status = live != null
        ? CourtOpsStatus.live
        : primary != null
        ? CourtOpsStatus.ready
        : CourtOpsStatus.free;

    return _CourtMatches(
      court: court,
      live: live,
      waitingMatch: waitingMatch,
      prepared: prepared,
      primary: primary,
      status: status,
    );
  }

  bool _matchesQuery(MatchModel match, String query) {
    if (query.isEmpty) return true;
    final normQuery = _normalizeCode(query);
    final code = _normalizeCode(_matchCodeLabel(match));
    final s1 = _sideLabel(match, 1).toLowerCase();
    final s2 = _sideLabel(match, 2).toLowerCase();
    return code.contains(normQuery) ||
        s1.contains(query.toLowerCase()) ||
        s2.contains(query.toLowerCase());
  }

  bool _courtMatchesFilter(_CourtMatches item) {
    if (_courtStatusFilter != 'all') {
      final statusKey = switch (item.status) {
        CourtOpsStatus.free => 'free',
        CourtOpsStatus.ready => 'ready',
        CourtOpsStatus.live => 'live',
      };
      if (statusKey != _courtStatusFilter) return false;
    }

    final q = _courtSearch.trim();
    if (q.isEmpty) return true;
    if (item.court.name.toLowerCase().contains(q.toLowerCase())) return true;
    final courtMatches = [
      ?item.live,
      ?item.waitingMatch,
      ?item.prepared,
    ];
    return courtMatches.any((m) => _matchesQuery(m, q));
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    final colors = context.colors;
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? colors.error : null,
        ),
      );
  }

  Future<void> _notifyChanged() async {
    await widget.onChanged?.call();
  }

  Future<void> _placeMatch(
    MatchModel match,
    ScheduleCourt court,
    String slot,
  ) async {
    if (_isLocked || !widget.canOperate) return;
    setState(() {
      _writeInFlight = true;
      _busyMatchId = match.id;
      _pendingPlacement[match.id] = _PendingPlacement(
        courtId: court.id,
        operationsSlot: slot,
      );
    });
    try {
      final nextConfig = <String, dynamic>{
        ...?match.matchConfig,
        'operationsSlot': slot,
      };
      await ref
          .read(matchRepositoryProvider)
          .updateSchedule(
            widget.tournamentId,
            match.id,
            courtId: court.id,
            matchConfig: nextConfig,
          );
      await _notifyChanged();
    } catch (error) {
      if (mounted) {
        final l10n = AppLocalizations.of(context)!;
        _showSnack(
          ErrorParser.parse(error, l10n.opsLoadFailed, l10n),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _writeInFlight = false;
          _busyMatchId = null;
          _pendingPlacement.remove(match.id);
        });
      }
    }
  }

  Future<void> _startMatch(MatchModel match, _CourtMatches courtData) async {
    if (_isLocked || !widget.canOperate) return;
    if (courtData.live != null) return;
    setState(() {
      _writeInFlight = true;
      _busyMatchId = match.id;
    });
    try {
      await ref
          .read(matchRepositoryProvider)
          .startMatch(
            widget.tournamentId,
            match.id,
            expectedRevision: match.revision,
          );
      await _notifyChanged();
    } catch (error) {
      if (mounted) {
        final l10n = AppLocalizations.of(context)!;
        _showSnack(
          ErrorParser.parse(error, l10n.opsLoadFailed, l10n),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _writeInFlight = false;
          _busyMatchId = null;
        });
      }
    }
  }

  Future<void> _returnToQueue(MatchModel match) async {
    if (_isLocked || !widget.canOperate) return;
    if (!_isScheduledStatus(match)) return;
    final slot = match.operationsSlot?.trim().toUpperCase();
    if (slot != 'PRIMARY' && slot != 'PREPARED') return;

    setState(() {
      _writeInFlight = true;
      _busyMatchId = match.id;
      _pendingPlacement[match.id] = const _PendingPlacement(cleared: true);
    });
    try {
      final nextConfig = <String, dynamic>{
        ...?match.matchConfig,
        'operationsSlot': null,
      };
      await ref
          .read(matchRepositoryProvider)
          .updateSchedule(
            widget.tournamentId,
            match.id,
            matchConfig: nextConfig,
          );
      await _notifyChanged();
    } catch (error) {
      if (mounted) {
        final l10n = AppLocalizations.of(context)!;
        _showSnack(
          ErrorParser.parse(error, l10n.opsLoadFailed, l10n),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _writeInFlight = false;
          _busyMatchId = null;
          _pendingPlacement.remove(match.id);
        });
      }
    }
  }

  Future<void> _moveMatch({
    required _CourtDragPayload source,
    required _CourtMatches targetCourt,
    required String targetSlot,
    bool confirmOverlap = false,
  }) async {
    if (_isLocked || !widget.canDecide) return;
    final sourceMatch = source.match;
    final sourceCourtId = source.sourceCourtId;
    final sourceSlot = source.sourceSlot;
    final sourceRevision = sourceMatch.revision;
    if (sourceCourtId == null || sourceSlot == null || sourceRevision == null) {
      return;
    }
    if (sourceCourtId == targetCourt.court.id && sourceSlot == targetSlot) {
      return;
    }

    final allEffective = _effectiveMatches();
    final sourceCourtMatches = _classifyCourt(
      widget.courts.firstWhere(
        (c) => c.id == sourceCourtId,
        orElse: () => (id: sourceCourtId, name: ''),
      ),
      allEffective,
    );

    final targetMatch = targetSlot == 'PRIMARY'
        ? (targetCourt.live ?? targetCourt.waitingMatch)
        : targetCourt.prepared;

    setState(() {
      _writeInFlight = true;
      _busyMatchId = sourceMatch.id;
    });
    try {
      await ref
          .read(matchRepositoryProvider)
          .moveCourtMatch(
            sourceMatch.id,
            sourceCourtId: sourceCourtId,
            sourceSlot: sourceSlot,
            sourceRevision: sourceRevision,
            sourceLiveMatchId: sourceCourtMatches.live?.id,
            targetCourtId: targetCourt.court.id,
            targetSlot: targetSlot,
            targetLiveMatchId: targetCourt.live?.id,
            targetMatchId: targetMatch?.id,
            targetRevision: targetMatch?.revision,
            confirmOverlap: confirmOverlap,
          );
      await _notifyChanged();
    } on CourtMoveOverlapException {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.courtOpsMoveOverlapTitle),
          content: Text(l10n.courtOpsMoveOverlapMessage),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.matchesCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l10n.courtOpsMoveOverlapConfirm),
            ),
          ],
        ),
      );
      if (confirmed == true && mounted) {
        setState(() => _writeInFlight = false);
        await _moveMatch(
          source: source,
          targetCourt: targetCourt,
          targetSlot: targetSlot,
          confirmOverlap: true,
        );
      }
    } on CourtMoveConflictException {
      if (mounted) {
        _showSnack(
          AppLocalizations.of(context)!.courtOpsMoveConflict,
          isError: true,
        );
      }
      await _notifyChanged();
    } catch (error) {
      if (mounted) {
        final l10n = AppLocalizations.of(context)!;
        _showSnack(
          ErrorParser.parse(error, l10n.opsLoadFailed, l10n),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _writeInFlight = false;
          _busyMatchId = null;
        });
      }
    }
  }

  Future<void> _handleDropOnCourt(
    _CourtDragPayload payload,
    _CourtMatches targetCourt,
    String targetSlot,
  ) async {
    if (_isLocked) return;
    if (payload.sourceCourtId == null) {
      // Kéo từ hàng đợi lên sân
      if (!widget.canOperate) return;
      if (targetSlot == 'PRIMARY' && targetCourt.primary != null) {
        _showSnack(
          AppLocalizations.of(context)!.courtOpsCourtOccupied,
          isError: true,
        );
        return;
      }
      if (targetSlot == 'PREPARED' && targetCourt.prepared != null) {
        _showSnack(
          AppLocalizations.of(context)!.courtOpsCourtPrepareFull,
          isError: true,
        );
        return;
      }
      await _placeMatch(payload.match, targetCourt.court, targetSlot);
      return;
    }

    // Chuyển / hoán đổi giữa các sân
    if (!widget.canDecide) return;
    await _moveMatch(
      source: payload,
      targetCourt: targetCourt,
      targetSlot: targetSlot,
    );
  }

  Future<void> _openCallMatchModal(_CourtMatches courtData) async {
    if (_isLocked || !widget.canOperate) return;
    final allEffective = _effectiveMatches();
    final waiting = _waitingMatches(allEffective);

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => _CallMatchDialog(
        court: courtData.court,
        waitingMatches: waiting,
        matchCodeLabel: _matchCodeLabel,
        sideLabel: _sideLabel,
        matchesQuery: _matchesQuery,
        onConfirm: (selectedMatch) =>
            _confirmPlacement(selectedMatch, courtData.court, dialogContext),
      ),
    );
  }

  Future<bool> _confirmPlacement(
    MatchModel selectedMatch,
    ScheduleCourt court,
    BuildContext dialogContext,
  ) async {
    if (_isLocked) return false;
    final l10n = AppLocalizations.of(context)!;
    setState(() => _placementCheckInFlight = true);
    try {
      final repo = ref.read(matchRepositoryProvider);
      final latestMatches = await repo.getManagedMatches(widget.tournamentId);

      MatchModel? freshMatch;
      for (final m in latestMatches) {
        if (m.id == selectedMatch.id) {
          freshMatch = m;
          break;
        }
      }

      if (freshMatch == null ||
          !_isScheduledStatus(freshMatch) ||
          (freshMatch.operationsSlot?.trim().isNotEmpty ?? false)) {
        _showSnack(l10n.courtOpsMatchNoLongerWaiting, isError: true);
        await _notifyChanged();
        return false;
      }

      final freshCourt = _classifyCourt(court, latestMatches);
      if (freshCourt.live == null &&
          (freshCourt.waitingMatch != null || freshCourt.prepared != null)) {
        _showSnack(l10n.courtOpsCourtOccupied, isError: true);
        await _notifyChanged();
        return false;
      }
      if (freshCourt.live != null && freshCourt.prepared != null) {
        _showSnack(l10n.courtOpsCourtPrepareFull, isError: true);
        await _notifyChanged();
        return false;
      }

      final slot = freshCourt.live != null ? 'PREPARED' : 'PRIMARY';
      setState(() => _placementCheckInFlight = false);
      if (dialogContext.mounted) {
        Navigator.of(dialogContext).pop();
      }
      await _placeMatch(freshMatch, court, slot);
      return true;
    } catch (error) {
      _showSnack(
        ErrorParser.parse(error, l10n.opsLoadFailed, l10n),
        isError: true,
      );
      return false;
    } finally {
      if (mounted) {
        setState(() => _placementCheckInFlight = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;

    if (widget.courts.isEmpty) {
      return _buildEmptyCourtsState(colors, l10n);
    }

    final allMatches = _effectiveMatches();
    final courtItems = [
      for (final court in widget.courts) _classifyCourt(court, allMatches),
    ];
    final filteredCourts = courtItems.where(_courtMatchesFilter).toList();

    final waitingAll = _waitingMatches(allMatches);
    final qQueue = _queueSearch.trim();
    final waitingFiltered = qQueue.isEmpty
        ? waitingAll
        : waitingAll.where((m) => _matchesQuery(m, qQueue)).toList();

    final pageCount = (waitingFiltered.length / _queuePageSize).ceil().clamp(
      1,
      9999,
    );
    final currentPage = _queuePage.clamp(1, pageCount);
    final startIdx = (currentPage - 1) * _queuePageSize;
    final pagedWaiting = waitingFiltered
        .skip(startIdx)
        .take(_queuePageSize)
        .toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 900;
        final leftPane = _buildCourtsPane(
          colors,
          l10n,
          filteredCourts,
          constraints.maxWidth,
        );
        final rightPane = _buildQueuePane(
          colors,
          l10n,
          totalWaiting: waitingAll.length,
          filteredCount: waitingFiltered.length,
          pagedWaiting: pagedWaiting,
          currentPage: currentPage,
          pageCount: pageCount,
        );

        if (isWide) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: leftPane),
                const SizedBox(width: 16),
                SizedBox(width: 320, child: rightPane),
              ],
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [leftPane, const SizedBox(height: 16), rightPane],
          ),
        );
      },
    );
  }

  Widget _buildEmptyCourtsState(
    AppColorsExtension colors,
    AppLocalizations l10n,
  ) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      decoration: BoxDecoration(
        color: colors.bgCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.map_outlined,
              color: AppTheme.primary,
              size: 28,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            l10n.courtOpsNoCourtsTitle,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            l10n.courtOpsNoCourtsSubtitle,
            style: TextStyle(fontSize: 13, color: colors.textSecondary),
            textAlign: TextAlign.center,
          ),
          if (widget.canEditCourts && widget.onConfigureCourts != null) ...[
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: widget.onConfigureCourts,
              icon: const Icon(Icons.add_location_alt_outlined, size: 18),
              label: Text(l10n.courtOpsConfigureCourts),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCourtsPane(
    AppColorsExtension colors,
    AppLocalizations l10n,
    List<_CourtMatches> courts,
    double maxWidth,
  ) {
    final availableWidth = maxWidth >= 900 ? maxWidth - 368 : maxWidth - 32;
    final columns = (availableWidth / 288).floor().clamp(1, 4);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.courtOpsTitle,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: colors.bgSurface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: colors.border),
                  ),
                  child: Text(
                    '${courts.length}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: colors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            if (widget.canOperate &&
                widget.canEditCourts &&
                widget.onConfigureCourts != null)
              FilledButton.icon(
                onPressed: _isLocked ? null : widget.onConfigureCourts,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(l10n.courtOpsAddCourt),
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _courtSearchCtrl,
                onChanged: (v) => setState(() => _courtSearch = v),
                decoration: InputDecoration(
                  hintText: l10n.courtOpsSearchHint,
                  prefixIcon: const Icon(Icons.search_rounded, size: 18),
                  suffixIcon: _courtSearch.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded, size: 16),
                          onPressed: () {
                            _courtSearchCtrl.clear();
                            setState(() => _courtSearch = '');
                          },
                        )
                      : null,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            DropdownButtonHideUnderline(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: colors.bgCard,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: colors.border),
                ),
                child: DropdownButton<String>(
                  value: _courtStatusFilter,
                  isDense: true,
                  onChanged: (v) {
                    if (v != null) setState(() => _courtStatusFilter = v);
                  },
                  items: [
                    DropdownMenuItem(
                      value: 'all',
                      child: Text(l10n.courtOpsFilterAll),
                    ),
                    DropdownMenuItem(
                      value: 'free',
                      child: Text(l10n.courtOpsFilterFree),
                    ),
                    DropdownMenuItem(
                      value: 'ready',
                      child: Text(l10n.courtOpsFilterReady),
                    ),
                    DropdownMenuItem(
                      value: 'live',
                      child: Text(l10n.courtOpsFilterLive),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (columns == 1)
          Column(
            children: [
              for (var i = 0; i < courts.length; i++) ...[
                _buildCourtCard(colors, l10n, courts[i]),
                if (i < courts.length - 1) const SizedBox(height: 12),
              ],
            ],
          )
        else
          LayoutBuilder(
            builder: (context, gridConstraints) {
              const spacing = 12.0;
              final cardWidth =
                  (gridConstraints.maxWidth - spacing * (columns - 1)) /
                  columns;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (final court in courts)
                    SizedBox(
                      width: cardWidth,
                      child: _buildCourtCard(colors, l10n, court),
                    ),
                ],
              );
            },
          ),
      ],
    );
  }

  Set<String> _presentParticipantIds() {
    final participants =
        ref.watch(organizerParticipantsProvider(widget.tournamentId)).value ??
        const [];
    if (participants.isEmpty) return const {};
    return {
      for (final p in participants)
        if (p.isPresent) p.id,
    };
  }

  bool? _sidePresent(String teamId, Set<String> presentIds) {
    if (presentIds.isEmpty || teamId.isEmpty) return null;
    return presentIds.contains(teamId);
  }

  String _suggestionReasonText(
    AppLocalizations l10n,
    CourtMatchSuggestion suggestion,
  ) {
    final base = switch (suggestion.reason) {
      CourtSuggestionReason.sameGroup => l10n.courtOpsSuggestSameGroup(
        suggestion.groupName ?? '',
      ),
      CourtSuggestionReason.otherGroup => l10n.courtOpsSuggestGroup(
        suggestion.groupName ?? '',
      ),
      CourtSuggestionReason.knockoutEarliestRound =>
        l10n.courtOpsSuggestKnockoutRound(suggestion.match.round),
    };
    if (suggestion.readyCount == 2) {
      return '$base · ${l10n.courtOpsSuggestAllReady}';
    }
    return base;
  }

  Widget _buildCourtCard(
    AppColorsExtension colors,
    AppLocalizations l10n,
    _CourtMatches item,
  ) {
    final presentIds = _presentParticipantIds();
    final isNearEnd = item.live != null && isTennisMatchNearEnd(item.live!);
    final (badgeLabel, badgeBg, badgeFg) = switch (item.status) {
      CourtOpsStatus.free => (
        l10n.courtOpsFilterFree,
        const Color(0xFFF1F5F9),
        const Color(0xFF475569),
      ),
      CourtOpsStatus.ready => (
        l10n.courtOpsFilterReady,
        const Color(0xFFFEF3C7),
        const Color(0xFFB45309),
      ),
      CourtOpsStatus.live => (
        l10n.courtOpsFilterLive,
        const Color(0xFFFFE4E6),
        const Color(0xFFBE123C),
      ),
    };

    final primary = item.primary;
    final prepared =
        item.prepared != null && item.prepared!.id != primary?.id
        ? item.prepared
        : null;
    final showPreparedArea = primary != null;
    final canCall =
        widget.canOperate &&
        !_isLocked &&
        !(item.live != null && item.prepared != null);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.bgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header: tên sân + badge trạng thái
          Row(
            children: [
              Expanded(
                child: Text(
                  item.court.name,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: colors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              if (isNearEnd) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.timer_outlined,
                        size: 11,
                        color: Color(0xFFB45309),
                      ),
                      const SizedBox(width: 3),
                      Text(
                        l10n.tennisNearEndBadge,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFB45309),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badgeLabel,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: badgeFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Vị trí chính (PRIMARY)
          _buildPrimarySlot(colors, l10n, item, primary, presentIds),
          const SizedBox(height: 10),

          // Hàng 2 nút hành động
          Row(
            children: [
              if (widget.canOperate) ...[
                Expanded(
                  child: OutlinedButton(
                    onPressed: canCall ? () => _openCallMatchModal(item) : null,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: Text(
                      l10n.courtOpsCallMatch,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: FilledButton(
                  onPressed: _buildRightActionCallback(item),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text(
                    item.status == CourtOpsStatus.live
                        ? l10n.courtOpsEnterScore
                        : l10n.courtOpsStartMatch,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ),
            ],
          ),

          // Vị trí phụ bên dưới (PREPARED)
          if (showPreparedArea) ...[
            const SizedBox(height: 10),
            _buildPreparedSlot(colors, l10n, item, prepared, presentIds),
          ],
        ],
      ),
    );
  }

  VoidCallback? _buildRightActionCallback(_CourtMatches item) {
    if (_isLocked) return null;
    if (item.status == CourtOpsStatus.live && item.live != null) {
      if (widget.onOpenScoreboard == null) return null;
      return () => widget.onOpenScoreboard!(item.live!);
    }
    if (item.status == CourtOpsStatus.ready &&
        item.primary != null &&
        widget.canOperate) {
      return () => _startMatch(item.primary!, item);
    }
    return null;
  }

  Widget _buildPrimarySlot(
    AppColorsExtension colors,
    AppLocalizations l10n,
    _CourtMatches item,
    MatchModel? primary,
    Set<String> presentIds,
  ) {
    return DragTarget<_CourtDragPayload>(
      onWillAcceptWithDetails: (details) {
        if (_isLocked) return false;
        final payload = details.data;
        if (payload.sourceCourtId == null) {
          return widget.canOperate && primary == null;
        }
        return widget.canDecide &&
            !(payload.sourceCourtId == item.court.id &&
                payload.sourceSlot == 'PRIMARY');
      },
      onAcceptWithDetails: (details) {
        unawaited(_handleDropOnCourt(details.data, item, 'PRIMARY'));
      },
      builder: (context, candidateData, _) {
        final isHovered = candidateData.isNotEmpty;
        if (primary == null) {
          final suggestion = suggestNextMatchForCourt(
            courtId: item.court.id,
            allMatches: widget.matches,
            presentParticipantIds: presentIds,
          );
          return _DashedBox(
            color: isHovered ? AppTheme.primary : colors.border,
            fillColor: isHovered
                ? AppTheme.primary.withValues(alpha: 0.08)
                : Colors.transparent,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Text(
                      l10n.courtOpsEmptySlot,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: isHovered ? AppTheme.primary : colors.textMuted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (suggestion != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colors.bgDark,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppTheme.primary.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.auto_awesome_rounded,
                                size: 13,
                                color: AppTheme.primary,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  _suggestionReasonText(l10n, suggestion),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.primary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.bgSurface,
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Text(
                                  _matchCodeLabel(suggestion.match),
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: colors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          _SuggestionSideLine(
                            name: _sideLabel(suggestion.match, 1),
                            isPresent: _sidePresent(
                              suggestion.match.team1Id,
                              presentIds,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Divider(
                                    height: 1,
                                    thickness: 1,
                                    color: colors.border,
                                  ),
                                ),
                                Container(
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.primary.withValues(
                                      alpha: 0.12,
                                    ),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    'VS',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.primary,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Divider(
                                    height: 1,
                                    thickness: 1,
                                    color: colors.border,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          _SuggestionSideLine(
                            name: _sideLabel(suggestion.match, 2),
                            isPresent: _sidePresent(
                              suggestion.match.team2Id,
                              presentIds,
                            ),
                          ),
                          if (widget.canOperate) ...[
                            const SizedBox(height: 10),
                            SizedBox(
                              height: 34,
                              child: FilledButton.tonal(
                                onPressed: _isLocked
                                    ? null
                                    : () => _placeMatch(
                                        suggestion.match,
                                        item.court,
                                        'PRIMARY',
                                      ),
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  textStyle: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                child: Text(l10n.courtOpsAssignSuggested),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        }

        final isScheduled = _isScheduledStatus(primary);
        final slotName = primary.operationsSlot?.trim().toUpperCase() == 'PREPARED'
            ? 'PREPARED'
            : 'PRIMARY';
        final card = _AssignedMatchCard(
          match: primary,
          codeLabel: _matchCodeLabel(primary),
          side1: _sideLabel(primary, 1),
          side2: _sideLabel(primary, 2),
          side1Present: _sidePresent(primary.team1Id, presentIds),
          side2Present: _sidePresent(primary.team2Id, presentIds),
          isBusy: _busyMatchId == primary.id,
          isHighlighted: isHovered,
          onDoubleTap:
              widget.canDecide && (primary.divisionId?.isNotEmpty ?? false)
              ? () => widget.onWithdrawMatch?.call(primary)
              : null,
          trailing: isScheduled && widget.canOperate
              ? IconButton(
                  tooltip: l10n.courtOpsReturnToQueue,
                  onPressed: _isLocked ? null : () => _returnToQueue(primary),
                  icon: const Icon(Icons.undo_rounded, size: 16),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  style: IconButton.styleFrom(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  constraints: const BoxConstraints.tightFor(
                    width: 24,
                    height: 24,
                  ),
                )
              : null,
        );

        if (isScheduled && (widget.canOperate || widget.canDecide)) {
          return LongPressDraggable<_CourtDragPayload>(
            data: _CourtDragPayload(
              match: primary,
              sourceCourtId: item.court.id,
              sourceSlot: slotName,
            ),
            feedback: Material(
              elevation: 6,
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(width: 240, child: card),
            ),
            childWhenDragging: Opacity(opacity: 0.45, child: card),
            child: card,
          );
        }
        return card;
      },
    );
  }

  Widget _buildPreparedSlot(
    AppColorsExtension colors,
    AppLocalizations l10n,
    _CourtMatches item,
    MatchModel? prepared,
    Set<String> presentIds,
  ) {
    return DragTarget<_CourtDragPayload>(
      onWillAcceptWithDetails: (details) {
        if (_isLocked) return false;
        final payload = details.data;
        if (payload.sourceCourtId == null) {
          return widget.canOperate && prepared == null && item.live != null;
        }
        return widget.canDecide &&
            !(payload.sourceCourtId == item.court.id &&
                payload.sourceSlot == 'PREPARED');
      },
      onAcceptWithDetails: (details) {
        unawaited(_handleDropOnCourt(details.data, item, 'PREPARED'));
      },
      builder: (context, candidateData, _) {
        final isHovered = candidateData.isNotEmpty;
        if (prepared == null) {
          if (item.live == null) return const SizedBox.shrink();
          return _DashedBox(
            color: isHovered ? AppTheme.primary : colors.border,
            fillColor: isHovered
                ? AppTheme.primary.withValues(alpha: 0.08)
                : Colors.transparent,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
              child: Center(
                child: Text(
                  l10n.courtOpsPreparedSlotPlaceholder,
                  style: TextStyle(
                    fontSize: 12,
                    color: isHovered ? AppTheme.primary : colors.textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          );
        }

        final card = _AssignedMatchCard(
          match: prepared,
          codeLabel: _matchCodeLabel(prepared),
          side1: _sideLabel(prepared, 1),
          side2: _sideLabel(prepared, 2),
          side1Present: _sidePresent(prepared.team1Id, presentIds),
          side2Present: _sidePresent(prepared.team2Id, presentIds),
          isBusy: _busyMatchId == prepared.id,
          isHighlighted: isHovered,
          backgroundColor: const Color(0xFFFFF2C7),
          foregroundColor: const Color(0xFF78350F),
          badgeLabel: l10n.courtOpsPreparedBadge,
          onDoubleTap:
              widget.canDecide && (prepared.divisionId?.isNotEmpty ?? false)
              ? () => widget.onWithdrawMatch?.call(prepared)
              : null,
          trailing: widget.canOperate
              ? IconButton(
                  tooltip: l10n.courtOpsReturnToQueue,
                  onPressed: _isLocked ? null : () => _returnToQueue(prepared),
                  icon: const Icon(
                    Icons.undo_rounded,
                    size: 15,
                    color: Color(0xFF78350F),
                  ),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 24,
                    height: 24,
                  ),
                )
              : null,
        );

        if (widget.canOperate || widget.canDecide) {
          return LongPressDraggable<_CourtDragPayload>(
            data: _CourtDragPayload(
              match: prepared,
              sourceCourtId: item.court.id,
              sourceSlot: 'PREPARED',
            ),
            feedback: Material(
              elevation: 6,
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(width: 240, child: card),
            ),
            childWhenDragging: Opacity(opacity: 0.45, child: card),
            child: card,
          );
        }
        return card;
      },
    );
  }

  Widget _buildQueuePane(
    AppColorsExtension colors,
    AppLocalizations l10n, {
    required int totalWaiting,
    required int filteredCount,
    required List<MatchModel> pagedWaiting,
    required int currentPage,
    required int pageCount,
  }) {
    return DragTarget<_CourtDragPayload>(
      onWillAcceptWithDetails: (details) {
        if (_isLocked || !widget.canOperate) return false;
        final payload = details.data;
        return payload.sourceCourtId != null &&
            _isScheduledStatus(payload.match);
      },
      onAcceptWithDetails: (details) {
        unawaited(_returnToQueue(details.data.match));
      },
      builder: (context, candidateData, _) {
        final isHovered = candidateData.isNotEmpty;
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isHovered
                ? AppTheme.primary.withValues(alpha: 0.06)
                : colors.bgCard,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isHovered ? AppTheme.primary : colors.border,
              width: isHovered ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Text(
                    l10n.courtOpsUpcomingTitle,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: colors.bgSurface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: colors.border),
                    ),
                    child: Text(
                      '$totalWaiting',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _queueSearchCtrl,
                onChanged: (v) => setState(() {
                  _queueSearch = v;
                  _queuePage = 1;
                }),
                decoration: InputDecoration(
                  hintText: l10n.courtOpsUpcomingSearchHint,
                  prefixIcon: const Icon(Icons.search_rounded, size: 18),
                  suffixIcon: _queueSearch.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded, size: 16),
                          onPressed: () {
                            _queueSearchCtrl.clear();
                            setState(() {
                              _queueSearch = '';
                              _queuePage = 1;
                            });
                          },
                        )
                      : null,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 9,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (pagedWaiting.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text(
                      l10n.courtOpsUpcomingEmpty,
                      style: TextStyle(fontSize: 13, color: colors.textMuted),
                    ),
                  ),
                )
              else
                Column(
                  children: [
                    for (var i = 0; i < pagedWaiting.length; i++) ...[
                      _buildQueueMatchCard(colors, l10n, pagedWaiting[i]),
                      if (i < pagedWaiting.length - 1)
                        const SizedBox(height: 8),
                    ],
                  ],
                ),
              if (filteredCount > _queuePageSize) ...[
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: currentPage > 1
                          ? () => setState(() => _queuePage = currentPage - 1)
                          : null,
                      child: Text(l10n.courtOpsPagePrev),
                    ),
                    Text(
                      '$currentPage/$pageCount',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: colors.textSecondary,
                      ),
                    ),
                    TextButton(
                      onPressed: currentPage < pageCount
                          ? () => setState(() => _queuePage = currentPage + 1)
                          : null,
                      child: Text(l10n.courtOpsPageNext),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildQueueMatchCard(
    AppColorsExtension colors,
    AppLocalizations l10n,
    MatchModel match,
  ) {
    final card = InkWell(
      onDoubleTap: widget.canDecide && (match.divisionId?.isNotEmpty ?? false)
          ? () => widget.onWithdrawMatch?.call(match)
          : null,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: colors.bgSurface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: colors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  _matchCodeLabel(match),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: colors.textSecondary,
                  ),
                ),
                const Spacer(),
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: colors.textMuted,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  l10n.courtOpsUpcomingTitle,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: colors.textMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              _sideLabel(match, 1),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
              ),
            ),
            Divider(height: 10, thickness: 1, color: colors.border),
            Text(
              _sideLabel(match, 2),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );

    if (!widget.canOperate) return card;
    return LongPressDraggable<_CourtDragPayload>(
      data: _CourtDragPayload(match: match),
      feedback: Material(
        elevation: 6,
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(width: 260, child: card),
      ),
      childWhenDragging: Opacity(opacity: 0.45, child: card),
      child: card,
    );
  }
}

class _AssignedMatchCard extends StatelessWidget {
  const _AssignedMatchCard({
    required this.match,
    required this.codeLabel,
    required this.side1,
    required this.side2,
    this.side1Present,
    this.side2Present,
    this.isBusy = false,
    this.isHighlighted = false,
    this.backgroundColor,
    this.foregroundColor,
    this.badgeLabel,
    this.trailing,
    this.onDoubleTap,
  });

  final MatchModel match;
  final String codeLabel;
  final String side1;
  final String side2;
  final bool? side1Present;
  final bool? side2Present;
  final bool isBusy;
  final bool isHighlighted;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final String? badgeLabel;
  final Widget? trailing;
  final VoidCallback? onDoubleTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final bg = backgroundColor ?? colors.bgSurface;
    final fg = foregroundColor ?? colors.textPrimary;
    final subFg = foregroundColor ?? colors.textSecondary;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isHighlighted ? AppTheme.primary : colors.border,
          width: isHighlighted ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                codeLabel,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: subFg,
                ),
              ),
              const Spacer(),
              if (badgeLabel != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFDE68A),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    badgeLabel!,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF78350F),
                    ),
                  ),
                ),
              if (isBusy) ...[
                const SizedBox(width: 6),
                const SizedBox.square(
                  dimension: 12,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ],
              if (trailing != null) ...[const SizedBox(width: 4), trailing!],
            ],
          ),
          InkWell(
            onDoubleTap: onDoubleTap,
            borderRadius: BorderRadius.circular(6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 6),
                Row(
                  children: [
                    if (side1Present != null) ...[
                      Icon(
                        side1Present!
                            ? Icons.check_circle_rounded
                            : Icons.schedule_rounded,
                        size: 13,
                        color: side1Present!
                            ? const Color(0xFF16A34A)
                            : const Color(0xFFD97706),
                      ),
                      const SizedBox(width: 5),
                    ],
                    Expanded(
                      child: Text(
                        side1,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: fg,
                        ),
                      ),
                    ),
                  ],
                ),
                Divider(height: 10, thickness: 1, color: colors.border),
                Row(
                  children: [
                    if (side2Present != null) ...[
                      Icon(
                        side2Present!
                            ? Icons.check_circle_rounded
                            : Icons.schedule_rounded,
                        size: 13,
                        color: side2Present!
                            ? const Color(0xFF16A34A)
                            : const Color(0xFFD97706),
                      ),
                      const SizedBox(width: 5),
                    ],
                    Expanded(
                      child: Text(
                        side2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: fg,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CallMatchDialog extends StatefulWidget {
  const _CallMatchDialog({
    required this.court,
    required this.waitingMatches,
    required this.matchCodeLabel,
    required this.sideLabel,
    required this.matchesQuery,
    required this.onConfirm,
  });

  final ScheduleCourt court;
  final List<MatchModel> waitingMatches;
  final String Function(MatchModel) matchCodeLabel;
  final String Function(MatchModel, int) sideLabel;
  final bool Function(MatchModel, String) matchesQuery;
  final Future<bool> Function(MatchModel selectedMatch) onConfirm;

  @override
  State<_CallMatchDialog> createState() => _CallMatchDialogState();
}

class _CallMatchDialogState extends State<_CallMatchDialog> {
  static const int _pickerPageSize = 8;

  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  int _page = 1;
  String? _selectedMatchId;
  bool _submitting = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;

    final q = _query.trim();
    final filtered = q.isEmpty
        ? widget.waitingMatches
        : widget.waitingMatches.where((m) {
            if (widget.matchesQuery(m, q)) return true;
            final courtHint = '${m.courtName ?? ''} ${m.court}'.toLowerCase();
            return courtHint.contains(q.toLowerCase());
          }).toList();

    final pageCount = (filtered.length / _pickerPageSize).ceil().clamp(1, 9999);
    final currentPage = _page.clamp(1, pageCount);
    final paged = filtered
        .skip((currentPage - 1) * _pickerPageSize)
        .take(_pickerPageSize)
        .toList();

    MatchModel? selectedMatch;
    if (_selectedMatchId != null) {
      for (final m in filtered) {
        if (m.id == _selectedMatchId) {
          selectedMatch = m;
          break;
        }
      }
    }

    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      title: Text(
        '${l10n.courtOpsCallModalTitle} · ${widget.court.name}',
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
      ),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() {
                _query = v;
                _page = 1;
              }),
              style: TextStyle(fontSize: 14, color: colors.textPrimary),
              decoration: InputDecoration(
                hintText: l10n.courtOpsCallModalSearchHint,
                prefixIcon: const Icon(Icons.search_rounded, size: 18),
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (paged.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    l10n.courtOpsUpcomingEmpty,
                    style: TextStyle(color: colors.textMuted),
                  ),
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: paged.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, index) {
                    final match = paged[index];
                    final selected = match.id == _selectedMatchId;
                    final side1 = widget.sideLabel(match, 1);
                    final side2 = widget.sideLabel(match, 2);
                    final courtHint = (match.courtName ?? '').trim();
                    final groupHint = (match.groupName ?? '').trim();
                    return InkWell(
                      onTap: _submitting
                          ? null
                          : () => setState(() => _selectedMatchId = match.id),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: selected
                              ? AppTheme.primary.withValues(alpha: 0.08)
                              : colors.bgSurface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selected ? AppTheme.primary : colors.border,
                            width: selected ? 1.5 : 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.bgDark,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    widget.matchCodeLabel(match),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: colors.textSecondary,
                                    ),
                                  ),
                                ),
                                if (groupHint.isNotEmpty) ...[
                                  const SizedBox(width: 6),
                                  Text(
                                    groupHint,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.primary,
                                    ),
                                  ),
                                ],
                                if (courtHint.isNotEmpty) ...[
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      courtHint,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: colors.textMuted,
                                      ),
                                    ),
                                  ),
                                ] else
                                  const Spacer(),
                                if (selected)
                                  Icon(
                                    Icons.check_circle_rounded,
                                    size: 18,
                                    color: AppTheme.primary,
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              side1,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14.5,
                                height: 1.25,
                                fontWeight: FontWeight.w700,
                                color: colors.textPrimary,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 5),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Divider(
                                      height: 1,
                                      thickness: 1,
                                      color: colors.border,
                                    ),
                                  ),
                                  Container(
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.primary.withValues(
                                        alpha: 0.12,
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      'VS',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.primary,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Divider(
                                      height: 1,
                                      thickness: 1,
                                      color: colors.border,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              side2,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14.5,
                                height: 1.25,
                                fontWeight: FontWeight.w700,
                                color: colors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            if (filtered.length > _pickerPageSize) ...[
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: currentPage > 1
                        ? () => setState(() => _page = currentPage - 1)
                        : null,
                    child: Text(l10n.courtOpsPagePrev),
                  ),
                  Text(
                    '$currentPage/$pageCount',
                    style: TextStyle(fontSize: 12, color: colors.textSecondary),
                  ),
                  TextButton(
                    onPressed: currentPage < pageCount
                        ? () => setState(() => _page = currentPage + 1)
                        : null,
                    child: Text(l10n.courtOpsPageNext),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.pop(context),
          child: Text(l10n.matchesCancel),
        ),
        FilledButton(
          onPressed: selectedMatch == null || _submitting
              ? null
              : () async {
                  setState(() => _submitting = true);
                  await widget.onConfirm(selectedMatch!);
                  if (mounted) {
                    setState(() => _submitting = false);
                  }
                },
          child: _submitting
              ? const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(l10n.courtOpsCallModalConfirm),
        ),
      ],
    );
  }
}

class _SuggestionSideLine extends StatelessWidget {
  const _SuggestionSideLine({
    required this.name,
    this.isPresent,
  });

  final String name;
  final bool? isPresent;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isPresent != null) ...[
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Icon(
              isPresent! ? Icons.check_circle_rounded : Icons.schedule_rounded,
              size: 13,
              color: isPresent!
                  ? const Color(0xFF16A34A)
                  : const Color(0xFFD97706),
            ),
          ),
          const SizedBox(width: 6),
        ],
        Expanded(
          child: Text(
            name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.25,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _DashedBox extends StatelessWidget {
  const _DashedBox({
    required this.color,
    required this.fillColor,
    required this.child,
  });

  final Color color;
  final Color fillColor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedBorderPainter(color: color),
      child: Container(
        decoration: BoxDecoration(
          color: fillColor,
          borderRadius: BorderRadius.circular(10),
        ),
        child: child,
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const radius = Radius.circular(10);
    final rrect = RRect.fromRectAndRadius(Offset.zero & size, radius);
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    const dashWidth = 5.0;
    const dashSpace = 4.0;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = (distance + dashWidth).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashWidth + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color;
}
