## Why

Bảng kết quả (tab Kết quả) đang viết tắt tên VĐV kiểu `A. S. QA`, khó nhận ra người; chấm đỏ cạnh số thứ tự lặp ý với gạch đỏ bên trái; cột số thứ tự rộng làm cặp đấu xa số, hai số điểm sát nhau.

## What Changes

- Tên VĐV ở bảng kết quả hiện đầy đủ tối đa 3 chữ, dài hơn thì viết tắt các chữ đầu (`shortenName`).
- Bỏ chấm đỏ cạnh số thứ tự của trận đang đấu (gạch đỏ bên trái đã báo).
- Người xem (số thứ tự 1, 2, …): cột # hẹp 24 thay 44, cặp đấu sát số. Ban tổ chức giữ 44 cho mã `#V1602`.
- Hai VĐV một bên sát nhau hơn (đệm dòng 0.5), dòng "vs" cao hơn để hai số điểm cách xa nhau; cột Kết quả hẹp 48 thay 56.

## Impact

- `lib/core/participants/participant_display.dart` (`shortenName`, `ParticipantSideLines.maxFullWords`/`lineGap`, mặc định giữ nguyên cho chỗ khác)
- `lib/features/tournament/widgets/results_match_row.dart`, `results_match_board.dart`
- Test: `results_match_row_test.dart` (TC-RBR-40..44), `participant_display_test.dart` (TC-PD-SHORT), `results_match_board_test.dart` (TC-BOARD-04 đổi: không còn chấm đỏ)
