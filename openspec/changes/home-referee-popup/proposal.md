## Why
Khi người dùng được phân quyền làm trọng tài cho một giải đấu, hiện tại họ phải tự vào tab Điều khiển hoặc Bảng hoạt động mới thấy giải đó. Mở app lên cần thông báo nổi bật ngay tại Trang chủ với giải được phân quyền trọng tài mới nhất đang hoạt động để trọng tài vào thẳng Bảng điều khiển trọng tài (`RefereeDeskScreen`) chỉ với một chạm.

## What Changes
- Thêm model `LatestRefereeTournament` (trong `lib/domain/entities/tournament_workspace.dart`) hứng dữ liệu từ endpoint mới `GET /tournaments/workspace/me/latest-referee`.
- Thêm `getLatestRefereeTournament()` vào `ITournamentRepository` và `ApiTournamentRepository` (trả `null` khi `data == null`, 404, hoặc giải đã kết thúc/huỷ/`DRAFT`/`PENDING`).
- Thêm `latestRefereeTournamentProvider` (Riverpod `FutureProvider`) kèm cờ phiên mở app để mỗi lần mở app chỉ bật pop-up 1 lần (không lặp khi chuyển tab).
- Tạo widget pop-up `HomeRefereeAssignmentDialog` hiển thị: thông báo *"Bạn đang làm trọng tài"*, **Banner giải** (`bannerUrl`, fallback theo `sport`), **Tên giải**, và **Button có icon còi** (`Icons.sports`) bấm vào lập tức đóng pop-up và điều hướng tới `/tournaments/:id/referee-desk`.
- Tích hợp trigger pop-up tại `HomeScreen` khi người dùng đã đăng nhập.
- Bổ sung chuỗi l10n (`app_vi.arb`, `app_en.arb`) và chạy `flutter gen-l10n`.

## Out of scope
- Triển khai Backend (`GET /tournaments/workspace/me/latest-referee` do team Backend thực hiện theo spec).
- Thay đổi màn `RefereeDeskScreen` hoặc phân quyền bên trong màn quản lý giải.

## Capabilities
### New Capabilities
- `home-referee-popup`: Pop-up ở Trang chủ thông báo giải được phân quyền trọng tài mới nhất đang hoạt động, hiện mỗi lần mở app cho đến khi giải kết thúc, có tên giải, banner và nút icon còi mở thẳng `RefereeDeskScreen`.

### Modified Capabilities
(không)

## Impact
`lib/domain/entities/tournament_workspace.dart`, `lib/domain/repositories/tournament_repository.dart`, `lib/data/repositories/api/api_tournament_repository.dart`, `lib/providers/my_tournament_workspace_provider.dart`, `lib/features/home/widgets/home_referee_assignment_dialog.dart`, `lib/features/home/screens/home_screen.dart`, `lib/l10n/app_vi.arb`, `lib/l10n/app_en.arb`, test đơn vị & widget test.
