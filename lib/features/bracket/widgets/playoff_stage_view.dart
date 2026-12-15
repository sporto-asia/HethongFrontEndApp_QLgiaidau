import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/core/di/repository_providers.dart';
import 'package:app_quanly_giaidau/data/models/match_model.dart';
import 'package:app_quanly_giaidau/domain/entities/playoff_bracket.dart';
import 'package:app_quanly_giaidau/features/bracket/utils/playoff_labels.dart';
import 'package:app_quanly_giaidau/features/bracket/utils/playoff_stage.dart';
import 'package:app_quanly_giaidau/features/bracket/widgets/bracket_card_parts.dart';
import 'package:app_quanly_giaidau/features/bracket/widgets/group_match_sheet.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

typedef PlayoffBracketParams = ({String tournamentId, String? divisionId});

/// Loads and parses the `PLAYOFF_KNOCKOUT` stage for one tournament/division.
/// Returns `null` when no valid Playoff stage is present.
final playoffBracketProvider = FutureProvider.autoDispose
    .family<PlayoffBracket?, PlayoffBracketParams>((ref, params) async {
      final stages = await ref
          .watch(tournamentRepositoryProvider)
          .getDivisionStages(
            params.tournamentId,
            divisionId: params.divisionId ?? '',
          );
      final stage = findPlayoffStage(stages);
      if (stage == null) return null;
      return PlayoffBracket.fromStage(stage);
    });

/// Read-only paged-by-phase view of a `PLAYOFF_KNOCKOUT` bracket.
class PlayoffStageView extends StatefulWidget {
  const PlayoffStageView({
    super.key,
    required this.bracket,
    required this.tournamentId,
    this.canScoreMatch = false,
    this.canEditBracket = false,
  });

  final PlayoffBracket bracket;
  final String tournamentId;
  final bool canScoreMatch;
  final bool canEditBracket;

  /// Returns whether a fixture is finished (`completed` or `BYE`).
  static bool isFixtureFinished(
    PlayoffFixture fixture,
    Map<String, MatchModel> matchesById,
  ) {
    final match = matchesById[fixture.id];
    if (match == null) return false;
    return match.isCompleted || match.isByeMatch;
  }

  /// Picks the first phase whose fixtures are not all finished; if every phase
  /// is finished, returns the last phase index (e.g. Final).
  static int defaultPhaseIndex(
    List<List<PlayoffFixture>> phaseFixtures,
    Map<String, MatchModel> matchesById,
  ) {
    if (phaseFixtures.isEmpty) return 0;
    for (var i = 0; i < phaseFixtures.length; i++) {
      if (phaseFixtures[i].any((f) => !isFixtureFinished(f, matchesById))) {
        return i;
      }
    }
    return phaseFixtures.length - 1;
  }

  @override
  State<PlayoffStageView> createState() => _PlayoffStageViewState();
}

class _PlayoffPhaseGroup {
  const _PlayoffPhaseGroup({
    required this.keyId,
    required this.title,
    this.statusBadge,
    required this.fixtures,
  });

  final String keyId;
  final String title;
  final String? statusBadge;
  final List<PlayoffFixture> fixtures;
}

class _PlayoffStageViewState extends State<PlayoffStageView> {
  static const double _swipeMinVelocity = 180;

  late int _activeIndex;
  bool _userNavigated = false;
  bool _forward = true;

  @override
  void initState() {
    super.initState();
    _activeIndex = _computeDefaultIndex();
  }

