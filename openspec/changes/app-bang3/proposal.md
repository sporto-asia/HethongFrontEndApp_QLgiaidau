## Why
Web đã có Bảng 3 đầy đủ (#51–#55: thẻ Bảng trong sơ đồ, bảng chéo ⇄ xếp hạng, hạng tô màu, 2 lượt, chốt hoà theo bảng; ô "Đội lẻ" khi tạo nội dung PLAYOFF). App mới chỉ có một trang "Nhóm vòng tròn ba đội" liệt kê thẻ trận, không đọc `groups[]`, và form nội dung không có thể thức PLAYOFF (sửa một nội dung PLAYOFF trên App còn lưu đè thành Loại trực tiếp). Chi tiết: `audit.md`.

## What Changes
- Model `PlayoffBracket` đọc `groups[]`, `draw[]`, `fixture.group`, `source.rank/group`, bảng điểm `table`; chịu được bảng N đội và field lạ.
- Trang "Vòng 1" của sơ đồ PLAYOFF hiện thẻ trận mở màn rồi thẻ Bảng (thay các thẻ trận bảng): header xám, chip x/y trận + trạng thái, nút Xếp hạng (bảng chéo ⇄ xếp hạng), ‹ › khi 2 lượt.
- Bảng xếp hạng: nút tròn hạng tô màu (vào thẳng / xuống vớt / bị loại) có nhãn đọc màn hình, T-B, Hiệu set (khi có), HS, Game, một dòng lý do khi có tiêu chí phụ.
- Trận đích có chip "Bảng k" ở header (không che tỉ số), bấm về Vòng 1 và cuộn tới bảng.
- Hoà tuyệt đối: người quản lý chọn phương án + thứ tự, gọi `PATCH /tournaments/:id/divisions/:divisionId/bracket/playoff-group` (kèm `groupIndex` khi ≠ 1).
- Form nội dung: thêm "PLAYOFF + Loại trực tiếp" với Thể thức chung kết và Đội lẻ (Như cũ / Bảng 3, số bảng, Nhất/Nhì, Gợi ý, 1/2 lượt, dòng kết quả), lưu `playoffFinalBestOf` + `playoffOddEntry` như Web.
- Nhãn ô trống in nghiêng, không cắt chữ cuối.
- Chuỗi vi/en lấy y câu chữ Web `TournamentDetail.playoff.*`.

## Out of scope
- Kéo thả đổi đội trong sơ đồ PLAYOFF (App chưa có hệ kéo thả cho PLAYOFF_KNOCKOUT; chờ người dùng quyết).
- Form Đội lẻ cho bảng 4/5 đội (agent bang-345 đang làm Backend/Web; App chỉ đọc tolerant).
- Không sửa Backend/Web.

## Capabilities
### New Capabilities
- `playoff-group-card`: thẻ Bảng, xếp hạng, chốt hoà, ô Đội lẻ trên App.

### Modified Capabilities
- (không)

## Impact
- Repo khác: chỉ đọc API có sẵn `GET /tournaments/:id/bracket?divisionId=` (`roundConfig.playoff.groups`) và `PATCH .../bracket/playoff-group`; ghi `roundConfig.playoffFinalBestOf`, `roundConfig.playoffOddEntry` qua `PATCH/POST division` có sẵn.
- App: `lib/domain/entities/playoff_bracket.dart`, `lib/features/bracket/widgets/playoff_stage_view.dart`, widget mới `playoff_group_card.dart`, `playoff_group_tie_form.dart`, util `playoff_odd_entry.dart`, `division_editor_sheet.dart`, repository tournament, l10n.
