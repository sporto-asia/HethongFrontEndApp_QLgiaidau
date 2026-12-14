# Handoff: nút to hơn khi cầm ngang + bỏ thông báo "Đã đổi chỗ" che sân
<!-- Đọc file này TRƯỚC khi làm tiếp nhánh. Cập nhật TRƯỚC khi báo xong, fast-handoff, hoặc hết phiên. -->
Cập nhật: 2026-12-14 17:46 · bởi: claude (cc-c91d912b) · nhánh: san-ngang-nut-to · OpenSpec: chưa có (tạo `san-ngang-nut-to`)

## Mục tiêu
Màn bấm điểm sân (tennis, pickleball, cầu lông dùng chung widget), KHI CẦM ĐIỆN THOẠI NGANG:
1. Nút ⇄ đổi sân (giữa ↶ Hoàn tác và ↷ Làm lại, dưới điểm số) to hơn hai nút đó.
2. Hàng nút dưới (+ − | Đổi giao | − +) to hơn, lấp bớt hai khoảng trống hai bên; Đổi giao nằm đúng giữa, cách đều hai cặp nút.
3. Bỏ thông báo SnackBar "Đã đổi chỗ A ↔ B" hiện lên mỗi lần đổi chỗ/đổi sân: nó che hết sân. Người dùng gọi nó là "log".
Màn CẦM DỌC giữ nguyên. Plan có hình: https://claude.ai/artifact/RQXTt6xGXzXjTPSY91kYft (chỉ chủ tài khoản mở được; số đo chép đủ ở dưới).

## Trạng thái
- Xong: đọc code trên origin/main 8fa40387, chốt số đo, tạo worktree. Chưa sửa code.
- Đang dở: không.
- Tiếp theo:
  1. `openspec new change "san-ngang-nut-to"`: proposal + 1 requirement có scenario (vào spec `referee-scoring-panel`) + tasks; `openspec validate san-ngang-nut-to --strict`.
  2. Viết test TRƯỚC, thấy ĐỎ đúng lý do, trong `test/match/racket_court_panel_test.dart` (đọc test đang có trước):
     - TC-COURT-LAND-01: cầm ngang (vd 915x412 và 640x360, tennis đôi): nút ⇄ (tooltip l10n.pickleballCourtActionSwitchEnds trong _CourtControls) có kích thước lớn hơn ↶ và ↷.
     - TC-COURT-LAND-02: cầm ngang: nút + − và Đổi giao cao >= 58 (trước khi FittedBox thu nhỏ, đo ở màn đủ rộng 915x412); khoảng cách từ cạnh phải nút − trái tới cạnh trái Đổi giao bằng khoảng từ cạnh phải Đổi giao tới nút − phải (±1).
     - TC-COURT-LAND-03: không tràn (không có lỗi overflow) ở 568x320, 640x360, 915x412, tennis đôi + pickleball đôi.
     - TC-COURT-LAND-04: đổi chỗ 2 VĐV (nút ⇅ trong ô) KHÔNG hiện SnackBar nào; Hoàn tác (↶) vẫn trả lại chỗ cũ. Sửa/bỏ test cũ nào đang kiểm SnackBar "courtSwapped" cho khớp hành vi mới (giữ ý kiểm Undo).
     - Màn cầm dọc: test cũ phải vẫn xanh.
  3. Sửa `lib/features/match/widgets/pickleball_court_scoreboard.dart` (chỉ nhánh cầm ngang):
     - `_RoundControl` (≈ dòng 624) thêm tham số cỡ (mặc định `_controlSize` 44, icon 26); `_CourtControls` (≈ dòng 1330) cho ⇄ dùng 60dp, icon 34; ↶ ↷ giữ 44.
     - `_BarButton` (≈ dòng 1656) nhận chiều cao (mặc định 44 cho cầm dọc).
     - `_BottomBar.build` nhánh cầm ngang (≈ dòng 1605-1650): + − rộng 88 cao 58, icon 36; Đổi giao rộng tối thiểu 150 cao 58, chữ 20; trong cặp cách 10, giữa cặp và Đổi giao cách 28 mỗi bên; SizedBox chiều cao hàng 64 -> 76; tăng `_minBarWidth` (600) cho vừa hàng mới để FittedBox thu nhỏ đúng trên máy hẹp. Đồng hồ trận vẫn ở góc trái.
     - `_uprightRow` (cầm dọc) KHÔNG đụng.
  4. Bỏ SnackBar đổi chỗ: `lib/features/match/widgets/racket_court_panel.dart` hàm `_announceSwap` (≈ dòng 101) và chỗ gọi (≈ dòng 507). Giữ việc đổi chỗ + nhớ bước Hoàn tác. Key l10n `courtSwapped` hết dùng thì xoá ở `lib/l10n/app_vi.arb`, `app_en.arb` rồi `flutter gen-l10n`. SnackBar BÁO LỖI (lưu điểm lỗi, bắt đầu trận lỗi) ở pickleball_court_panel.dart / official_score_modal.dart GIỮ NGUYÊN.
  5. Kiểm: `flutter analyze --no-pub` các file sửa; `flutter test --no-pub` từng file: test/match/racket_court_panel_test.dart, test/match/racket_court_view_test.dart, test/match/official_score_modal_pickleball_court_test.dart, test/match/score_panel_notifier_racket_test.dart (và test pickleball court nếu có test đụng _BottomBar: `rg -l "Đổi giao|pickleballCourtChangeServe|_BottomBar" test`). Ghi mã thoát thật.
  6. Archive OpenSpec sau khi rebase lên origin/main mới nhất, commit hẹp, push nhánh, mở PR vào main. Không push main.

## Đã thử
| Cách | Kết quả | Vì sao / bằng chứng |
|---|---|---|
| fast-handoff lần 1 (tự chọn máy) | thất bại | danh1/danh3 đủ 3 việc; danh4/danh5 chưa clone App; danh6 thiếu cloud-giao; còn lại đang ngủ. Đã resume máy danh (tài khoản mặc định), giao lại bằng -Machine danh |
| Đọc code origin/main 8fa40387 | thành công | Cụm ↶⇄↷ = `_CourtControls` dùng `_RoundControl` 44dp; hàng dưới = `_BottomBar`, nút `_BarButton` minWidth 56 cao 44, Row spacing 10, cao 64, FittedBox scaleDown với `_minBarWidth` 600; SnackBar "Đã đổi chỗ" ở racket_court_panel.dart `_announceSwap` |

## Ràng buộc đang có
- Áp dụng cho cả 3 môn khi cầm ngang (phương án A đề xuất; người dùng giao làm luôn, không phản đối). Cầm dọc giữ nguyên. (nguồn: người dùng 2026-12-14)
- Không có cỡ cố định gây tràn: máy hẹp phải tự thu nhỏ (FittedBox như hiện tại). Test nhiều cỡ bằng tester.view.physicalSize. (nguồn: luật RUN-08)
- Code comment tiếng Anh; chữ hiện trên app tiếng Việt qua l10n. Commit không có Co-Authored-By.
- Không commit .env, google-services.json, GoogleService-Info.plist, firebase_options.dart.
- Không push main; lên main chỉ khi người dùng bảo, qua merge-lane.py --push.
- Test nặng/cả bộ chạy trên GitHub Actions (cloud-test-runner), máy cloud chỉ chạy từng file test.

## Ràng buộc thay đổi lần này
- Thêm: tất cả ở trên (lần đầu tạo file).

## Câu hỏi còn mở
- không
