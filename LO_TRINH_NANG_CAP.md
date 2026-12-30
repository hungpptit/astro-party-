# Lộ Trình Nâng Cấp: Astro Party 2.0 – Space Arena Battle

**Dự án gốc:** `hungpptit/astro-party-` (Python + Pygame, 1280 × 720)  
**Tài liệu liên quan:** [DANH_GIA_DU_AN.md](./DANH_GIA_DU_AN.md)

---

## 1. Tầm nhìn & Định hướng nâng cấp

Nâng cấp từ đồ án đối kháng 2–4 người chơi hiện tại thành **Astro Party 2.0 – Space Arena Battle**: giữ nguyên bản sắc điều khiển **2 phím tối giản** (Xoay + Tấn công, nhấn đúp xoay để Tốc biến) nhưng mở rộng chiều sâu chiến thuật, giá trị chơi lại (replayability) và nhiều chế độ chơi.

**Trụ cột gameplay:**
- Điều khiển 2 phím dễ tiếp cận nhưng có trần kỹ năng cao (quán tính, phản lực, dash, né đạn).
- Đấu trường biến đổi động theo thời gian và sự kiện ngẫu nhiên.
- Đa dạng lớp tàu chiến với chỉ số & kỹ năng chủ động riêng thay vì chỉ đổi màu.
- Hệ thống Round, tính điểm, bảng xếp hạng và điều kiện thắng/thua rõ ràng.
- AI Bot (FSM) cho phép chơi đơn hoặc bù người chơi còn thiếu.
- Mở rộng chế độ chơi (Free For All, Team Battle, Survival, Boss Battle, Roguelite Arena) và Multiplayer Online ở giai đoạn sau.

---

## 2. Lựa chọn Công nghệ & Nền tảng

| Tiêu chí | Giữ Python Pygame | Chuyển sang Godot 4 *(Đề xuất nếu phát hành rộng)* | Unity |
|---|---|---|---|
| Tận dụng code cũ | Rất tốt (refactor trực tiếp) | Chuyển đổi logic/luật chơi sang GDScript/C# | Viết lại |
| Làm game 2D | Tốt | Rất tốt | Rất tốt |
| Map Editor / Particle / Animation | Tự code | Tích hợp sẵn | Tích hợp sẵn |
| Multiplayer Online | Tự triển khai | Có High-level Multiplayer API | Có Netcode |
| Độ phức tạp | Thấp | Trung bình | Cao |
| Đa nền tảng (PC/Web/Mobile) | Hạn chế (chủ yếu PC) | Rất tốt | Rất tốt |

**Khuyến nghị thực tế:**
- **Hướng A (Nhanh, kế thừa đồ án):** Hoàn thành **Phase 1 → Phase 5** trên **Python Pygame** để ra bản chơi hoàn chỉnh trên PC, sau đó mới quyết định port sang Godot 4 nếu muốn làm Online & đa nền tảng.
- **Hướng B (Làm sản phẩm dài hạn):** Chốt xong Game Design Document (GDD) từ code Python hiện tại rồi dựng **Astro Party 2.0** trên **Godot 4** ngay từ Phase 1.

---

## 3. Thiết kế Gameplay mở rộng

### 3.1. Các chế độ chơi (Game Modes)
1. **Free For All (Ưu tiên 1):** 2–4 người chơi (hoặc kèm AI Bot) đối kháng tự do; người sống sót cuối cùng thắng round, đạt đủ điểm mục tiêu sẽ thắng trận.
2. **Team Battle:** Đấu đội 2v2, tắt sát thương đồng đội (hoặc tùy chọn bật), phối hợp kỹ năng hỗ trợ.
3. **Survival:** 1–4 người hợp tác sinh tồn qua các đợt quái vật (`Dragonfly`, thiên thạch, quái mới) có độ khó tăng dần theo wave.
4. **Boss Battle:** Hợp tác tiêu diệt Boss nhiều pha tấn công (bullet-hell, triệu hồi lính, đổi địa hình).
5. **Roguelite Arena:** Sau mỗi round, người chơi chọn 1 trong 3 nâng cấp ngẫu nhiên (tăng đạn, giảm cooldown dash, đạn nảy tường, lá chắn...) để tạo build riêng.

