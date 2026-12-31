# Phase 7 QA Report — PvE UI, Art, VFX & Visual Verification (0.7.0)

## 1. Phạm vi kiểm tra chéo (Bước 1)

- Đã đối chiếu độc lập `pve_rules.gd`, `pve_director.gd`, `pve_enemy.gd`, `match_config.gd`, `flight_lab.gd`, `round.gd`, `scoreboard.gd` và `phase_seven.gd` với GDD và `PHASE_7_HANDOFF.md`.
- Xác nhận:
  - Công thức ngân sách wave `ceili((3 + 2*(wave - 1)) * (count + 1) / 2.0)` khớp GDD `(3 + 2*(w-1)) * (1 + 0.5*(slots-1))`.
  - Công thức HP Boss `900 + 585*(count - 1)` khớp `900 * (1 + 0.65*(slots-1))`, ngưỡng chuyển Phase 70% và 35% dùng nhân chéo số nguyên chính xác, xử lý đồng thời nhiều ngưỡng và hòa khi Boss cùng đồng đội cuối chết trong cùng tick (`status = &"draw", reason = &"mutual"`).
  - Bộ test mở rộng `phase_seven.gd -- --playthroughs` đạt **233/233 checks, 0 failures**.
  - Không phát hiện bug blocker trong phần lõi Step 1; giữ nguyên luật GDD và `EventDirector`.

## 2. Giao diện, tạo hình, telegraph & VFX đã tích hợp (Bước 2)

- **Lobby PvE (`ui/ffa_screen.gd`):**
  - Bổ sung chọn mode `SURVIVAL` và `BOSS BATTLE` trên thanh mode bar (không làm thay đổi các chỉ số nút và luồng test của FFA/Training/Team).
  - Mặc định tắt `EVENTS` (`OFF`) khi chuyển sang PvE và khôi phục lựa chọn trước đó khi quay lại FFA/Team.
  - Hỗ trợ 1–4 slot đồng minh (`KEYBOARD`, `BOT`, `PAD`), hiển thị chỉ dẫn đội hình đồng minh và chặn launch khi rỗng.
- **HUD & Kết quả PvE (`ui/ffa_screen.gd`):**
  - **Survival HUD:** Hiển thị `WAVE X / 10`, đồng hồ wave, thanh tiến trình tiêu diệt ngân sách, số địch đang có và còn lại, trạng thái `NEXT WAVE X IN Ys` trong thời gian nghỉ 5 giây, kèm cơ chế tự làm mờ HUD khi tàu bay ngang qua (`hud_occupied`).
  - **Boss HUD:** Hiển thị tên `HELIX WARDEN`, thanh HP Boss đổi màu theo phase với vạch mốc 35% và 70%, nhãn `PHASE X / 3`, đếm minion và đồng hồ 180 giây.
  - **Kết quả trận:** Hiển thị `VICTORY` / `DEFEAT` / `MUTUAL DRAW`, lý do (`SURVIVED ALL 10 WAVES`, `HELIX WARDEN DESTROYED`, `ALL PILOTS LOST`, `TIME EXPIRED`, `MUTUAL DESTRUCTION`), wave/phase đạt được, tổng thời gian và trạng thái từng phi công.
- **Tạo hình quái, Boss, đạn & Telegraph (`game/arenas/arena_visuals.gd`, `game/entities/weapons/round.gd`):**
  - Phân biệt đạn địch (`source_slot >= 100`) bằng hình thoi cam-đỏ có lõi sáng và vệt đuôi đỏ, tách biệt rõ với đạn đồng minh theo màu slot.
  - Tạo hình riêng và thanh HP cho `Scout`, `Chaser` (càng húc phát sáng theo tốc độ), `Turret` (bệ 6 cạnh cố định + tháp 3 nòng xoay) và `Helix Warden` (biến đổi rõ qua Phase 1 vòng giáp cam, Phase 2 lõi Rift tím 3 vệ tinh xoay, Phase 3 lõi quá tải đỏ với 6 gai overdrive và vòng HP quanh tâm).
  - Vẽ telegraph theo đúng `warning` & `pattern` (`fan`, `rift` 6 nhịp xoay +0.15 rad/9 tick, `burst` 3 nhịp, `summon` vị trí gọi minion), có chắn tường `obstacles` và cắt tối đa 1 lần qua biên wrap (`wraps`), tự đóng băng khi `PAUSED` và dọn sạch khi reset/kết thúc.
  - VFX triệu hồi, nổ tiêu diệt quái theo kích cỡ, hồi sinh đồng minh, chuyển wave và sốc chuyển phase qua pool không rò rỉ node (`node_delta = 0`).

