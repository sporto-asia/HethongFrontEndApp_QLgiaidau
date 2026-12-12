## 1. Bố cục sân

- [x] 1.1 Tab/info/đóng vào cuối hàng trên của sân, bỏ `Positioned` (`official_score_modal.dart`, `pickleball_court_scoreboard.dart`). Test: TC-RACKET-W-20 (5 cỡ màn), modal pickleball landscape
- [x] 1.2 Bỏ dải gợi ý + chip set đầu màn; set nhỏ giữa sân (`racket_court_panel.dart`, `racket_court_view.dart`, `pickleball_court_panel.dart`). Test: W-04, W-17, modal portrait
- [x] 1.3 Tiebreak dạng viên thuốc chữ nhỏ; ↶ ⇄ ↷ giữa sân; "Đổi giao" giữa thanh dưới. Test: W-15, W-18, W-19, TC-COURT-11
- [x] 1.4 Dark mode theo theme (màu ô, mực, nền giữa)

## 2. Logic tennis

- [x] 2.1 Popup 40-40 + `advantagePlay` một bước undo/redo. Test: TC-TN-4040, TC-RACKET-P-40/41
- [x] 2.2 Tiebreak bật tay không tự kết thúc (`tennisTiebreakByRule`), tắt công tắc = đội dẫn thắng. Test: TC-TN-TBM, TC-RACKET-TB-04; TC-CBD-TN-07/08, TC-TENNIS-MTB-01 (luật giải) giữ nguyên
- [x] 2.3 Đổi giao xoay vòng (`racketRotateServer`). Test: TC-TN-ROT
- [x] 2.4 ↕ cặp đang giao chỉ đổi chỗ (TC-RACKET-P-13), thanh báo đổi chỗ kèm Hoàn tác

## 3. KẾT THÚC một bước

- [x] 3.1 `endNowResult` + `finishMatchNow` + hộp `EndMatchDialog` cho sân racket; pickleball giữ menu KẾT THÚC có khoá luật. Test: TC-TN-END, TC-RACKET-P-42, pickleball_court_panel_actions_test

## 4. Kiểm và đưa lên

- [x] 4.1 CI nhánh (run 48931310728): analyze đạt; test chỉ còn 3 test đỏ có sẵn trên gốc 0e29a429 (profile_screen_test x2, batch_ab_verification_test), không do change này
