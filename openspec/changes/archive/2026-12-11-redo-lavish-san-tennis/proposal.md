## Why

Trọng tài tennis (và cầu lông, chung màn sơ đồ sân) chỉ có Hoàn tác: bấm nhầm Hoàn tác thì phải bấm lại điểm bằng tay. Nút điều khiển trên sân cũng chưa theo bộ Lavish. Người dùng muốn Hoàn tác / Làm lại chạy thật như trình soạn thảo (Word).

## What Changes

- Notifier giữ thêm ngăn `racketRedo`: Hoàn tác cất trạng thái hiện tại vào đó, Làm lại đưa về; bước chấm mới xoá ngăn Làm lại; sang set mới thì cả hai khoá (cùng điều kiện `closedSetCount` như Hoàn tác).
- Sơ đồ sân cầu lông / tennis: cặp nút Lavish có chữ "Hoàn tác" / "Làm lại" trên thanh nút của sân (mờ khi không có bước), thêm mục "Làm lại" trong menu ⋯. Pickleball giữ nút tròn cũ.
- Thêm nhãn l10n `courtRedo`.

## Impact

- `lib/features/match/notifiers/score_panel_{notifier,state,racket}.dart`
- `lib/features/match/widgets/{racket_court_panel,racket_court_view,pickleball_court_controls,pickleball_court_scoreboard}.dart`
- `lib/l10n/app_{vi,en}.arb` + code sinh
- Test: `test/match/score_panel_notifier_racket_test.dart` (TC-RACKET-REDO-01..05), `test/match/racket_court_panel_test.dart` (TC-RACKET-REDO-UI-01..03)
