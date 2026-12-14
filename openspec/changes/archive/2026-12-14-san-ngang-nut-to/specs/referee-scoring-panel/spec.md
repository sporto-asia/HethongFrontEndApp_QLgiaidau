## ADDED Requirements

### Requirement: Nút to hơn khi cầm ngang và không thông báo che sân khi đổi chỗ
Khi cầm điện thoại ngang, màn bấm điểm sân SHALL vẽ nút ⇄ to hơn ↶ và ↷, hàng nút dưới (+ − | Đổi giao | − +) cao ít nhất 58dp với Đổi giao ở giữa cách đều hai cặp nút. Đổi chỗ hai VĐV SHALL NOT hiện SnackBar nào.

#### Scenario: Cầm ngang nút to và cân giữa
- **WHEN** màn bấm điểm mở ở 915x412
- **THEN** ⇄ lớn hơn ↶, các nút + − Đổi giao cao >= 58dp, khoảng từ nút − trái tới Đổi giao bằng khoảng từ Đổi giao tới nút − phải
- **AND** không tràn ở 568x320, 640x360, 915x412

#### Scenario: Đổi chỗ không hiện thông báo
- **WHEN** trọng tài bấm nút ⇅ đổi chỗ hai VĐV
- **THEN** không có SnackBar nào hiện và Hoàn tác trả lại chỗ cũ
