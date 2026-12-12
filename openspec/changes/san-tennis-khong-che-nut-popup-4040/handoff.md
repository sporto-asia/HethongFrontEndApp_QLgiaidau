# Handoff: sân tennis/pickleball gọn + popup 40-40 (cc-be9f3d68)

## Mục tiêu
Làm theo mockup Lavish đã duyệt (scratchpad/lavish/plan.html): sân gọn, popup 40-40, tiebreak do trọng tài kết thúc, KẾT THÚC một bước, Đổi giao xoay vòng, ↕ chỉ đổi chỗ, dark mode, pickleball cùng bố cục.

## Trạng thái
- Commit trên nhánh: 36bafe9, 304004b, ada2e73, 336ba68 (integration test), df2f22a (tiebreak luật giải tự kết thúc lại; pickleball giữ menu KẾT THÚC có khoá luật; cột giữa co thay vì tràn), 98d8a24 (OpenSpec 4.1).
- CI run 48931310728: analyze đạt; test chỉ còn 3 đỏ có sẵn trên gốc 0e29a429 (profile_screen_test x2, batch_ab_verification_test).
- Đang: merge-lane gộp main; sau đó cài lên máy (adb chưa thấy máy aa785b1a lúc kiểm).

## Đã thử
- Hiệu ứng trượt tên khi đổi chỗ (AnimatedSwitcher theo tên) → 5 test vị trí đỏ, hai tên cùng hiện 0,3s, sau chọn người giao tên lệch ô → bỏ, giữ thanh báo "Đã đổi chỗ A ↔ B" + Hoàn tác.
- Thêm key l10n ở cuối arb → đụng lane app-camera-ip-rtsp → dời key vào sau "tennisTiebreakLabel".

- Mọi tiebreak "trọng tài tự kết thúc" → 9 test luật giải đỏ (MATCH_TB10, 6-6 tới 7) → đổi: chỉ tiebreak bật tay đếm mãi, tiebreak luật gọi vẫn tự kết thúc (`tennisTiebreakByRule`).
- KẾT THÚC một bước cho pickleball → 12 test khoá luật chọn đội thắng/lý do override đỏ, bỏ qua luật pickleball → trả pickleball về menu cũ.

## Câu hỏi mở
- Mở lại trận đã kết thúc: Backend có POST /matches/:id/reopen-group-result (vòng bảng, giữ điểm) và reset-result; App chưa có nút. Chưa làm.

## Ràng buộc: không đổi (đã so)
