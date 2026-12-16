## ADDED Requirements

### Requirement: Pop-up thông báo trọng tài ở Trang chủ
Khi người dùng đã đăng nhập mở app và vào Trang chủ (`HomeScreen`), App SHALL gọi `GET /tournaments/workspace/me/latest-referee`. Nếu Backend trả về một giải đấu hợp lệ mà người dùng đang làm trọng tài (không thuộc `DRAFT`, `PENDING`, `COMPLETED`, `CANCELLED`), App SHALL hiển thị pop-up thông báo người dùng đang làm trọng tài cho giải đó.

#### Scenario: Có giải đang làm trọng tài khi mở app
- **WHEN** người dùng đã đăng nhập mở app vào Trang chủ và API trả về giải đang hoạt động
- **THEN** App hiển thị pop-up theo giao diện sáng/tối của hệ thống gồm tên giải, banner giải, nút icon còi (`Icons.sports`) ở góc trên trái và nút `X` ở góc trên phải

#### Scenario: Không lặp lại trong cùng phiên mở app
- **WHEN** người dùng đóng pop-up hoặc chuyển tab rồi quay lại Trang chủ trong cùng phiên mở app
- **THEN** pop-up không tự bật lại cho đến lần mở app tiếp theo

#### Scenario: Giải đã kết thúc hoặc chưa được phân quyền
- **WHEN** API trả về `data: null` hoặc trạng thái giải là `COMPLETED`/`CANCELLED`/`DRAFT`/`PENDING`
- **THEN** App không hiển thị pop-up

### Requirement: Điều hướng thẳng tới Bảng điều khiển trọng tài
Trên pop-up trọng tài ở Trang chủ, khi người dùng bấm thẳng vào thẻ pop-up, App SHALL đóng pop-up và điều hướng lập tức tới `/tournaments/:id/referee-desk` (`RefereeDeskScreen`). Nút `X` ở góc trên phải dùng để đóng pop-up mà không điều hướng.

#### Scenario: Bấm vào pop-up
- **WHEN** người dùng bấm vào thẻ pop-up
- **THEN** pop-up đóng lại và App mở màn `RefereeDeskScreen` của giải tương ứng
