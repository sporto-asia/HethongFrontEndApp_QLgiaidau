## Why
Cầm điện thoại ngang, nút ⇄ đổi sân nhỏ bằng ↶ ↷, hàng nút dưới (+ − | Đổi giao | − +) nhỏ và để trống hai bên; thông báo "Đã đổi chỗ A ↔ B" che hết sân mỗi lần đổi chỗ.

## What Changes
- Cầm ngang: nút ⇄ to hơn ↶ ↷; hàng nút dưới to hơn, Đổi giao nằm đúng giữa.
- Bỏ SnackBar "Đã đổi chỗ" (key l10n `courtSwapped` giữ lại, chưa xoá). Hoàn tác (↶) vẫn trả lại chỗ cũ khi đó là một bước.
- Màn cầm dọc giữ nguyên. Áp dụng cho tennis, pickleball, cầu lông.

## Impact
- `lib/features/match/widgets/pickleball_court_scoreboard.dart`, `racket_court_panel.dart`.
