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

Sơ đồ sân cầu lông và tennis SHALL có hai nút tròn chỉ có biểu tượng "Hoàn tác" và "Làm lại" (tên nằm trong tooltip), cùng cỡ với nút Tiebreak và nút ⋯. Mỗi thao tác trên sân (ghi điểm, Đổi giao, đổi chỗ, đổi sân, Tiebreak, chọn người giao) SHALL là một bước Hoàn tác. Làm lại SHALL đưa lại đúng các bước Hoàn tác vừa lấy đi, theo thứ tự ngược, và SHALL bị xoá khi trọng tài chấm một bước mới. Hoàn tác và Làm lại SHALL đi được qua set đã đóng; cả hai SHALL tắt khi trận đã kết thúc.

#### Scenario: Hoàn tác rồi Làm lại một điểm tennis
- **GIVEN** trận tennis đang 15-0 sau một điểm
- **WHEN** trọng tài bấm Hoàn tác rồi bấm Làm lại
- **THEN** điểm về 0-0 rồi trở lại 15-0, và nút Làm lại mờ đi vì không còn bước

#### Scenario: Chấm điểm mới sau khi Hoàn tác
- **GIVEN** trọng tài vừa Hoàn tác một điểm
- **WHEN** trọng tài chấm một điểm khác
- **THEN** nút Làm lại mờ và không đưa lại điểm đã hoàn tác

#### Scenario: Hoàn tác điểm vừa chốt set
- **GIVEN** set 1 đang 5-0, game 40-0, và đội 1 ghi điểm chốt set 6-0
- **WHEN** trọng tài bấm Hoàn tác rồi bấm Làm lại
- **THEN** set mở lại ở 5-0, game 40-0, rồi Làm lại chốt set 6-0 lần nữa

#### Scenario: Trận đã kết thúc
- **GIVEN** trận vừa kết thúc vì một đội đủ số set thắng
- **THEN** nút Hoàn tác và Làm lại tắt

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

### Requirement: Nút Đổi giao đi đủ vòng 4 người ở tennis đánh đôi

Ở tennis đánh đôi, nút "Đổi giao" SHALL chuyển giao cho người kế tiếp trong vòng A1 → B1 → A2 → B2 → A1 mà không đổi điểm, và các game sau SHALL đi tiếp theo vòng mới. Ở đánh đơn, nút SHALL chuyển giao sang người kia.

#### Scenario: Bấm Đổi giao bốn lần giữa game
- **GIVEN** trận đôi, A1 đang giao, điểm 30-15
- **WHEN** trọng tài bấm Đổi giao bốn lần
- **THEN** người giao lần lượt là B1, A2, B2, A1 và điểm vẫn 30-15

### Requirement: Điểm chưa gửi không mất khi rời màn bấm điểm

Màn bấm điểm SHALL gửi lên server mọi điểm chưa gửi khi trọng tài đóng màn và khi app xuống nền, cho mọi môn. Điểm bấm trong lúc một lần ghi đang chạy, và điểm đầu tiên của trận chưa bắt đầu, SHALL vẫn được ghi sau khi màn đã đóng.

#### Scenario: Đóng màn ngay sau khi bấm điểm
- **GIVEN** trận cầu lông đang 0-0
- **WHEN** trọng tài bấm 2 điểm liên tiếp cho đội 1 rồi đóng màn ngay
- **THEN** server nhận lần ghi cuối là 2-0

#### Scenario: Bấm điểm khi lần ghi trước chưa xong rồi đóng màn
- **GIVEN** lần ghi 1-0 đang chờ server trả lời
- **WHEN** trọng tài bấm thêm một điểm rồi đóng màn
- **THEN** sau khi lần ghi 1-0 xong, lần ghi 2-0 được gửi, và không có hai lần ghi chạy cùng lúc

#### Scenario: Điểm đầu của trận chưa bắt đầu
- **GIVEN** trận ở trạng thái chưa bắt đầu và yêu cầu bắt đầu trận đang chạy
- **WHEN** trọng tài đóng màn
- **THEN** trận được bắt đầu một lần và điểm 1-0 vẫn được ghi

#### Scenario: Bàn thắng bóng đá đang chờ gửi
- **GIVEN** trọng tài vừa ghi một bàn cho đội 1
- **WHEN** màn đóng trước khi bàn thắng được gửi
- **THEN** server nhận bàn thắng đó

#### Scenario: App xuống nền
- **GIVEN** còn điểm chưa gửi
- **WHEN** app chuyển sang trạng thái tạm dừng
- **THEN** điểm được gửi ngay, không chờ hết thời gian gộp

### Requirement: Điểm trên máy không nhảy lùi khi đồng bộ

Mọi lần ghi điểm, đóng set và ghi sân của một trận SHALL chạy lần lượt, mỗi lúc một lần ghi. Khi server báo xung đột revision (409), màn bấm điểm SHALL giữ điểm trên máy, lấy revision mới và gửi lại tối đa 2 lần; bản server SHALL chỉ thay điểm trên máy khi trận đã kết thúc. Bản server tới trong lúc còn điểm chờ gửi hoặc đang ghi SHALL NOT thay điểm trên máy. Hoàn tác về 0-0 SHALL được gửi khi server đang có điểm khác 0.

