## Why

Ảnh màn sân tennis xoay ngang (điện thoại 25053RT47C): thanh tab "Tính điểm | Phạm lỗi" nổi đè lên hàng nút của sân, chip "Set 1" đè icon vợt, dải vàng "Bấm VĐV để chọn người giao" chiếm chỗ. Trọng tài muốn màn gọn theo mockup Lavish đã duyệt: điểm set ghi nhỏ giữa sân, popup ở 40-40, tiebreak đếm +1 do trọng tài tự kết thúc, KẾT THÚC một bước, mũi tên ↕ chỉ đổi chỗ, nút "Đổi giao" xoay vòng, dark mode.

## What Changes

- Bỏ thanh tab nổi: tab, info, đóng nằm cuối hàng trên của sân (một `Row`, không chồng).
- Bỏ dải vàng gợi ý và chip set ở đầu màn. Giữa sân: ô xám các set đã xong, ô đen set đang đánh, một dòng chữ nhỏ khi cần (điểm set, nghỉ, đổi sân).
- Hàng trên: KẾT THÚC · nút "Tiebreak" chữ nhỏ (cam khi bật) · ⋯. Màn ngang: ↶ ⇄ ↷ giữa sân dưới điểm; thanh dưới: + − · Đổi giao · − +.
- 40-40 trong game thường: popup "KẾT THÚC GAME" / "CÁCH 2 ĐIỂM" / Huỷ, hỏi mỗi lần về 40-40, một bước Hoàn tác / Làm lại.
- Tiebreak: mỗi điểm +1. Bật tay thì đếm tới khi trọng tài tắt; tiebreak luật giải gọi (6-6, super tiebreak) vẫn tự kết thúc theo cấu hình. Tắt công tắc khi có đội dẫn thì đội đó thắng game tiebreak.
- KẾT THÚC (tennis): một hộp kết quả theo tỉ số đang có (set đang đánh chốt như hiện tại), XÁC NHẬN là xong trận; hoà thì chọn đội; có "Chỉ kết thúc set này".
- Tennis: "Đổi giao" chuyển giao cho người giao game kế tiếp, vòng xoay chạy tiếp từ đó. ↕ của cặp đang giao chỉ đổi chỗ, giữ người giao; đổi chỗ có thanh báo kèm Hoàn tác.
- Dark mode cho sân theo theme của app. Pickleball dùng chung bố cục, giữ luật, lời hô và menu KẾT THÚC cũ (Chốt set / Chọn đội thắng có khoá theo luật).

## Impact

- `lib/features/match/widgets/`: `official_score_modal.dart`, `pickleball_court_scoreboard.dart`, `pickleball_court_controls.dart`, `racket_court_view.dart`, `racket_court_panel.dart`, `pickleball_court_view.dart`, `pickleball_court_panel.dart`, mới `court_end_dialogs.dart`, `court_end_flow.dart`
- `lib/features/match/notifiers/`: `score_panel_notifier.dart`, `score_panel_state.dart`, `score_panel_tennis.dart`, `score_panel_racket.dart`, mới `score_panel_end_now.dart`
- l10n vi/en (14 key `court*`)
- Mở lại trận đã kết thúc: Backend có `POST /matches/:id/reopen-group-result` (vòng bảng) và `reset-result`; App chưa gọi, ngoài phạm vi change này.
