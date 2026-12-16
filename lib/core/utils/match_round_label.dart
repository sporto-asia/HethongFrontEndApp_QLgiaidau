import 'dart:math' as math;
import 'dart:ui';
import 'package:app_quanly_giaidau/core/utils/match_code.dart';
import 'package:app_quanly_giaidau/data/models/match_model.dart';
import 'package:app_quanly_giaidau/domain/entities/tournament.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';

class MatchRoundLabel {
  const MatchRoundLabel._();

  static const Set<int> knockoutRoundSizes = {2, 4, 8, 16, 32, 64, 128};

  /// Tên vòng loại trực tiếp có [matches] trận: vi "Vòng 1/8", en "Round of 16".
  static String roundOfMatches(AppLocalizations l10n, int matches) =>
      l10n.matchTableRoundOf(matches, matches * 2);

  static String _normalize(String? text) =>
      (text ?? '').trim().toUpperCase().replaceAll(RegExp(r'[\s-]+'), '_');

  static bool isGroupOrRoundRobin(MatchModel match, [String? bracketType]) {
    final stageType = _normalize(match.stageType);
    final stageName = _normalize(match.stageName);
    final groupName = _normalize(match.groupName);
    final branch = _normalize(match.bracketPosition.bracket);
    final format = _normalize(
      bracketType ?? match.tournamentConfig?['bracketType']?.toString(),
    );

    if (stageType == 'SWISS') return false;
    if (stageType == 'ROUND_ROBIN' ||
        stageType == 'GROUP_STAGE' ||
        format == 'ROUND_ROBIN') {
      return true;
    }
    if (stageType == 'SINGLE_ELIMINATION' ||
        stageType == 'DOUBLE_ELIMINATION' ||
        stageType == 'KNOCKOUT' ||
        stageType == 'PLAYOFF' ||
        stageType == 'PLAYOFF_KNOCKOUT') {
      return false;
    }
    if (branch == 'GROUP' ||
        branch == 'GROUPS' ||
        branch == 'GROUP_STAGE' ||
        branch == 'ROUND_ROBIN') {
      return true;
    }
    if (stageName.contains('GROUP') ||
        stageName.contains('VONG_BANG') ||
        stageName.contains('BẢNG')) {
      return true;
    }
    if (stageName.contains('KNOCKOUT') ||
        stageName.contains('PLAYOFF') ||
        stageName.contains('ELIMINATION') ||
        stageName.contains('MAIN')) {
      return false;
    }
    if (groupName.isNotEmpty &&
        !groupName.contains('KNOCKOUT') &&
        !groupName.contains('PLAYOFF') &&
        !groupName.contains('WINNERS') &&
        !groupName.contains('LOSERS') &&
        !groupName.contains('GRAND') &&
        !groupName.contains('MAIN') &&
        !groupName.contains('BRACKET')) {
      return true;
    }
    return false;
  }

  static String knockoutRoundName(
    int round,
    int totalRounds, {
    AppLocalizations? l10n,
    bool short = false,
  }) {
    final strings =
        l10n ?? lookupAppLocalizations(PlatformDispatcher.instance.locale);
    final fromEnd = totalRounds - round;
    if (fromEnd <= 0) return strings.matchTableRoundFinal;
    if (fromEnd == 1) return strings.matchTableRoundSemifinal;
    if (fromEnd == 2) return strings.matchTableRoundQuarterfinal;
    if (fromEnd >= 3 && fromEnd <= 7) {
      // Vòng có 2^fromEnd trận = "Vòng 1/2^fromEnd" (16 VĐV → Vòng 1/8), như web.
      return roundOfMatches(strings, 1 << fromEnd);
    }
    return strings.matchTableRoundQualifying;
  }

