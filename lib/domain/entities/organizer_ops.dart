import 'package:app_quanly_giaidau/core/participants/participant_display.dart';

class OrganizerOpsMember {
  const OrganizerOpsMember({
    this.id,
    required this.userId,
    required this.fullName,
    this.avatarUrl,
    this.role,
    this.isMock = false,
    this.email,
    this.phoneNumber,
    this.isPresent,
  });

  final String? id;
  final String userId;
  final String fullName;
  final String? avatarUrl;
  final String? role;
  final bool isMock;

  /// Chỉ màn quản lý BTC mới thấy email/SĐT thành viên (DTO organizer).
  final String? email;
  final String? phoneNumber;
  final bool? isPresent;

  OrganizerOpsMember copyWith({Object? isPresent = _memberSentinel}) {
    return OrganizerOpsMember(
      id: id,
      userId: userId,
      fullName: fullName,
      avatarUrl: avatarUrl,
      role: role,
      isMock: isMock,
      email: email,
      phoneNumber: phoneNumber,
      isPresent: identical(isPresent, _memberSentinel)
          ? this.isPresent
          : isPresent as bool?,
    );
  }

  factory OrganizerOpsMember.fromJson(Map<String, dynamic> json) {
    return OrganizerOpsMember(
      id: _textOrNull(json['id']),
      userId:
          (json['userId'] ?? json['user_id'] ?? json['id'])?.toString() ?? '',
      fullName:
          (json['fullName'] ?? json['full_name'] ?? json['name'])?.toString() ??
          'Vận động viên',
      avatarUrl: (json['avatarUrl'] ?? json['avatar_url'])?.toString(),
      role: json['role']?.toString(),
      isMock: json['isMock'] == true || json['is_mock'] == true,
      email: _textOrNull(json['email']),
      phoneNumber: _textOrNull(json['phoneNumber'] ?? json['phone_number']),
      isPresent: json['isPresent'] is bool ? json['isPresent'] as bool : null,
    );
  }
}

const Object _memberSentinel = Object();

class OrganizerOpsParticipant {
  const OrganizerOpsParticipant({
    required this.id,
    this.teamName = '',
    required this.teamStatus,
    required this.isPaid,
    required this.members,
    this.players = const [],
    this.registeredByUserId,
    this.footballTeamId,
    this.divisionId,
    this.seed,
    this.entryFee,
    this.registeredAt,
    this.customResponses = const {},
    this.canUnpair = false,
    this.canOrganizerEdit = false,
    this.rosterLockedAt,
    this.isWildcard = false,
    this.isPresent = false,
    this.guestPresences = const [],
    this.teamInviteToken,
    this.payment,
  });

  final String id;
  final String teamName;
  final String teamStatus;
  final bool isPaid;
  final List<OrganizerOpsMember> members;
  final List<ParticipantPlayer> players;
  final String? registeredByUserId;
  final String? divisionId;
  final String? footballTeamId;
  final int? seed;
  final double? entryFee;
  final DateTime? registeredAt;

  /// Câu trả lời form đăng ký + dữ liệu BTC nhập (ghi chú nằm ở `notes`).
  final Map<String, dynamic> customResponses;

  /// BTC tách được cặp này (server quyết định: cặp do BTC ghép/nhập, đang
  /// COMPLETE/PENDING_APPROVAL và giữ đủ 2 VĐV).
  final bool canUnpair;

  /// BTC sửa được hồ sơ do BTC tạo (liên hệ từng thành viên khách).
  final bool canOrganizerEdit;

  final DateTime? rosterLockedAt;
  final bool isWildcard;

  /// Organizer's day-of-event check-in mark (a note only, gates nothing).
  final bool isPresent;
  final List<bool?> guestPresences;
  final String? teamInviteToken;

  /// Thanh toán thô (amount/status/transactionReference/paidAt…).
  final Map<String, dynamic>? payment;

