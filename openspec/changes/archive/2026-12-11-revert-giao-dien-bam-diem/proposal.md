## Why

Các commit 02/12–07/12 (`1f50c833`, `47a7c82f`, `24583121`) thay màn bấm điểm trọng tài bằng bảng 3 cột (`RefereeScoreboardLayout`, `TennisRefereeScoreboardLayout`), ép điện thoại xoay ngang và đổi thanh tab. Người dùng (PO) yêu cầu đưa giao diện bấm điểm về y bản `a6fe74ad`, giữ lại mọi API và logic mới gắn kèm.

## What Changes

- Khôi phục giao diện bấm điểm bản `a6fe74ad`: `rally_score_panel.dart`, `pickleball_court_panel.dart` (sơ đồ sân mặc định), `racket_court_panel.dart`, `tennis_score_panel.dart` (bố cục tên đội), `official_score_modal.dart` (thanh tab, dải set, không ép xoay ngang, tab Phạm lỗi luôn có).
- Xoá `referee_scoreboard_layout.dart`, `tennis_referee_scoreboard_layout.dart` và test của nó (không còn nơi dùng).
- Giữ logic mới (audit API: không có endpoint nào chỉ phục vụ UI 3 cột):
  - notifier/state/`sport_rule_service` không đổi (tier tennis Nghiệp dư/Chuyên nghiệp, tự start trận, tự chốt tennis, `isServerTerminal`).
  - Modal: `applyTemporaryTennisRefereeRules`, khoá chấm khi trận đã xong, tiêu đề đội theo `matchSideLabel`, nút Lưu chỉ đóng khi `isServerTerminal`, nút phạt theo `canScore`.
  - Tennis: tên VĐV qua `matchSideLabel`, thanh chọn tier `RefereeTierToggle` vì notifier mặc định Nghiệp dư: ở panel tennis, và DƯỚI sơ đồ sân tennis (xoay ngang, hàng tab của modal phủ lên đầu sân). Trận còn lên lịch vẫn chọn được trước điểm đầu (điểm đầu tự bắt đầu trận).
  - Chặn mở chồng hộp thoại chọn đội thắng (`_pickWinnerOpen`).
- Bỏ: tự bật hộp thoại chọn đội thắng khi chốt set, nhãn nút "Lưu kết quả: <đội>", cỡ chữ dải set mới.
- Sửa fake `startMatch` trong `pickleball_court_panel_start_test.dart` theo chữ ký `expectedRevision` (đang không biên dịch trên main).

## Impact

- Code: `lib/features/match/widgets/*` (5 file sửa, 2 file xoá); test `test/match/*`.
- Không đổi API, notifier, l10n (key `matchSaveWinnerResult` để lại, không dùng).