## 3. Kết quả kiểm thử & hiệu năng (Bước 3)

Chạy bằng `D:\Godot_4.3\Godot_v4.3-stable_win64_console.exe` (GL Compatibility, RTX 3050 Laptop):

| Bộ test | Kết quả | Ghi chú |
|---|---|---|
| Phase 0 (`run_tests.gd`) | PASS | Headless 60 Hz |
| Sprint 1 (`sprint_one.gd`) | 0 failures | Movement core |
| Phase 2 (`phase_two.gd`) | 312/312 | FFA rules |
| Phase 2 Soak (`phase_two_soak.gd`) | 0 failures | 20 rematches, object delta=0 |
| Phase 3 (`phase_three.gd`) | 145/145 | Weapons/pickups |
| Phase 4 (`phase_four.gd`) | 2231/2231 | Maps & 6 events |
| Phase 5 (`phase_five.gd`) | 122/122 | AI & Training |
| Phase 6 (`phase_six.gd`) | 172/172 | Team 2v2 logic |
| Phase 7 (`phase_seven.gd`) | 221/221 (233/233 `--playthroughs`) | Survival + Boss logic |
| Movement FPS (`movement.gd`) | 0 failures | 30/60/120 FPS |
| UI Regression (`phase_two_ui`, `phase_six_ui`) | 0 failures | 1280×720, 1680×720 |
| PvE UI (`phase_seven_ui.gd`) | 135/135 (720p, 1680×720), 137/137 (1080p) | Đã duyệt ảnh lobby, 3 map, 3 phase boss, kết quả |
| Render Stress (`phase_two_render.gd` 720p) | 120 FPS, p95 11.849 ms | 0 failures |
| PvE Stress (`phase_seven_ui.gd --stress` 1080p, 12 địch) | **avg 133.0 FPS**, **p95 10.12 ms**, peak 14.72 ms | `node_delta = 0` |

## 4. Nhận xét cân bằng Survival wave 6–10

- Trên cả 3 map ở chạy thử bot tự nhiên (`--playthroughs`):
  - **Boss Battle:** 4 bot Normal thắng tự nhiên trên cả 3 map (`2169`–`3052` tick).
  - **Survival:** Đội hình 4 bot Normal hiện dừng ở **wave 6** trên cả `Aurora Ring`, `Debris Foundry` và `Rift Basin` (budget wave 6 cho 4 người đạt `ceili(13 * 2.5) = 33`, dồn liên tiếp đến tối đa 12 địch đồng thời với nhiều Turret/Chaser cùng bắn đạn 430 px/s khiến sát thương chồng lấp rất nhanh, trong khi giữa các wave chỉ hồi 20% HP).
- **Khuyến nghị cân bằng (không tự ý sửa ngoài phạm vi Bước 2):**
  1. Giữ nguyên thông số lõi để Codex đánh giá cùng test người thật (4 người có điều khiển né chủ động và phối hợp powerup khác bot Normal).
  2. Nếu muốn nới nhịp độ wave 6–10 cho chơi tự nhiên/co-op phổ thông, các điểm chỉnh nhẹ nhất có thể cân nhắc sau Phase 7 là giảm nhẹ tỷ lệ spam bắn của `Turret`/`Scout` ở wave cao hoặc tăng hồi HP giữa wave lên ~30–35%.
