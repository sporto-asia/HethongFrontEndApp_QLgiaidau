# Handoff: ci-runner-danh6 (Web + App)

Phiên trước: cc-13efe031-55f1-40b9-ae16-3b6eea5a4420 (tra OpenViking session_history). Cập nhật 2026-12-01.

## Mục tiêu
Chạy CI Web/App (và sau đó salesbot, ITService, bước kiểm deploy.yml) trên máy InstaBox self-hosted để không tốn phút GitHub Actions của org sporto-asia.

## Trạng thái
- Backend: đã lên main 07ac16e1, CI chạy trên runner danh6-backend (giữ nguyên).
- Web + App: nhánh ci-runner-danh6 đã push, CHƯA gộp. ci.yml có job pick (InstaBox API → danh6 hoặc ubuntu-latest).
- Runner danh6-web, danh6-app trên danh6: đã stop + disable (2026-11-30 16:24 UTC).
- danh6 bị InstaBox chặn CPU đúng 25% (1/4 vCPU) từ 2026-11-30 08:41:00 UTC, giữ nguyên sau cả đêm nghỉ (đo lại 2026-12-01 01:08: us≈24 st≈76; instabox metrics cũng cpuUsedPct=25).
- Trước khi bị chặn: các đợt nặng 15–35 phút, tổng ~431 vCPU-phút (~1h50 đủ 4 nhân) trong 6h20. Tài liệu InstaBox (llms-full.txt) không ghi giới hạn CPU nào; abuse_cpu là dừng + khoá 24h, không phải trường hợp này.

## Tiếp theo (chờ người dùng chọn)
- A (đề xuất): runner CPUQuota=200% (systemd) + CI nhánh chỉ chạy test liên quan + pick tự về ubuntu khi metrics kẹt 25%; thử App trên agent8 vài ngày, đo steal mỗi giờ, rồi Web trên agent9.
- B: chỉ CPUQuota + fallback trong pick.
- C: bỏ Web/App trên InstaBox, danh6 chỉ Backend.
- Có thể gửi phiếu hỗ trợ InstaBox (tài khoản phamduchan21) — cần người dùng đồng ý.
- Sau khi xanh: hỏi "cho deploy" một lần cho Web + App.

## Đã thử
- Dồn Web+App lên danh6 → App bị huỷ ở mốc 60 phút (~40 test/phút), Web chậm 4–5 lần (đỏ 40/4153 giống ubuntu) → do CPU bị chặn.
- stop/start danh6, nghỉ qua đêm → không hết chặn.
- Dọn đĩa danh6: swap 4→2 GB, /data/tmp → còn 3,4 GB (83%).

## Ràng buộc
- Không đổi (đã so): không push main Web/Backend ngoài merge-lane --push + "cho deploy"; không đụng .env/.env.bot/fleet-data trên node4; không in khoá.
- Mới: bot fleet-watch node4 giữ danh6 thức (FLEET_KEEP) → tắt danh6 thì bot bật lại sau ≤3 phút.

## Câu hỏi còn mở
- Ngưỡng chặn của InstaBox là đợt dài liên tục hay tổng tích luỹ? Có tự gỡ không?
- agent9 đang chạy việc Auto3Dvideo — có dùng chung cho CI Web được không?
