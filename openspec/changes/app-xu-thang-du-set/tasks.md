## 1. Xử thắng đủ set

- [x] 1.1 Test đỏ TC-APP-FORCEWIN-01..04 (`test/match/force_win_sets_test.dart`)
- [x] 1.2 `forceWinSets` + `forceWinErrorMessage`, nối vào `_forceWinMatch`
- [x] 1.3 dart analyze + flutter test file liên quan, mở PR (không gộp)

## 2. Review P2

- [x] 2.1 P2-a: `ScorePanelNotifier.forceWin` lấy set đã đóng trên máy (chưa lên server), chờ lần ghi đang bay, dùng `_nextExpectedRevision` (TC-APP-FORCEWIN-05)
- [x] 2.2 P2-b: chưa có điểm → `ForceWinNoScore`, không ghi tỉ số; hộp thoại Bỏ cuộc / Không có mặt → `applyOperation` WALKOVER/NO_SHOW (TC-APP-FORCEWIN-06, 07)