  @override
  void didUpdateWidget(PlayoffStageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tournamentId != widget.tournamentId) {
      _userNavigated = false;
      _activeIndex = _computeDefaultIndex();
      return;
    }
    final phaseCount = _extractPhaseFixtureGroups(widget.bracket).length;
    if (!_userNavigated) {
      _activeIndex = _computeDefaultIndex();
    } else if (phaseCount == 0) {
      _activeIndex = 0;
    } else if (_activeIndex >= phaseCount) {
      _activeIndex = phaseCount - 1;
    }
  }

  int _computeDefaultIndex() {
    final matchesById = <String, MatchModel>{
      for (final m in widget.bracket.matches) m.id: m,
    };
    final groups = _extractPhaseFixtureGroups(widget.bracket);
    return PlayoffStageView.defaultPhaseIndex(groups, matchesById);
  }

  ({
    List<PlayoffFixture> opening,
    List<PlayoffFixture> group,
    List<PlayoffFixture> playoff,
    List<int> knockoutRoundsSorted,
    Map<int, List<PlayoffFixture>> knockoutByRound,
  })
  _partitionFixtures(PlayoffBracket bracket) {
    final opening = bracket.fixtures
        .where((f) => f.phase == 'OPENING')
        .toList()
      ..sort((a, b) => a.code.compareTo(b.code));
    final group = bracket.fixtures
        .where((f) => f.phase == 'GROUP')
        .toList()
      ..sort((a, b) => a.code.compareTo(b.code));
    final playoff = bracket.fixtures
        .where((f) => f.phase == 'PLAYOFF')
        .toList()
      ..sort((a, b) => a.position.compareTo(b.position));
    final knockoutByRound = <int, List<PlayoffFixture>>{};
    for (final f in bracket.fixtures.where((f) => f.phase == 'KNOCKOUT')) {
      (knockoutByRound[f.round] ??= <PlayoffFixture>[]).add(f);
    }
    final knockoutRoundsSorted = knockoutByRound.keys.toList()..sort();
    for (final r in knockoutRoundsSorted) {
      knockoutByRound[r]!.sort((a, b) {
        final pos = a.position.compareTo(b.position);
        if (pos != 0) return pos;
        return (a.finalGame ?? 0).compareTo(b.finalGame ?? 0);
      });
    }
    return (
      opening: opening,
      group: group,
      playoff: playoff,
      knockoutRoundsSorted: knockoutRoundsSorted,
      knockoutByRound: knockoutByRound,
    );
  }

  List<List<PlayoffFixture>> _extractPhaseFixtureGroups(
    PlayoffBracket bracket,
  ) {
    final p = _partitionFixtures(bracket);
    return [
      if (p.opening.isNotEmpty) p.opening,
      if (p.group.isNotEmpty) p.group,
      if (p.playoff.isNotEmpty) p.playoff,
      for (final round in p.knockoutRoundsSorted)
        if (p.knockoutByRound[round]!.isNotEmpty) p.knockoutByRound[round]!,
    ];
  }

  List<_PlayoffPhaseGroup> _buildPhases(AppLocalizations l10n) {
    final bracket = widget.bracket;
    final p = _partitionFixtures(bracket);
    return [
      if (p.opening.isNotEmpty)
        _PlayoffPhaseGroup(
          keyId: 'OPENING',
          title: l10n.playoffPhaseOpening,
          fixtures: p.opening,
        ),
      if (p.group.isNotEmpty)
        _PlayoffPhaseGroup(
          keyId: 'GROUP',
          title: l10n.playoffPhaseGroup,
          statusBadge: _groupStatusLabel(l10n, bracket.group?.status),
          fixtures: p.group,
        ),
      if (p.playoff.isNotEmpty)
        _PlayoffPhaseGroup(
          keyId: 'PLAYOFF',
          title: l10n.playoffPhasePlayoff,
          fixtures: p.playoff,
        ),
      for (final round in p.knockoutRoundsSorted)
        if (p.knockoutByRound[round]!.isNotEmpty)
          _PlayoffPhaseGroup(
            keyId: 'KNOCKOUT_$round',
            title: _knockoutRoundTitle(
              l10n,
              round: round,
              totalRounds: bracket.knockoutRounds,
            ),
            fixtures: p.knockoutByRound[round]!,
          ),
    ];
  }

  void _selectPage(int index) {
    setState(() {
      _forward = index >= _activeIndex;
      _activeIndex = index;
      _userNavigated = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final bracket = widget.bracket;

    final matchesById = <String, MatchModel>{
      for (final m in bracket.matches) m.id: m,
    };
    final participantNames = _buildParticipantNameMap(bracket.matches);
    final phases = _buildPhases(l10n);
    final active = phases.isEmpty ? 0 : _activeIndex.clamp(0, phases.length - 1);
    final finalResult = bracket.finalResult;
    final showFinalOnCurrentPage =
        finalResult != null &&
        finalResult.hasAny &&
        (phases.isEmpty || active == phases.length - 1);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.canEditBracket)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 14,
                    color: colors.textMuted,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      l10n.playoffOrganizerWebHint,
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (phases.length > 1) ...[
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragEnd: (details) {
                final velocity = details.primaryVelocity ?? 0;
                if (velocity <= -_swipeMinVelocity &&
                    active < phases.length - 1) {
                  _selectPage(active + 1);
                } else if (velocity >= _swipeMinVelocity && active > 0) {
                  _selectPage(active - 1);
                }
              },
              child: _PlayoffPhaseStepper(
                label: phases[active].title,
                position: '${active + 1}/${phases.length}',
                onPrev: active > 0 ? () => _selectPage(active - 1) : null,
                onNext: active < phases.length - 1
                    ? () => _selectPage(active + 1)
                    : null,
              ),
            ),
            const SizedBox(height: 6),
          ],
          if (phases.isNotEmpty)
            AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) {
                final beginOffset = _forward
                    ? const Offset(0.06, 0)
                    : const Offset(-0.06, 0);
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: beginOffset,
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                );
              },
              child: _PhaseSection(
                key: ValueKey(phases[active].keyId),
                title: phases[active].title,
                statusBadge: phases[active].statusBadge,
                fixtures: phases[active].fixtures,
                bracket: bracket,
                matchesById: matchesById,
                tournamentId: widget.tournamentId,
                canScoreMatch: widget.canScoreMatch,
              ),
            ),
          if (showFinalOnCurrentPage)
            _FinalResultsSection(
              finalResult: finalResult,
              participantNames: participantNames,
            ),
        ],
      ),
    );
  }

  String _knockoutRoundTitle(
    AppLocalizations l10n, {
    required int round,
    required int totalRounds,
  }) {
    if (round == totalRounds) return l10n.playoffPhaseFinal;
    if (totalRounds >= 2 && round == totalRounds - 1) {
      return l10n.playoffPhaseSemifinal;
    }
    if (totalRounds >= 3 && round == totalRounds - 2) {
      return l10n.playoffPhaseQuarterfinal;
    }
    return l10n.playoffPhaseRound(round);
  }

  String? _groupStatusLabel(AppLocalizations l10n, String? status) {
    switch (status) {
      case 'WAITING':
        return l10n.playoffGroupStatusWaiting;
      case 'TIED':
        return l10n.playoffGroupStatusTied;
      case 'RANKED':
        return l10n.playoffGroupStatusRanked;
      default:
        return null;
    }
  }

  Map<String, String> _buildParticipantNameMap(List<MatchModel> matches) {
    final map = <String, String>{};
    for (final m in matches) {
      if (m.team1Id.isNotEmpty && m.team1Name.isNotEmpty) {
        map[m.team1Id] = m.team1Name;
      }
      if (m.team2Id.isNotEmpty && m.team2Name.isNotEmpty) {
        map[m.team2Id] = m.team2Name;
      }
    }
    return map;
  }
}

