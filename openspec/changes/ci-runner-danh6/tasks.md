## 1. Runner và workflow

- [x] 1.1 Cài runner `danh6-app` trên danh6. Tiêu chí: `gh api repos/sporto-asia/HethongFrontEndApp_QLgiaidau/actions/runners` → `online`
  - Files: (ngoài repo) `C:/Users/GIGABYTE/.harness/scripts/runner-danh6.sh`
  - Giao: runner nhãn `[self-hosted, Linux, X64, danh6]` · Nhận: (không)
  - Chủ file chung: (không)
  - Phụ thuộc: (không)
- [ ] 1.2 Job `pick` + `runs-on` động cho `check`. Tiêu chí: push nhánh `ci-runner-danh6` → run `ci.yml` success, job `check` chạy trên runner `danh6-app`
  - Files: sửa `.github/workflows/ci.yml`
  - Giao: `needs.pick.outputs.runner` = chuỗi JSON (`["self-hosted","danh6"]` | `"ubuntu-latest"`) · Nhận: secret `INSTABOX_API_KEY`, runner 1.1
  - Chủ file chung: 1.2 giữ `ci.yml`
  - Phụ thuộc: sau 1.1
