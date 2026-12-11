## 1. Đưa giao diện bấm điểm về bản a6fe74ad

- [x] 1.1 Khôi phục 5 file UI và ghép lại hành vi mới. Tiêu chí: `flutter analyze --no-pub lib/features/match test/match` → không lỗi trong file sửa
  - Files: sửa `lib/features/match/widgets/{rally_score_panel,pickleball_court_panel,racket_court_panel,tennis_score_panel,official_score_modal}.dart`; xoá `lib/features/match/widgets/{referee_scoreboard_layout,tennis_referee_scoreboard_layout}.dart`
  - Giao: (không) · Nhận: `ScorePanelNotifier.setRefereeScoringTier(RefereeScoringTier)`, `ScorePanelState.refereeTier`, `applyTemporaryTennisRefereeRules(SportConfig)`
- [x] 1.2 Test thanh chọn tier trên sơ đồ sân tennis (TC-RACKET-TIER-01..04: chọn được, không hiện ở cầu lông/chỉ xem, nằm dưới sân, trận lên lịch vẫn chọn). Tiêu chí: `flutter test --no-pub test/match/racket_court_panel_test.dart` → exit 0
  - Files: `test/match/racket_court_panel_test.dart`
- [x] 1.3 Khôi phục/xoá test theo UI cũ, sửa fake `startMatch`. Tiêu chí: 11 file `test/match/{rally_score_panel_serve,pickleball_court_panel_start,pickleball_court_panel_actions,pickleball_court_undo_panel,pickleball_court_scoreboard,racket_court_panel,official_score_modal_pickleball_court,official_score_modal_slice_b,pickleball_scoring_menu,tennis_score_panel,score_panel_notifier_tennis}_test.dart` → exit 0
  - Files: `test/match/rally_score_panel_serve_test.dart`, `test/match/pickleball_court_panel_start_test.dart`, xoá `test/match/referee_scoreboard_layout_test.dart`