class _PlayoffPhaseStepper extends StatelessWidget {
  const _PlayoffPhaseStepper({
    required this.label,
    required this.position,
    required this.onPrev,
    required this.onNext,
  });

  final String label;
  final String position;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    Widget arrow(
      IconData icon,
      String tooltip,
      VoidCallback? onTap, {
      required Key key,
    }) => IconButton(
      key: key,
      iconSize: 20,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      tooltip: tooltip,
      onPressed: onTap,
      icon: Icon(
        icon,
        color: onTap == null
            ? colors.textMuted.withValues(alpha: 0.3)
            : AppTheme.primary,
      ),
    );
    return Row(
      children: [
        arrow(
          Icons.chevron_left_rounded,
          l10n.playoff_prevRound,
          onPrev,
          key: const ValueKey('playoff-stage-prev'),
        ),
        Expanded(
          child: Text(
            '$label · $position',
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: AppTheme.primary,
            ),
          ),
        ),
        arrow(
          Icons.chevron_right_rounded,
          l10n.playoff_nextRound,
          onNext,
          key: const ValueKey('playoff-stage-next'),
        ),
      ],
    );
  }
}

class _PhaseSection extends StatelessWidget {
  const _PhaseSection({
    super.key,
    required this.title,
    this.statusBadge,
    required this.fixtures,
    required this.bracket,
    required this.matchesById,
    required this.tournamentId,
    required this.canScoreMatch,
  });

