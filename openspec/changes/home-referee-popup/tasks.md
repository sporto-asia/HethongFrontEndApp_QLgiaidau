## 1. Domain & API Repository

- [x] 1.1 Thêm `LatestRefereeTournament` vào `lib/domain/entities/tournament_workspace.dart` và `getLatestRefereeTournament()` vào `ITournamentRepository` (`lib/domain/repositories/tournament_repository.dart`) + `ApiTournamentRepository` (`lib/data/repositories/api/api_tournament_repository.dart`).
  - Tiêu chí: Parse đúng JSON `{ data: { ... } }`, trả `null` khi `data == null`, 404, hoặc trạng thái giải là `DRAFT`/`PENDING`/`COMPLETED`/`CANCELLED`.
  - Test: `test/data/latest_referee_tournament_repository_test.dart`.

## 2. Provider & State phiên mở app

- [x] 2.1 Thêm `latestRefereeTournamentProvider` và cờ session `homeRefereePopupShownProvider` trong `lib/providers/my_tournament_workspace_provider.dart` (tự reset khi `authProvider` đổi trạng thái/đăng xuất).
  - Tiêu chí: Chỉ fetch khi `authProvider.isAuthenticated == true`.

## 3. UI Pop-up & Tích hợp Trang chủ

- [x] 3.1 Thêm chuỗi l10n vào `lib/l10n/app_vi.arb` và `lib/l10n/app_en.arb`, chạy `flutter gen-l10n`.
- [x] 3.2 Tạo `lib/features/home/widgets/home_referee_assignment_dialog.dart` hiển thị banner giải, tên giải, thông báo *"Bạn đang làm trọng tài"* và button có icon còi (`Icons.sports`) điều hướng tới `/tournaments/:id/referee-desk`.
- [x] 3.3 Tích hợp listener tại `lib/features/home/screens/home_screen.dart` để hiển thị pop-up 1 lần mỗi lần mở app khi có dữ liệu hợp lệ.
  - Test: `test/features/home/home_referee_assignment_dialog_test.dart`.

## 4. Kiểm tra cuối

- [x] 4.1 Chạy `flutter analyze --no-pub lib/domain lib/data lib/providers lib/features/home` và `flutter test --no-pub test/data/latest_referee_tournament_repository_test.dart test/features/home/home_referee_assignment_dialog_test.dart`.
