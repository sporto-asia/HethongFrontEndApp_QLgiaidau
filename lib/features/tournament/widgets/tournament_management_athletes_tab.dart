import 'package:app_quanly_giaidau/core/dialogs/popup_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/core/di/di.dart';
import 'package:app_quanly_giaidau/core/participants/match_side_players.dart';
import 'package:app_quanly_giaidau/core/services/roster_template_service.dart';
import 'package:app_quanly_giaidau/core/utils/upcoming_match_sort.dart';
import 'package:app_quanly_giaidau/data/models/match_model.dart';
import 'package:app_quanly_giaidau/domain/entities/organizer_ops.dart';
import 'package:app_quanly_giaidau/domain/entities/pairing.dart';
import 'package:app_quanly_giaidau/domain/entities/tournament.dart';
import 'package:app_quanly_giaidau/features/organizer_ops/screens/add_athlete_sheet.dart';
import 'package:app_quanly_giaidau/features/organizer_ops/screens/mock_participants_sheet.dart';
import 'package:app_quanly_giaidau/features/organizer_ops/screens/roster_import_sheet.dart';
import 'package:app_quanly_giaidau/features/tournament/screens/tournament_management_people_section.dart';
import 'package:app_quanly_giaidau/features/tournament/screens/tournament_management_widgets.dart';
import 'package:app_quanly_giaidau/features/tournament/widgets/division_strip.dart';
import 'package:app_quanly_giaidau/features/tournament/widgets/lavish_kit.dart';
import 'package:app_quanly_giaidau/features/tournament/widgets/pair_move_sheet.dart';
import 'package:app_quanly_giaidau/features/tournament/widgets/pairing_sheet.dart';
import 'package:app_quanly_giaidau/features/tournament/widgets/pairing_strategy_picker.dart';
import 'package:app_quanly_giaidau/features/tournament/widgets/wildcard_sheet.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:app_quanly_giaidau/providers/query_providers.dart';
import 'package:app_quanly_giaidau/providers/step_summary_provider.dart';
import 'package:app_quanly_giaidau/features/tournament/widgets/tournament_bone_loading.dart';

/// Tab VĐV của hub quản lý: chọn nội dung thi đấu bằng `DivisionStrip` dùng
/// chung, bên dưới là danh sách đội của nội dung đó (kèm duyệt/từ chối đăng ký
/// chờ) và nút thêm VĐV.
class TournamentManagementAthletesTab extends ConsumerStatefulWidget {
  const TournamentManagementAthletesTab({
    super.key,
    required this.tournament,
    this.selectedDivisionId,
    this.onDivisionChanged,
    this.readOnly = false,
  });

  final Tournament tournament;

  /// View only (referee): names, teams and check-in state, no write action.
  final bool readOnly;

  /// Nội dung do host chọn (hub dùng chung một lựa chọn cho các tab); null thì
  /// tab tự giữ lựa chọn, mặc định nội dung đầu tiên.
  final String? selectedDivisionId;
  final ValueChanged<String>? onDivisionChanged;

  @override
  ConsumerState<TournamentManagementAthletesTab> createState() =>
      _TournamentManagementAthletesTabState();
}