### 3.2. Hệ thống lớp tàu chiến (Ship Classes)
Thay vì 4 tàu chỉ khác màu và vị trí spawn trong `Player.py`, mỗi tàu có bộ chỉ số và kỹ năng đặc trưng:

| Lớp tàu | Vai trò | Đặc điểm chỉ số | Kỹ năng đặc trưng |
|---|---|---|---|
| **Interceptor** | Tốc độ / Áp sát | Tốc độ cao, sát thương trung bình, giáp thấp | Tốc biến liên tiếp (Multi-dash) |
| **Titan** | Đấu sĩ / Phòng thủ | Tốc độ chậm, sát thương cao, giáp dày | Lá chắn năng lượng tạm thời |
| **Phantom** | Sát thủ | Tốc độ cao, sát thương bùng nổ, giáp thấp | Tàng hình ngắn hạn + tăng tốc |
| **Engineer** | Chiến thuật | Chỉ số cân bằng | Triệu hồi Drone hỗ trợ bắn/chắn đạn |

### 3.3. Hệ thống sự kiện ngẫu nhiên (Arena Events)
Mở rộng từ cơ chế đổi map mỗi `15s` hiện tại trong `gameplay.py` thành bộ sự kiện kích hoạt định kỳ hoặc ngẫu nhiên:
- **Meteor Storm:** Mưa thiên thạch (`Rock`) xuất hiện theo hướng ngẫu nhiên.
- **Black Hole:** Hố đen hút tàu và đạn về tâm đấu trường.
- **Gravity Shift:** Thay đổi gia tốc / quán tính di chuyển của toàn bộ tàu.
- **Weapon Frenzy:** Giảm mạnh thời gian hồi đạn (`ball_recharge_time`).
- **Alien Invasion:** Cổng `Port` mở liên tục, tăng giới hạn `Dragonfly`.
- **Safe Zone:** Thu hẹp vùng an toàn theo thời gian (vòng bo), ép giao tranh.
- **Teleport Portal:** Cặp cổng dịch chuyển tức thời trên bản đồ.
- **Item Rush:** Tăng tần suất spawn vật phẩm (`Skill`).
- **Darkness:** Giảm tầm nhìn, chỉ sáng quanh tàu và tia đạn/laser.
- **Mirror Control:** Đảo ngược hướng xoay (nâng cấp từ `skill_reverse` hiện có).

### 3.4. Hệ thống AI Bot (Finite State Machine)
Xây dựng bộ điều khiển AI dùng chung giao diện điều khiển 2 phím với `Player`, chia 3 mức độ:
- **Easy:** Bay tuần tra, quay về phía đối thủ gần nhất và bắn khi vào tầm.
- **Normal:** Biết né đạn/thiên thạch gần, ưu tiên nhặt `Skill`, tránh mép nguy hiểm.
- **Hard:** Dự đoán hướng di chuyển của đối thủ để bắn đón đầu, chủ động dùng Dash né Laser/Bom và tận dụng kỹ năng theo tình huống.

---

## 4. Lộ trình triển khai 9 Phase

### Phase 1: Chuẩn hóa kiến trúc & Sửa lỗi nền tảng cũ
- [ ] Tạo `.gitignore` (loại bỏ `.idea/`, `__pycache__/`), bỏ `import numpy as np` dư thừa trong `config.py`.
- [ ] Chuẩn hóa đường dẫn assets (không phụ thuộc thư mục chạy lệnh) và cập nhật `README.md`.
- [ ] Sửa lỗi `gameplay.py`: bỏ khởi tạo trùng `Menu`/`Background` trong `Playgame.__init__`, sửa bug reset `next_spawn_time` ở Map 2, mở rộng vùng spawn `Skill` và `Port` ra toàn màn hình `1280 × 720`, không random trùng map hiện tại.
- [ ] Chuẩn hóa `dt` (Delta Time tính theo giây với `clock.tick(60)`), áp dụng Game State Machine thay cho nhiều cờ boolean rời rạc.
- [ ] Kiểm tra điều kiện tối thiểu 2 người chơi (hoặc có AI Bot) ở `Menu3.py` trước khi bấm `Next`.

