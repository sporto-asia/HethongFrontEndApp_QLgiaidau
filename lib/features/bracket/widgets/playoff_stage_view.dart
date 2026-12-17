import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/core/di/repository_providers.dart';
import 'package:app_quanly_giaidau/data/models/match_model.dart';
import 'package:app_quanly_giaidau/data/models/match_recording_catalog_model.dart';
import 'package:app_quanly_giaidau/domain/entities/playoff_bracket.dart';
import 'package:app_quanly_giaidau/features/bracket/utils/playoff_labels.dart';
import 'package:app_quanly_giaidau/features/bracket/utils/playoff_stage.dart';
import 'package:app_quanly_giaidau/features/bracket/widgets/bracket_card_parts.dart';
import 'package:app_quanly_giaidau/features/bracket/widgets/group_match_sheet.dart';
import 'package:app_quanly_giaidau/features/bracket/widgets/playoff_group_card.dart';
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
    this.livestreams = const {},
    this.onConfirmGroup,
  });

  final PlayoffBracket bracket;
  final String tournamentId;
  final bool canScoreMatch;
  final bool canEditBracket;
  final Map<String, MatchLivestreamSummary> livestreams;

  /// Organizer only: settles an absolutely tied group (`groupIndex` 1-based).
  final Future<void> Function(
    String method,
    List<String> order,
    int groupIndex,
  )?
  onConfirmGroup;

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
    required this.fixtures,
    this.withGroups = false,
  });

  final String keyId;
  final String title;
  final List<PlayoffFixture> fixtures;

  /// The opening page also carries the group cards (Web: below the opening
  /// column), which replace the GROUP match cards.
  final bool withGroups;
}

class _PlayoffStageViewState extends State<PlayoffStageView> {
  static const double _swipeMinVelocity = 180;