  factory OrganizerOpsParticipant.fromJson(Map<String, dynamic> json) {
    final rawMembers = json['members'];
    final members = rawMembers is List
        ? rawMembers
              .whereType<Map>()
              .map(
                (member) => OrganizerOpsMember.fromJson(
                  Map<String, dynamic>.from(member),
                ),
              )
              .where((member) => member.userId.isNotEmpty)
              .toList(growable: false)
        : const <OrganizerOpsMember>[];
    final rawFee = json['entryFeeAtRegistration'] ?? json['entryFee'];
    final rawDate = json['registeredAt'] ?? json['registered_at'];
    final rawRosterLock = json['rosterLockedAt'] ?? json['roster_locked_at'];
    final rawPayment = json['payment'];

    return OrganizerOpsParticipant(
      id: json['id']?.toString() ?? '',
      teamName: _teamNameOf(
        json['teamName'] ?? json['team_name'] ?? json['name'],
      ),
      teamStatus:
          (json['teamStatus'] ?? json['team_status'])?.toString() ?? 'PENDING',
      isPaid: json['isPaid'] == true || json['is_paid'] == true,
      members: members,
      players: toParticipantPlayers(json),
      registeredByUserId:
          (json['registeredBy'] is Map
                  ? json['registeredBy']['id']
                  : json['registeredBy'])
              ?.toString() ??
          (json['registeredByUser'] is Map
                  ? json['registeredByUser']['id']
                  : json['registeredByUser'])
              ?.toString(),
      divisionId: (json['tournamentDivisionId'] ?? json['divisionId'])
          ?.toString(),
      footballTeamId: (json['footballTeamId'] ?? json['football_team_id'])
          ?.toString(),
      seed: _toInt(json['seed']),
      entryFee: _toDouble(rawFee),
      registeredAt: rawDate is String ? DateTime.tryParse(rawDate) : null,
      customResponses: json['customResponses'] is Map
          ? Map<String, dynamic>.from(json['customResponses'] as Map)
          : const {},
      canUnpair: json['canUnpair'] == true,
      canOrganizerEdit: json['canOrganizerEdit'] == true,
      rosterLockedAt: rawRosterLock is String
          ? DateTime.tryParse(rawRosterLock)
          : null,
      isWildcard: json['isWildcard'] == true || json['is_wildcard'] == true,
      isPresent: json['isPresent'] == true,
      guestPresences: json['guestPresences'] is List
          ? (json['guestPresences'] as List)
                .map((e) => e is bool ? e : null)
                .toList(growable: false)
          : const [],
      teamInviteToken: _textOrNull(json['teamInviteToken']),
      payment: rawPayment is Map ? Map<String, dynamic>.from(rawPayment) : null,
    );
  }

  /// Có VĐV ảo (mock) trong roster — Web hiện nút "Xoá VĐV ảo" cho hồ sơ này.
  bool get hasMockMember => members.any((member) => member.isMock);

  /// Tên đội đã chuẩn hoá; '' khi chưa có tên (không dựng tên giả, VĐV hiển thị qua ParticipantLabel).
  static String _teamNameOf(Object? value) =>
      normalizeParticipantText(value?.toString());

  bool get isKicked => teamStatus.toUpperCase() == 'KICKED';
  bool get isDisciplined =>
      teamStatus.toUpperCase() == 'DISQUALIFIED' ||
      teamStatus.toUpperCase() == 'DISCIPLINED';

  bool get isFootballTeam =>
      footballTeamId != null && footballTeamId!.trim().isNotEmpty;