class _TournamentManagementAthletesTabState
    extends ConsumerState<TournamentManagementAthletesTab> {
  static const _switchDuration = Duration(milliseconds: 180);

  late Future<List<OrganizerOpsParticipant>> _participantsFuture;
  String? _chosenDivisionId;

  /// Check-in flips reported by the rows, so the header count stays in step.
  final Map<String, bool> _presence = {};
  bool _autoPairing = false;

  @override
  void initState() {
    super.initState();
    _participantsFuture = _load();
  }

  Future<List<OrganizerOpsParticipant>> _load() => ref
      .read(tournamentRepositoryProvider)
      .getOrganizerParticipants(widget.tournament.id);

  void _reload() => setState(() {
    _presence.clear();
    _participantsFuture = _load();
  });

  void _select(String? divisionId) {
    if (divisionId == null) return;
    setState(() => _chosenDivisionId = divisionId);
    widget.onDivisionChanged?.call(divisionId);
  }

  /// Host choice first, then the user's own, then the first division; a choice
  /// that is no longer in the tournament falls through.
  TournamentDivision? _activeDivision(List<TournamentDivision> divisions) {
    for (final id in [widget.selectedDivisionId, _chosenDivisionId]) {
      final match = divisions.where((division) => division.id == id);
      if (match.isNotEmpty) return match.first;
    }
    return divisions.isEmpty ? null : divisions.first;
  }

  Future<void> _addAthlete(
    TournamentDivision division,
    List<OrganizerOpsParticipant> participants,
  ) async {
    // Phí theo nội dung chỉ có ở tournamentDivisionsProvider; không truyền
    // null vì sheet dùng nó để hiển thị và tính lệ phí.
    final raw = await ref.read(
      tournamentDivisionsProvider(widget.tournament.id).future,
    );
    final match = raw.where((item) => item['id']?.toString() == division.id);
    final json = match.isEmpty ? const <String, dynamic>{} : match.first;
    double? fee(String key) => json[key] is num
        ? (json[key] as num).toDouble()
        : double.tryParse(json[key]?.toString() ?? '');
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      isDismissible: true,
      enableDrag: false,
      builder: (_) => AddAthleteSheet(
        tournament: widget.tournament,
        divisionId: division.id,
        divisionName: division.name,
        divisionMatchType: division.matchType,
        divisionEntryFee: fee('entryFee'),
        effectiveEntryFee: fee('effectiveEntryFee'),
        participants: participants,
        onRefresh: () async {
          if (!mounted) return;
          ref.invalidate(tournamentDivisionsProvider(widget.tournament.id));
          _reload();
        },
      ),
    );
  }

  Future<void> _importRoster(TournamentDivision division) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      enableDrag: false,
      builder: (_) => RosterImportSheet(
        tournament: widget.tournament,
        defaultDivision: division,
        onRefresh: () async {
          if (!mounted) return;
          ref.invalidate(tournamentDivisionsProvider(widget.tournament.id));
          _reload();
        },
      ),
    );
  }

  /// Sheet sinh VĐV ảo của hạng mục (task 3.4); chọn sẵn hạng mục đang mở.
  Future<void> _openMockParticipants(TournamentDivision division) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      enableDrag: false,
      builder: (_) => MockParticipantsSheet(
        tournamentId: widget.tournament.id,
        divisions: widget.tournament.divisions,
        initialDivisionId: division.id,
        onRefresh: () async {
          if (!mounted) return;
          ref.invalidate(tournamentDivisionsProvider(widget.tournament.id));
          _reload();
        },
      ),
    );
  }

  /// Sheet gán suất đặc cách của hạng mục (task 3.5).
  Future<void> _openWildcard(TournamentDivision division) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      enableDrag: false,
      builder: (_) => WildcardSheet(
        tournamentId: widget.tournament.id,
        divisions: widget.tournament.divisions,
        initialDivisionId: division.id,
        onRefresh: () async {
          if (!mounted) return;
          ref.invalidate(tournamentDivisionsProvider(widget.tournament.id));
          _reload();
        },
      ),
    );
  }

  /// Sheet ghép cặp của hạng mục đôi (task 3.6/3.7); Web chỉ hiện nút ghép
  /// khi giải có nội dung đôi nên App hiện theo từng hạng mục đôi.
  Future<void> _openPairing(TournamentDivision division) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      enableDrag: false,
      builder: (_) => PairingSheet(
        tournamentId: widget.tournament.id,
        divisionId: division.id,
        divisionName: division.name,
        onRefresh: () async {
          if (!mounted) return;
          ref.invalidate(tournamentDivisionsProvider(widget.tournament.id));
          _reload();
        },
      ),
    );
  }

  /// Đổi VĐV giữa các cặp / gỡ VĐV khỏi cặp của hạng mục đôi.
  Future<void> _openPairMove(TournamentDivision division) async {
    await PairMoveSheet.show(
      context,
      tournamentId: widget.tournament.id,
      divisionId: division.id,
      onRefresh: () async {
        if (!mounted) return;
        ref.invalidate(tournamentDivisionsProvider(widget.tournament.id));
        _reload();
      },
    );
  }

  /// "Tự ghép": pick one of the three strategies, confirm, then one POST for
  /// the open division only. Double taps are ignored while it runs.
  Future<void> _autoPair(TournamentDivision division) async {
    if (_autoPairing) return;
    final strategy = await showPopupDialog<PairingStrategy>(
      context: context,
      builder: (_) => const _AutoPairDialog(),
    );
    if (strategy == null || !mounted || _autoPairing) return;
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() => _autoPairing = true);
    try {
      final result = await ref
          .read(tournamentManagementRepositoryProvider)
          .pairGenerate(
            widget.tournament.id,
            strategy: strategy,
            divisionId: division.id,
          );
      if (!mounted) return;
      ref.invalidate(tournamentDivisionsProvider(widget.tournament.id));
      _reload();
      final text = result.pairedCount == 0
          ? l10n.pairingNoPairsFormed
          : result.unpairedCount > 0
          ? l10n.pairingSuccessWithUnpaired(
              result.pairedCount,
              result.unpairedCount,
            )
          : l10n.pairingSuccess(result.pairedCount);
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text)));
    } catch (_) {
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.pairingActionFailed)));
    } finally {
      if (mounted) setState(() => _autoPairing = false);
    }
  }

  /// Tải file mẫu xlsx đúng ngôn ngữ đang dùng. Lỗi hiện thông báo thay vì văng ra ngoài.
  Future<void> _downloadTemplate() async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      await shareRosterTemplate(
        locale: Localizations.localeOf(context).languageCode,
      );
    } catch (_) {
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(l10n.rosterImportTemplateFailed)),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final divisions = widget.tournament.divisions;
    return FutureBuilder<List<OrganizerOpsParticipant>>(
      future: _participantsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox(height: 240, child: BoneListLoading());
        }
        if (snapshot.hasError) {
          return SizedBox(
            height: 320,
            child: TournamentManagementError(
              error: snapshot.error,
              onRetry: _reload,
            ),
          );
        }
        final participants = snapshot.data ?? const <OrganizerOpsParticipant>[];
        final active = _activeDivision(divisions);
        final duration = MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : _switchDuration;
        return Padding(
          padding: const EdgeInsets.only(bottom: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DivisionStrip(
                keyPrefix: 'athlete-division',
                items: [
                  for (final division in divisions)
                    DivisionStripItem(
                      id: division.id,
                      name: division.name,
                      count: participants
                          .where((item) => item.divisionId == division.id)
                          .length,
                      capacity: (division.maxParticipants ?? 0) > 0
                          ? division.maxParticipants
                          : null,
                    ),
                ],
                selectedId: active?.id,
                onChanged: _select,
              ),
              AnimatedSwitcher(
                duration: duration,
                child: active == null
                    ? const SizedBox.shrink()
                    : _DivisionBody(
                        key: ValueKey('athlete-division-body-${active.id}'),
                        division: active,
                        participants: participants
                            .where((item) => item.divisionId == active.id)
                            .toList(growable: false),
                        tournament: widget.tournament,
                        onAddAthlete: (list) => _addAthlete(active, list),
                        onImportExcel: () => _importRoster(active),
                        onDownloadTemplate: _downloadTemplate,
                        onOpenMockParticipants: () =>
                            _openMockParticipants(active),
                        onOpenWildcard: () => _openWildcard(active),
                        onOpenPairing: () => _openPairing(active),
                        onAutoPair: () => _autoPair(active),
                        onOpenPairMove: () => _openPairMove(active),
                        presence: _presence,
                        onPresenceChanged: (id, present) =>
                            setState(() => _presence[id] = present),
                        readOnly: widget.readOnly,
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Body of the chosen division: attendance summary, the action boxes and the
/// teams (with pending approvals).
class _DivisionBody extends StatelessWidget {
  const _DivisionBody({
    super.key,
    required this.division,
    required this.participants,
    required this.tournament,
    required this.onAddAthlete,
    required this.onImportExcel,
    required this.onDownloadTemplate,
    required this.onOpenMockParticipants,
    required this.onOpenWildcard,
    required this.onOpenPairing,
    required this.onAutoPair,
    required this.onOpenPairMove,
    required this.presence,
    required this.onPresenceChanged,
    required this.readOnly,
  });

  final TournamentDivision division;
  final List<OrganizerOpsParticipant> participants;
  final Tournament tournament;
  final void Function(List<OrganizerOpsParticipant>) onAddAthlete;
  final VoidCallback onImportExcel;
  final VoidCallback onDownloadTemplate;
  final VoidCallback onOpenMockParticipants;
  final VoidCallback onOpenWildcard;
  final VoidCallback onOpenPairing;
  final VoidCallback onAutoPair;
  final VoidCallback onOpenPairMove;
  final Map<String, bool> presence;
  final void Function(String participantId, bool present) onPresenceChanged;
  final bool readOnly;

  bool _isPending(OrganizerOpsParticipant item) => const {
    'PENDING',
    'PENDING_APPROVAL',
  }.contains(item.teamStatus.toUpperCase());

  @override
  Widget build(BuildContext context) {
    final pending = participants.where(_isPending).length;
    final waitingPartner = participants
        .where((item) => item.teamStatus.toUpperCase() == 'PENDING_PARTNER')
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CheckInSummaryCard(
          tournamentId: tournament.id,
          divisionId: division.id,
          participants: participants,
          presence: presence,
          pendingCount: pending,
          readOnly: readOnly,
          onPresenceChanged: onPresenceChanged,
        ),
        if (!readOnly)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
            child: _CollapsibleAthleteActions(
              waitingPartner: waitingPartner,
              child: _AthleteActionRow(
                showPairing: division.isDoubles,
                waitingPartner: waitingPartner,
                onImportExcel: onImportExcel,
                onOpenPairing: onOpenPairing,
                onAutoPair: onAutoPair,
                onOpenPairMove: onOpenPairMove,
                onAddAthlete: () => onAddAthlete(participants),
                onDownloadTemplate: onDownloadTemplate,
                onOpenWildcard: onOpenWildcard,
                onOpenMockParticipants: onOpenMockParticipants,
              ),
            ),
          ),
        TournamentManagementPeopleSection(
          tournament: tournament,
          showRegistration: true,
          divisionId: division.id,
          divisionName: division.name,
          embedded: true,
          readOnly: readOnly,
          onPresenceChanged: onPresenceChanged,
          // Như web: nội dung đôi hoặc môn đồng đội (teamSize).
          pairFormat:
              tournament.teamSize != null ||
              const {
                'DOUBLES',
                'MIXED_DOUBLES',
              }.contains(division.matchType.toUpperCase()),
        ),
      ],
    );
  }
}

/// Design 2b: one row of equal boxes, icon above a one-line label; the main
/// action (add athlete) is filled and the rarely used ones sit in the more box.
class _AthleteActionRow extends StatelessWidget {
  const _AthleteActionRow({
    required this.showPairing,
    required this.waitingPartner,
    required this.onImportExcel,
    required this.onOpenPairing,
    required this.onAutoPair,
    required this.onOpenPairMove,
    required this.onAddAthlete,
    required this.onDownloadTemplate,
    required this.onOpenWildcard,
    required this.onOpenMockParticipants,
  });

  /// Pairing (manual + auto) only applies to doubles divisions.
  final bool showPairing;

  /// Athletes still waiting for a partner (badge on the pairing box).
  final int waitingPartner;
  final VoidCallback onImportExcel;
  final VoidCallback onOpenPairing;
  final VoidCallback onAutoPair;
  final VoidCallback onOpenPairMove;
  final VoidCallback onAddAthlete;
  final VoidCallback onDownloadTemplate;
  final VoidCallback onOpenWildcard;
  final VoidCallback onOpenMockParticipants;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    const gap = SizedBox(width: 4);
    return Row(
      children: [
        Expanded(
          child: _ActionBox(
            boxKey: const ValueKey('athletes-import-excel'),
            icon: Icons.upload_file_rounded,
            label: l10n.rosterImportOpen,
            onTap: onImportExcel,
          ),
        ),
        if (showPairing) ...[
          gap,
          Expanded(
            child: _ActionBox(
              boxKey: const ValueKey('athletes-pairing'),
              icon: Icons.handshake_rounded,
              label: l10n.pairingOpen,
              onTap: onOpenPairing,
              badge: waitingPartner,
            ),
          ),
          gap,
          Expanded(
            child: _ActionBox(
              boxKey: const ValueKey('athletes-auto-pair'),
              icon: Icons.shuffle_rounded,
              label: l10n.athletesAutoPair,
              onTap: onAutoPair,
            ),
          ),
        ],
        gap,
        Expanded(
          child: _ActionBox(
            icon: Icons.person_add_alt_1_rounded,
            label: l10n.opsAddAthlete,
            onTap: onAddAthlete,
            primary: true,
          ),
        ),
        gap,
        Expanded(
          child: PopupMenuButton<String>(
            key: const ValueKey('athletes-more'),
            padding: EdgeInsets.zero,
            tooltip: l10n.club_moreOptions,
            onSelected: (value) => switch (value) {
              'pairMove' => onOpenPairMove(),
              'wildcard' => onOpenWildcard(),
              'template' => onDownloadTemplate(),
              _ => onOpenMockParticipants(),
            },
            itemBuilder: (_) => [
              if (showPairing)
                PopupMenuItem(
                  key: const ValueKey('athletes-pair-move'),
                  value: 'pairMove',
                  child: Text(l10n.pairMoveOpen),
                ),
              PopupMenuItem(
                key: const ValueKey('athletes-wildcard'),
                value: 'wildcard',
                child: Text(l10n.wildcardOpen),
              ),
              PopupMenuItem(
                key: const ValueKey('athletes-download-template'),
                value: 'template',
                child: Text(l10n.rosterImportDownloadTemplate),
              ),
              PopupMenuItem(
                key: const ValueKey('athletes-mock-data'),
                value: 'mock',
                child: Text(l10n.mockParticipantsOpen),
              ),
            ],
            child: _ActionBoxFace(
              icon: Icons.more_vert,
              label: l10n.manageSettingsOtherSection,
            ),
          ),
        ),
      ],
    );
  }
}

