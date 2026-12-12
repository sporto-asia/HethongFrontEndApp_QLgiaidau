## Why

Trọng tài báo điểm trên màn bấm điểm "nhảy lùi", không mượt, và vài điểm cuối bị mất khi rời màn. Kiểm tra code `ScorePanelNotifier` cho thấy bốn nhóm lỗi:

- Rời màn (hoặc app xuống nền) là mất các điểm chưa gửi: điểm còn chờ trong 250 ms, điểm bấm khi một lần ghi đang chạy, điểm đầu của trận chưa bắt đầu, bàn thắng bóng đá đang chờ.
- Hoàn tác / Làm lại nhanh làm điểm nhảy lùi: lỗi 409 để bản server cũ đè điểm trên máy mà không gửi lại; ghi sân và ghi điểm chạy song song tranh cùng một revision; hoàn tác về 0-0 không được gửi; bản server tới lúc một lần ghi đang chạy đè lên bước mới hơn.
- Không mượt: bấm liên tục thì không gửi gì cho tới khi dừng tay, có độ trễ thừa sau mỗi lần ghi, chờ bằng vòng lặp 20 ms.
- Đóng màn là mất lịch sử Hoàn tác / Làm lại.

## What Changes

- Mọi lần ghi điểm, đóng set và ghi sân của một trận đi qua một hàng đợi duy nhất (mỗi lúc một lần ghi), revision đọc lúc lần ghi thật sự bắt đầu.
- Điểm chưa gửi được gửi khi đóng màn và khi app xuống nền (`AppLifecycleState.paused`); lần ghi không còn phụ thuộc `ref`/`state` của notifier đã huỷ.
- Gặp 409: giữ điểm trên máy, đọc lại trận để lấy revision mới rồi gửi lại (tối đa 2 lần); chỉ nhận bản server khi trận đã kết thúc.
- Bản server tới khi còn điểm chờ gửi hoặc đang ghi không được đè điểm trên máy.
- Hoàn tác về 0-0 được gửi khi server đang có điểm khác 0.
- Điểm đầu gửi ngay; các điểm sau gộp lại, chờ tối đa 250 ms; lần ghi xong mà còn thay đổi thì gửi tiếp ngay; lần bấm mới bỏ thời gian chờ thử lại của lỗi cũ.
- Lịch sử Hoàn tác / Làm lại (cầu lông, tennis) và Hoàn tác (pickleball) lưu trên máy theo từng trận bằng `SharedPreferences`; mở lại chỉ khôi phục khi tỉ số server trùng tỉ số lúc lưu.

## Impact

- Code: `lib/features/match/notifiers/score_panel_notifier.dart`, `score_panel_live_payload.dart` (mới), `pickleball_court_notifier.dart`, `lib/features/match/utils/score_undo_store.dart` (mới), `lib/features/match/widgets/pickleball_court_panel.dart`, `lib/providers/match_control_notifier.dart`.
- Không đổi API Backend, không thêm package (`shared_preferences` đã có).
- Hành vi đổi có chủ ý: lỗi 409 khi ghi điểm live trước đây chỉ hiện cảnh báo, nay được gửi lại trên revision mới; lỗi mạng tạm thời không còn làm tải lại trận.
- Test: `test/match/score_panel_dispose_flush_test.dart`, `score_panel_snapshot_race_test.dart`, `score_panel_live_sync_retry_test.dart`, `score_panel_notifier_racket_test.dart`, `pickleball_court_undo_panel_test.dart`.