#### Scenario: Xung đột revision
- **GIVEN** revision trên server đã tăng vì một lần ghi khác, tỉ số server vẫn 0-0
- **WHEN** trọng tài bấm một điểm và lần ghi đầu bị 409
- **THEN** màn vẫn hiện 1-0, lần ghi được gửi lại với revision mới và không hiện cảnh báo

#### Scenario: Hoàn tác về 0-0
- **GIVEN** server đã có 1-0
- **WHEN** trọng tài bấm Hoàn tác
- **THEN** server nhận lần ghi 0-0

#### Scenario: Bản server cũ tới khi đang ghi bước hoàn tác
- **GIVEN** trọng tài hoàn tác từ 2-0 về 1-0 và lần ghi 1-0 đang chạy
- **WHEN** bản server cũ 2-0 tới
- **THEN** màn vẫn hiện 1-0

#### Scenario: Bấm điểm khi đang ghi đóng set
- **GIVEN** lần ghi đóng set đang chờ server
- **WHEN** trọng tài bấm điểm đầu của set mới
- **THEN** lần ghi điểm chờ lần ghi đóng set xong và dùng revision kế tiếp

### Requirement: Gửi điểm mượt khi bấm liên tục

Điểm đầu tiên sau lúc nghỉ SHALL được gửi ngay. Các điểm bấm tiếp theo SHALL được gộp và gửi sau tối đa 250 ms, kể cả khi trọng tài bấm không ngừng. Lần ghi xong mà còn thay đổi chưa gửi SHALL được gửi ngay sau đó. Lần bấm mới sau một lần ghi lỗi SHALL được gửi ngay và đặt lại thời gian chờ thử lại.

#### Scenario: Bấm liên tục
- **GIVEN** trọng tài bấm điểm mỗi 100 ms trong 1 giây
- **WHEN** 300 ms đầu trôi qua
- **THEN** server đã nhận ít nhất một lần ghi, và nhận ít nhất 3 lần ghi trong cả giây

#### Scenario: Bấm mới sau khi ghi lỗi
- **GIVEN** nhiều lần ghi liên tiếp lỗi mạng và lần thử lại kế tiếp còn vài giây nữa
- **WHEN** trọng tài bấm một điểm mới
- **THEN** điểm được gửi ngay; nếu lần đó lại lỗi thì thử lại sau thời gian chờ ngắn nhất

### Requirement: Lịch sử hoàn tác còn sau khi đóng màn

Lịch sử Hoàn tác và Làm lại của cầu lông / tennis, và lịch sử Hoàn tác của pickleball, SHALL được lưu trên máy theo từng trận mỗi khi thay đổi. Khi mở lại màn, lịch sử SHALL chỉ được khôi phục khi tỉ số server trùng tỉ số lúc lưu; khác thì SHALL NOT khôi phục.

#### Scenario: Mở lại màn cầu lông với tỉ số không đổi
- **GIVEN** trọng tài bấm 2 điểm, hoàn tác 1 điểm (còn 1-0) rồi đóng màn
- **WHEN** mở lại màn và server vẫn 1-0
- **THEN** nút Hoàn tác và Làm lại đều bấm được; Làm lại đưa về 2-0

#### Scenario: Tỉ số đã đổi từ thiết bị khác
- **GIVEN** lịch sử được lưu lúc 2-0
- **WHEN** mở lại màn và server đang 5-0
- **THEN** nút Hoàn tác và Làm lại đều tắt

#### Scenario: Mở lại sân pickleball
- **GIVEN** trọng tài ghi một điểm (3-1) rồi đóng màn
- **WHEN** mở lại màn và server vẫn 3-1
- **THEN** nút Hoàn tác bấm được và đưa điểm về 2-1

### Requirement: Nút to hơn khi cầm ngang và không thông báo che sân khi đổi chỗ
Khi cầm điện thoại ngang, màn bấm điểm sân SHALL vẽ nút ⇄ to hơn ↶ và ↷, hàng nút dưới (+ − | Đổi giao | − +) cao ít nhất 58dp với Đổi giao ở giữa cách đều hai cặp nút. Đổi chỗ hai VĐV SHALL NOT hiện SnackBar nào.

#### Scenario: Cầm ngang nút to và cân giữa
- **WHEN** màn bấm điểm mở ở 915x412
- **THEN** ⇄ lớn hơn ↶, các nút + − Đổi giao cao >= 58dp, khoảng từ nút − trái tới Đổi giao bằng khoảng từ Đổi giao tới nút − phải
- **AND** không tràn ở 568x320, 640x360, 915x412

#### Scenario: Đổi chỗ không hiện thông báo
- **WHEN** trọng tài bấm nút ⇅ đổi chỗ hai VĐV
- **THEN** không có SnackBar nào hiện và Hoàn tác trả lại chỗ cũ
