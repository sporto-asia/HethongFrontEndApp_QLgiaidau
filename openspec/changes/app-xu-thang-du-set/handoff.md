# Handoff: Xử thắng gửi đủ set
Cập nhật: 2026-12-17 · bởi: claude (cloud) · nhánh: cloud/danh1-app-xu-thang-du-set · OpenSpec: app-xu-thang-du-set

## Mục tiêu
Nút "Xử thắng" không làm mất các set đã đánh. Xem `proposal.md`.

## Trạng thái
- Xong:
  - Test TC-APP-FORCEWIN-01..04: chạy đỏ trước (4 lỗi), sau khi sửa thì xanh 4/4.
  - `flutter test --no-pub` trên test mới và 7 file test có import `live_score_screen.dart`: 66 xanh, 2 bỏ qua, exit 0.
  - `dart analyze` trên các file đã sửa: sạch, exit 0.
- Tiếp theo: người dùng duyệt PR.

## Đã thử
| Cách | Kết quả | Vì sao / bằng chứng |
|---|---|---|
| Gửi set dở luôn ở dạng chưa xong (phương án B) | bỏ | Ở giải thường, 6-4, 3-6 + 2-1 thành hoà 1-1 về set nên Backend từ chối. Người dùng chốt phương án A |
| Đọc Backend main, `matches.service.ts` | đã đọc | `validateBasicOverrideScoreDetails` (853-925). Chặn "đội thắng phải nhiều set hơn" ở `updateScore` (2322-2379) |

## Ràng buộc đang có
- Chỉ sửa App; không đụng Backend/Web/DB.
- PR riêng, không gộp. Không Co-Authored-By.
- Nguồn yêu cầu chính: mục "Cập nhật 2026-12-17" trong `CLOUD-VIEC.md`.

## Ràng buộc thay đổi lần này
- Thêm: người dùng chốt phương án A cho set đang đánh (đang dẫn thì gửi là xong, hoà thì gửi chưa xong và đặt cuối, 0-0 thì bỏ). Khi Backend từ chối thì hiện thông báo rõ.
- Bỏ: không.

## Câu hỏi còn mở
- Chưa có widget test bấm nút "Xử thắng" từ đầu tới cuối; phần logic đã được test qua hàm thuần.
