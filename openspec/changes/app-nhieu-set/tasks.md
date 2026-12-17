## 1. Dò lỗi

- [x] 1.1 Log NDJSON (scratchpad) từng chặng: notifier → payload → Backend resolve/validate → lưu → hiển thị
- [x] 1.2 Chứng minh: App BO3, Backend BO1, lần ghi live sau set 1 bị Backend tự chốt

## 2. Sửa (TDD)

- [x] 2.1 Test đỏ TC-APP-SETS-01..04 (`test/domain/match_round_best_of_test.dart`)
- [x] 2.2 `matchBestOfOverride` + `roundBestOf` trong `resolveSportConfig`, giữ qua socket
- [x] 2.3 Gỡ hết log debug, chạy test liên quan, mở PR (không gộp)

## 3. Review P2

- [x] 3.1 Đường REST/socket thật (`ApiMatchRepository._parseMatch` → `_readSportRules`) cũng gắn `roundBestOf` (`withRoundBestOf`)
- [x] 3.2 Tin socket có `matchConfig` giữ `roundBestOf` (`carryRoundBestOf`), test TC-APP-SETS-05
