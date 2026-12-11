## ADDED Requirements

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
