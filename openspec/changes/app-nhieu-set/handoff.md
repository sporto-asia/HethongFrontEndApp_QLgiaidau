# Handoff: App bấm điểm nhiều set nhưng chỉ lưu 1 set
<!-- Đọc file này TRƯỚC khi làm tiếp nhánh. Cập nhật TRƯỚC khi báo xong, fast-handoff, hoặc hết phiên. -->
Cập nhật: 2026-12-17 · bởi: claude (cloud) · nhánh: cloud/danh1-app-nhieu-set · OpenSpec: app-nhieu-set

## Mục tiêu
Trận nhiều set bấm trên App phải lưu và hiện đủ các set trên sơ đồ và màn tỉ số. Xem `proposal.md`.

## Trạng thái
- Xong: tìm ra nguyên nhân gốc có log. Backend chấm theo số set đặt riêng cho vòng/bảng/trận, còn App chỉ đọc số set cấp giải. Đã sửa App, kèm test TC-APP-SETS-01..04 (đỏ trước rồi mới xanh). Đã gỡ hết log debug.
- Kiểm tra:
  - `flutter test --no-pub` trên 74 file test có dùng `resolveSportConfig`/`MatchModel.fromJson`/`carryMatchConfigScoring`: 892 xanh, 30 đỏ.
  - 30 test đỏ nằm ở 6 file lịch thi đấu (`ops_*`, `schedule_*`, `referee_mode_schedule`). Chạy lại trên bản main của 2 file lib cũng đỏ đúng 30 test đó, nên là lỗi có sẵn.
  - `dart analyze` trên các file đã sửa: sạch.
- Review P2 (2026-12-17): bản sửa đầu chỉ ở `MatchModel.fromJson`, nhưng màn chấm điểm đọc trận qua `ApiMatchRepository._parseMatch`, nên chưa tới được. Đã gắn `withRoundBestOf` vào `_parseMatch` và giữ `roundBestOf` ở cả hai nhánh gộp socket. TC-APP-SETS-05 chạy đỏ trước rồi mới xanh. Test liên quan: 976 xanh, 30 đỏ có sẵn (lịch thi đấu), exit 1.
- Đang dở: không.
- Tiếp theo: người dùng duyệt PR. Trận prod đã bị chốt sai (1 set) không tự sửa lại; BTC sửa kết quả nếu cần.

## Đã thử
| Cách | Kết quả | Vì sao / bằng chứng |
|---|---|---|
| H1: notifier không gửi set kế (strict, Lite, KẾT THÚC) | loại | Log `fake.updateScoreDetails`: payload cuối có đủ 3 set hoặc 2 set |
| H1b: repository hoặc Backend cắt set khi lưu | loại | `updateScoreDetails` gửi nguyên mảng. Backend `mergeTrustedSetOverrides` và `completeMatch` lưu nguyên `sets` (chỉ ghép thêm `courtState`) |
| H1c: widget chỉ đọc set cuối | loại | `bracketSideScores` và `scoreHistory` đọc cả `scoreDetails.sets` |
| H3: App và Backend lệch số set | xác nhận | Backend `resolveEffectiveSportRules`: vòng 1 = BO1, setsToWin 1 → `autoWinner:true` với `[6-2 xong]`. App `resolveSportConfig` với cùng JSON: BO3, setsToWin 2. Lần ghi live sau set 1 là `[6-0 xong]`, không có winner |
| Ghi chú | — | `_forceWinMatch` (`live_score_screen.dart`) chỉ gửi 1 set, nhưng có overrideReason nên không khớp mẫu prod. Chưa sửa, đã ghi trong PR |

## Ràng buộc đang có
- Nguồn yêu cầu chính: mục "Cập nhật 2026-12-17" trong `CLOUD-VIEC.md` ở gốc worktree. Đọc lại sau mỗi lần compact.
- **Việc này (app-nhieu-set):**
  - Theo systematic-debugging.
  - Log NDJSON (vùng `#region` gỡ lỗi) chỉ ghi ra scratchpad, không ghi vào repo, không có PII.
  - Chỉ sửa khi log đã chứng minh, viết test đỏ trước.
  - PR riêng, không gộp.
  - Kéo thả trên App: CHƯA làm.
- **An toàn prod (giải CCTV 25 đội, 1 bảng 3, đánh 18/12):**
  - Không migration DB; không chạm DB prod/staging.
  - Sơ đồ và round_config đã lưu phải đọc, xếp hạng, đi tiếp y như main; giữ test parity 4537 mã băm (Backend).
  - Không `-u` snapshot của main.
  - Chỉ mở PR, KHÔNG gộp.
- **Luật PLAYOFF bảng (việc app-bang3 / bang-345, nhắc lại):**
  - Nhất luôn vào thẳng; Nhì mặc định xuống vớt (đổi được).
  - Nhãn ô bảng là W/L(số cặp mở màn + chỉ số bảng).
  - Vòng vớt lẻ: miễn vòng cho đội thua mở màn cuối, không cho Nhì.
  - Chip LUCKY cho đội được miễn vòng KO đầu.
  - Màu nút hạng theo nơi vào.
  - Gợi ý chia bảng: ít đội bị loại nhất → ít miễn vòng → ít trận; 25 đội = 1 bảng 3.
- **Việc của bang-345 (không phải nhánh này):** Web kéo thả cả khung Bảng. App chỉ cần đọc được hợp đồng JSON không đổi kiểu.
- **Repo:**
  - Không sửa Backend/Web.
  - Không push main, không merge-lane `--push`, không deploy.
  - Không Co-Authored-By.
  - Không đọc `.env`; chỉ copy `.env.example` → `.env` để chạy test, xoá trước khi commit.

## Ràng buộc thay đổi lần này
- Thêm: toàn bộ mục "Cập nhật 2026-12-17" của `CLOUD-VIEC.md` (lần đầu ghi vào handoff này).
- Bỏ: không.

## Câu hỏi còn mở
- Có sửa `_forceWinMatch` để gửi đủ các set đã đánh không (PR khác)?
- Có cần Backend trả `effectiveSportRules` cho trận giải đấu không? App đã ưu tiên đọc khoá này, nếu có thì App và Backend không thể lệch nữa. Việc này phải để người dùng quyết vì không được sửa Backend.
