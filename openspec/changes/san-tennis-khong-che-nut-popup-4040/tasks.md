## 1. Hàng nút không bị che

- [ ] 1.1 Test trước (RED): ở 915x412, 844x390, 740x360, 568x320, 1024x768 xoay ngang, khung các nút sân không cắt khung tab/info/đóng (`official_score_modal_pickleball_court_test.dart`, thêm ca tennis). Files: test đó. Tiêu chí: đỏ đúng vì chồng khung
- [ ] 1.2 Bỏ `Positioned` thanh tab ở `official_score_modal.dart`, truyền khe trái/phải xuống `CourtScoreboard._TopRow` qua view/panel. Files: `official_score_modal.dart`, `pickleball_court_scoreboard.dart`, `racket_court_view.dart`, `racket_court_panel.dart`, `pickleball_court_view.dart`, `pickleball_court_panel.dart`. Tiêu chí: test 1.1 xanh, test sân cũ (12 file pickleball + 4 file racket) xanh

## 2. Popup 40-40

- [ ] 2.1 Test notifier trước (RED): điểm 40-40 với lựa chọn "kết thúc game" cho đội thắng game kể cả khi giải có AD; "cách 2 điểm" cho AD kể cả khi giải No-Ad; Hoàn tác / Làm lại một bước. Files: `score_panel_notifier_tennis_test.dart`
- [ ] 2.2 Notifier: tham số lựa chọn cho riêng điểm 40-40 (`score_panel_notifier.dart`, `score_panel_racket.dart`). Tiêu chí: 2.1 xanh, test tennis cũ (TN-06…) xanh
- [ ] 2.3 Test widget trước (RED) rồi popup: 2 nút cao ≥ 64dp, Huỷ không ghi, chạm ngoài không đóng, không hiện khi tiebreak/30-40/pickleball/cầu lông; l10n vi/en + `flutter gen-l10n`. Files: `racket_court_panel.dart`, `app_vi.arb`, `app_en.arb`, `racket_court_panel_test.dart`. Tiêu chí: xanh, popup không tràn ở 568x320

## 3. Kiểm và đưa lên máy

- [ ] 3.1 `flutter analyze --no-pub` các file sửa, `openspec-gate` exit 0, gộp `main`, app-run cài lên máy 25053RT47C, chụp màn 40-40 và hàng nút để đối chiếu