  OrganizerOpsParticipant copyWith({
    List<OrganizerOpsMember>? members,
    Map<String, dynamic>? customResponses,
    bool? isPresent,
    List<bool?>? guestPresences,
  }) {
    return OrganizerOpsParticipant(
      id: id,
      teamName: teamName,
      teamStatus: teamStatus,
      isPaid: isPaid,
      members: members ?? this.members,
      players: players,
      registeredByUserId: registeredByUserId,
      footballTeamId: footballTeamId,
      divisionId: divisionId,
      seed: seed,
      entryFee: entryFee,
      registeredAt: registeredAt,
      customResponses: customResponses ?? this.customResponses,
      canUnpair: canUnpair,
      canOrganizerEdit: canOrganizerEdit,
      rosterLockedAt: rosterLockedAt,
      isWildcard: isWildcard,
      isPresent: isPresent ?? this.isPresent,
      guestPresences: guestPresences ?? this.guestPresences,
      teamInviteToken: teamInviteToken,
      payment: payment,
    );
  }
}

/// Check-in summary of one participant / side (`present` out of `total` athletes).
class SidePresence {
  const SidePresence({required this.present, required this.total});

  final int present;
  final int total;

  bool get isFull => total > 0 && present >= total;
  bool get isPartial => !isFull && present > 0;
}

/// Finds the matching [OrganizerOpsMember] for a [ParticipantPlayer] at [index].
OrganizerOpsMember? findMemberForPlayer(
  OrganizerOpsParticipant participant,
  ParticipantPlayer player,
  int index,
) {
  final uid = player.userId;
  if (uid != null && uid.isNotEmpty) {
    for (final m in participant.members) {
      if (m.userId == uid) return m;
    }
  }
  final target = player.fullName.trim().toLowerCase();
  if (target.isNotEmpty) {
    for (final m in participant.members) {
      if (m.fullName.trim().toLowerCase() == target) return m;
    }
  }
  return index < participant.members.length
      ? participant.members[index]
      : null;
}

/// Resolves the `memberId` sent to `PATCH .../members/:memberId/presence`.
String resolveParticipantMemberId(
  OrganizerOpsParticipant participant,
  ParticipantPlayer player,
  int index,
) {
  final member = findMemberForPlayer(participant, player, index);
  return member?.id ?? member?.userId ?? player.userId ?? 'guest-$index';
}

/// Resolves a single member's check-in state (member's own flag, `guestPresences`,
/// `customResponses.memberPresences`, then participant-level `isPresent`).
bool resolvePersonPresence(
  OrganizerOpsParticipant participant,
  ParticipantPlayer player,
  int index,
) {
  final member = findMemberForPlayer(participant, player, index);
  if (member?.isPresent != null) return member!.isPresent!;

  final memberId = resolveParticipantMemberId(participant, player, index);
  final guestMatch = RegExp(r'^guest-(\d+)$').firstMatch(memberId);
  if (guestMatch != null) {
    final gIdx = int.tryParse(guestMatch.group(1)!);
    if (gIdx != null &&
        gIdx < participant.guestPresences.length &&
        participant.guestPresences[gIdx] != null) {
      return participant.guestPresences[gIdx]!;
    }
  }

  final rawMap = participant.customResponses['memberPresences'];
  if (rawMap is Map && rawMap[memberId] is bool) {
    return rawMap[memberId] as bool;
  }
  return participant.isPresent;
}

/// Computes `(present, total)` for a participant (mirroring Web `resolveParticipantPresence`).
SidePresence resolveParticipantPresence(OrganizerOpsParticipant participant) {
  final players = participant.players;
  if (players.isEmpty) {
    return SidePresence(present: participant.isPresent ? 1 : 0, total: 1);
  }
  var presentCount = 0;
  for (var i = 0; i < players.length; i++) {
    if (resolvePersonPresence(participant, players[i], i)) {
      presentCount++;
    }
  }
  return SidePresence(present: presentCount, total: players.length);
}

