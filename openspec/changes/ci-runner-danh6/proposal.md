## Why

Org sporto-asia chạy thử Enterprise, giới hạn 3.000 phút Actions/tháng; job `check` của `ci.yml` chạy `ubuntu-latest` mỗi lần push nhánh. Backend đã chuyển sang runner danh6 (07ac16e1, chạy xanh, 0 ms tính phí); App làm giống vậy.

## What Changes

- Runner self-hosted `danh6-app` (nhãn `danh6`) trên InstaBox danh6, cài bằng `~/.harness/scripts/runner-danh6.sh`.
- `ci.yml` thêm job `pick` hỏi InstaBox trạng thái danh6 (secret `INSTABOX_API_KEY`): `running` thì `check` chạy trên `[self-hosted, danh6]`, khác đi thì `ubuntu-latest` như cũ.
- Trên danh6 bỏ `subosito/flutter-action`, dùng chung SDK `~/flutter-<version>` với instabox-test (đĩa `/data` còn ~6 GB), phiên bản đọc từ dòng `flutter-version` của chính `ci.yml`.

## Impact

- File: `.github/workflows/ci.yml`.
- Phút Actions mỗi lượt: chỉ còn job `pick` khi danh6 chạy.
