## Context
- Endpoint Backend mới (Phương án B): `GET /tournaments/workspace/me/latest-referee` trả về giải mới nhất mà user hiện tại đang có quyền trọng tài (`ACCEPTED`) và giải chưa kết thúc.
- App đã có sẵn màn Bảng điều khiển trọng tài `RefereeDeskScreen` tại route `/tournaments/:id/referee-desk`.
- App đã có sẵn `BlurredBannerImage` / `FeaturedTournamentBannerCard` để render banner có fallback theo `sport`, và dùng `Icons.sports` làm icon còi.

## Decisions
1. **Model & Repository**:
   - Tạo `LatestRefereeTournament` với các trường: `refereeId`, `tournamentId`, `tournamentName`, `tournamentStatus`, `bannerUrl`, `sport`, `assignedAt`, `acceptedAt`.
   - `ApiTournamentRepository.getLatestRefereeTournament()` gọi `GET /tournaments/workspace/me/latest-referee`. Nếu `data == null` hoặc HTTP 404 (backend chưa deploy) → trả `null` an toàn, không làm lỗi Trang chủ.
   - Lọc an toàn phía client: nếu `tournamentId` rỗng hoặc `tournamentStatus` thuộc `DRAFT`, `PENDING`, `COMPLETED`, `CANCELLED` → coi như `null`.
2. **Tần suất hiển thị (mỗi lần mở app)**:
   - Không lưu `SharedPreferences` chặn vĩnh viễn. Dùng cờ trạng thái trong phiên chạy app (`hasShownHomeRefereePopupProvider` hoặc biến static/provider trong session) để pop-up hiện **1 lần mỗi lần mở app** (reset khi tắt app mở lại hoặc khi đăng xuất/đăng nhập lại), tránh bật lại liên tục khi chuyển tab hoặc rebuild `HomeScreen`.
3. **UI Pop-up**:
   - Dùng `showDialog` với `Dialog` tuân theo `AppTheme.dialogTheme` (hoặc `AlertDialog` gọn, giữ bo góc chuẩn của theme).
   - Bố cục gồm:
     - Ảnh banner ở trên (`bannerUrl` resolve URL tương đối giống `FeaturedTournamentBannerCard`, fallback gradient + icon môn thể thao nếu thiếu ảnh).
     - Nhãn/tiêu đề: *"Bạn đang làm trọng tài"* (l10n).
     - Tên giải (`tournamentName`).
     - Button chính nổi bật có icon còi `Icons.sports` (l10n: *"Bảng điều khiển trọng tài"* / *"Vào bảng điều khiển"*), bấm vào gọi `Navigator.of(context).pop()` rồi `context.push('/tournaments/${item.tournamentId}/referee-desk')`.
     - Nút đóng phụ (*"Để sau"* / nút `X`).

## Risks / Trade-offs
- **Backend chưa deploy kịp**: Nếu trả 404 khi gọi `/tournaments/workspace/me/latest-referee`, app bắt `DioException` 404 và trả `null` để không ảnh hưởng trải nghiệm Trang chủ.
- **Nhiều dialog chồng nhau**: Chỉ hiện khi `mounted` và `ModalRoute.of(context)?.isCurrent == true` trên `HomeScreen`.
