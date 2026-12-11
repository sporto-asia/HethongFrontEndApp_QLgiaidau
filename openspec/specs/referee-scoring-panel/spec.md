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

### Requirement: Hoàn tác và Làm lại trên sơ đồ sân cầu lông / tennis

Sơ đồ sân cầu lông và tennis SHALL có hai nút Lavish có chữ "Hoàn tác" và "Làm lại". Làm lại SHALL đưa lại đúng các bước Hoàn tác vừa lấy đi, theo thứ tự ngược, và SHALL bị xoá khi trọng tài chấm một bước mới hoặc khi đã sang set mới.

#### Scenario: Hoàn tác rồi Làm lại một điểm tennis
- **GIVEN** trận tennis đang 15-0 sau một điểm
- **WHEN** trọng tài bấm Hoàn tác rồi bấm Làm lại
- **THEN** điểm về 0-0 rồi trở lại 15-0, và nút Làm lại mờ đi vì không còn bước

#### Scenario: Chấm điểm mới sau khi Hoàn tác
- **GIVEN** trọng tài vừa Hoàn tác một điểm
- **WHEN** trọng tài chấm một điểm khác
- **THEN** nút Làm lại mờ và không đưa lại điểm đã hoàn tác
