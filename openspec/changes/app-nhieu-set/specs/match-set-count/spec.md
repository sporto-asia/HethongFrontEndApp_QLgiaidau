## ADDED Requirements

### Requirement: App đếm số set như Backend

App SHALL dùng số set (best-of) của trận theo cùng thứ tự Backend: `matchConfig`, vòng của bảng, vòng của stage, bảng, stage, rồi mới tới luật cấp giải.

#### Scenario: Vòng 1 đặt 1 set, giải BO3

- **WHEN** trận vòng 1 có `stage.roundConfig.rounds["1"].bestOf = 1` và luật giải `setsToWin = 2`
- **THEN** App chấm trận đó là 1 set thắng (setsToWin = 1); trận vòng 2 vẫn 2 set thắng

#### Scenario: Tin socket thiếu stage

- **WHEN** tin cập nhật điểm qua socket không có `stage`/`group`
- **THEN** số set theo vòng đã đọc từ trận đầy đủ vẫn giữ nguyên
