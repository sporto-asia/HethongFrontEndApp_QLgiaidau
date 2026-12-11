# referee-scoring-panel Specification

## Purpose
Màn bấm điểm của trọng tài trong App (modal chấm điểm, panel rally, sơ đồ sân pickleball/cầu lông/tennis): bố cục người dùng thấy khi chấm và các lựa chọn phải có trước điểm đầu tiên.

## Requirements

### Requirement: Giao diện bấm điểm trọng tài theo bản cổ điển

Màn bấm điểm trọng tài SHALL dùng bố cục cổ điển (thẻ đội ngang cho rally, sơ đồ sân cho pickleball/cầu lông/tennis, thanh tab Tính điểm | Phạm lỗi) và SHALL giữ cách chọn chế độ tennis Nghiệp dư/Chuyên nghiệp trước điểm đầu tiên.

#### Scenario: Trọng tài mở sân tennis trước điểm đầu
- **GIVEN** trận tennis chưa có điểm và trọng tài có quyền chấm
- **WHEN** màn sơ đồ sân tennis mở ra
- **THEN** dưới sơ đồ sân có thanh chọn Nghiệp dư (1 set · No-Ad) / Chuyên nghiệp, mặc định Nghiệp dư, chạm Chuyên nghiệp thì notifier đổi `refereeTier`, kể cả khi trận còn lên lịch

#### Scenario: Sân cầu lông hoặc chỉ xem
- **GIVEN** trận cầu lông, hoặc trận tennis ở chế độ chỉ xem
- **WHEN** màn sơ đồ sân mở ra
- **THEN** không có thanh chọn chế độ