### Phase 2: Hoàn thiện vòng đời trận đấu (Match & Round Manager)
- [ ] Xây dựng `MatchManager` / `RoundManager`: đếm ngược `3 - 2 - 1` trước khi xuất phát.
- [ ] Kiểm tra điều kiện thắng round (`<= 1` người/đội sống sót), cộng điểm, hiển thị bảng điểm giữa các round.
- [ ] Reset sạch toàn bộ `sprite.Group` (đạn, laser, kiếm, bom, skill, quái, cổng, đá, hiệu ứng) và timers khi sang round mới hoặc chơi lại.
- [ ] Xây dựng màn hình **Pause / Resume / Restart** riêng khi nhấn `ESC`, và màn hình **Victory / Match Summary** khi kết thúc trận.

### Phase 3: Thiết kế lại Tàu chiến & Kỹ năng
- [ ] Tách cấu hình chỉ số tàu ra file dữ liệu (`ships_config.json` hoặc module cấu hình).
- [ ] Triển khai 4 lớp tàu (`Interceptor`, `Titan`, `Phantom`, `Engineer`) và cho phép chọn tàu ở màn hình Lobby (`Menu3` mới).
- [ ] Tách hệ thống vũ khí/skill khỏi `Player.py` để dễ thêm vũ khí mới và cân bằng cooldown.

### Phase 4: Hệ thống Bản đồ, Vật phẩm & Sự kiện ngẫu nhiên
- [ ] Xây dựng `EventManager` điều phối 10 sự kiện đấu trường (Meteor Storm, Black Hole, Safe Zone, Darkness...).
- [ ] Thiết kế nhiều bản đồ có chướng ngại vật tĩnh/động khác nhau thay vì chỉ đổi ảnh nền.
- [ ] Thêm HUD hiển thị thông báo sự kiện sắp diễn ra và trạng thái đạn/kỹ năng của từng người chơi.

### Phase 5: AI Bot & Chế độ chơi đơn
- [ ] Cài đặt `AIController` theo mô hình Finite State Machine (Patrol, Chase, Evade, CollectItem, Attack).
- [ ] Cho phép thêm Bot (`Easy` / `Normal` / `Hard`) vào slot trống trong Lobby để chơi 1 người hoặc đủ 4 tàu.

### Phase 6: Mở rộng Chế độ chơi (Game Modes)
- [ ] Hoàn thiện **Free For All** và **Team Battle (2v2)**.
- [ ] Xây dựng **Survival** (hệ thống Wave Manager) và **Boss Battle** (Boss State Machine theo từng phase máu).
- [ ] Thử nghiệm **Roguelite Arena** (hệ thống thẻ nâng cấp sau mỗi round).

### Phase 7: Đại tu UI/UX, VFX & Audio
- [ ] Thiết kế lại toàn bộ UI Lobby, HUD trong trận, Bảng điểm, Cài đặt (âm lượng, phím bấm).
- [ ] Bổ sung hệ thống Particle (vệt động cơ, tia lửa va chạm, hiệu ứng nạp năng lượng) và đồng bộ âm thanh qua `AudioManager`.

### Phase 8: Multiplayer Online *(Nếu dùng Godot 4 hoặc kiến trúc Client-Server)*
- [ ] Tách rõ Simulation Logic và Rendering.
- [ ] Xây dựng Lobby tạo/vào phòng, đồng bộ trạng thái tàu/đạn/sự kiện qua mạng, xử lý độ trễ (interpolation/prediction).

### Phase 9: Kiểm thử, Cân bằng & Phát hành
- [ ] Playtest cân bằng chỉ số 4 lớp tàu, tần suất spawn vật phẩm và độ khó sự kiện/AI.
- [ ] Tối ưu FPS, kiểm tra memory leak khi reset nhiều round liên tục.
- [ ] Đóng gói bản build phát hành (`.exe` cho Windows hoặc bản Web/đa nền tảng) và tạo GitHub Release chính thức.

---

## 5. Bước tiếp theo khuyến nghị
1. Chốt lựa chọn công nghệ (**tiếp tục Python Pygame** cho Phase 1–5 hay **chuyển Godot 4**).
2. Nếu làm trên repo hiện tại, bắt đầu ngay từ **Phase 1 & Phase 2** để biến game thành một bản chơi có vòng đời trận đấu hoàn chỉnh trước khi thêm nội dung mới.
