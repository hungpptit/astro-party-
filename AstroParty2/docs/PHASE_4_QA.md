# Phase 4 • Arena & Events 0.4.0 (Logic + Visuals/VFX)

Kiểm thử trên Windows, Godot `4.3-stable`, `GL Compatibility`, RTX 3050 Laptop. Chạy từ thư mục gốc repo:

```powershell
./AstroParty2/tools/check_phase_two.ps1 -Godot 'D:\Godot_4.3\Godot_v4.3-stable_win64_console.exe' -Graphics
```

## Phạm vi hoàn thành

| Ticket | Chi tiết thực hiện & bằng chứng |
|---|---|
| MAP-01 | `game/arenas/arena.gd` (bounds `1920×1080`, `SPAWN_AREA`, `obstacles`, `gates`, `landmarks`, `lanes`, `spawns`, `anchors`). |
| MAP-02 | 3 map nguyên bản (`aurora_ring.tscn`, `debris_foundry.tscn`, `rift_basin.tscn`), shader nền `assets/shaders/space_backdrop.gdshader` và đồ họa riêng từng map trong `game/arenas/arena_visuals.gd` (parallax sao, tinh vân, orbital beacon + viền wrap, khối thép lò đúc có dải cảnh báo & khe nhiệt, đảo tinh thể obsidian có tinh thể góc + cổng xoáy kép). |
| MAP-03 | T15: `formation()`, `choose()`, `safe()`, bảo vệ vùng HUD/obstacle/gate/lane đã cảnh báo, bỏ lượt khi hết chỗ hợp lệ. |
| EVT-01 | `EventDirector`: cảnh báo trước `120` tick (`2s`), nhịp `18–25s`, không chồng sự kiện, vùng yên `8s` cuối, lịch theo seed (`T14`). |
| EVT-02 | `Debris Drift`: hành lang cảnh báo cuộn chevron + đèn phát biên + thiên thạch 3D đa giác có viền plasma nóng, tàn lửa và nổ va chạm. |
| EVT-03 | `Rift Surge`: phân biệt rõ cổng cố định cyan (`arena.gates`) và cổng tạm magenta (`director.gates`), cooldown `48` tick/tàu, vòng shockwave khi dịch chuyển (`T16`). |
| EVT-04 | `Flux Well`: shader hố đen `assets/shaders/flux_well.gdshader` hỗ trợ xuyên biên wrap mượt trên `Aurora Ring`, đĩa bồi tụ xoáy + hạt bụi hút vào tâm; dash thoát lực hút. |
| EVT-05 | `Supply Burst`: cột sáng quỹ đạo + vòng ngắm thu nhỏ khi cảnh báo, chớp sáng & vòng lan khi thả vật phẩm; giới hạn tạm `4` vật phẩm. |
| EVT-06 | `Overcharge`: nhân hệ số hồi đạn `0,65`, viền năng lượng vàng + vòng cung điện quanh từng tàu còn sống. |
| EVT-07 | `Zone Pressure`: shader bão plasma `assets/shaders/zone_pressure.gdshader` co từ `1120` xuống `320 px`, giữ trong vùng an toàn trong suốt, `8 HP/s` ngoài vòng kèm tia lửa đỏ; banner cảnh báo nằm sắc nét phía trước bão. |
| EVT-08 | `ArenaVisuals` thay thế lớp tạm `arena_debug.gd`, giữ nguyên gameplay/collision/RNG; đóng băng hoàn toàn khi Pause (`PAUSE_FREEZE delta=0`); dọn sạch hạt/shockwave/shader khi đổi `generation` hoặc hết round. |

## Kết quả kiểm thử (Sau bước Art/VFX & Polish)