/// Returns a copy of [participant] with [memberId]'s presence updated to [value]
/// and overall `isPresent` recomputed from all members.
OrganizerOpsParticipant withMemberPresence(
  OrganizerOpsParticipant participant,
  String memberId,
  bool? value,
) {
  final nextMembers = [
    for (final m in participant.members)
      (m.id == memberId || m.userId == memberId)
          ? m.copyWith(isPresent: value)
          : m,
  ];

  final guestMatch = RegExp(r'^guest-(\d+)$').firstMatch(memberId);
  List<bool?>? nextGuestPresences;
  if (guestMatch != null) {
    final gIdx = int.parse(guestMatch.group(1)!);
    final len = participant.guestPresences.length > gIdx + 1
        ? participant.guestPresences.length
        : gIdx + 1;
    nextGuestPresences = List<bool?>.generate(
      len,
      (i) => i == gIdx
          ? value
          : (i < participant.guestPresences.length
                ? participant.guestPresences[i]
                : null),
      growable: false,
    );
  }

  final rawMap = participant.customResponses['memberPresences'];
  final nextMemberPresences = <String, dynamic>{
    if (rawMap is Map) ...Map<String, dynamic>.from(rawMap),
    memberId: value,
  };
  final nextCustom = <String, dynamic>{
    ...participant.customResponses,
    'memberPresences': nextMemberPresences,
  };

  final updated = participant.copyWith(
    members: nextMembers,
    guestPresences: nextGuestPresences,
    customResponses: nextCustom,
  );

  final players = updated.players;
  final allPresent =
      players.isNotEmpty &&
      List.generate(
        players.length,
        (i) => resolvePersonPresence(updated, players[i], i),
      ).every((p) => p);

  return updated.copyWith(isPresent: allPresent);
}

class OrganizerOpsReferee {
  const OrganizerOpsReferee({
    required this.id,
    required this.userId,
    required this.fullName,
    this.email,
    this.avatarUrl,
    this.status,
  });

  final String id;
  final String userId;
  final String fullName;
  final String? email;
  final String? avatarUrl;
  final String? status;

  factory OrganizerOpsReferee.fromJson(Map<String, dynamic> json) {
    return OrganizerOpsReferee(
      id: json['id']?.toString() ?? '',
      userId: (json['userId'] ?? json['user_id'])?.toString() ?? '',
      fullName:
          (json['fullName'] ?? json['full_name'] ?? json['name'])?.toString() ??
          'Trọng tài',
      email: json['email']?.toString(),
      avatarUrl: (json['avatarUrl'] ?? json['avatar_url'])?.toString(),
      status: json['status']?.toString(),
    );
  }
}

class OrganizerOpsAuditEntry {
  const OrganizerOpsAuditEntry({
    required this.id,
    required this.tableName,
    required this.recordId,
    required this.action,
    required this.createdAt,
    this.actorName,
  });

  final String id;
  final String tableName;
  final String recordId;
  final String action;
  final DateTime createdAt;
  final String? actorName;

  factory OrganizerOpsAuditEntry.fromJson(Map<String, dynamic> json) {
    final rawCreatedAt = json['createdAt'] ?? json['created_at'];
    final user = json['user'];
    final actorName = user is Map
        ? (user['fullName'] ?? user['full_name'] ?? user['email'])?.toString()
        : null;
    return OrganizerOpsAuditEntry(
      id: json['id']?.toString() ?? '',
      tableName: (json['tableName'] ?? json['table_name'])?.toString() ?? '',
      recordId: (json['recordId'] ?? json['record_id'])?.toString() ?? '',
      action: json['action']?.toString() ?? 'UPDATE',
      createdAt: rawCreatedAt is String
          ? DateTime.tryParse(rawCreatedAt) ??
                DateTime.fromMillisecondsSinceEpoch(0)
          : DateTime.fromMillisecondsSinceEpoch(0),
      actorName: actorName,
    );
  }
}

double? _toDouble(dynamic value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

int? _toInt(dynamic value) {
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

/// Chuỗi đã trim; null khi rỗng (dùng cho trường tuỳ chọn của DTO organizer).
String? _textOrNull(Object? value) {
  final text = value?.toString().trim();
  return text == null || text.isEmpty ? null : text;
}
