## MODIFIED Requirements

### Requirement: Giao diện bấm điểm trọng tài theo bản cổ điển

Màn bấm điểm trọng tài SHALL dùng bố cục cổ điển (thẻ đội ngang cho rally, sơ đồ sân cho pickleball/cầu lông/tennis, thanh tab Tính điểm | Phạm lỗi). Tennis SHALL chấm đúng luật của giải/hạng mục; màn bấm điểm SHALL NOT có thanh chọn Nghiệp dư/Chuyên nghiệp.

#### Scenario: Trọng tài mở sân tennis trước điểm đầu
- **GIVEN** giải tennis đánh 3 set, có AD, trận chưa có điểm
- **WHEN** màn sơ đồ sân tennis mở ra
- **THEN** không có thanh Nghiệp dư/Chuyên nghiệp và trận đếm 3 set, có AD như cấu hình giải

#### Scenario: Sân cầu lông hoặc chỉ xem
- **GIVEN** trận cầu lông, hoặc trận tennis ở chế độ chỉ xem
- **WHEN** màn sơ đồ sân mở ra
- **THEN** không có thanh chọn chế độ

### Requirement: Hoàn tác và Làm lại trên sơ đồ sân cầu lông / tennis

Sơ đồ sân cầu lông và tennis SHALL có hai nút tròn chỉ có biểu tượng "Hoàn tác" và "Làm lại" (tên nằm trong tooltip), cùng cỡ với nút Tiebreak và nút ⋯. Làm lại SHALL đưa lại đúng các bước Hoàn tác vừa lấy đi, theo thứ tự ngược, và SHALL bị xoá khi trọng tài chấm một bước mới hoặc khi đã sang set mới.

#### Scenario: Hoàn tác rồi Làm lại một điểm tennis
- **GIVEN** trận tennis đang 15-0 sau một điểm
- **WHEN** trọng tài bấm Hoàn tác rồi bấm Làm lại
- **THEN** điểm về 0-0 rồi trở lại 15-0, và nút Làm lại mờ đi vì không còn bước

#### Scenario: Chấm điểm mới sau khi Hoàn tác
- **GIVEN** trọng tài vừa Hoàn tác một điểm
- **WHEN** trọng tài chấm một điểm khác
- **THEN** nút Làm lại mờ và không đưa lại điểm đã hoàn tác

## ADDED Requirements

### Requirement: Nút đổi chỗ ở cả hai nửa sân và ảnh VĐV trên sân

Sơ đồ sân đôi (pickleball, cầu lông, tennis) SHALL có nút đổi chỗ ở cả hai nửa sân. Ở tennis đôi, nút đổi chỗ của cặp đang giao SHALL trao lượt giao cho đồng đội, theo đúng luật như khi chạm vào người đó. Ô VĐV SHALL hiện ảnh đại diện khi có (không có ảnh thì hiện biểu tượng người), và màu ô sân SHALL nhạt hơn để tên và ảnh nổi rõ.

#### Scenario: Đổi người ở cặp đang giao tennis đôi
- **GIVEN** trận tennis đôi, đội 1 giao và Binh đang giao
- **WHEN** trọng tài bấm nút đổi chỗ ở nửa sân đội 1
- **THEN** An thành người giao, vẫn là đội 1 giao

#### Scenario: VĐV có ảnh
- **GIVEN** VĐV Lan có ảnh đại diện
- **WHEN** sơ đồ sân hiện ra
- **THEN** ô của Lan hiện ảnh đó thay cho biểu tượng người
