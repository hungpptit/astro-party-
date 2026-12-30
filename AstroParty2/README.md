# Astro Party 2.0 (`AstroParty2`)

Phiên bản tái thiết kế trên **Godot 4.3-stable (Standard GDScript)** từ đồ án gốc [Astro Party](https://github.com/hungpptit/astro-party-) (nhánh `main`).

## Môi trường & Phiên bản
- **Engine:** Godot `4.3-stable` (GDScript, không dùng bản .NET)
- **Renderer:** `GL Compatibility` (`gl_compatibility`)
- **Độ phân giải logic:** `1920 × 1080` (`canvas_items`, aspect `keep`)
- **Physics Tick:** `60 Hz`

## Sprint 1 — Sân thử hai người
1. Tải và cài **Godot 4.3-stable** (Standard) từ trang chủ: https://godotengine.org/download/archive/4.3-stable/
2. Mở Godot Project Manager → **Import** → chọn file `AstroParty2/project.godot`.
3. Nhấn **F5** để chạy scene khởi động `res://core/app_root.tscn`.
4. Sau 3 giây, hai tàu Interceptor tự tiến. P1 xanh giữ **1** để xoay, bấm **2** để bắn. P2 đỏ dùng **V/B**. Nhấn phím xoay hai lần trong 250 ms để dash. Tay cầm 0 và 1 dùng vai trái và A.
5. **M** đổi sân xuyên biên (viền xanh) và sân tường kín (viền cam), đồng thời đặt lại tàu. **R** đặt lại, **Esc** tạm dừng hoặc tiếp tục. **F3** bật thông tin Phase 0 và kiểm tra phím của cả bốn slot.

Mỗi tàu có 90 HP. Vòng bảo vệ biến mất sau 1 giây hoặc khi khai hỏa. Mỗi phát gây 25 sát thương, tối đa 2 viên, hồi 1 viên mỗi 0,7 giây, cách nhau ít nhất 0,16 giây. Đạn bay 850 px/s cộng vận tốc tàu giới hạn ở 180 px/s, tồn tại 1,6 giây, xuyên biên tối đa một lần. Cả hai bị hạ trong cùng tick thì hòa. Bấm **R** để đấu lại.

F3 hiển thị vector vận tốc màu vàng. Interceptor đạt 420 px/s, dash 750 px/s trong 0,15 s và hồi sau 0,9 s tính từ khi kích hoạt. Hệ số cản ban đầu là 0,8 mỗi giây trong `data/definitions/ship_stats.gd`.

### Kiểm tra chuyển động với cửa sổ đồ họa

Chạy từ thư mục gốc repo. Bài test dùng cùng chuỗi lệnh trong 120 tick ở từng mức 30/60/120 FPS, kiểm tra sai lệch vị trí và vận tốc dưới 5%. Nếu máy không đạt mức FPS yêu cầu, test báo lỗi riêng.

```bash
godot --path AstroParty2 --resolution 960x540 --script res://tests/movement.gd
```

### Chạy kiểm tra headless (CLI)
```bash
godot --headless --path AstroParty2 --script res://tests/run_tests.gd
godot --headless --path AstroParty2 --script res://tests/sprint_one.gd
```

### Export Windows x64 (sau khi cài Export Templates 4.3-stable)
```bash
mkdir build
godot --headless --path AstroParty2 --export-release "Windows Desktop" ../build/AstroParty2.exe
```

## Input Map mặc định
| Action | Keyboard | Gamepad |
|---|---|---|
| `p1_turn` / `p1_fire` | `1` / `2` | Pad 0: Left Shoulder / A |
| `p2_turn` / `p2_fire` | `V` / `B` | Pad 1: Left Shoulder / A |
| `p3_turn` / `p3_fire` | `Left` / `Right` | Pad 2: Left Shoulder / A |
| `p4_turn` / `p4_fire` | `Numpad 8` / `Numpad 9` | Pad 3: Left Shoulder / A |
| `pause` | `ESC` | Any Pad: Start |

## Tài liệu dự án
- [docs/GDD.md](./docs/GDD.md) — Game Design Document
- [docs/IMPLEMENTATION_PLAN.md](./docs/IMPLEMENTATION_PLAN.md) — Kế hoạch triển khai kỹ thuật
- [docs/migration_baseline.md](./docs/migration_baseline.md) — Bảng đối chiếu baseline từ bản Python cũ
- [docs/asset_manifest.csv](./docs/asset_manifest.csv) — Quản lý bản quyền & quy cách asset
