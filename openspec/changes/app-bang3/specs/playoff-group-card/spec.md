## ADDED Requirements

### Requirement: Đọc nhiều Bảng 3 từ API sơ đồ
App SHALL đọc `roundConfig.playoff.groups[]` (index, status, order, resolution, table, playedCount, totalCount), `draw[]`, `fixture.group`, `source.rank`, `source.group`; SHALL bỏ qua field không biết và chịu được bảng có hơn 3 đội.

#### Scenario: Server mới có groups
- **WHEN** API trả `groups` hai phần tử và fixture GROUP có `group: 2`
- **THEN** sơ đồ hiện hai thẻ "Bảng 1", "Bảng 2", mỗi thẻ chỉ có đội của bảng đó

#### Scenario: Server cũ chỉ có group
- **WHEN** API không có `groups` mà có `group`
- **THEN** App coi đó là Bảng 1 như trước

### Requirement: Thẻ Bảng trong sơ đồ
Trang "Vòng 1" SHALL hiện thẻ Bảng dưới các trận mở màn thay cho thẻ trận bảng, có header xám, chip "x/y trận", chip trạng thái, nút Xếp hạng chuyển giữa bảng chéo và bảng xếp hạng, và nút ‹ › khi bảng đá 2 lượt.

#### Scenario: Bảng 2 lượt
- **WHEN** fixture GROUP có `round` 1 và 2
- **THEN** thẻ hiện "Lượt 1 / 2" với nút ‹ bị tắt và nút › chuyển sang lượt 2

#### Scenario: Chưa có trận nào
- **WHEN** các trận bảng chưa đá
- **THEN** ô bảng chéo hiện "–" và chip "0/3 trận"

### Requirement: Bảng xếp hạng gọn như Web
Bảng xếp hạng SHALL có cột #, Đội, T-B, Hiệu set (chỉ khi có), HS, Game; nút hạng tô màu theo nơi đội đi tiếp và có nhãn đọc màn hình "hạng · nơi đi"; SHALL KHÔNG có cột "Đi tiếp" hay dòng "Xếp theo".

#### Scenario: Đã xếp hạng
- **WHEN** bảng RANKED, hạng 1 vào thẳng Bán kết, hạng 2 xuống vớt
- **THEN** nút "1" màu xanh nhãn "1 · Vào Bán kết", "2" màu cam "2 · Xuống vớt", "3" màu xám "3 · Bị loại"

#### Scenario: Chưa xếp hạng
- **WHEN** bảng WAITING
- **THEN** cột # hiện "—", không có dòng lý do

### Requirement: Chốt hoà tuyệt đối
Người quản lý SHALL chọn được phương án và thứ tự khi bảng TIED; App SHALL gửi `PATCH .../bracket/playoff-group` với `groupIndex` khi bảng ≠ 1 và tải lại sơ đồ.

#### Scenario: Chốt thành công
- **WHEN** chọn Bốc thăm công khai, TV1, TV2, Bị loại rồi bấm Chốt thứ hạng ở Bảng 2
- **THEN** App gửi `{method: DRAW, orderedParticipantIds, groupIndex: 2}`

#### Scenario: Lỗi lưu
- **WHEN** API trả lỗi
- **THEN** form hiện "Không chốt được thứ hạng nhóm PLAYOFF." và giữ lựa chọn

### Requirement: Ô Đội lẻ khi tạo/sửa nội dung PLAYOFF
Form nội dung SHALL có thể thức "PLAYOFF + Loại trực tiếp" với Thể thức chung kết và Đội lẻ; SHALL lưu `playoffOddEntry` như Web (null khi sửa và chọn Như cũ; bỏ `groups`/`legs` mặc định).

#### Scenario: Chọn Bảng 3 với 11 đội
- **WHEN** nội dung có 11 đội và BTC chọn Bảng 3
- **THEN** App điền sẵn gợi ý số bảng, Nhất/Nhì và hiện dòng "→ N đội vào loại trực tiếp · M trận"

#### Scenario: Số bảng sai chẵn lẻ
- **WHEN** số bảng không cùng chẵn lẻ với số đội
- **THEN** App hiện cảnh báo "Số bảng phải cùng chẵn lẻ với số đội…" và không hiện dòng kết quả

### Requirement: Luật cập nhật 2026-12-17 (Backend #31, Web #57, người dùng chốt)
Nhất bảng SHALL luôn vào thẳng (form chỉ cho chọn Nhì; cấu hình cũ có Nhất xuống vớt đọc ra vào thẳng). Gợi ý SHALL ưu tiên ít đội bị loại ở vòng bảng nhất, hoà thì ít miễn vòng, rồi ít trận. Ô trống của hạng bảng SHALL ghi W/L(số cặp mở màn + chỉ số bảng); form chốt hoà dùng cùng nhãn. Đội thắng mở màn hoặc hạng bảng được miễn vòng loại trực tiếp đầu SHALL có chip LUCKY (sơ đồ có `seedingPolicy`).

#### Scenario: 25 đội
- **WHEN** nội dung có 25 đội và BTC chọn Bảng 3
- **THEN** gợi ý là 1 bảng, Nhất vào thẳng, Nhì xuống vớt

#### Scenario: Cấu hình cũ Nhất xuống vớt
- **WHEN** `playoffOddEntry.first = PLAYOFF` đã lưu
- **THEN** form hiện "Nhất: Vào thẳng" và lưu lại `first: KNOCKOUT`

#### Scenario: Nhãn ô bảng
- **WHEN** sơ đồ có 11 trận mở màn và 1 bảng
- **THEN** ô của Nhất ghi "W12", Nhì ghi "L12"
