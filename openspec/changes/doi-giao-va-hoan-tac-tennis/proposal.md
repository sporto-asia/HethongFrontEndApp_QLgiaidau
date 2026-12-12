## Why

Trên sân tennis đánh đôi, nút "Đổi giao" chỉ chuyển qua lại giữa hai người đầu của mỗi đội (A1 ↔ B1), không đi đủ vòng 4 người. Hoàn tác / Làm lại thì tắt hẳn ngay khi có set đóng, nên trọng tài không lấy lại được điểm vừa chốt set hay các bước trước đó.

## What Changes

- "Đổi giao" (đánh đôi) chuyển giao cho người kế tiếp trong vòng 4 người A1 → B1 → A2 → B2 → A1, giữ nguyên điểm; các game sau đi tiếp theo vòng mới. Đánh đơn giữ cách cũ (đổi sang người kia).
- Hoàn tác / Làm lại đi xuyên qua set đã đóng (mở lại set, rồi đóng lại khi Làm lại). Chỉ khoá khi trận đã kết thúc (mở lại trận đã xong là việc của server).
- Mọi thao tác trên sân (ghi điểm, Đổi giao, đổi chỗ, đổi sân, Tiebreak, chọn người giao) vẫn là một bước Hoàn tác.

## Impact

- `lib/domain/services/tennis_serve_state.dart`: thêm `tennisRotateServe`.
- `lib/features/match/notifiers/score_panel_notifier.dart`, `score_panel_racket.dart`, `score_panel_state.dart`: `racketRotateServer` dùng hàm mới; bỏ điều kiện `closedSetCount` của Hoàn tác / Làm lại.
- Test: `test/match/score_panel_notifier_tennis_test.dart` (TC-TN-ROT), `test/match/score_panel_notifier_racket_test.dart` (TC-RACKET-N-05 đổi theo luật mới), `test/match/racket_court_panel_test.dart` (TC-RACKET-REDO-UI-04).
