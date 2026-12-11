# referee-scoring-panel Specification

## Purpose
TBD - created by archiving change revert-giao-dien-bam-diem. Update Purpose after archive.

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
