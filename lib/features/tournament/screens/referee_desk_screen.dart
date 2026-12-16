import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/core/participants/match_side_players.dart';
import 'package:app_quanly_giaidau/core/utils/date_formatter_utils.dart';
import 'package:app_quanly_giaidau/core/utils/error_parser.dart';
import 'package:app_quanly_giaidau/core/utils/match_round_label.dart';
import 'package:app_quanly_giaidau/core/utils/match_visibility.dart';
import 'package:app_quanly_giaidau/core/utils/tennis_game_point_display.dart';
import 'package:app_quanly_giaidau/core/utils/upcoming_match_sort.dart';
export 'package:app_quanly_giaidau/core/utils/upcoming_match_sort.dart'
    show
        compareAllRefereeMatches,
        compareLiveRefereeMatches,
        compareNaturalCourtNames,
        compareOperatingRefereeMatches,
        compareUpcomingRefereeMatches;
import 'package:app_quanly_giaidau/data/models/match_model.dart';
import 'package:app_quanly_giaidau/data/models/match_recording_catalog_model.dart';
import 'package:app_quanly_giaidau/data/models/tournament_model.dart';
import 'package:app_quanly_giaidau/features/match/utils/tennis_near_end.dart';
import 'package:app_quanly_giaidau/features/match/widgets/official_score_modal.dart';
import 'package:app_quanly_giaidau/features/tournament/widgets/division_strip.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:app_quanly_giaidau/providers/app_providers.dart';
import 'package:app_quanly_giaidau/providers/match_control_notifier.dart';
import 'package:app_quanly_giaidau/providers/tournament_match_livestreams_provider.dart';

enum _DeskFilter { operating, done, all }

bool _isOperatingMatch(MatchModel match) =>
    !match.isCompleted && (hasAssignedCourt(match) || match.isLive);

const String _allCourtsMenuValue = '__all__';
const String _unassignedCourtKey = '__unassigned__';

String? _courtFilterKey(MatchModel match) {
  final name = normalizedCourtName(match);
  if (name != null) return 'name:${name.toLowerCase()}';
  final id = match.courtId?.trim();
  if (id != null && id.isNotEmpty) return 'id:$id';
  return null;
}

/// Heuristic for whether a live match already has an active scorer based on
/// existing match fields (score/sets/liveState, assigned referee, or recent
/// updates within 3 minutes).
bool isMatchActivelyScored(MatchModel match, {DateTime? now}) {
  if (!match.isLive || match.isCompleted) return false;
  if (match.score1 > 0 ||
      match.score2 > 0 ||
      match.sets.isNotEmpty ||
      match.scoreDetails?['liveState'] != null) {
    return true;
  }
  if ((match.refereeName ?? '').trim().isNotEmpty) return true;
  final current = (now ?? DateTime.now()).toUtc();
  final diff = current.difference(match.updatedAt.toUtc());
  return !diff.isNegative && diff < const Duration(minutes: 3);
}

/// Màn hình điều khiển dành cho trọng tài: liệt kê trận sắp diễn ra / đang đấu
/// của một giải và cho phép bấm `MỞ BẢNG` nhập điểm trực tiếp không cần qua Live.
class RefereeDeskScreen extends ConsumerStatefulWidget {
  const RefereeDeskScreen({
    super.key,
    required this.tournamentId,
    this.isEmbedded = false,
    this.overlapHandles = const [],
    this.selectedDivisionId,
    this.onDivisionChanged,
  });

  final String tournamentId;
  final bool isEmbedded;
  final List<SliverOverlapAbsorberHandle> overlapHandles;
  final String? selectedDivisionId;
  final ValueChanged<String?>? onDivisionChanged;

  @override
  ConsumerState<RefereeDeskScreen> createState() => _RefereeDeskScreenState();
}

