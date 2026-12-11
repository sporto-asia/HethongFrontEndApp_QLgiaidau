import 'package:app_quanly_giaidau/core/utils/json_parser.dart';

/// Model cho lời mời tham gia câu lạc bộ.
class CommunityInviteModel {
  final String id;
  final String communityId;
  final String communityName;
  final String? communityLogoUrl;
  final String? communityBannerUrl;
  final String inviterName;
  final String role;
  final String status; // PENDING, ACCEPTED, DECLINED
  final String createdAt;

  const CommunityInviteModel({
    required this.id,
    required this.communityId,
    required this.communityName,
    this.communityLogoUrl,
    this.communityBannerUrl,
    this.inviterName = '',
    this.role = 'MEMBER',
    this.status = 'PENDING',
    this.createdAt = '',
  });

  factory CommunityInviteModel.fromJson(Map<String, dynamic> json) {
    // Hỗ trợ cả cấu trúc lồng (community { name, logoUrl }) và phẳng
    final community = JsonParser.parseMap(json['community']);
    final inviter = JsonParser.parseMap(json['inviter']);

    final flatName = JsonParser.parseString(json['communityName']) ?? '';
    final flatLogoUrl = JsonParser.parseString(json['communityLogoUrl']);
    final flatBannerUrl = JsonParser.parseString(json['communityBannerUrl']);
    final flatInviterName = JsonParser.parseString(json['inviterName']) ?? '';

    return CommunityInviteModel(
      id: JsonParser.parseString(json['id']) ?? '',
      communityId:
          JsonParser.parseString(json['communityId']) ??
          JsonParser.parseString(community?['id']) ??
          '',
      communityName: JsonParser.parseString(community?['name']) ?? flatName,
      communityLogoUrl:
          JsonParser.parseString(community?['logoUrl']) ?? flatLogoUrl,
      communityBannerUrl:
          JsonParser.parseString(community?['bannerUrl']) ?? flatBannerUrl,
      inviterName:
          JsonParser.parseString(inviter?['fullName']) ?? flatInviterName,
      role: JsonParser.parseString(json['role']) ?? 'MEMBER',
      status: JsonParser.parseString(json['status']) ?? 'PENDING',
      createdAt: JsonParser.parseString(json['createdAt']) ?? '',
    );
  }

  bool get isPending => status.toUpperCase() == 'PENDING';
}
