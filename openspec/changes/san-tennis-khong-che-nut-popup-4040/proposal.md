## Why

Ảnh màn sân tennis xoay ngang (điện thoại 25053RT47C): hàng nút trên cùng (KẾT THÚC, Hoàn tác, Làm lại, TB, ⋯) bị thanh tab "Tính điểm | Phạm lỗi" và nút info/đóng đè lên; nút ⋯ nằm dưới vạch tab, chip "Set 1" đè icon vợt. Nguyên nhân: màn xoay ngang rộng ≥ 760 (`official_score_modal.dart:245`) đặt thanh tab bằng `Positioned` NỔI lên trên sân (dòng 441–466), còn hàng nút của sân căn giữa và đã dài thêm (Làm lại, TB) nên chui xuống dưới thanh tab.

Trọng tài muốn ở 40-40, điểm tiếp theo được hỏi rõ: kết thúc game luôn (điểm quyết định) hay đánh tiếp cần cách 2 điểm (AD), bằng popup to, dễ bấm, không nhầm, gỡ được bằng Hoàn tác / Làm lại.

## What Changes

- Bỏ thanh tab nổi. Sân nhận một "khe đầu sân" (trái: chip set đã xong; phải: tab Tính điểm | Phạm lỗi, info, đóng) và xếp chung MỘT hàng với nút của sân bằng `Row` có `Flexible`, nên không phần nào đè phần nào; hẹp quá thì nút co lại (scaleDown) chứ không chồng.
- Tennis, game thường (không phải tiebreak) đang 40-40 (từ deuce trở đi): bấm + cho một đội thì hiện popup toàn chiều ngang 2 nút lớn cao ≥ 64dp, màu đội được điểm: "KẾT THÚC GAME" (đội đó thắng game) và "CÁCH 2 ĐIỂM" (đội đó lên AD). Nút mặc định (viền đậm) theo cấu hình giải (`noAd`). Có nút Huỷ: không ghi gì. Chạm ra ngoài không đóng (tránh bấm nhầm).
- Chọn xong = MỘT bước Hoàn tác như một điểm; Làm lại đưa lại đúng kết quả đã chọn.
- Đang AD mà đội kia gỡ về 40-40 rồi có điểm tiếp: popup hiện lại.
- Pickleball, cầu lông, tiebreak: không có popup.

## Impact

- `lib/features/match/widgets/official_score_modal.dart` (bỏ `Positioned` thanh tab, truyền khe đầu sân)
- `lib/features/match/widgets/pickleball_court_scoreboard.dart` (`_TopRow` nhận khe trái/phải)
- `lib/features/match/widgets/{racket_court_view,racket_court_panel,pickleball_court_view,pickleball_court_panel}.dart` (chuyền khe; panel tennis mở popup 40-40)
- `lib/features/match/notifiers/score_panel_notifier.dart` + `score_panel_racket.dart` (điểm 40-40 nhận lựa chọn "kết thúc game" cho riêng điểm đó)
- l10n `app_vi.arb` / `app_en.arb`: tiêu đề popup, 2 nút, Huỷ
- Test: `test/match/official_score_modal_pickleball_court_test.dart`, `racket_court_panel_test.dart`, `score_panel_notifier_tennis_test.dart`