- `run_tests.gd`: **PASS**
- `sprint_one.gd`: **PASS** (`0` failures)
- `phase_two.gd`: **PASS** (`312` checks, `0` failures)
- `phase_two_soak.gd`: **PASS** (`0` failures, `Natural match seed=1053 ticks=15186 peak=10 rounds=12`, `20 settled rematches memory delta=0`, `object delta=0`, `tree nodes=60`)
- `phase_three.gd`: **PASS** (`145` checks, `0` failures)
- `phase_four.gd`: **PASS** (`2231` checks, `0` failures — gồm `T14`, `T15`, `T16`)
- `movement.gd`: **PASS** (`30.1 / 60.1 / 120.1 FPS`, sai số lớn nhất `0.00000023`)
- `phase_two_ui.gd`: **PASS** ở `1280×720` và `1680×720` (`status_fade()` và bố cục nút đều đạt)
- `phase_two_render.gd` (1280×720, 4 tàu + 4 skill + shaders): **PASS** (`fps=120`, `p95 ms=11.648`, `peak bullets=15`)

## Kiểm tra trực quan (8 tình huống)

Đã chụp và duyệt bằng mắt các khung hình thực tế trên Godot 4.3 `GL Compatibility`:
- `Aurora Ring` + `Flux Well` (ở tâm & cắt ngang mép wrap `x=1890`)
- `Debris Foundry` + `Debris Drift` (cảnh báo & thiên thạch đang bay)
- `Rift Basin` + cổng cố định cyan + `Rift Surge` magenta + đảo tinh thể obsidian
- `Rift Basin` + `Zone Pressure` (tàu ngoài vùng bão bị ám đỏ + banner rõ nét phía trước viền bão)
- `Aurora Ring` + `Overcharge` (vòng sóng vàng mượt & hào quang tàu)
- `Aurora Ring` + `Supply Burst` (cột sáng thả quỹ đạo & vòng ngắm)

Các lỗi trực quan phát hiện trong lúc duyệt và đã sửa (gồm cả lượt QA 1080p từ `QA-Phase4-Render-1798623904924`):
1. `core/app_root.tscn` `Background` đặt `z_index = -100` để không che `BackdropRect` (`-20`), `ArenaVisuals` (`-5`) và `FluxRect` (`-2`).
2. `ui/ffa_screen.gd`: khi tàu đi vào vùng HUD, làm mờ đồng bộ cả nền, viền, chữ và thanh HP/đạn (`alpha = 0.28`) thay vì chỉ làm mờ nền.
3. `game/entities/pickups/pickups.gd`: tự động đưa tên vật phẩm lên phía trên (`y - 34`) khi vật phẩm nằm gần thanh sự kiện (`y >= 880`).
4. `game/arenas/arena_visuals.gd`: tăng độ tương phản cảnh báo `Debris Drift` (nhất là `0,5s` cuối), bỏ vòng lớn giữa sân của `Overcharge` để thay bằng shockwave/hào quang điện trên từng tàu + nhãn `ALL SHIPS: FASTER RELOAD (×0.65)` + `⚡` trên HUD, đưa `PressureRect` về `z_index = -1` (sau tàu) kèm viền trắng tương phản cho tàu ngoài vùng an toàn, nâng cấp cột sáng `Supply Burst` và chi tiết cơ khí cho khối thép `Debris Foundry`.
5. `assets/shaders/space_backdrop.gdshader`: bổ sung hành tinh có vành đai ở nền sâu `Aurora Ring` và khung dầm công nghiệp xa cho `Debris Foundry`.

*(Số liệu chạy lại `check_phase_two.ps1 -Graphics` sau lượt polish cuối: `phase_four` `2231/2231`, `phase_two` `312/312`, `phase_three` `145/145`, `phase_two_soak` `0` object/memory delta, `phase_two_ui` 720p & 1680x720 `0` failures, `phase_two_render` `120 fps`, `p95 = 11.649 ms`.)*

## Ghi chú còn mở

- Chưa chạy chế độ `-Exclusive` `1920×1080` trong lượt kiểm thử này (mới chạy `-Graphics` ở `1280×720` và `1680×720`).
- Chưa test cân bằng thực tế với người chơi (sát thương đá, mức `Strong`, tần suất sự kiện) và chưa xuất bản build Windows `0.4.0` mới (chỉ xuất khi người dùng yêu cầu).
