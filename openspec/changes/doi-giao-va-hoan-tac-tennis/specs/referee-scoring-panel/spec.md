## MODIFIED Requirements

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

## ADDED Requirements

### Requirement: Nút Đổi giao đi đủ vòng 4 người ở tennis đánh đôi

Ở tennis đánh đôi, nút "Đổi giao" SHALL chuyển giao cho người kế tiếp trong vòng A1 → B1 → A2 → B2 → A1 mà không đổi điểm, và các game sau SHALL đi tiếp theo vòng mới. Ở đánh đơn, nút SHALL chuyển giao sang người kia.

#### Scenario: Bấm Đổi giao bốn lần giữa game
- **GIVEN** trận đôi, A1 đang giao, điểm 30-15
- **WHEN** trọng tài bấm Đổi giao bốn lần
- **THEN** người giao lần lượt là B1, A2, B2, A1 và điểm vẫn 30-15
