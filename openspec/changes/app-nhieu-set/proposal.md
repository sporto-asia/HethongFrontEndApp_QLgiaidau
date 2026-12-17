## Why

Prod: mọi trận COMPLETED 3 ngày qua chỉ lưu 1 set (vd `{"sets":[{"team1Score":6,"team2Score":2,"isFinished":true}]}`), dù trọng tài bấm điểm nhiều set trên App.
Nguyên nhân (có log): Backend chấm theo số set đã ghép tầng giải → stage → bảng → vòng → trận (`resolveEffectiveSportRules`), còn App chỉ đọc luật cấp giải.
Vòng có đặt "1 set" thì App vẫn tưởng BO3; lần ghi live ngay sau set 1 gửi `sets:[6-x xong]`, Backend thấy đủ số set thắng nên tự chốt trận với đúng 1 set đó.
Sơ đồ và màn tỉ số đọc đúng những gì đã lưu, nên chỉ hiện 1 set.

## What Changes

- `MatchModel.fromJson` đọc số set ghi đè từ `matchConfig`, `group.roundConfig.rounds[n]`, `stage.roundConfig.rounds[n]`, `group.roundConfig`, `stage.roundConfig` (đúng thứ tự Backend), lưu vào `sportRules.roundBestOf`.
- `resolveSportConfig` ưu tiên `roundBestOf` trước `bestOf` cấp giải.
- Tin socket không có stage/group giữ lại `roundBestOf` đã có (`carryMatchConfigScoring`).
- Không đổi Backend, Web, hợp đồng API, DB.

## Impact

- `lib/domain/entities/match.dart`, `lib/domain/services/sport_rule_service.dart`, test `test/domain/match_round_best_of_test.dart`.
- Trận đã chốt sai trên prod không tự sửa lại; BTC sửa kết quả nếu cần.
