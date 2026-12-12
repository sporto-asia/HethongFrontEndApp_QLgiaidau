## ADDED Requirements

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