  static String groupOrRoundRobinName(
    MatchModel match, {
    AppLocalizations? l10n,
    bool short = false,
  }) {
    final strings =
        l10n ?? lookupAppLocalizations(PlatformDispatcher.instance.locale);
    final groupName = match.groupName?.trim();
    if (groupName != null && groupName.isNotEmpty) {
      final normGroup = _normalize(groupName);
      if (!normGroup.contains('DEFAULT') &&
          !normGroup.contains('CHUNG') &&
          !normGroup.contains('VONG_BANG') &&
          !normGroup.contains('MAIN') &&
          !normGroup.contains('BRACKET')) {
        // Như Web (`match-round-label.ts`): "Bảng B • Lượt 1"; thẻ hẹp "Bảng B".
        final display = groupDisplayName(groupName, l10n: strings);
        if (short) return display;
        return strings.matchRoundGroupLeg(display, match.leg ?? 1);
      }
    }
    final title = strings.bracketView_groupStage;
    if (short || match.leg == null || match.leg! <= 1) {
      return title;
    }
    return strings.crossTableLegTitle(match.leg ?? 1, title);
  }

  static final RegExp _groupLetter = RegExp(
    r'^(?:bảng|group)?\s*([a-z0-9]+)$',
    caseSensitive: false,
  );

  /// Tên bảng chỉ là ký hiệu ("B", "Bảng b", "Group B") thành "Bảng B"; tên
  /// khác giữ nguyên.
  static String groupDisplayName(String groupName, {AppLocalizations? l10n}) {
    final strings =
        l10n ?? lookupAppLocalizations(PlatformDispatcher.instance.locale);
    final letter = _groupLetter.firstMatch(groupName.trim())?.group(1);
    if (letter == null) return groupName.trim();
    return strings.matchRoundGroupPrefix(letter.toUpperCase());
  }

  static String formatStageOrGroupName(String? raw, {AppLocalizations? l10n}) {
    if (raw == null || raw.trim().isEmpty) return '';
    final trimmed = raw.trim();
    final upper = trimmed.toUpperCase();
    final strings =
        l10n ?? lookupAppLocalizations(PlatformDispatcher.instance.locale);

    if (upper == 'MAIN BRACKET' ||
        upper == 'MAIN' ||
        upper == 'WINNERS BRACKET' ||
        upper == 'WINNERS') {
      return strings.bracketView_winners;
    }
    if (upper == 'LOSERS BRACKET' || upper == 'LOSERS') {
      return strings.bracketView_losers;
    }
    if (upper == 'ELIMINATION STAGE' ||
        upper == 'KNOCKOUT STAGE' ||
        upper == 'KNOCKOUT') {
      return strings.bracketView_knockoutStage;
    }
    if (upper == 'GROUP STAGE') {
      return strings.bracketView_groupStage;
    }
    return trimmed;
  }

  static String doubleUpperHeader(int fromEnd, {AppLocalizations? l10n}) {
    final strings =
        l10n ?? lookupAppLocalizations(PlatformDispatcher.instance.locale);
    if (fromEnd <= 0) return strings.matchRoundWinnersFinal;
    if (fromEnd == 1) return strings.matchRoundWinnersSemifinal;
    if (fromEnd == 2) return strings.matchRoundWinnersQuarterfinal;
    if (fromEnd >= 3 && fromEnd <= 6) {
      return strings.matchRoundWinnersRoundOf(1 << (fromEnd + 1));
    }
    return strings.matchRoundWinnersQualifying;
  }

  static String doubleLowerHeader(
    int fromEnd,
    int displayRound, {
    AppLocalizations? l10n,
  }) {
    final strings =
        l10n ?? lookupAppLocalizations(PlatformDispatcher.instance.locale);
    if (fromEnd <= 0) return strings.matchRoundLosersFinal;
    if (fromEnd == 1) return strings.matchRoundLosersSemifinal;
    return strings.matchRoundLosersRound(displayRound);
  }

