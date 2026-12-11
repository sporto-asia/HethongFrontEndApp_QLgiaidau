## ADDED Requirements

### Requirement: Hàng nút sân không bị thanh tab che

Khi màn bấm điểm xoay ngang, tab "Tính điểm | Phạm lỗi", nút thông tin, nút đóng và chip set đã xong SHALL nằm chung một hàng với nút của sân (KẾT THÚC, Hoàn tác, Làm lại, Tiebreak, ⋯) và SHALL NOT chồng lên nhau ở mọi cỡ màn ngang từ 568x320 đến 1366x1024, cho cả pickleball, cầu lông và tennis.

#### Scenario: Tennis xoay ngang trên điện thoại rộng
- **GIVEN** trận tennis đôi mở trên màn 915x412 xoay ngang
- **WHEN** sơ đồ sân hiện ra
- **THEN** khung của Hoàn tác, Làm lại, Tiebreak và ⋯ không cắt khung tab "Tính điểm", "Phạm lỗi", nút thông tin và nút đóng, và bấm được từng nút

#### Scenario: Màn ngang hẹp
- **GIVEN** trận pickleball mở trên màn 568x320
- **WHEN** sơ đồ sân hiện ra
- **THEN** không có lỗi tràn và không nút nào bị che

### Requirement: Popup chọn cách kết thúc game ở 40-40

Ở game tennis thường (không phải tiebreak) đang 40-40, khi trọng tài bấm + cho một đội, màn SHALL hiện popup với hai nút lớn "KẾT THÚC GAME" và "CÁCH 2 ĐIỂM" cùng nút Huỷ. "KẾT THÚC GAME" SHALL cho đội đó thắng game; "CÁCH 2 ĐIỂM" SHALL cho đội đó lên AD. Lựa chọn SHALL là một bước Hoàn tác / Làm lại. Huỷ hoặc chạm ra ngoài SHALL NOT ghi điểm.

#### Scenario: Chọn kết thúc game
- **GIVEN** game đang 40-40, set 2-2
- **WHEN** trọng tài bấm + cho đội 1 rồi chọn "KẾT THÚC GAME"
- **THEN** set thành 3-2 và game mới 0-0

#### Scenario: Chọn cách 2 điểm rồi Hoàn tác, Làm lại
- **GIVEN** game đang 40-40
- **WHEN** trọng tài bấm + cho đội 2, chọn "CÁCH 2 ĐIỂM", bấm Hoàn tác rồi Làm lại
- **THEN** đội 2 lên AD, về lại 40-40, rồi lại AD cho đội 2

#### Scenario: Huỷ
- **GIVEN** game đang 40-40
- **WHEN** trọng tài bấm + cho đội 1 rồi bấm Huỷ
- **THEN** điểm vẫn 40-40 và không có bước Hoàn tác mới

#### Scenario: Không hỏi khi không phải 40-40
- **GIVEN** game đang 30-40, hoặc đang tiebreak, hoặc là trận pickleball/cầu lông
- **WHEN** trọng tài bấm + cho một đội
- **THEN** điểm được ghi ngay, không có popup