  late int _activeIndex;
  bool _userNavigated = false;
  bool _forward = true;
  final Map<int, GlobalKey> _groupKeys = {};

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
    final opening = bracket.fixtures.where((f) => f.phase == 'OPENING').toList()
      ..sort((a, b) => a.code.compareTo(b.code));
    final group = bracket.fixtures.where((f) => f.phase == 'GROUP').toList()
      ..sort((a, b) => a.code.compareTo(b.code));
    final playoff = bracket.fixtures.where((f) => f.phase == 'PLAYOFF').toList()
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
      if (p.opening.isNotEmpty || p.group.isNotEmpty)
        [...p.opening, ...p.group],
      if (p.playoff.isNotEmpty) p.playoff,
      for (final round in p.knockoutRoundsSorted)
        if (p.knockoutByRound[round]!.isNotEmpty) p.knockoutByRound[round]!,
    ];
  }

  List<_PlayoffPhaseGroup> _buildPhases(AppLocalizations l10n) {
    final bracket = widget.bracket;
    final p = _partitionFixtures(bracket);
    return [
      if (p.opening.isNotEmpty || p.group.isNotEmpty)
        _PlayoffPhaseGroup(
          keyId: 'OPENING',
          title: l10n.bang3Opening,
          fixtures: p.opening,
          withGroups: p.group.isNotEmpty,
        ),
      if (p.playoff.isNotEmpty)
        _PlayoffPhaseGroup(
          keyId: 'PLAYOFF',
          title: 'PLAYOFF',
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

  /// Chip on a target match: back to the opening page, then scroll the
  /// group card into view.
  void _showGroup(int index) {
    _selectPage(0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _groupKeys[index]?.currentContext;
      if (target == null || !target.mounted) return;
      Scrollable.ensureVisible(
        target,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    });
  }

  /// Where each rank of group [index] goes, from the first fixture that takes
  /// it (the second final game repeats the first).
  Map<int, PlayoffGroupAdvance> _groupAdvance(
    AppLocalizations l10n,
    int index,
  ) {
    final result = <int, PlayoffGroupAdvance>{};
    for (final f in widget.bracket.fixtures) {
      if ((f.finalGame ?? 1) != 1) continue;
      for (final s in f.sources) {
        final rank = s.rank;
        if (s.kind != 'GROUP_RANK' || rank == null) continue;
        if ((s.group ?? 1) != index || result.containsKey(rank)) continue;
        result[rank] = f.phase == 'PLAYOFF'
            ? (toPlayoff: true, label: l10n.bang3AdvancePlayoff)
            : (
                toPlayoff: false,
                label: l10n.bang3AdvanceTo(
                  _knockoutRoundTitle(
                    l10n,
                    round: f.round,
                    totalRounds: widget.bracket.knockoutRounds,
                  ),
                ),
              );
      }
    }
    return result;
  }

  List<Widget> _groupCards(
    BuildContext context,
    AppLocalizations l10n,
    Map<String, String> names,
  ) {
    final bracket = widget.bracket;
    final sets = bracket.groupSets();
    final multi = sets.length > 1;
    final confirm = widget.onConfirmGroup;
    return [
      for (final set in sets)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: PlayoffGroupCard(
            key: _groupKeys.putIfAbsent(set.index, GlobalKey.new),
            bracket: bracket,
            groupSet: set,
            group:
                bracket.groups.where((g) => g.index == set.index).firstOrNull ??
                PlayoffGroupState(
                  status: 'WAITING',
                  order: const [],
                  index: set.index,
                ),
            title: multi
                ? l10n.bang3GroupNumbered(set.index)
                : l10n.bang3GroupLink,
            names: names,
            advance: _groupAdvance(l10n, set.index),
            onMatchTap: (match) {
              final fixture = set.fixtures.firstWhere((f) => f.id == match.id);
              showGroupMatchSheet(
                context,
                match: match,
                tournamentId: widget.tournamentId,
                title: playoffMatchLabel(
                  fixture,
                  knockoutRounds: bracket.knockoutRounds,
                  finalBestOf: bracket.finalBestOf,
                ),
                canScore: widget.canScoreMatch,
              );
            },
            rankLabels: [
              for (final rank in const [1, 2])
                playoffGroupRankLabel(
                  rank: rank,
                  group: set.index,
                  openingCount: bracket.fixtures
                      .where((f) => f.phase == 'OPENING')
                      .length,
                ),
            ],
            onConfirmTie: confirm == null
                ? null
                : (method, order) => confirm(method, order, set.index),
          ),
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
    final active = phases.isEmpty
        ? 0
        : _activeIndex.clamp(0, phases.length - 1);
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
                      style: TextStyle(fontSize: 12, color: colors.textMuted),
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
              child: BracketRoundStepper(
                label: phases[active].title,
                position: '${active + 1}/${phases.length}',
                prevTooltip: l10n.playoff_prevRound,
                nextTooltip: l10n.playoff_nextRound,
                prevKey: const ValueKey('playoff-stage-prev'),
                nextKey: const ValueKey('playoff-stage-next'),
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
                fixtures: phases[active].fixtures,
                groupCards: phases[active].withGroups
                    ? _groupCards(context, l10n, participantNames)
                    : const [],
                multiGroup: bracket.groupSets().length > 1,
                onShowGroup: _showGroup,
                bracket: bracket,
                matchesById: matchesById,
                tournamentId: widget.tournamentId,
                canScoreMatch: widget.canScoreMatch,
                livestreams: widget.livestreams,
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
    return l10n.playoffPhaseRound(round + 1);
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

class _PhaseSection extends StatelessWidget {
  const _PhaseSection({
    super.key,
    required this.title,
    required this.fixtures,
    required this.bracket,
    required this.matchesById,
    required this.tournamentId,
    required this.canScoreMatch,
    this.livestreams = const {},
    this.groupCards = const [],
    this.multiGroup = false,
    this.onShowGroup,
  });

  final String title;
  final List<PlayoffFixture> fixtures;
  final List<Widget> groupCards;
  final bool multiGroup;
  final ValueChanged<int>? onShowGroup;
  final PlayoffBracket bracket;
  final Map<String, MatchModel> matchesById;
  final String tournamentId;
  final bool canScoreMatch;
  final Map<String, MatchLivestreamSummary> livestreams;

  /// Web `layoutPlayoffBracket`: an opening winner or a group rank that skips
  /// the first knockout round is LUCKY (seeded brackets only).
  bool _isLucky(PlayoffSource source) {
    if (bracket.seedingPolicy == null || !source.bypass.contains('KNOCKOUT')) {
      return false;
    }
    if (source.kind == 'GROUP_RANK') return true;
    final from = bracket.fixtures
        .where((f) => f.id == source.matchId)
        .firstOrNull;
    return source.kind == 'WINNER' && from?.phase == 'OPENING';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: colors.textPrimary,
            ),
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
              isStreaming:
                  livestreams[matchesById[fixture.id]?.id]?.isLive == true,
              groupIndexes: {
                for (final s in fixture.sources)
                  if (s.kind == 'GROUP_RANK') s.group ?? 1,
              }.toList(),
              multiGroup: multiGroup,
              onShowGroup: onShowGroup,
              openingCount: bracket.fixtures
                  .where((f) => f.phase == 'OPENING')
                  .length,
              lucky: [for (final s in fixture.sources) _isLucky(s)],
            ),
            const SizedBox(height: 8),
          ],
          ...groupCards,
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
    this.isStreaming = false,
    this.groupIndexes = const [],
    this.multiGroup = false,
    this.onShowGroup,
    this.openingCount = 0,
    this.lucky = const [false, false],
  });

  final PlayoffFixture fixture;
  final String label;
  final MatchModel? match;
  final String tournamentId;
  final bool canScoreMatch;
  final bool isStreaming;

  /// Groups feeding this match ("Bảng k" chips in the header).
  final List<int> groupIndexes;
  final bool multiGroup;
  final ValueChanged<int>? onShowGroup;

  /// OPENING fixtures in the bracket; group ranks are numbered after them.
  final int openingCount;

  /// Per side: the slot skips the first knockout round (LUCKY chip).
  final List<bool> lucky;

  String _slotLabel(PlayoffSource source) {
    final rank = source.rank;
    if (source.kind == 'GROUP_RANK' && rank != null) {
      return playoffGroupRankLabel(
        rank: rank,
        group: source.group ?? 1,
        openingCount: openingCount,
      );
    }
    return playoffSourceLabel(source.label);
  }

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
    final source1 = _slotLabel(fixture.sources[0]);
    final source2 = _slotLabel(fixture.sources[1]);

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
        decoration: bracketMatchCardDecoration(
          context,
          isLive: effectiveMatch.isLive,
          isStreaming: isStreaming,
          radius: 10,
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
                if (onShowGroup != null)
                  for (final index in groupIndexes)
                    _GroupChip(
                      index: index,
                      multiGroup: multiGroup,
                      onTap: () => onShowGroup!(index),
                    ),
                if (isStreaming)
                  const BracketMatchStreamBadge(compact: true)
                else if (effectiveMatch.isLive)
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
              placeholder: _SourceLabelText(source1, lucky: lucky[0]),
              badge: lucky[0] ? const _LuckyTag() : null,
            ),
            const SizedBox(height: 4),
            BracketSideRow(
              match: effectiveMatch,
              side: 2,
              placeholder: _SourceLabelText(source2, lucky: lucky[1]),
              badge: lucky[1] ? const _LuckyTag() : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _SourceLabelText extends StatelessWidget {
  const _SourceLabelText(this.label, {this.lucky = false});

  final String label;
  final bool lucky;

  @override
  Widget build(BuildContext context) {
    if (lucky) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: _SourceLabelText(label)),
          const _LuckyTag(),
        ],
      );
    }
    // The right padding keeps the italic overhang of the last glyph inside
    // the clip box ("L10" was cut to "L1C" on Web).
    return Padding(
      padding: const EdgeInsets.only(right: 3),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          fontStyle: FontStyle.italic,
          color: context.colors.textMuted,
        ),
      ),
    );
  }
}

/// Amber "LUCKY" tag (Web `playoffLucky`).
class _LuckyTag extends StatelessWidget {
  const _LuckyTag();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 4),
    child: Text(
      AppLocalizations.of(context)!.bang3Lucky,
      softWrap: false,
      style: const TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.4,
        color: Color(0xFFF59E0B),
      ),
    ),
  );
}

/// "Bảng k" link in a target match header; sits beside the match code so it
/// never covers the score column.
class _GroupChip extends StatelessWidget {
  const _GroupChip({
    required this.index,
    required this.multiGroup,
    required this.onTap,
  });

  final int index;
  final bool multiGroup;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final text = multiGroup
        ? l10n.bang3GroupNumbered(index)
        : l10n.bang3GroupLink;
    final label = multiGroup
        ? l10n.bang3GroupViewNumbered(index)
        : l10n.bang3ViewGroup;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
            decoration: BoxDecoration(
              color: context.colors.bgCard,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: context.colors.border),
            ),
            child: Text(
              text,
              softWrap: false,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.primary,
              ),
            ),
          ),
        ),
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
