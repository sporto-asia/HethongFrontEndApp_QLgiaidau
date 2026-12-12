## ADDED Requirements

### Requirement: Hàng nút sân không bị thanh tab che

Khi màn bấm điểm xoay ngang, tab "Tính điểm | Phạm lỗi", nút thông tin và nút đóng SHALL nằm cuối hàng trên của sân, chung hàng với KẾT THÚC, Tiebreak, ⋯, và SHALL NOT chồng lên nút nào ở mọi cỡ màn ngang từ 568x320 đến 1024x768, cho pickleball, cầu lông và tennis.

#### Scenario: Tennis xoay ngang trên điện thoại rộng
- **GIVEN** trận tennis mở trên màn 915x412 xoay ngang
- **WHEN** sân hiện ra
- **THEN** khung tab không cắt khung KẾT THÚC, Tiebreak và ⋯

### Requirement: Điểm set ghi nhỏ giữa sân

Màn sân SHALL NOT hiện dải gợi ý chọn người giao và chip set ở đầu màn. Giữa sân SHALL ghi các set đã xong (ô xám) và set tennis đang đánh (ô đen), số bên trái là của đội bên trái.

#### Scenario: Set 3 đang đánh
- **GIVEN** trận tennis đã xong 6-3, 4-6, đang 5-5
- **WHEN** sân hiện ra
- **THEN** giữa sân có 6-3, 4-6, 5-5 và đầu màn không có "Set 1:"

### Requirement: Popup chọn cách kết thúc game ở 40-40

Ở game tennis thường đang 40-40 (kể cả về lại 40-40 sau AD), khi bấm + cho một đội màn SHALL hỏi "KẾT THÚC GAME" (đội đó thắng game) hay "CÁCH 2 ĐIỂM" (lên AD), có Huỷ không ghi điểm, chạm ngoài không đóng. Lựa chọn SHALL là một bước Hoàn tác / Làm lại. Tiebreak SHALL NOT hỏi.

#### Scenario: Chọn kết thúc game rồi Hoàn tác
- **GIVEN** game đang 40-40
- **WHEN** bấm + cho đội 1, chọn "KẾT THÚC GAME", rồi Hoàn tác
- **THEN** đội 1 thắng game, sau Hoàn tác điểm về 40-40

### Requirement: Tiebreak do trọng tài kết thúc

Trong tiebreak mỗi điểm SHALL cộng 1. Tiebreak trọng tài bật tay SHALL NOT tự kết thúc; tiebreak luật giải gọi (hoà ở mốc tiebreak, super tiebreak set quyết định) SHALL tự kết thúc ở mốc cấu hình khi cách 2 điểm. Tắt công tắc Tiebreak khi có đội dẫn SHALL cho đội đó thắng game tiebreak; khi đang hoà công tắc SHALL bị khoá.

#### Scenario: Tiebreak bật tay, trọng tài kết thúc 9-7
- **GIVEN** set 3-3, trọng tài bật Tiebreak, đếm tới 9-7
- **WHEN** trọng tài tắt Tiebreak
- **THEN** set thành 4-3, game sau là game thường

#### Scenario: Tiebreak theo luật ở 6-6
- **GIVEN** set 6-6, giải cấu hình tiebreak tới 7
- **WHEN** đội 1 lên 7-5
- **THEN** set thành 7-6 và đóng, không cần tắt công tắc

### Requirement: KẾT THÚC trận một bước

Ở sân tennis, bấm KẾT THÚC SHALL mở một hộp ghi kết quả theo tỉ số đang có (set đang đánh chốt như hiện tại). Có đội dẫn số set: XÁC NHẬN SHALL kết thúc trận luôn; đang hoà: SHALL cho chọn đội thắng. Kết quả chưa đủ luật SHALL gửi kèm lý do trọng tài kết thúc.

#### Scenario: Kết thúc khi đang dẫn
- **GIVEN** tennis 6-3, 4-6, 6-4 đang đánh dở
- **WHEN** trọng tài bấm KẾT THÚC rồi XÁC NHẬN
- **THEN** trận kết thúc, đội 1 thắng 2-1

### Requirement: Đổi giao và đổi chỗ trong tennis

Nút "Đổi giao" SHALL chuyển giao cho người giao game kế tiếp theo vòng và các game sau SHALL tiếp tục vòng đó. Nút ↕ của cặp đang giao SHALL chỉ đổi chỗ hai người, giữ người giao.

#### Scenario: Đổi chỗ cặp đang giao
- **GIVEN** tennis đôi, Binh đang giao
- **WHEN** bấm ↕ của cặp Binh
- **THEN** Binh và An đổi ô, Binh vẫn giao
