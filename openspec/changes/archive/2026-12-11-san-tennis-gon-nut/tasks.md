## 1. Gọn sơ đồ sân tennis

- [x] 1.1 Nút trên cùng cùng cỡ, không chữ; bỏ thanh Nghiệp dư/Chuyên nghiệp. Tiêu chí: `flutter test --no-pub test/match/racket_court_view_test.dart test/match/racket_court_panel_test.dart` → exit 0
- [x] 1.2 Đổi chỗ cặp đang giao tennis đôi = trao lượt giao. Tiêu chí: TC-RACKET-P-13, `racket_court_drag_test.dart` → exit 0
- [x] 1.3 Ảnh VĐV trên sân, sân nhạt hơn; pickleball không vỡ. Tiêu chí: test pickleball court (12 file) → exit 0, `flutter analyze --no-pub` các file đã sửa không lỗi mới
