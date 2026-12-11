## 1. Bảng kết quả gọn

- [x] 1.1 `shortenName` + tham số `maxFullWords`/`lineGap` cho `ParticipantSideLines`. Tiêu chí: `flutter test --no-pub test/core/participants/participant_display_test.dart` → exit 0
- [x] 1.2 Dòng trận: bỏ chấm đỏ, cột # hẹp khi đánh số, điểm xa nhau, tên tối đa 3 chữ. Tiêu chí: `flutter test --no-pub test/features/tournament/widgets/results_match_row_test.dart` → exit 0
- [x] 1.3 Test liên quan + `flutter analyze --no-pub lib/core/participants lib/features/tournament/widgets`. Tiêu chí: exit 0
