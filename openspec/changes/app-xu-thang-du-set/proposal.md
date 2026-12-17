## Why

Nút "Xử thắng" (`_forceWinMatch`) chỉ gửi 1 set, là tỉ số set đang đánh và luôn gửi ở dạng đã xong. Vì vậy mọi set đã đánh trước đó bị xoá khỏi `score_details`. Set dở 0-0 hoặc đang hoà còn bị Backend từ chối ("không được phép hòa").

## What Changes

- Gửi đủ các set đã xong (giữ nguyên tỉ số) cộng thêm set đang đánh:
  - Có điểm và một đội đang dẫn: gửi `isFinished:true`, set được tính cho đội dẫn.
  - Đang hoà: gửi `isFinished:false`, đặt cuối mảng.
  - Đang 0-0: bỏ, không gửi.
- `p1SetsWon`/`p2SetsWon` tính từ chính mảng set đã gửi. Giữ `overrideReason`, winner/loser và `expectedRevision`.
- Giải thường (không Lite) mà Backend từ chối vì đội được xử thắng không dẫn về số set: hiện "Đội này đang không dẫn về số set, chưa thể xử thắng" thay vì lỗi chung.
- Không đổi Backend, Web hay DB.

## Impact

- File sửa: `lib/features/match/screens/live_score_screen.dart`, `lib/features/match/utils/force_win_sets.dart`.
- Chuỗi mới: l10n `liveForceWinNotAhead` (vi + en).
- Test: `test/match/force_win_sets_test.dart`.
