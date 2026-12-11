## Why

Trọng tài phàn nàn sơ đồ sân tennis: nút trên cùng to nhỏ khác nhau và Hoàn tác/Làm lại thừa chữ, thanh Nghiệp dư/Chuyên nghiệp không ai cần (còn ép tennis về 1 set No-Ad), thiếu nút đổi người ở nửa sân đội đang giao, sân màu đậm làm tên và ảnh khó nhìn, VĐV có ảnh mà sân chỉ hiện biểu tượng.

## What Changes

- Hàng nút trên cùng: Hoàn tác, Làm lại, Tiebreak ("TB", tô cam khi bật) và ⋯ là nút tròn 44dp cùng cỡ, chỉ biểu tượng; tên nằm trong tooltip.
- Bỏ thanh Nghiệp dư/Chuyên nghiệp (`RefereeTierToggle`) ở sơ đồ sân và bảng điểm tennis cũ; mặc định `refereeTier = professional` nên tennis chấm đúng cấu hình giải.
- Tennis đôi: cho phép đổi chỗ cặp đang giao (`racketResolveDrop`); panel đổi thao tác đó thành trao lượt giao cho đồng đội (pickServer/correctServer như khi chạm).
- Ô VĐV: ảnh đại diện (viền trắng) khi có, cho cả pickleball, cầu lông, tennis; màu ô sân pha trắng 35%.

## Impact

- `lib/features/match/widgets/{pickleball_court_scoreboard,racket_court_view,racket_court_panel,pickleball_court_view,pickleball_court_panel,tennis_score_panel}.dart`
- `lib/features/match/utils/racket_court_drag.dart`, `lib/features/match/notifiers/{score_panel_state,score_panel_notifier}.dart`
- Test: `test/match/racket_court_{view,panel,drag}_test.dart` (TC-RACKET-W-15/16, TC-RACKET-P-13, TIER-01/02, REDO-UI, TB-UI), `test/match/score_panel_notifier_tennis_test.dart`
