# Handoff: nút to hơn khi cầm ngang + bỏ thông báo "Đã đổi chỗ" che sân
<!-- Đọc file này TRƯỚC khi làm tiếp nhánh. Cập nhật TRƯỚC khi báo xong, fast-handoff, hoặc hết phiên. -->
Cập nhật: 2026-12-14 · bởi: claude cloud · nhánh: san-ngang-nut-to · OpenSpec: chưa có (tạo `san-ngang-nut-to`)

## Mục tiêu
Màn bấm điểm sân (tennis, pickleball, cầu lông dùng chung widget), KHI CẦM ĐIỆN THOẠI NGANG:
1. Nút ⇄ đổi sân (giữa ↶ Hoàn tác và ↷ Làm lại, dưới điểm số) to hơn hai nút đó.
2. Hàng nút dưới (+ − | Đổi giao | − +) to hơn, lấp bớt hai khoảng trống hai bên; Đổi giao nằm đúng giữa, cách đều hai cặp nút.
3. Bỏ thông báo SnackBar "Đã đổi chỗ A ↔ B" hiện lên mỗi lần đổi chỗ/đổi sân: nó che hết sân. Người dùng gọi nó là "log".
Màn CẦM DỌC giữ nguyên. Plan có hình: https://claude.ai/artifact/RQXTt6xGXzXjTPSY91kYft (chỉ chủ tài khoản mở được; số đo chép đủ ở dưới).

## Trạng thái
- Xong (2026-12-14, cloud): test đỏ trước rồi code xong, 4 việc của mục Mục tiêu; OpenSpec đã archive `2026-12-14-san-ngang-nut-to`; test từng file liên quan xanh. Key l10n `courtSwapped` đã xoá.
- Ghi chú: ⇅ của đội ĐANG GIAO (tennis đôi) chỉ đổi chỗ trong widget, không phải bước Hoàn tác; bấm ⇅ lần nữa để trả lại (TC-COURT-LAND-05). ⇅ đội còn lại là bước Hoàn tác (TC-COURT-LAND-04). Test cũ đổi theo hợp đồng mới: pickleball_court_view_layout_test (sân thấp hơn 12dp), racket_court_view_test W-15 (⇄ to hơn).
- Đang dở: không. Tiếp theo: người dùng xem PR rồi bảo gộp (merge-lane --push).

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
