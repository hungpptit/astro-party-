# Astro Party 2.0 (`AstroParty2`)

Phiên bản tái thiết kế trên **Godot 4.3-stable (Standard GDScript)** từ đồ án gốc [Astro Party](https://github.com/hungpptit/astro-party-) (nhánh `main`).

## Môi trường & Phiên bản
- **Engine:** Godot `4.3-stable` (GDScript, không dùng bản .NET)
- **Renderer:** `GL Compatibility` (`gl_compatibility`)
- **Độ phân giải logic:** `1920 × 1080` (`canvas_items`, aspect `keep`)
- **Physics Tick:** `60 Hz`

## Cách chạy (Phase 0 Smoke Test)
1. Tải và cài **Godot 4.3-stable** (Standard) từ trang chủ: https://godotengine.org/download/archive/4.3-stable/
2. Mở Godot Project Manager → **Import** → chọn file `AstroParty2/project.godot`.
3. Nhấn **F5** để chạy scene khởi động `res://core/app_root.tscn`.
4. Kiểm tra thông số hiển thị trên màn hình (`1920x1080`, `60 Hz`, `gl_compatibility`, `InputMap: OK (9 actions)`) và bấm thử các phím `1/2`, `V/B`, `Left/Right`, `Numpad 8/9`, `ESC`.

### Chạy kiểm tra headless (CLI)
```bash
godot --headless --path AstroParty2 --script res://tests/run_tests.gd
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