  /// Primary round label formatter. Set [includeMatchCode] to false for overlays.
  static String formatRound({
    required MatchModel match,
    List<MatchModel>? allMatches,
    Tournament? tournament,
    int? bracketSize,
    bool short = false,
    bool includeBranch = true,
    bool includeMatchCode = true,
    AppLocalizations? l10n,
  }) {
    final strings =
        l10n ?? lookupAppLocalizations(PlatformDispatcher.instance.locale);
    final division = _findDivision(tournament, match.divisionId);
    final bracketType =
        (division?.bracketType?.trim().isNotEmpty == true
            ? division!.bracketType
            : null) ??
        (tournament?.bracketType.trim().isNotEmpty == true
            ? tournament!.bracketType
            : null) ??
        (tournament?.format.trim().isNotEmpty == true
            ? tournament!.format
            : null) ??
        match.tournamentConfig?['bracketType']?.toString() ??
        '';

    var branch = _normalize(match.bracketPosition.bracket);
    if (branch == 'MAIN') branch = 'WINNERS';
    final matchCode = includeMatchCode ? matchCodeOrNull(match) : null;
    String appendMatchCode(String label) =>
        matchCode == null || label.contains('#$matchCode')
        ? label
        : '$label - #$matchCode';

    final roundKind = _normalize(match.roundKind);
    final serverRoundName = match.roundName?.trim();

    // 1. Grand Finals / Third Place (Double Elimination / Playoff)
    if (roundKind == 'GRAND_FINAL' ||
        branch == 'GRAND_FINALS' ||
        branch == 'GRAND_FINAL' ||
        branch == 'FINAL') {
      return appendMatchCode(short ? 'CK Tổng' : strings.matchRoundGrandFinal);
    }
    if (roundKind == 'GRAND_FINAL_RESET' || branch == 'GRAND_FINAL_RESET') {
      return appendMatchCode(
        short ? 'CK Tổng 2' : strings.matchRoundGrandFinalReset,
      );
    }
    if (roundKind == 'THIRD_PLACE' || branch == 'THIRD_PLACE') {
      final label = (serverRoundName != null && serverRoundName.isNotEmpty)
          ? serverRoundName
          : strings.resultsTab_thirdPlace;
      return appendMatchCode(label);
    }

    // 1b. Playoff phases (Opening, Three-team round robin, Playoff) matching Web
    if (branch == 'PLAYOFF_OPENING') {
      return appendMatchCode(strings.playoffPhaseRound(1));
    }
    if (branch == 'PLAYOFF_GROUP') {
      return appendMatchCode(strings.playoffThreeTeamRoundRobin);
    }
    if (branch == 'PLAYOFF_PLAYOFF') {
      return appendMatchCode('PLAYOFF');
    }
    if (branch == 'PLAYOFF' &&
        _labelFromServerRound(match, roundKind, strings, short).isEmpty) {
      final label = (serverRoundName != null && serverRoundName.isNotEmpty)
          ? serverRoundName
          : 'PLAYOFF';
      return appendMatchCode(label);
    }

    // 2. Swiss: plain "Round N", never knockout names.
    if (roundKind == 'SWISS' || _normalize(match.stageType) == 'SWISS') {
      return appendMatchCode(strings.swissRoundLabel(match.round));
    }

    // 3. Group stage / Round robin
    if (roundKind == 'GROUP' || isGroupOrRoundRobin(match, bracketType)) {
      final hasGroupName = match.groupName?.trim().isNotEmpty == true;
      if (!hasGroupName &&
          serverRoundName != null &&
          serverRoundName.isNotEmpty) {
        return appendMatchCode(serverRoundName);
      }
      return appendMatchCode(
        groupOrRoundRobinName(match, l10n: strings, short: short),
      );
    }

    // 4. Knockout rounds resolution
    String baseLabel = _labelFromServerRound(match, roundKind, strings, short);

    // Step A: Resolution by counting matches of the same round in allMatches list
    if (baseLabel.isEmpty && allMatches != null && allMatches.isNotEmpty) {
      final matchDivisionId = match.divisionId?.trim() ?? '';
      bool sameDivision(MatchModel m) =>
          matchDivisionId.isEmpty ||
          (m.divisionId?.trim() ?? '') == matchDivisionId;

      if (branch != 'PLAYOFF_KNOCKOUT') {
        final sameRoundMatches = allMatches
            .where(
              (m) =>
                  sameDivision(m) &&
                  m.round == match.round &&
                  _normalize(m.bracketPosition.bracket) == branch &&
                  _normalize(m.stageName) == _normalize(match.stageName),
            )
            .toList();

        if (sameRoundMatches.isNotEmpty) {
          final slotCount = sameRoundMatches.length * 2;
          if (slotCount == 2) {
            baseLabel = strings.matchTableRoundFinal;
          } else if (slotCount == 4) {
            baseLabel = strings.matchTableRoundSemifinal;
          } else if (slotCount == 8) {
            baseLabel = strings.matchTableRoundQuarterfinal;
          } else if (knockoutRoundSizes.contains(slotCount)) {
            baseLabel = roundOfMatches(strings, sameRoundMatches.length);
          }
        }
      }

      if (baseLabel.isEmpty) {
        final stageMatches = allMatches
            .where(
              (m) =>
                  sameDivision(m) &&
                  _normalize(m.bracketPosition.bracket) == branch &&
                  _normalize(m.stageName) == _normalize(match.stageName),
            )
            .toList();
        final maxRound = stageMatches
            .map((m) => m.round)
            .fold(match.round, math.max);
        final fromEnd = maxRound - match.round;
        if (fromEnd <= 0) {
          baseLabel = strings.matchTableRoundFinal;
        } else if (fromEnd == 1) {
          baseLabel = strings.matchTableRoundSemifinal;
        } else if (fromEnd == 2) {
          baseLabel = strings.matchTableRoundQuarterfinal;
        } else if (branch == 'PLAYOFF_KNOCKOUT') {
          baseLabel = strings.playoffPhaseRound(match.round);
        } else if (fromEnd >= 3 && fromEnd <= 7) {
          baseLabel = roundOfMatches(strings, 1 << fromEnd);
        }
      }
    }

    // Step B: Explicit bracketSize or match-level tournamentConfig.bracketSize
    if (baseLabel.isEmpty) {
      final explicitSize =
          bracketSize ??
          (match.tournamentConfig?['bracketSize'] as num?)?.toInt() ??
          _playoffKnockoutSize(division);
      baseLabel = _labelFromBracketSize(explicitSize, match.round, strings);
    }

    // Step C: Fallback from stageName text (more specific than tournament cap)
    if (baseLabel.isEmpty) {
      final stageName = (match.stageName ?? '').toLowerCase();
      if (stageName.contains('chung kết') || stageName.contains('final')) {
        baseLabel = strings.matchTableRoundFinal;
      } else if (stageName.contains('bán kết') ||
          stageName.contains('semifinal')) {
        baseLabel = strings.matchTableRoundSemifinal;
      } else if (stageName.contains('tứ kết') ||
          stageName.contains('quarterfinal')) {
        baseLabel = strings.matchTableRoundQuarterfinal;
      } else if (stageName.contains('1/16') || stageName.contains('vòng 16')) {
        baseLabel = roundOfMatches(strings, 16);
      } else if (stageName.contains('1/32') || stageName.contains('vòng 32')) {
        baseLabel = roundOfMatches(strings, 32);
      } else if (stageName.contains('1/64') || stageName.contains('vòng 64')) {
        baseLabel = roundOfMatches(strings, 64);
      } else if (stageName.contains('1/128') ||
          stageName.contains('vòng 128')) {
        baseLabel = roundOfMatches(strings, 128);
      }
    }

    // Step C2: Division / tournament participant cap (skip for hybrid
    // group+knockout because maxTeams reflects group stage, not knockout).
    if (baseLabel.isEmpty && !_isHybridBracket(bracketType)) {
      final capSize = division?.maxParticipants ?? tournament?.maxTeams;
      baseLabel = _labelFromBracketSize(capSize, match.round, strings);
    }

    // Step C3: Backend-computed roundName fallback if still unresolved
    if (baseLabel.isEmpty &&
        serverRoundName != null &&
        serverRoundName.isNotEmpty) {
      return appendMatchCode(serverRoundName);
    }

    // Step D: Generic fallback
    if (baseLabel.isEmpty) {
      if (match.round > 0) {
        baseLabel = strings.matchTableRound(match.round);
      } else if (match.matchNumber > 0) {
        baseLabel = matchCode == null
            ? 'Trận ${match.matchNumber}'
            : '#$matchCode';
      } else {
        baseLabel = strings.matchTableRoundQualifying;
      }
    }

    // Wrap branch
    if (includeBranch && branch == 'LOSERS') {
      return appendMatchCode(
        short ? '$baseLabel (NT)' : 'Nhánh thua • $baseLabel',
      );
    }

    return appendMatchCode(baseLabel);
  }