class _RefereeDeskScreenState extends ConsumerState<RefereeDeskScreen> {
  _DeskFilter _filter = _DeskFilter.operating;
  String? _selectedDivisionId;
  String? _selectedCourtKey;
  String _searchQuery = '';
  String? _openingMatchId;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _selectedDivisionId = widget.selectedDivisionId;
  }

  @override
  void didUpdateWidget(covariant RefereeDeskScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedDivisionId != oldWidget.selectedDivisionId &&
        widget.selectedDivisionId != _selectedDivisionId) {
      _selectedDivisionId = widget.selectedDivisionId;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<MatchModel> _applySearch(List<MatchModel> matches) {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return matches;
    return matches.where((m) {
      final t1 = matchSideLabel(m, 1).toLowerCase();
      final t2 = matchSideLabel(m, 2).toLowerCase();
      final code = (m.matchCode ?? '').toLowerCase();
      final court = (m.courtName ?? '').toLowerCase();
      return t1.contains(q) ||
          t2.contains(q) ||
          code.contains(q) ||
          court.contains(q);
    }).toList();
  }

  Future<void> _openScoreboard(MatchModel match) async {
    if (_openingMatchId != null) return;
    final l10n = AppLocalizations.of(context)!;
    setState(() => _openingMatchId = match.id);
    try {
      var activeMatch = match;
      if (match.isScheduled) {
        await ref
            .read(
              matchControllerProvider((
                tournamentId: widget.tournamentId,
                matchId: match.id,
              )),
            )
            .startMatch();
        activeMatch = match.copyWith(
          status: 'ONGOING',
          startedAt: match.startedAt ?? DateTime.now(),
        );
      }
      if (!mounted) return;
      showOfficialScoreModal(
        context,
        tournamentId: widget.tournamentId,
        matchId: match.id,
        match: activeMatch,
        // A finished match: the page checks the scorer itself, to offer
        // reopening it.
        canScore: activeMatch.isCompleted ? null : true,
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ErrorParser.parse(error, l10n.liveMatchStartError, l10n),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _openingMatchId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final tournamentAsync = ref.watch(tournamentProvider(widget.tournamentId));
    final tournament = tournamentAsync.value;
    final isLite = tournament?.isLite == true;
    final matchesAsync = ref.watch(
      isLite
          ? liteBracketMatchesWithDivisionProvider((
              tournamentId: widget.tournamentId,
              divisionId: _selectedDivisionId,
            ))
          : managedMatchesWithDivisionProvider((
              tournamentId: widget.tournamentId,
              divisionId: _selectedDivisionId,
            )),
    );
    final divisionsAsync = ref.watch(
      tournamentDivisionsProvider(widget.tournamentId),
    );
    final livestreams =
        ref
            .watch(tournamentMatchLivestreamsProvider(widget.tournamentId))
            .asData
            ?.value ??
        const <String, MatchLivestreamSummary>{};
    final tournamentCourts =
        ref
            .watch(tournamentCourtsProvider(widget.tournamentId))
            .asData
            ?.value ??
        const <({String id, String name})>[];

    final bodyContent = matchesAsync.when(
      loading: () => widget.isEmbedded
          ? CustomScrollView(
              slivers: [
                ...widget.overlapHandles.map(
                  (handle) => SliverOverlapInjector(handle: handle),
                ),
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                ),
              ],
            )
          : const Center(child: CircularProgressIndicator()),
      error: (error, _) {
        final errorWidget = Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  ErrorParser.parse(error, l10n.errorPrefix, l10n),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: colors.textSecondary),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => ref.invalidate(
                    isLite
                        ? liteBracketMatchesWithDivisionProvider((
                            tournamentId: widget.tournamentId,
                            divisionId: _selectedDivisionId,
                          ))
                        : managedMatchesWithDivisionProvider((
                            tournamentId: widget.tournamentId,
                            divisionId: _selectedDivisionId,
                          )),
                  ),
                  child: Text(l10n.club_retryButton),
                ),
              ],
            ),
          ),
        );
        if (!widget.isEmbedded) return errorWidget;
        return CustomScrollView(
          slivers: [
            ...widget.overlapHandles.map(
              (handle) => SliverOverlapInjector(handle: handle),
            ),
            SliverFillRemaining(hasScrollBody: false, child: errorWidget),
          ],
        );
      },
      data: (rawMatches) {
        final valid = rawMatches.where(isRenderablePublicMatch).toList();
        final courtMap = <String, String>{
          for (final court in tournamentCourts)
            'name:${court.name.toLowerCase()}': court.name,
        };
        var hasUnassigned = false;
        for (final m in valid) {
          final key = _courtFilterKey(m);
          if (key == null) {
            hasUnassigned = true;
          } else {
            courtMap.putIfAbsent(
              key,
              () => normalizedCourtName(m) ?? m.courtId!.trim(),
            );
          }
        }
        final courtOptions = courtMap.entries.toList()
          ..sort((a, b) => compareNaturalCourtNames(a.value, b.value));
        final effectiveCourtKey =
            _selectedCourtKey == null ||
                (_selectedCourtKey == _unassignedCourtKey && hasUnassigned) ||
                courtMap.containsKey(_selectedCourtKey)
            ? _selectedCourtKey
            : null;

        final searched = _applySearch(valid);
        final courtFiltered = effectiveCourtKey == null
            ? searched
            : searched.where((m) {
                final key = _courtFilterKey(m);
                if (effectiveCourtKey == _unassignedCourtKey) {
                  return key == null;
                }
                return key == effectiveCourtKey;
              }).toList();

        final operatingCount = courtFiltered.where(_isOperatingMatch).length;
        final doneCount = courtFiltered.where((m) => m.isCompleted).length;
        final activeFilter = _filter;
        final showUnassignedOption =
            hasUnassigned && activeFilter != _DeskFilter.operating;
        final resolvedCourtKey =
            activeFilter == _DeskFilter.operating &&
                effectiveCourtKey == _unassignedCourtKey
            ? null
            : effectiveCourtKey;

        final filtered = switch (activeFilter) {
          _DeskFilter.operating =>
            courtFiltered.where(_isOperatingMatch).toList()..sort(
              (a, b) => compareOperatingRefereeMatches(
                a,
                b,
                livestreams: livestreams,
              ),
            ),
          _DeskFilter.done =>
            courtFiltered.where((m) => m.isCompleted).toList(),
          _DeskFilter.all =>
            List<MatchModel>.of(courtFiltered)..sort(
              (a, b) =>
                  compareAllRefereeMatches(a, b, livestreams: livestreams),
            ),
        };

        final divisions = divisionsAsync.value ?? const <Map<String, dynamic>>[];
        final filtersWidget = _buildSearchAndFilters(
          colors: colors,
          l10n: l10n,
          tournament: tournament,
          divisions: divisions,
          activeFilter: activeFilter,
          operatingCount: operatingCount,
          doneCount: doneCount,
          allCount: courtFiltered.length,
          courtOptions: courtOptions,
          hasUnassigned: showUnassignedOption,
          effectiveCourtKey: resolvedCourtKey,
        );
        final emptyWidget = Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 48),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.scoreboard_outlined,
                  size: 48,
                  color: colors.textMuted,
                ),
                const SizedBox(height: 10),
                Text(
                  l10n.refereeDeskEmpty,
                  style: TextStyle(
                    fontSize: 15,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        );

        Widget buildMatchCard(int index) {
          final match = filtered[index];
          final roundLabel = MatchRoundLabel.formatRound(
            match: match,
            allMatches: rawMatches,
            tournament: tournament,
            l10n: l10n,
          );
          final isLivestreaming =
              match.isLive &&
              !match.isCompleted &&
              (livestreams[match.id]?.isLive == true);
          return _RefereeMatchCard(
            match: match,
            roundLabel: roundLabel,
            showStatusBadge:
                activeFilter == _DeskFilter.operating ||
                activeFilter == _DeskFilter.all,
            isLivestreaming: isLivestreaming,
            isOpening: _openingMatchId == match.id,
            onOpenScoreboard: () => _openScoreboard(match),
          );
        }

        if (widget.isEmbedded) {
          return CustomScrollView(
            slivers: [
              ...widget.overlapHandles.map(
                (handle) => SliverOverlapInjector(handle: handle),
              ),
              SliverToBoxAdapter(child: filtersWidget),
              if (filtered.isEmpty)
                SliverFillRemaining(hasScrollBody: false, child: emptyWidget)
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
                  sliver: SliverList.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, index) => buildMatchCard(index),
                  ),
                ),
            ],
          );
        }

        return Column(
          children: [
            filtersWidget,
            Expanded(
              child: filtered.isEmpty
                  ? emptyWidget
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, index) => buildMatchCard(index),
                    ),
            ),
          ],
        );
      },
    );

    if (widget.isEmbedded) {
      return bodyContent;
    }

    return Scaffold(
      backgroundColor: colors.bgDark,
      appBar: AppBar(
        backgroundColor: colors.bgCard,
        surfaceTintColor: Colors.transparent,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.refereeDeskTitle,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
            Text(
              tournament?.name ?? l10n.refereeDeskSubtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: colors.textMuted),
            ),
          ],
        ),
      ),
      body: bodyContent,
    );
  }

  Widget _buildSearchAndFilters({
    required AppColorsExtension colors,
    required AppLocalizations l10n,
    required Tournament? tournament,
    required List<Map<String, dynamic>> divisions,
    required _DeskFilter activeFilter,
    required int operatingCount,
    required int doneCount,
    required int allCount,
    required List<MapEntry<String, String>> courtOptions,
    required bool hasUnassigned,
    required String? effectiveCourtKey,
  }) {
    return Container(
      color: colors.bgCard,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _searchQuery = value),
                  style: TextStyle(fontSize: 14, color: colors.textPrimary),
                  decoration: InputDecoration(
                    hintText: l10n.refereeDeskSearchHint,
                    hintStyle: TextStyle(color: colors.textMuted, fontSize: 13),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      size: 20,
                      color: colors.textMuted,
                    ),
                    suffixIcon: _searchQuery.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          ),
                    isDense: true,
                    filled: true,
                    fillColor: colors.bgDark,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                      borderSide: BorderSide(color: colors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                      borderSide: BorderSide(color: colors.border),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _CourtDropdownButton(
                courtOptions: courtOptions,
                hasUnassigned: hasUnassigned,
                selectedCourtKey: effectiveCourtKey,
                onSelected: (key) => setState(() {
                  _selectedCourtKey = key;
                }),
              ),
            ],
          ),
          if (divisions.length > 1) ...[
            const SizedBox(height: 8),
            DivisionStrip(
              items: [
                for (final d in divisions)
                  if ((d['id']?.toString() ?? '').isNotEmpty)
                    DivisionStripItem(
                      id: d['id'].toString(),
                      name: d['name']?.toString() ?? '',
                    ),
              ],
              selectedId: _selectedDivisionId,
              showAll: true,
              onChanged: (id) {
                setState(() => _selectedDivisionId = id);
                widget.onDivisionChanged?.call(id);
              },
            ),
          ],
          const SizedBox(height: 8),
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _FilterChip(
                  label: '${l10n.refereeDeskFilterOperating} ($operatingCount)',
                  selected: activeFilter == _DeskFilter.operating,
                  accent: AppTheme.primary,
                  onTap: () => setState(() {
                    _filter = _DeskFilter.operating;
                    if (_selectedCourtKey == _unassignedCourtKey) {
                      _selectedCourtKey = null;
                    }
                  }),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: '${l10n.refereeDeskFilterDone} ($doneCount)',
                  selected: activeFilter == _DeskFilter.done,
                  accent: colors.success,
                  onTap: () => setState(() => _filter = _DeskFilter.done),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: '${l10n.refereeDeskFilterAll} ($allCount)',
                  selected: activeFilter == _DeskFilter.all,
                  accent: colors.textSecondary,
                  onTap: () => setState(() => _filter = _DeskFilter.all),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CourtDropdownButton extends StatelessWidget {
  const _CourtDropdownButton({
    required this.courtOptions,
    required this.hasUnassigned,
    required this.selectedCourtKey,
    required this.onSelected,
  });

  final List<MapEntry<String, String>> courtOptions;
  final bool hasUnassigned;
  final String? selectedCourtKey;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;

    final selectedLabel = switch (selectedCourtKey) {
      null => l10n.refereeDeskFilterAll,
      _unassignedCourtKey => l10n.refereeDeskCourtUnassigned,
      final key =>
        courtOptions
                .where((e) => e.key == key)
                .map((e) => e.value)
                .firstOrNull ??
            l10n.refereeDeskFilterAll,
    };
    final isFiltered = selectedCourtKey != null;

    return PopupMenuButton<String>(
      key: const ValueKey('referee-desk-court-dropdown'),
      onSelected: (value) =>
          onSelected(value == _allCourtsMenuValue ? null : value),
      itemBuilder: (context) => [
        _buildMenuItem(
          value: _allCourtsMenuValue,
          label: l10n.refereeDeskFilterAll,
          selected: selectedCourtKey == null,
          colors: colors,
        ),
        for (final court in courtOptions)
          _buildMenuItem(
            value: court.key,
            label: court.value,
            selected: selectedCourtKey == court.key,
            colors: colors,
          ),
        if (hasUnassigned)
          _buildMenuItem(
            value: _unassignedCourtKey,
            label: l10n.refereeDeskCourtUnassigned,
            selected: selectedCourtKey == _unassignedCourtKey,
            colors: colors,
          ),
      ],
      child: Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: isFiltered
              ? AppTheme.primary.withValues(alpha: 0.18)
              : AppTheme.primary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
          border: Border.all(
            color: AppTheme.primary.withValues(alpha: isFiltered ? 1.0 : 0.45),
            width: isFiltered ? 1.6 : 1.2,
          ),
          boxShadow: isFiltered
              ? [
                  BoxShadow(
                    color: AppTheme.primary.withValues(alpha: 0.18),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.stadium_outlined,
              size: 20,
              color: AppTheme.primary,
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 132),
              child: Text(
                selectedLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: isFiltered ? AppTheme.primary : colors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 22,
              color: AppTheme.primary,
            ),
          ],
        ),
      ),
    );
  }

  PopupMenuItem<String> _buildMenuItem({
    required String value,
    required String label,
    required bool selected,
    required AppColorsExtension colors,
  }) {
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: [
          Icon(
            selected ? Icons.check_rounded : Icons.stadium_outlined,
            size: 16,
            color: selected ? AppTheme.primary : colors.textMuted,
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? AppTheme.primary : colors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.14) : colors.bgDark,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? accent : colors.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? accent : colors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _RefereeMatchCard extends StatelessWidget {
  const _RefereeMatchCard({
    required this.match,
    required this.roundLabel,
    required this.showStatusBadge,
    this.isLivestreaming = false,
    required this.isOpening,
    required this.onOpenScoreboard,
  });

  final MatchModel match;
  final String roundLabel;
  final bool showStatusBadge;
  final bool isLivestreaming;
  final bool isOpening;
  final VoidCallback onOpenScoreboard;

  Widget? _buildCourtBadge(AppColorsExtension colors, AppLocalizations l10n) {
    final hasCourt = hasAssignedCourt(match);
    final courtLabel = normalizedCourtName(match) ?? '';
    final slot = match.operationsSlot?.trim().toUpperCase();

    final ({String label, Color color, IconData icon})? badge = switch ((
      hasCourt,
      match.isCompleted,
      slot,
    )) {
      (true, false, 'PREPARED') => (
        label: courtLabel.isNotEmpty
            ? l10n.refereeDeskCourtNext(courtLabel)
            : l10n.refereeDeskCourtNextNoName,
        color: colors.info,
        icon: Icons.schedule_rounded,
      ),
      (true, _, _) when courtLabel.isNotEmpty => (
        label: courtLabel,
        color: AppTheme.primary,
        icon: Icons.stadium_outlined,
      ),
      (false, false, _) => (
        label: l10n.refereeDeskCourtWaiting,
        color: colors.textMuted,
        icon: Icons.hourglass_empty_rounded,
      ),
      _ => null,
    };

    if (badge == null) return null;

    return Container(
      key: ValueKey('referee-desk-court-badge-${match.id}'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: badge.color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: badge.color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(badge.icon, size: 17, color: badge.color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              badge.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: badge.color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final team1 = matchSideLabel(match, 1);
    final team2 = matchSideLabel(match, 2);
    final tennisPoints = match.isLive && !match.isCompleted
        ? readTennisGamePointDisplay(match, isLive: true)
        : null;

    final (statusLabel, statusColor) = match.isCompleted
        ? (l10n.refereeDeskFilterDone, colors.textSecondary)
        : match.isLive
        ? (l10n.refereeDeskFilterLive, colors.success)
        : (l10n.refereeDeskStatusUpcoming, AppTheme.primary);

    final courtBadge = _buildCourtBadge(colors, l10n);
    final isNearEnd = isTennisMatchNearEnd(match);

    final metaParts = <String>[
      if ((match.matchCode ?? '').trim().isNotEmpty) match.matchCode!.trim(),
      if (courtBadge == null && (match.courtName ?? '').trim().isNotEmpty)
        match.courtName!.trim(),
      if (match.scheduledTime != null)
        DateFormatterUtils.formatDateTime(match.scheduledTime!.toLocal()),
    ];

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.bgCard,
        borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
        border: Border.all(
          color: match.isLive && !match.isCompleted
              ? colors.error.withValues(alpha: 0.45)
              : colors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (courtBadge != null ||
              roundLabel.isNotEmpty ||
              showStatusBadge ||
              isNearEnd ||
              isLivestreaming ||
              metaParts.isNotEmpty) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ?courtBadge,
                      if (roundLabel.isNotEmpty)
                        Container(
                          key: ValueKey('referee-desk-round-badge-${match.id}'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: colors.bgDark,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: colors.border),
                          ),
                          child: Text(
                            roundLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: colors.textPrimary,
                            ),
                          ),
                        ),
                      if (isLivestreaming)
                        Container(
                          key: ValueKey('referee-desk-livestream-${match.id}'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: colors.error.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: colors.error.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.videocam_rounded,
                                size: 12,
                                color: colors.error,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                l10n.refereeDeskLivestreamBadge,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: colors.error,
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (isNearEnd)
                        Container(
                          key: ValueKey('referee-desk-near-end-${match.id}'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: colors.warning.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: colors.warning.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.timer_outlined,
                                size: 12,
                                color: colors.warning,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                l10n.tennisNearEndBadge,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: colors.warning,
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (metaParts.isNotEmpty)
                        Text(
                          metaParts.join(' • '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.textMuted,
                          ),
                        ),
                    ],
                  ),
                ),
                if (showStatusBadge) ...[
                  const SizedBox(width: 8),
                  Container(
                    key: ValueKey('referee-desk-status-badge-${match.id}'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      statusLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: statusColor,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
          const SizedBox(height: 8),
          _TeamScoreRow(
            name: team1,
            score: '${match.score1}',
            point: tennisPoints?.team1,
            highlight: match.isCompleted && match.winnerId == match.team1Id,
          ),
          const SizedBox(height: 6),
          _TeamScoreRow(
            name: team2,
            score: '${match.score2}',
            point: tennisPoints?.team2,
            highlight: match.isCompleted && match.winnerId == match.team2Id,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (!match.isCompleted)
                Expanded(
                  child: FilledButton.icon(
                    key: ValueKey('referee-desk-open-${match.id}'),
                    onPressed: isOpening ? null : onOpenScoreboard,
                    icon: isOpening
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.scoreboard_rounded, size: 18),
                    label: Text(
                      isOpening
                          ? l10n.refereeDeskMatchStarting
                          : l10n.refereeDeskOpenScoreboard,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                )
              else
                Expanded(
                  child: OutlinedButton.icon(
                    key: ValueKey('referee-desk-details-${match.id}'),
                    onPressed: isOpening ? null : onOpenScoreboard,
                    icon: const Icon(Icons.visibility_outlined, size: 18),
                    label: Text(l10n.liveMatchDetails),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TeamScoreRow extends StatelessWidget {
  const _TeamScoreRow({
    required this.name,
    required this.score,
    this.point,
    this.highlight = false,
  });

  final String name;
  final String score;
  final String? point;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      children: [
        Expanded(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: highlight ? FontWeight.w700 : FontWeight.w600,
              color: colors.textPrimary,
            ),
          ),
        ),
        if (point != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(5),
            ),
            child: Text(
              point!,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppTheme.primary,
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
        SizedBox(
          width: 28,
          child: Text(
            score,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: highlight ? colors.success : colors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