  final String title;
  final String? statusBadge;
  final List<PlayoffFixture> fixtures;
  final PlayoffBracket bracket;
  final Map<String, MatchModel> matchesById;
  final String tournamentId;
  final bool canScoreMatch;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: colors.textPrimary,
                ),
              ),
              if (statusBadge != null) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: colors.bgSurface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: colors.border),
                    ),
                    child: Text(
                      statusBadge!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          for (final fixture in fixtures) ...[
            _PlayoffMatchCard(
              fixture: fixture,
              label: playoffMatchLabel(
                fixture,
                knockoutRounds: bracket.knockoutRounds,
                finalBestOf: bracket.finalBestOf,
              ),
              match: matchesById[fixture.id],
              tournamentId: tournamentId,
              canScoreMatch: canScoreMatch,
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class _PlayoffMatchCard extends StatelessWidget {
  const _PlayoffMatchCard({
    required this.fixture,
    required this.label,
    required this.match,
    required this.tournamentId,
    required this.canScoreMatch,
  });

  final PlayoffFixture fixture;
  final String label;
  final MatchModel? match;
  final String tournamentId;
  final bool canScoreMatch;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final effectiveMatch =
        match ??
        MatchModel(
          id: fixture.id,
          tournamentId: tournamentId,
          round: fixture.round,
          matchNumber: fixture.code,
          bracketPosition: BracketPosition(
            round: fixture.round,
            position: fixture.position,
          ),
          status: 'scheduled',
          updatedAt: DateTime.fromMillisecondsSinceEpoch(0),
        );
    final source1 = playoffSourceLabel(fixture.sources[0].label);
    final source2 = playoffSourceLabel(fixture.sources[1].label);

    final court = (effectiveMatch.courtName ?? '').trim();
    final time = effectiveMatch.scheduledTime;
    final timeText = time == null
        ? ''
        : DateFormat('HH:mm dd/MM').format(time.toLocal());

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: match == null
          ? null
          : () => showGroupMatchSheet(
              context,
              match: match!,
              tournamentId: tournamentId,
              title: label,
              canScore: canScoreMatch,
            ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: colors.bgCard,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: colors.border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: label,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: colors.textPrimary,
                          ),
                        ),
                        if (court.isNotEmpty)
                          TextSpan(
                            text: ' · $court',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: colors.textMuted,
                            ),
                          ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (effectiveMatch.isLive)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: colors.error.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'LIVE',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: colors.error,
                      ),
                    ),
                  ),
                if (timeText.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Text(
                    timeText,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: colors.textMuted,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            BracketSideRow(
              match: effectiveMatch,
              side: 1,
              placeholder: _SourceLabelText(source1),
            ),
            const SizedBox(height: 4),
            BracketSideRow(
              match: effectiveMatch,
              side: 2,
              placeholder: _SourceLabelText(source2),
            ),
          ],
        ),
      ),
    );
  }
}

class _SourceLabelText extends StatelessWidget {
  const _SourceLabelText(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        color: context.colors.textMuted,
      ),
    );
  }
}

class _FinalResultsSection extends StatelessWidget {
  const _FinalResultsSection({
    required this.finalResult,
    required this.participantNames,
  });

  final PlayoffFinalResult finalResult;
  final Map<String, String> participantNames;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;

    String resolve(String id) => participantNames[id] ?? id;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.bgCard,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.playoffFinalResultsTitle,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          if (finalResult.winnerId != null)
            _podiumRow(
              context,
              rank: l10n.playoffChampionLabel,
              name: resolve(finalResult.winnerId!),
              color: const Color(0xFFF59E0B),
            ),
          if (finalResult.runnerUpId != null)
            _podiumRow(
              context,
              rank: l10n.playoffRunnerUpLabel,
              name: resolve(finalResult.runnerUpId!),
              color: colors.textSecondary,
            ),
          for (final bronzeId in finalResult.bronzeIds)
            _podiumRow(
              context,
              rank: l10n.playoffBronzeLabel,
              name: resolve(bronzeId),
              color: const Color(0xFFB45309),
            ),
        ],
      ),
    );
  }

  Widget _podiumRow(
    BuildContext context, {
    required String rank,
    required String name,
    required Color color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            child: Text(
              rank,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: context.colors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
