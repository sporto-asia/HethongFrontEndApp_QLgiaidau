## MODIFIED Requirements

### Requirement: Chỗ hẹp viết tắt, chỗ rộng hiển thị đầy đủ

Hệ thống SHALL dùng `ParticipantLabel` với `compact` cho sơ đồ nhánh, thẻ trận, lịch sân, overlay và điều khiển tỉ số. Ở PLAYERS, mỗi bên MUST là một dòng: tối đa 2 avatar chồng nhau và tên các VĐV nối bằng " / "; compact viết tắt bằng `abbreviateName`, tên đầy đủ qua Tooltip hoặc nhấn giữ. Danh sách, bảng xếp hạng, roster và Excel MUST hiển thị tên đầy đủ. Bảng kết quả MUST hiển thị tối đa 3 chữ đầy đủ của tên VĐV; các chữ đứng trước 3 chữ cuối viết tắt bằng `shortenName`. Tên đội MUST NOT bị viết tắt; tên dài cắt bằng "…" kèm Tooltip.

#### Scenario: Thẻ trận compact hiển thị hai VĐV

- **WHEN** một đội không có tên và có hai VĐV `Nguyễn Văn An`, `Trần Văn Bình` ở chế độ compact
- **THEN** hiển thị đúng một dòng `N. V. An / T. V. Bình` kèm hai avatar chồng nhau, Tooltip là tên đầy đủ, không tràn khung

#### Scenario: Avatar không có ảnh

- **WHEN** VĐV `Nguyễn Văn An` không có `avatarUrl`
- **THEN** avatar hiện chữ `N`, không hiện `NA`

#### Scenario: Tên đội dài ở danh sách

- **WHEN** tên đội dài hơn chiều rộng khung ở chế độ đầy đủ
- **THEN** tên được cắt bằng "…" và Tooltip hiển thị tên đầy đủ, không hiển thị viết tắt

#### Scenario: Bảng kết quả rút tên dài hơn 3 chữ

- **WHEN** bảng kết quả hiển thị VĐV `Phạm Nguyễn Quỳnh Như Anh` và `Nguyễn Văn An`
- **THEN** hiển thị `P. N. Quỳnh Như Anh` và `Nguyễn Văn An`, không viết tắt kiểu `N. V. An`
