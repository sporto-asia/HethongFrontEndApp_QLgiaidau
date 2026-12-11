## Why

Trọng tài tennis muốn tự quyết đánh tiebreak (ví dụ giải Lite đánh tiebreak ở 5-5, hoặc luật giải khác mặc định), không phải chờ app tự vào tiebreak ở 6-6. Bật nhầm thì phải gỡ được bằng Hoàn tác / Làm lại như một điểm.

## What Changes

- Notifier: `tennisToggleTiebreak()` bật/tắt tiebreak cho game đang chơi, chỉ khi game chưa có điểm, trận chưa xong và không phải match tie-break do luật bắt buộc; ghi một bước Hoàn tác như chấm điểm (Làm lại đưa lại được). Getter `tennisCanToggleTiebreak`.
- Sơ đồ sân tennis: nút Lavish "Tiebreak" trên hàng nút trên cùng, cạnh Hoàn tác / Làm lại; tô đầy khi đang tiebreak, mờ khi game đã có điểm. Cầu lông và pickleball không có nút này.
- Thắng game tiebreak tính là một game, game sau về cách đếm thường. Chế độ tiebreak đã lưu trong `liveState.tennisPointState.mode` nên mở lại trận vẫn giữ.

## Impact

- `lib/features/match/notifiers/score_panel_{notifier,tennis}.dart`
- `lib/features/match/widgets/{racket_court_panel,racket_court_view,pickleball_court_controls,pickleball_court_scoreboard}.dart`
- Dùng lại nhãn l10n `tennisTiebreakLabel`, không thêm key mới.
- Test: `test/match/score_panel_notifier_racket_test.dart` (TC-RACKET-TB-01..05), `test/match/racket_court_panel_test.dart` (TC-RACKET-TB-UI-01..04)
