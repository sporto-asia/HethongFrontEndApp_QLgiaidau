## 1. Test hồi quy (đỏ trước)

- [x] 1.1 `test/match/score_panel_dispose_flush_test.dart`: TC-SYNC-06..10 (đóng màn, đang ghi, trận chưa bắt đầu, bóng đá, app xuống nền)
- [x] 1.2 `test/match/score_panel_snapshot_race_test.dart`: TC-SYNC-02..05 (409, hoàn tác về 0-0, bản server khi đang ghi, bấm khi đóng set)
- [x] 1.3 `test/match/score_panel_live_sync_retry_test.dart`: TC-SYNC-11, TC-SYNC-12 (bấm liên tục, bấm mới sau lỗi)
- [x] 1.4 `test/match/score_panel_notifier_racket_test.dart`: TC-UNDO-APP-10; `test/match/pickleball_court_undo_panel_test.dart`: TC-UNDO-APP-11

## 2. Một đường ghi, không mất điểm

- [x] 2.1 Tách payload ghi điểm live thành hàm thuần (`score_panel_live_payload.dart`)
- [x] 2.2 Hàng đợi ghi chung cho điểm, đóng set, kết thúc trận, sân tennis và sân pickleball (`saveCourtState`)
- [x] 2.3 Giữ `MatchController`, gửi điểm chờ khi dispose và khi app `paused`
- [x] 2.4 409: giữ điểm, `MatchController.refetchMatch`, gửi lại tối đa 2 lần
- [x] 2.5 Chặn bản server khi còn điểm chờ hoặc đang ghi; gửi 0-0 khi server có điểm
- [x] 2.6 Gửi ngay điểm đầu, gộp tối đa 250 ms, bỏ vòng chờ 20 ms, bấm mới đặt lại backoff

## 3. Lưu lịch sử hoàn tác

- [x] 3.1 `score_undo_store.dart`: lưu / đọc theo trận kèm chữ ký tỉ số
- [x] 3.2 Cầu lông / tennis: lưu khi ngăn xếp đổi, khôi phục khi tỉ số trùng
- [x] 3.3 Pickleball: lưu `_undoSteps`, khôi phục khi mở lại sân

## 4. Sửa theo review

- [x] 4.1 Test đỏ trước: TC-SYNC-13..17 (`score_panel_dispose_flush_test.dart`, `score_panel_snapshot_race_test.dart`), "the saved steps are cleared once the match is over" (`score_panel_notifier_racket_test.dart`)
- [x] 4.2 Sau khi đóng màn: không gửi lại sau 409; thử lại lỗi mạng chỉ khi revision server chưa đổi (`_staleAfterDispose`)
- [x] 4.3 Kết thúc trận (`completeMatch`, `finishMatchNow`) bỏ lần ghi live còn chờ
- [x] 4.4 Hoàn tác về 0-0 khi lần ghi đầu còn đang chạy vẫn được gửi
- [x] 4.5 Bóng đá ghi qua hàng đợi chung, lỗi mạng tạm thời tự gửi lại
- [x] 4.6 Xoá lịch sử hoàn tác đã lưu khi trận kết thúc (`clearScoreUndo`)

## 5. Kiểm tra

- [x] 5.1 Chạy từng file test liên quan trong `test/match`
- [x] 5.2 `flutter analyze --no-pub lib/features/match`
- [x] 5.3 `openspec validate dong-bo-diem-live --strict`
