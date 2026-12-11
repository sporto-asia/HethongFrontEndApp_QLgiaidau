## ADDED Requirements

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
