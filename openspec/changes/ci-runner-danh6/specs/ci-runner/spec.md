## ADDED Requirements

### Requirement: CI nhánh chạy trên danh6 khi máy đang chạy
Job `check` của `ci.yml` SHALL chạy trên runner self-hosted nhãn `danh6` khi InstaBox báo máy danh6 `running`, và SHALL chạy trên `ubuntu-latest` trong mọi trường hợp khác.

#### Scenario: danh6 đang chạy
- **WHEN** một nhánh (không phải main) được push và InstaBox trả `state: running` cho danh6
- **THEN** job `check` chạy trên runner `danh6-app`

#### Scenario: danh6 ngủ hoặc không hỏi được
- **WHEN** InstaBox trả trạng thái khác `running`, lỗi, hoặc thiếu secret
- **THEN** job `check` chạy trên `ubuntu-latest` như trước thay đổi
