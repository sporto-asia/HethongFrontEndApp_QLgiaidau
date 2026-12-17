# Audit Bảng 3: Web main ↔ App main (2026-12-17)

Nguồn đối chiếu: Backend `4d72b1d6` (#29), Web `c91d2bb7` (#51–#55), App `3a0dbdd7`.

| # | Chức năng Web (file) | App hiện có (file:dòng) | Việc cần làm |
|---|---|---|---|
| 1 | Ô "Đội lẻ" khi tạo/sửa nội dung PLAYOFF: Như cũ / Bảng 3, số bảng (cùng chẵn lẻ số đội), Nhất/Nhì → Vào thẳng/Xuống vớt, Gợi ý / Dùng gợi ý, 1/2 lượt, dòng "→ N đội vào loại trực tiếp · M trận"; khoá khi đã có sơ đồ (`PlayoffOddEntryField.tsx`, `playoff-odd-entry.ts`, `useManageState.ts:2113-2152`). Kèm "Thể thức chung kết" 1 trận / Thắng 2 trong 3 (`DivisionRoundRulesSection.tsx:191`). | **Không có.** App không có thể thức `PLAYOFF_KNOCKOUT` trong form (`division_editor_sheet.dart:38-44` `_bracketTypes`). Tệ hơn: sửa một nội dung PLAYOFF trên App thì `_normalize` (`division_editor_sheet.dart:302`) đổi về `SINGLE_ELIMINATION` rồi lưu đè thể thức (lỗi P1 sẵn có). | Thêm ô thể thức "PLAYOFF + Loại trực tiếp"; khi chọn: mục cài đặt có Thể thức chung kết + Đội lẻ. Port `playoff-odd-entry.ts` sang Dart (gợi ý, số bảng hợp lệ, kế hoạch). Lưu `playoffFinalBestOf`, `playoffOddEntry` (null khi sửa và chọn Như cũ) giống Web. Khoá khi `lockContent`. |
| 2 | Model `bracket.groups[]` {index,status,order,resolution,table,playedCount,totalCount}, `bracket.group` (tương thích), `fixture.group`, `source.group`/`rank`, `draw[]`, nhãn "TV1·B2" (`types/tournament.ts:136-240`). | Chỉ `group` đơn {status, order} (`playoff_bracket.dart:87-104`); không parse `groups`, `table`, `fixture.group`, `source.rank/group`, `draw`. | Mở rộng model, parse chịu được bảng N đội (3–5), `size`, `third`, field lạ; không có `groups` thì dùng `group` cũ. |
| 3 | Thẻ Bảng nằm trong sơ đồ, dưới cột Mở màn, thay các thẻ trận bảng; header xám; chip "x/y trận" + trạng thái; nút Xếp hạng (bảng chéo ⇄ xếp hạng); 2 lượt có ‹ › "Lượt 1 / 2"; chip "Bảng k" ở trận đích bấm cuộn tới bảng, không che tỉ số (`PlayoffBracketView.tsx`, `PlayoffGroupCard.tsx`). | Trang riêng "Nhóm vòng tròn ba đội" liệt kê 3 thẻ trận + 1 badge trạng thái (`playoff_stage_view.dart:196-202`, `_PhaseSection`). Không bảng chéo, không xếp hạng, không lượt, không chip. | Bỏ trang GROUP; trang "Vòng 1" hiện thẻ trận mở màn rồi các thẻ Bảng. Widget `PlayoffGroupCard` mới (header xám, chip, nút Xếp hạng, ‹ ›). Chip "Bảng k" ở header thẻ trận đích (không đè ô tỉ số), bấm → về trang Vòng 1 và cuộn tới bảng. |
| 4 | Bảng xếp hạng: # là nút tròn tô màu (xanh vào thẳng / cam xuống vớt / xám loại, aria-label "1 · Vào Vòng 3"), Đội, T-B, Hiệu set (khi >1 set), HS, Game; một dòng lý do khi có tiêu chí phụ; không cột "Đi tiếp", không "Xếp theo", không "TV1 vào…" (`PlayoffGroupCard.tsx` `GroupRanking`, `rankingReasons`). | Không có. | Làm y Web; số `tabular` không xuống dòng (`softWrap: false`). Hạng không có trận đích → "Bị loại" (chịu được bảng 4–5 đội). |
| 5 | Hoà tuyệt đối: nút "Chọn đội đi tiếp" mở form (Phương án: Bốc thăm công khai / Vòng tròn mini; TV1, TV2, Bị loại) → `PATCH /tournaments/:id/divisions/:divisionId/bracket/playoff-group` {method, orderedParticipantIds, groupIndex khi ≠ 1} (`PlayoffGroupTieForm.tsx`, `api.ts:1766`, `BracketTab.tsx:810`). | Không có (chỉ badge "Hoà — chờ BTC phân định"). | Thêm `resolvePlayoffGroup` vào repository + form trong thẻ Bảng cho người quản lý (`canEditBracket`). Lưu xong tải lại sơ đồ. |
| 6 | Kéo thả đổi đội PLAYOFF_SWAP, gồm hàng của bảng ↔ ô mở màn (`playoff-swap.ts`, `MatrixRow`). | **App chưa có kéo thả cho sơ đồ PLAYOFF_KNOCKOUT**: `PlayoffStageView` chỉ đọc và hiện dòng "Chỉnh sơ đồ Playoff trên Web" (`playoff_stage_view.dart:257-279`). Kéo thả hiện có chỉ cho loại trực tiếp/loại kép (`PlayoffEditingHost`, `bracket_slot_row.dart`). | **Không làm** (theo brief): để người dùng quyết có dựng kéo thả PLAYOFF trên App không. Giữ dòng hướng dẫn sang Web. |
| 7 | Nhãn ô trống in nghiêng, `pr-1` để chữ cuối (L10, TV1) không bị cắt (`MatchCard.tsx:363`). | Nhãn nguồn chữ thẳng, không đệm (`playoff_stage_view.dart:603-620` `_SourceLabelText`). | In nghiêng + đệm phải để không cắt chữ cuối. |

## Câu chữ (vi.json `TournamentDetail.playoff.*`) dùng lại trên App

`opening` Vòng 1 · `groupLink` Bảng 3 · `groupNumbered` Bảng {index} · `viewGroup` Xem bảng 3 đội · `groupViewNumbered` Xem Bảng {index} · `groupPlayed` {played}/{total} trận · `groupStatusWaiting` Đang đấu · `groupStatusRanked` Đã xếp hạng · `groupStatusTied` Hoà · `groupRankingView` Xếp hạng · `legProgress` Lượt {current} / {total} · `previousLeg`/`nextLeg` · `colTeam` Đội · `colRecord` T-B · `colSetDiff` Hiệu set · `colGameDiff` HS · `colGamesWon` Game · `groupWin` Thắng · `groupLoss` Thua · `advanceTo` Vào {round} · `advancePlayoff` Xuống vớt · `eliminated` Bị loại · `reasonHeadToHead` / `reasonFirst` / `reasonThird` / `reasonOrganizer` · `criterionSetDiff/GameDiff/GamesWon` · `groupChooseAdvance` Chọn đội đi tiếp · `method` · `drawMethod` · `miniMethod` · `confirmOrder` · `orderSaved` · `orderError` · `name` PLAYOFF + Loại trực tiếp · `finalFormat` · `finalOne` · `finalBestOfThree` · `finalFormatHelp` · `oddEntry` … `oddOutcome`.

## Chỗ chưa chắc

- Agent A (bang-345) đang thêm bảng 4/5 đội (`groups[].size`, `groupSizes`, `third`). App parse bỏ qua field lạ, xếp hạng/ma trận dựng theo số đội thật; form Đội lẻ vẫn chỉ Bảng 3 như Web main. Khi Backend chốt hợp đồng mới cần một lượt nữa cho form.
- Form hoà gửi đúng 3 đội (Backend main bắt buộc 3).

## Cập nhật 2026-12-17 (Backend #31, Web #57, người dùng chốt)

| Luật | App trước | Đã làm |
|---|---|---|
| Nhất luôn vào thẳng; cài cũ đọc ra vào thẳng | Form cho chọn Nhất | Form chỉ chọn Nhì, hiện "Nhất: Vào thẳng"; `oddEntryDraftFromRoundConfig` ép KNOCKOUT |
| Gợi ý: ít đội bị loại ở vòng bảng → ít miễn vòng → ít trận; 25 đội = 1 bảng 3 | Ít miễn vòng trước (25 → 5 bảng như Web #57) | Đổi thứ tự tiêu chí; test 25/23/27 |
| Nhãn hạng bảng W/L(mở màn + bảng) | "TV1·B2" | `playoffGroupRankLabel`; form hoà cùng nhãn |
| LUCKY khi miễn vòng loại trực tiếp đầu | Không có chip LUCKY ở sơ đồ PLAYOFF | Chip LUCKY ở ô trống và sau tên đội |
| Màu nút hạng theo nơi vào | Đã theo nơi vào | Giữ |
| Vòng vớt lẻ / NO_SHOW (Backend #31) | — | Chỉ Backend, App không đổi |
| Kéo thả PLAYOFF | Chưa có | Người dùng chốt: CHƯA làm, giữ dòng "Chỉnh sơ đồ Playoff trên Web" |

Ghi chú: trận nguồn WINNER/LOSER trên App vẫn hiện T/B như cũ (có test riêng `playoff_labels_test`), chỉ hạng bảng đổi sang W/L theo phiếu BTC.
Ảnh hưởng tới sơ đồ đã lưu: không (App không ghi DB ngoài API có sẵn; `round_config.playoff` cũ chỉ có `group` vẫn đọc thành Bảng 1, `playoffOddEntry` không có `size` đọc như trước).