  static String forMatch({
    required MatchModel match,
    required String bracketType,
    int? totalRounds,
    bool includeBranch = true,
    AppLocalizations? l10n,
  }) {
    return formatRound(
      match: match,
      bracketSize: totalRounds != null ? (1 << totalRounds) : null,
      includeBranch: includeBranch,
      l10n: l10n,
    );
  }

  static String _labelFromServerRound(
    MatchModel match,
    String roundKind,
    AppLocalizations strings,
    bool short,
  ) {
    if (roundKind == 'FINAL') return strings.matchTableRoundFinal;
    if (roundKind == 'SEMIFINAL') return strings.matchTableRoundSemifinal;
    if (roundKind == 'QUARTERFINAL') return strings.matchTableRoundQuarterfinal;
    if (roundKind == 'ROUND_OF' &&
        match.roundSize != null &&
        match.roundSize! >= 2) {
      return roundOfMatches(strings, match.roundSize! ~/ 2);
    }
    final totalRounds = match.totalRounds;
    if (totalRounds != null && totalRounds > 0 && match.round > 0) {
      return knockoutRoundName(
        match.round,
        totalRounds,
        l10n: strings,
        short: short,
      );
    }
    return '';
  }

  static TournamentDivision? _findDivision(
    Tournament? tournament,
    String? divisionId,
  ) {
    final id = divisionId?.trim();
    if (tournament == null || id == null || id.isEmpty) return null;
    for (final division in tournament.divisions) {
      if (division.id == id) return division;
    }
    return null;
  }

  static int? _playoffKnockoutSize(TournamentDivision? division) {
    final playoff = division?.roundConfig?['playoff'];
    if (playoff is Map) {
      return (playoff['knockoutSize'] as num?)?.toInt();
    }
    return null;
  }

  static bool _isHybridBracket(String bracketType) {
    final norm = _normalize(bracketType);
    return norm.contains('HYBRID') ||
        norm.contains('GROUP_KNOCKOUT') ||
        norm.contains('GROUP_STAGE_KNOCKOUT');
  }

  static String _labelFromBracketSize(
    int? size,
    int round,
    AppLocalizations strings,
  ) {
    if (size == null || size < 2) return '';
    final normalizedSize = 1 << ((math.log(size) / math.log(2)).ceil());
    final slots = normalizedSize ~/ (1 << math.max(0, round - 1));
    if (slots == 2) return strings.matchTableRoundFinal;
    if (slots == 4) return strings.matchTableRoundSemifinal;
    if (slots == 8) return strings.matchTableRoundQuarterfinal;
    if (knockoutRoundSizes.contains(slots)) {
      return roundOfMatches(strings, slots ~/ 2);
    }
    return '';
  }
}
