# Phase 6 • Team Battle 2v2 (`0.6.0` — Logic + UI Integration)

Kiểm thử trên Windows, Godot `4.3-stable`, `GL Compatibility`, RTX 3050 Laptop. Chạy từ thư mục gốc repo:

```powershell
./AstroParty2/tools/check_phase_two.ps1 -Godot 'D:\Godot_4.3\Godot_v4.3-stable_win64_console.exe' -Graphics
```

## Phạm vi đã hoàn thành & kiểm chứng

1. **Kiểm tra chéo độc lập logic Team Battle (Bước 1):**
   - `phase_six.gd`: **172/172** checks PASS (`setup_checks`, `scoring`, `weapons`, `bots_and_events`, `complete_match`), trận 4 bot ngẫu nhiên kết thúc tự nhiên 4 vòng tỷ số `3–1`.
   - Đã kiểm tra chéo `team_battle.gd` (`arrange` đặt đội 1 bên trái / đội 2 bên phải, `evaluate` tính cross-product `hp[1]*capacity[2] - hp[2]*capacity[1]` giữ nguyên `max_hp` của đồng đội đã chết), `match_config.gd` (`fill_team_bots`, chặn 3v1, chặn friendly fire, tự set mốc 3 điểm / giới hạn 9 vòng), `scoreboard.gd` (`score_for_slot`, lưu `hp`/`capacity` vào `history`), `combat_resolver.gd`, `round.gd`, `abilities.gd`, `basic_bot.gd` và `perception.gd`. Không phát hiện lỗi logic.

2. **Giao diện Team Battle 2v2 (Bước 2 — [ui/ffa_screen.gd](file:///d:/astro-party-/AstroParty2/ui/ffa_screen.gd), [flight_lab.gd](file:///d:/astro-party-/AstroParty2/game/arenas/flight_lab.gd), [arena_visuals.gd](file:///d:/astro-party-/AstroParty2/game/arenas/arena_visuals.gd)):**
   - **Lobby:** Chuyển đổi mượt giữa `FREE FOR ALL`, `TEAM 2V2` và `TRAINING`; đổi đội từng ô (`TEAM 1 ◆` cyan / `TEAM 2 ▲` coral-amber), chọn tàu, độ khó bot (`EASY` / `NORMAL` / `HARD`), nút `FILL BOTS` + `BOT: <LEVEL>` tự điền bot vào ghế trống và cập nhật ngược lại lobby, bộ đếm quân số `TEAM 1: x/2` vs `TEAM 2: y/2`, thông báo lỗi validation nếu thiếu người hoặc 3v1.
   - **Nhận diện đồng minh ngoài màu:** Giữ màu & tên `P1`–`P4` riêng từng tàu, thêm ký hiệu `P1 · T1` / `P2 · T2` trên tàu và vòng dấu hiệu hình học riêng (`T1` ngoặc kép cyan vs `T2` kim cương coral-amber) trong `arena_visuals.gd`.
   - **HUD & Kết quả:** Thanh tỷ số tổng `TEAM 1 x — y TEAM 2` ở giữa trên, thẻ từng tàu dùng `board.score_for_slot(id)` + thanh viền màu đội + giữ nguyên cơ chế làm mờ HUD khi tàu bay qua; màn hình `Round Result` / `Match Result` hiển thị `TEAM 1 WINS` / `TEAM 2 WINS` / `DRAW`, danh sách thành viên mỗi đội và tỷ lệ `ROUND HP` từ `board.history.back()`.

3. **Kiểm thử tự động & Trực quan (Bước 3):**
   - `run_tests.gd`: **PASS**
   - `sprint_one.gd`: **PASS** (`0` failures)
   - `phase_two.gd`: **PASS** (`312` checks, `0` failures)
   - `phase_two_soak.gd`: **PASS** (`0` failures, `object delta=0`, `memory delta=288` bytes, `tree nodes=60`)
   - `phase_three.gd`: **PASS** (`145` checks, `0` failures)
   - `phase_four.gd`: **PASS** (`2231` checks, `0` failures)
   - `phase_five.gd`: **PASS** (`122` checks, `0` failures)
   - `phase_six.gd`: **PASS** (`172` checks, `0` failures)
   - `movement.gd` (`30/60/120 FPS`): **PASS** (`0` failures)
   - `phase_two_ui.gd` (`1280×720`, `1680×720`): **PASS** (`0` failures)
   - `phase_six_ui.gd` (`1280×720`, `1680×720`, `1920×1055`): **PASS** (`0` failures — kiểm tra chọn đội `P1+P4 vs P2+P3`, từ chối thiếu ô & `3v1`, `FILL BOTS` Hard, 4 lớp tàu, HUD fade khi tàu ở mép trên, thắng 3 round, Rematch & chuyển về FFA/Training)
   - `phase_two_render.gd` (`1280×720`): **PASS** (`120 fps`, `p95 ms=11.627`, `peak bullets=12`)
   - Đã chụp và duyệt ảnh thực tế tại `720p`, `1680×720` (ultrawide) và `1080p`, sau đó dọn sạch file ảnh tạm.

## Còn chờ bước tiếp theo

- Codex kiểm tra chéo lại sau tích hợp UI (`-Graphics -Exclusive` và chơi thử trên phần cứng thật).
