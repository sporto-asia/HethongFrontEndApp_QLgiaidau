# referee-scoring-panel Specification

## Purpose
Màn bấm điểm của trọng tài trong App (modal chấm điểm, panel rally, sơ đồ sân pickleball/cầu lông/tennis): bố cục người dùng thấy khi chấm và các lựa chọn phải có trước điểm đầu tiên.

## Requirements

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

### Requirement: Nút Tiebreak trên sơ đồ sân tennis

Sơ đồ sân tennis SHALL có nút "Tiebreak" trên hàng nút trên cùng để trọng tài cho game đang chơi đếm theo tiebreak, hoặc trả về game thường. Nút SHALL chỉ bấm được khi game chưa có điểm, trận chưa kết thúc và không phải match tie-break do luật bắt buộc. Mỗi lần bấm SHALL là một bước Hoàn tác / Làm lại như chấm điểm.

#### Scenario: Bật tiebreak rồi Hoàn tác, Làm lại
- **GIVEN** trận tennis ở đầu một game, 0-0
- **WHEN** trọng tài bấm Tiebreak, rồi Hoàn tác, rồi Làm lại
- **THEN** game chuyển sang đếm tiebreak, về game thường, rồi lại là tiebreak

#### Scenario: Game đã có điểm
- **GIVEN** game đang có điểm 15-0
- **WHEN** trọng tài nhìn nút Tiebreak
- **THEN** nút mờ và không đổi cách đếm

#### Scenario: Thắng game tiebreak
- **GIVEN** set đang 3-3 và trọng tài đã bật Tiebreak
- **WHEN** một đội thắng 7 điểm cách 2
- **THEN** set thành 4-3 và game tiếp theo đếm 15-30-40 như thường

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
