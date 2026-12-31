# Phase 7 · Lõi PvE 0.7.0 và kế hoạch kiểm tra chéo

## Phạm vi

| Người thực hiện | Việc phụ trách |
|---|---|
| Codex · 7A | Scout, Chaser, Turret, điều khiển wave, ngân sách, safe spawn, hồi sinh và T18 |
| Codex · 7B | Helix Warden, các mốc HP, mẫu đòn, thông tin báo trước, kết quả đồng thời và T19 |
| Gemini · bước 2 | Kiểm tra độc lập T18–T19 trước khi thay đổi UI. Làm lobby, HUD, tạo hình quái, boss, đạn và hiệu ứng cảnh báo. Kiểm tra trực quan và hiệu năng. |
| Codex sau tích hợp | Đối chiếu ảnh, hình học vùng trúng đòn, dữ liệu HUD, kết quả trận, pause, rematch, số lượng đối tượng và hồi quy |

Bản lõi chưa thêm nút chọn mode. Không mở PvE cho người chơi trước khi hiển thị được quái và cảnh báo.

## Kết nối lobby và kết quả

Tạo Config mới khi đổi mode. Đặt `mode_id` thành `&"survival"` hoặc `&"boss"` trước các tùy chọn. Chọn 1–4 slot bàn phím, tay cầm hoặc bot, team_id mặc định 0 hoặc 1. Trong trận tất cả phi công cùng đội 1. Không có dummy và không bật friendly fire. Chọn một trong ba sân hoặc random. Giữ EVENTS tắt mặc định để đọc đòn boss rõ hơn. Khởi chạy bằng `game.start(cfg)` và hiển thị lỗi nếu chuỗi trả về khác rỗng.

Mỗi trận PvE là một round. Không gọi begin_round khi đổi wave. Dùng `game.world.outcome` hoặc `game.board.history.back()` sau khi chốt trận. Đọc status (win, loss, draw), reason (survived, wipe, timeout, boss_down, mutual), wave và phase. winner 1 là phe phi công, 2 là phe địch, 0 là hòa. Không hiển thị P1/P2 thắng hoặc first-to. Dùng rematch/lobby/pause của MatchController.

## Dữ liệu cho lớp hình ảnh

- Khi `world.pve != null`, lấy `world.pve.snapshot(world.tick)`. Tọa độ 1920 × 1080, góc radian, 60 tick/giây. Dùng tick game cho chuyển động và countdown. Dừng hiệu ứng khi pause. Lấy lại snapshot sau khi đổi world hoặc generation.
- HUD Survival đọc wave, budget, left (chi phí chưa sinh), remaining (tick còn lại), rest (tick nghỉ). Đếm quái từ enemies. Khi rest > 0 ưu tiên hiển thị đếm ngược wave tiếp. HUD boss đọc boss.hp, boss.max_hp, phase và remaining.
- enemies gồm cả boss. Mỗi phần tử có id, kind (scout, chaser, turret, warden), pos, angle, velocity, radius, hp, max_hp, flip, next_fire. Không vẽ boss hai lần. Xóa hình khi id biến mất. Không thêm hitbox hoặc gọi damage từ UI. Đạn địch có source_slot >= 100, tốc độ 430 px/s, bán kính 5. Phân biệt đạn địch và đạn đồng minh rõ ràng.
- Signal của director gồm wave_started(wave,budget), intermission(wave,until_tick), phase_changed(phase), telegraph(info). Đọc snapshot ban đầu vì wave đầu có thể bắt đầu trước khi UI đăng ký. Nếu đổi phase hoặc hết trận, xóa tín hiệu đòn cũ.
- warning rỗng khi không báo trước. Khi có cảnh báo, đọc kind, start, fire, origin, angles, points, count, step, interval. Mỗi hướng ban đầu a tạo tia ở góc a + i × step tại tick fire + i × interval, với i từ 0 đến count − 1. Vẽ đường theo đúng tường, xuyên biên tối đa một lần. Sau lần bắn đầu, pattern chứa các lần tiếp theo, index và next. Summon chỉ báo vị trí points. Địa điểm bị chiếm có thể bị bỏ qua.
- Fan báo trước 60 tick, rift quay 90 tick, burst và summon 48 tick. Cảnh báo dùng hướng đã khóa, giữ lối né rõ. Không tự nhắm lại bằng vị trí tàu tại lúc bắn.

## Quyết định cân bằng cần chơi thử

- Wave 1 chỉ Scout, wave 2 thêm Chaser, từ wave 3 có Turret. Tối đa 3 quái mỗi đợt cách nhau 45 tick, tổng tối đa 12. Hồi HP làm tròn lên. Không có chỗ an toàn thì hoãn sinh.
- Boss ở giữa sân, tối đa 4 minion. Khi có từ 64 viên đạn trên sân, ngừng tạo đạn địch mới. Mỗi loạt đồng thời trừ máu mỗi phi công tối đa một lần. Scout, Chaser, Turret và Warden gây lần lượt 3, 5, 4, 5 HP mỗi loạt. Đây là thông số khởi điểm để chơi thử.
- Clear ngay tick cuối vẫn được tính. Cả đội chết cùng quái cuối trong Survival là thua. Cả đội chết cùng boss là hòa. HP boss giảm qua hai ngưỡng trong một tick phát hai tín hiệu theo thứ tự.

## Kiểm tra chéo

Kết quả tham chiếu trên Godot 4.3, seed 709, không bật sự kiện sân. T18 đi đến chiến thắng wave 10 bằng kịch bản điều khiển HP và tick. Trong trận tự chơi, bốn Interceptor Normal bị hạ ở wave 6 trên cả ba sân nhưng thắng boss trên cả ba. Thử riêng bốn Titan Hard đến wave 7, thua do hết giờ ở Rift Basin và bị hạ ở hai sân còn lại. Chưa có lần thắng Survival tự nhiên trong mẫu này. Cần chơi thử khi có cảnh báo và tạo hình, đặc biệt các wave 6–10. Các trận bot không đại diện tỷ lệ thắng của người chơi.

Tại AstroParty2, chạy `godot --headless --fixed-fps 60 --script res://tests/phase_seven.gd -- --playthroughs`. Đọc cả mã thoát, lỗi script và tổng kết. Lệnh có thêm 6 trận tự chơi, kết quả thua hợp lệ nếu khớp luật. Chạy toàn bộ bằng `./tools/check_phase_two.ps1 -Godot <Godot-console.exe> -Graphics -Exclusive`.

1. Trước khi chỉnh code, đối chiếu công thức trong GDD với 1, 2, 3, 4 slot. Thử T18 với hết ngân sách nhưng còn quái, sạch quái nhưng còn ngân sách, wipe đồng thời, quá 90 giây, nghỉ đủ 300 tick, che chắn 120 tick và wave 10.
2. T19 kiểm tra đúng mốc 70% và 35%, mất nhiều máu trong một tick, summon khi đủ 4 minion, đòn bị hủy do đổi phase, timeout 180 giây và hai viên đạn giết boss cùng người cuối trong cùng tick.
3. Chụp 720p, 1080p và 1680×720 trên ba sân. Kiểm tra cả lúc cảnh báo và khi đạn xuất phát. Xem cảnh báo ở mép xuyên biên, sau vật chắn, khi pause, reset và rematch. Không để thanh máu che vùng né.
4. Ghi seed, cấu hình, tick, kết quả mong đợi và thực tế cho từng lỗi. Đo FPS/p95 trong trận PvE đã có art. Chưa đóng gói Windows.
