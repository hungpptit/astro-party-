# Astro Party 2.0 (`AstroParty2`)

**0.7.0 · Lõi PvE** đã có Survival và Boss Battle cho 1–4 đồng minh. Hai chế độ đang chờ tích hợp giao diện. Xem [kế hoạch 7A/7B và API cho Gemini](docs/PHASE_7_HANDOFF.md). Kiểm thử độc lập bằng `godot --headless --fixed-fps 60 --script res://tests/phase_seven.gd -- --playthroughs` từ thư mục này.

Phiên bản tái thiết kế trên **Godot 4.3-stable (Standard GDScript)** từ đồ án gốc [Astro Party](https://github.com/hungpptit/astro-party-) (nhánh `main`).

## Môi trường & Phiên bản
- **Engine:** Godot `4.3-stable` (GDScript, không dùng bản .NET)
- **Renderer:** `GL Compatibility` (`gl_compatibility`)
- **Độ phân giải logic:** `1920 × 1080` (`canvas_items`, aspect `keep`)
- **Physics Tick:** `60 Hz`

## Phase 5 — Bot & Training 0.5.0

- Trong FFA, bấm nút **AI** trên từng ô BOT để chuyển Easy, Normal, Hard. Chu kỳ suy nghĩ lần lượt là 300, 180 và 100 ms. Hard dự đoán tối đa 0,35 giây. Bot dùng cùng InputCommand, giới hạn đạn và dash với người chơi.
- Bấm **TRAINING** ở đầu lobby. Chọn tàu P1, bật hoặc tắt **DUMMY**, chọn sân rồi bắt đầu. Tập tự do không tính điểm, tàu bị hạ sẽ hồi sinh khi có chỗ an toàn. **Esc → Restart round** để tập lại. **Return to lobby → FREE FOR ALL** khôi phục các ô FFA trước đó.
- Tay cầm dùng LB để xoay, nhấn LB hai lần trong 250 ms để dash và A để bắn. Khi ngắt kết nối, cắm lại cùng thiết bị hoặc dùng **Assign PAD** để gán thiết bị rảnh cho ô mất kết nối đầu tiên. **Use bots** thay các ô còn thiếu trong FFA.
- Chạy `godot --headless --fixed-fps 60 --script res://tests/phase_five.gd` hoặc `./tools/check_phase_two.ps1 -Godot <đường-dẫn-Godot-console> -Graphics -Exclusive` cho toàn bộ bộ kiểm thử.
- Kiểm tra trên phần cứng thật bằng cách lên trận hỗn hợp bàn phím và tay cầm, giữ xoay đồng thời và nhấn bắn từng ô. Kiểm tra mất phím khi giữ nhiều phím, rút tay cầm trong countdown và khi đang chơi, thử gán lại rồi resume. Mô phỏng input không kiểm tra được ghosting hay driver USB.

## Phase 4 — Arena & Events

Trong lobby, **MAP** chọn Aurora Ring, Debris Foundry, Rift Basin hoặc Random. **EVENTS** chọn Off, Mild hoặc Strong. Xem [quy ước tích hợp đồ họa và kiểm thử T14–T16](docs/PHASE_4_HANDOFF.md).

1. Mở `project.godot` trong Godot 4.3 Standard và nhấn **F5**. Với bản xuất Windows, giải nén rồi chạy `AstroParty2.exe` cạnh `AstroParty2.pck`.
2. Mặc định P1 đấu một bot. Nhấn **Enter** để bắt đầu hoặc bấm nút loại điều khiển từng ô để chuyển giữa bàn phím, bot, trống và tay cầm đã kết nối. Bấm tên tàu để đổi lớp. Bấm **Click to ready** cho từng người. Cần 2–4 ô hợp lệ.
3. Sau 3 giây, các tàu tự tiến. Giữ nút xoay, nhấn hai lần trong 250 ms để dash. Nhấn nút bắn từng phát. Dùng bảng phím bên dưới. Mỗi tay cầm chỉ điều khiển một ô, LB xoay và A bắn.
4. Người sống cuối được 1 điểm. Hết 90 giây xét tỉ lệ HP còn lại. Nếu nhiều tàu đồng hạng cao nhất hoặc tất cả cùng bị hạ thì hòa. Sau 4 giây chuyển vòng. Đạt 5 điểm trước sẽ thắng. Sau 12 vòng xét điểm cao nhất, đồng hạng dẫn đầu thì hòa.
5. **Esc / Start** tạm dừng. Tiếp tục sau 1 giây, chơi lại vòng hoặc về lobby sau xác nhận. Ngắt tay cầm thì kết nối lại cùng ID hoặc đổi sang bot. Khi kết thúc chọn **Rematch** để đổi seed, giữ **Shift** khi chọn để dùng lại seed, hoặc về lobby.

Tàu có 80–130 HP tùy lớp. Vòng bảo vệ biến mất sau 1 giây hoặc khi khai hỏa. Mỗi phát gây 25 sát thương, tối đa 2 viên, hồi 1 viên mỗi 0,7 giây, cách nhau ít nhất 0,16 giây. Đạn bay 850 px/s cộng vận tốc tàu giới hạn ở 180 px/s, tồn tại 1,6 giây, xuyên biên tối đa một lần.

F3 hiển thị vector vận tốc màu vàng. Interceptor đạt 420 px/s, dash 750 px/s trong 0,15 s và hồi sau 0,9 s tính từ khi kích hoạt. Hệ số cản ban đầu là 0,8 mỗi giây trong `data/definitions/ship_stats.gd`.

### Chọn tàu và nhặt vật phẩm

| Tàu | HP | Đặc tính |
|---|---:|---|
| Interceptor | 90 | Hồi dash 0,9 giây |
| Titan | 130 | Khiên 25 điểm mỗi vòng, không tự hồi |
| Phantom | 80 | Ảnh mồi 0,25 giây khi dash, vẫn nhận sát thương |
| Engineer | 105 | Hút vật phẩm trong 115 px thay vì 100 px |

Vật phẩm xuất hiện mỗi 7 giây, tối đa hai vật phẩm trên sân và tự biến mất sau 15 giây. Nếu đã có kỹ năng, bạn không nhặt thêm được. **Nhấn nút bắn để dùng kỹ năng**. Lần bắn này không tiêu đạn thường.

| Ký hiệu | Kỹ năng | Tác dụng |
|---|---|---|
| B | Prism Beam | Báo trước 0,3 giây. Tia đi tiếp qua mép sân Wrap, tổng tầm 1050 px. Tường chặn tia. Mỗi tàu trúng nhận 55 sát thương một lần. |
| O | Orbit Blades | Ba lưỡi dao quay 4 giây, 20 sát thương khi chạm, cách ít nhất 0,7 giây trên mỗi mục tiêu. |
| M | Pulse Mine | Sẵn sàng sau 0,6 giây. Phát hiện trong 85 px, nổ 145 px, 60 sát thương, tồn tại tối đa 7 giây. |
| F | Polarity Flip | Đảo chiều xoay kẻ địch trong 320 px trong 3 giây. Trúng lại làm mới thời gian. |

### Kiểm thử Phase 3

Xem [báo cáo Phase 3](docs/PHASE_3_QA.md). Script Phase 2 đã được mở rộng để kiểm tra cả Phase 3. Trong PowerShell, từ thư mục gốc repo chạy lệnh sau, thay đường dẫn Godot nếu cần.

```powershell
./AstroParty2/tools/check_phase_two.ps1 -Godot 'D:\Godot_4.3\Godot_v4.3-stable_win64_console.exe' -Graphics -Exclusive
```

Bỏ `-Exclusive` nếu màn hình không phải 1920×1080. Bỏ cả hai tùy chọn để chỉ chạy headless. Script kiểm tra cả mã thoát và thông báo hoàn tất.

### Kiểm tra chuyển động với cửa sổ đồ họa

Chạy từ thư mục gốc repo. Bài test dùng cùng chuỗi lệnh trong 120 tick ở từng mức 30/60/120 FPS, kiểm tra sai lệch vị trí và vận tốc dưới 5%. Nếu máy không đạt mức FPS yêu cầu, test báo lỗi riêng.

```bash
godot --path AstroParty2 --resolution 960x540 --script res://tests/movement.gd
```

### Chạy kiểm tra headless (CLI)
```bash
godot --headless --path AstroParty2 --script res://tests/run_tests.gd
godot --headless --path AstroParty2 --script res://tests/sprint_one.gd
godot --headless --path AstroParty2 --fixed-fps 60 --script res://tests/phase_three.gd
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
