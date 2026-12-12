## 1. Đổi giao vòng 4 người

- [x] 1.1 Test TC-TN-ROT (đôi: 4 lần bấm ở 30-15, các game sau theo vòng mới, Hoàn tác / Làm lại từng lần), thấy đỏ.
- [x] 1.2 `tennisRotateServe` trong `tennis_serve_state.dart`; `racketRotateServer` gọi hàm này.

## 2. Hoàn tác / Làm lại qua set đã đóng

- [x] 2.1 TC-RACKET-N-05 đổi theo luật mới (cầu lông + tennis mở lại set, trận xong thì tắt), thấy đỏ.
- [x] 2.2 Bỏ điều kiện `closedSetCount`; chỉ khoá khi trận đã kết thúc.
- [x] 2.3 TC-RACKET-REDO-UI-04: trên sân ở 30-15, Hoàn tác / Làm lại qua cả Đổi giao lẫn điểm.

## 3. Kiểm tra

- [x] 3.1 CI nhánh (run 48944123185): 5677 đạt, 129 đỏ, trùng đúng 129 test đỏ sẵn của main (so từng tên), không thêm test đỏ mới.