class _ActionBox extends StatelessWidget {
  const _ActionBox({
    required this.icon,
    required this.label,
    required this.onTap,
    this.boxKey,
    this.primary = false,
    this.badge,
  });

  final Key? boxKey;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;

  /// Small count in the top-right corner (null: none).
  final int? badge;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: boxKey,
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: _ActionBoxFace(
        icon: icon,
        label: label,
        primary: primary,
        badge: badge,
      ),
    );
  }
}

class _ActionBoxFace extends StatelessWidget {
  const _ActionBoxFace({
    required this.icon,
    required this.label,
    this.primary = false,
    this.badge,
  });

  final IconData icon;
  final String label;
  final bool primary;
  final int? badge;

  @override
  Widget build(BuildContext context) {
    final colors = LavishColors.of(context);
    final fg = primary ? Colors.white : colors.text;
    return Container(
      height: 46,
      decoration: BoxDecoration(
        color: primary ? LavishColors.accent : colors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: primary ? LavishColors.accent : colors.chipLine,
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: primary ? Colors.white : LavishColors.accent,
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
          if (badge != null)
            Positioned(
              top: 2,
              right: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFE0ECFF),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$badge',
                  style: const TextStyle(
                    fontSize: 9,
                    height: 14 / 9,
                    fontWeight: FontWeight.w700,
                    color: LavishColors.accent,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Three-way strategy choice for "Tự ghép"; pops the chosen strategy only when
/// the organizer confirms. Labels only, no instructions.
class _AutoPairDialog extends StatefulWidget {
  const _AutoPairDialog();

  @override
  State<_AutoPairDialog> createState() => _AutoPairDialogState();
}

class _AutoPairDialogState extends State<_AutoPairDialog> {
  PairingStrategy _strategy = PairingStrategy.random;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final c = LavishColors.of(context);
    return AlertDialog(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      actionsPadding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      title: Text(
        l10n.pairingAutoTitle,
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w800,
          color: c.text,
        ),
      ),
      content: SingleChildScrollView(
        child: PairingStrategyPicker(
          keyPrefix: 'auto-pair-strategy',
          value: _strategy,
          onChanged: (value) => setState(() => _strategy = value),
        ),
      ),
      actions: [
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 44,
                child: LavishButton(
                  buttonKey: const ValueKey('auto-pair-cancel'),
                  kind: LavishButtonKind.outline,
                  label: l10n.commonCancel,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SizedBox(
                height: 44,
                child: LavishButton(
                  buttonKey: const ValueKey('auto-pair-confirm'),
                  label: l10n.pairingRandomConfirmAction,
                  onPressed: () => Navigator.of(context).pop(_strategy),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _CheckInSummaryCard extends ConsumerStatefulWidget {
  const _CheckInSummaryCard({
    required this.tournamentId,
    required this.divisionId,
    required this.participants,
    required this.presence,
    required this.pendingCount,
    required this.readOnly,
    required this.onPresenceChanged,
  });

  final String tournamentId;
  final String divisionId;
  final List<OrganizerOpsParticipant> participants;
  final Map<String, bool> presence;
  final int pendingCount;
  final bool readOnly;
  final void Function(String participantId, bool present) onPresenceChanged;

  @override
  ConsumerState<_CheckInSummaryCard> createState() =>
      _CheckInSummaryCardState();
}

class _CheckInSummaryCardState extends ConsumerState<_CheckInSummaryCard> {
  String? _selectedCourt;
  final Set<String> _busyIds = {};

  Future<void> _toggleCheckIn(OrganizerOpsParticipant participant) async {
    if (widget.readOnly || _busyIds.contains(participant.id)) return;
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final current = widget.presence[participant.id] ?? participant.isPresent;
    final next = !current;
    setState(() => _busyIds.add(participant.id));
    widget.onPresenceChanged(participant.id, next);
    try {
      await ref
          .read(tournamentManagementRepositoryProvider)
          .setParticipantPresent(widget.tournamentId, participant.id, next);
      if (!mounted) return;
      ref.invalidate(organizerParticipantsProvider(widget.tournamentId));
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              next ? l10n.athletePresenceMarked : l10n.athletePresenceCleared,
            ),
          ),
        );
    } catch (_) {
      if (!mounted) return;
      widget.onPresenceChanged(participant.id, current);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.athletePresenceFailed)));
    } finally {
      if (mounted) setState(() => _busyIds.remove(participant.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final count = widget.participants.length;
    final present = widget.participants
        .where((item) => widget.presence[item.id] ?? item.isPresent)
        .length;
    final absent = (count - present).clamp(0, count);
    final progress = count > 0 ? present / count : 0.0;

    final matchesAsync = ref.watch(
      managedMatchesWithDivisionProvider((
        tournamentId: widget.tournamentId,
        divisionId: widget.divisionId,
      )),
    );
    final matches = matchesAsync.value ?? const <MatchModel>[];
    final upcomingByCourt = <String, MatchModel>{};
    final upcomingMatches =
        matches
            .where(
              (m) =>
                  !m.isCompleted &&
                  !m.isBye &&
                  (normalizedCourtName(m) ?? '').isNotEmpty,
            )
            .toList()
          ..sort(compareUpcomingRefereeMatches);
    for (final m in upcomingMatches) {
      final court = normalizedCourtName(m)!;
      upcomingByCourt.putIfAbsent(court, () => m);
    }
    final courtNames = upcomingByCourt.keys.toList()
      ..sort(compareNaturalCourtNames);
    final activeCourt =
        _selectedCourt != null && upcomingByCourt.containsKey(_selectedCourt)
        ? _selectedCourt
        : (courtNames.isNotEmpty ? courtNames.first : null);
    final activeMatch = activeCourt != null
        ? upcomingByCourt[activeCourt]
        : null;

    final byId = <String, OrganizerOpsParticipant>{
      for (final p in widget.participants) p.id: p,
    };

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.bgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color:
                      (absent > 0 ? colors.warning : colors.success).withValues(
                        alpha: 0.14,
                      ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  absent > 0
                      ? l10n.checkInRemainingAbsent(absent)
                      : l10n.checkInAllPresent,
                  style: TextStyle(
                    color: absent > 0 ? colors.warning : colors.success,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                '${l10n.athletesPresentCount} $present/$count',
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (widget.pendingCount > 0) ...[
                const SizedBox(width: 8),
                Tooltip(
                  message: l10n.tournamentManagementPendingApplications,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: colors.warning.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${widget.pendingCount}',
                      style: TextStyle(
                        color: colors.warning,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 5,
              backgroundColor: colors.bgDark,
              valueColor: AlwaysStoppedAnimation<Color>(
                absent == 0 && count > 0 ? colors.success : AppTheme.primary,
              ),
            ),
          ),
          if (courtNames.isNotEmpty && activeMatch != null) ...[
            const SizedBox(height: 10),
            Text(
              l10n.checkInUpcomingByCourtTitle,
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 30,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: courtNames.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (context, index) {
                  final court = courtNames[index];
                  final selected = court == activeCourt;
                  return ChoiceChip(
                    label: Text(court),
                    selected: selected,
                    visualDensity: VisualDensity.compact,
                    labelStyle: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: selected ? Colors.white : colors.textPrimary,
                    ),
                    selectedColor: AppTheme.primary,
                    onSelected: (_) => setState(() => _selectedCourt = court),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colors.bgDark,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: colors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.sports_tennis_rounded,
                        size: 14,
                        color: AppTheme.primary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '$activeCourt · ${(activeMatch.matchCode ?? '').isNotEmpty ? activeMatch.matchCode : '#${activeMatch.matchNumber}'}',
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: (activeMatch.isLive
                                  ? colors.error
                                  : AppTheme.primary)
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          activeMatch.isLive
                              ? l10n.refereeDeskFilterLive
                              : l10n.refereeDeskFilterUpcoming,
                          style: TextStyle(
                            color: activeMatch.isLive
                                ? colors.error
                                : AppTheme.primary,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _CourtSideCheckInRow(
                    label: matchSideLabel(activeMatch, 1),
                    participant: byId[activeMatch.team1Id],
                    presence: widget.presence,
                    busy: _busyIds.contains(activeMatch.team1Id),
                    readOnly: widget.readOnly,
                    onToggle: _toggleCheckIn,
                  ),
                  const SizedBox(height: 6),
                  _CourtSideCheckInRow(
                    label: matchSideLabel(activeMatch, 2),
                    participant: byId[activeMatch.team2Id],
                    presence: widget.presence,
                    busy: _busyIds.contains(activeMatch.team2Id),
                    readOnly: widget.readOnly,
                    onToggle: _toggleCheckIn,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CourtSideCheckInRow extends StatelessWidget {
  const _CourtSideCheckInRow({
    required this.label,
    required this.participant,
    required this.presence,
    required this.busy,
    required this.readOnly,
    required this.onToggle,
  });

  final String label;
  final OrganizerOpsParticipant? participant;
  final Map<String, bool> presence;
  final bool busy;
  final bool readOnly;
  final Future<void> Function(OrganizerOpsParticipant) onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final p = participant;
    final isPresent = p != null && (presence[p.id] ?? p.isPresent);
    return Row(
      children: [
        Icon(
          isPresent ? Icons.check_circle_rounded : Icons.schedule_rounded,
          size: 16,
          color: isPresent ? colors.success : colors.warning,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label.isNotEmpty ? label : 'TBD',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (p != null)
          TextButton.icon(
            onPressed: (readOnly || busy) ? null : () => onToggle(p),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              minimumSize: const Size(0, 28),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              backgroundColor:
                  (isPresent ? colors.success : AppTheme.primary).withValues(
                    alpha: 0.12,
                  ),
              foregroundColor: isPresent ? colors.success : AppTheme.primary,
            ),
            icon: busy
                ? const SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    isPresent ? Icons.done_rounded : Icons.how_to_reg_rounded,
                    size: 14,
                  ),
            label: Text(
              isPresent
                  ? l10n.checkInReadyShort
                  : l10n.participantDetailCheckIn,
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
            ),
          ),
      ],
    );
  }
}

class _CollapsibleAthleteActions extends StatefulWidget {
  const _CollapsibleAthleteActions({
    required this.waitingPartner,
    required this.child,
  });

  final int waitingPartner;
  final Widget child;

  @override
  State<_CollapsibleAthleteActions> createState() =>
      _CollapsibleAthleteActionsState();
}

class _CollapsibleAthleteActionsState
    extends State<_CollapsibleAthleteActions> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          key: const ValueKey('athletes-actions-toggle'),
          onTap: () => setState(() => _expanded = !_expanded),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: colors.bgCard,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: colors.border),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.tune_rounded,
                  size: 16,
                  color: colors.textSecondary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.checkInManageAthletesToggle,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                if (widget.waitingPartner > 0) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${widget.waitingPartner}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Icon(
                  _expanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: colors.textSecondary,
                ),
              ],
            ),
          ),
        ),
        if (_expanded) ...[
          const SizedBox(height: 6),
          widget.child,
        ],
      ],
    );
  }
}
