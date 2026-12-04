import 'package:app_quanly_giaidau/core/utils/upcoming_match_sort.dart';
import 'package:app_quanly_giaidau/data/models/match_recording_catalog_model.dart';
import 'package:app_quanly_giaidau/domain/entities/match.dart';

/// Bộ lọc trạng thái trận dùng chung cho feed trang chủ, card giải và
/// `/matches`: một nơi ánh xạ khóa UI sang tham số server và điều kiện client,
/// để trận qua lọc client không bị server loại (và ngược lại).
enum MatchStatusFilter {
  live,
  scheduled,
  completed,
  all;

  static MatchStatusFilter parse(String key) => switch (key) {
    'live' => live,
    'scheduled' => scheduled,
    'completed' => completed,
    _ => all,
  };

  /// Giá trị `status` gửi lên `GET /matches`; `null` = không lọc.
  String? toServerParam() => switch (this) {
    live => 'ONGOING',
    scheduled => 'SCHEDULED',
    completed => 'COMPLETED',
    all => null,
  };

  bool accepts(MatchModel match) => switch (this) {
    live => match.isLive && !match.isStaleLive,
    scheduled => match.isScheduled && !match.isCompleted,
    completed => match.isCompleted,
    all => true,
  };

  /// Lọc bổ sung cho feed trang chủ:
  /// - `scheduled` ("Sắp diễn ra"): chỉ nhận trận đang chờ bắt đầu và đã được
  ///   thêm vào sân ([hasAssignedCourt]), khớp với tab Sắp diễn ra của bảng
  ///   trọng tài; sau đó feed sắp xếp ưu tiên `PRIMARY` → `PREPARED` → sân khác.
  /// - `completed` ("Đã kết thúc"): yêu cầu `hasRecording == true` khi dữ liệu
  ///   livestream khả dụng; nếu [livestreams] là `null`, fallback về [accepts].
  bool acceptsWithLivestream(
    MatchModel match,
    Map<String, MatchLivestreamSummary>? livestreams,
  ) {
    if (!accepts(match)) return false;
    if (this == MatchStatusFilter.scheduled) {
      return hasAssignedCourt(match);
    }
    if (livestreams == null) return true;
    final summary = livestreams[match.id];
    return switch (this) {
      live => true,
      scheduled => hasAssignedCourt(match),
      completed => summary?.hasRecording == true,
      all => true,
    };
  }
}
