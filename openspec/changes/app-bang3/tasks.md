## 1. Model
- [x] 1.1 Parse `groups[]`, `draw[]`, `fixture.group`, `source.rank/group`, `table` (TC-APP-BANG3-01). Xong: `flutter test --no-pub test/domain/playoff_bracket_test.dart` xanh.

## 2. Đội lẻ
- [x] 2.1 Port `playoff-odd-entry.ts` → `lib/features/bracket/utils/playoff_odd_entry.dart` (TC-APP-BANG3-07). Xong: `test/features/playoff_odd_entry_test.dart` xanh.
- [x] 2.2 Form nội dung có PLAYOFF + Thể thức chung kết + Đội lẻ, lưu đúng payload (TC-APP-BANG3-08). Xong: `test/features/division_editor_playoff_test.dart` xanh.

## 3. Thẻ Bảng
- [x] 3.1 `PlayoffGroupCard`: bảng chéo, ‹ › 2 lượt, xếp hạng tô màu, không "Đi tiếp" (TC-APP-BANG3-02..04), ở 360/768/1280 không tràn. Xong: `test/features/playoff_group_card_test.dart` + `test/features/public_bracket_playoff_test.dart` + `test/features/stage_operations_repository_test.dart`.xanh.
- [x] 3.2 Form hoà gửi đúng body (TC-APP-BANG3-05). Xong: test trong `playoff_group_card_test.dart`.
- [x] 3.3 Sơ đồ: thẻ Bảng trong trang Vòng 1, chip Bảng k cuộn tới bảng, nhãn nghiêng (TC-APP-BANG3-06). Xong: `test/features/playoff_stage_view_bang3_test.dart` xanh.

## 4. Kiểm
- [x] 4.1 `flutter analyze --no-pub` trên file đã sửa + `flutter test --no-pub` các file test trên.

## 5. Luật cập nhật 2026-12-17
- [x] 5.1 Nhất luôn vào thẳng (đọc/lưu/form), gợi ý theo ít đội bị loại → ít miễn vòng → ít trận; 25/23/27 → 1 bảng. Xong: `test/features/playoff_odd_entry_test.dart`, `test/features/division_editor_playoff_test.dart` xanh.
- [x] 5.2 Nhãn W/L(mở màn + bảng) cho hạng bảng ở ô trống và form hoà; chip LUCKY khi miễn vòng loại trực tiếp đầu. Xong: `test/features/playoff_labels_test.dart`, `test/features/playoff_stage_view_bang3_test.dart` xanh.
