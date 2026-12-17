## ADDED Requirements

### Requirement: Xử thắng giữ đủ các set

Khi BTC xử thắng, App SHALL gửi mọi set đã xong cùng set đang đánh (đang dẫn thì tính là xong, đang hoà thì để là chưa xong và đặt cuối, 0-0 thì bỏ), và SHALL hiện thông báo rõ khi Backend từ chối vì đội được xử thắng không dẫn về số set.

#### Scenario: Set dở 2-1

- **WHEN** đã xong 6-4, 3-6, set đang đánh 2-1, BTC xử thắng đội 1
- **THEN** App gửi [6-4, 3-6, 2-1 xong], số set thắng 2-1

#### Scenario: Set dở 0-0 hoặc đang hoà

- **WHEN** set đang đánh là 0-0
- **THEN** chỉ gửi 2 set đã xong
- **WHEN** set đang đánh là 3-3
- **THEN** set đó được gửi cuối cùng với isFinished false

#### Scenario: Backend từ chối

- **WHEN** Backend trả 400 "… chỉ có thể được chốt thắng khi số set/game thắng cao hơn"
- **THEN** App hiện "Đội này đang không dẫn về số set, chưa thể xử thắng"
