# Handoff app-bang3 (App Flutter, nhánh cloud/danh1-app-bang3)

## Mục tiêu
App làm y Web các chức năng Bảng 3 (#51–#55 Web, #27–#29 Backend): ô Đội lẻ khi tạo/sửa nội dung PLAYOFF, đọc `groups[]`, thẻ Bảng trong sơ đồ (bảng chéo ⇄ xếp hạng, ‹ › 2 lượt), hạng tô màu, chốt hoà theo bảng, chip "Bảng k", nhãn nghiêng. Audit: `audit.md`.

## Trạng thái
Xong mục 1–5 và 7 của audit; mục 6 (kéo thả PLAYOFF) KHÔNG làm vì App chưa có hệ kéo thả cho sơ đồ PLAYOFF_KNOCKOUT — chờ người dùng quyết. Đã push nhánh, mở PR, chưa merge.

## Đã thử
- `dart format` cả file test cũ → diff phình 400 dòng vì file gốc không theo format → khôi phục từ HEAD và chèn tay; chỉ format file mới.
- `flutter analyze` trên máy lỗi `PathNotFoundException .../flutter-3.47.9/dev` (bản SDK thiếu thư mục dev) → dùng `dart analyze` cho đúng file đã sửa.
- Test cần `.env`: chép `.env.example` (như CI) rồi xoá sau khi chạy.

## Ràng buộc
- Không sửa Backend/Web; dùng sẵn `GET /tournaments/:id/bracket?divisionId=` và `PATCH /tournaments/:id/divisions/:divisionId/bracket/playoff-group` (gửi `groupIndex` chỉ khi ≠ 1).
- Form Đội lẻ lưu `roundConfig.playoffOddEntry` như Web (`null` khi sửa + Như cũ; không gửi `groups` = 1, `legs` = 1).
- So với ràng buộc lúc nhận việc: không đổi (đã so).

## Cập nhật 2026-12-17
- Áp luật Backend #31 / Web #57 + người dùng chốt (xem `audit.md` cuối). Kéo thả PLAYOFF: người dùng chốt CHƯA làm.
- Gợi ý App đã theo tiêu chí mới (ít đội bị loại trước); Web #57 còn tiêu chí cũ (25 → 5 bảng) — agent bang-345 cần làm Web/Backend cho khớp.
- Ràng buộc so với lúc nhận việc: đổi (Nhất luôn vào thẳng, tiêu chí gợi ý, nhãn W/L, LUCKY) — đã ghi ở trên.

## Câu hỏi mở
- Agent bang-345 thêm bảng 4/5 đội (`groups[].size`, `groupSizes`, `third`): App đã đọc tolerant (bảng N đội, hạng không có trận đích → Bị loại), nhưng form Đội lẻ vẫn chỉ Bảng 3 và form hoà gửi đúng số đội của bảng (Backend main bắt buộc 3). Cần một lượt nữa khi hợp đồng mới lên main.
- `test/features/playoff_stage_view_test.dart` có 2 test đỏ sẵn trên main (tìm "PLAYOFF · 2/3" — stepper không còn hiện vị trí), không thuộc việc này.
