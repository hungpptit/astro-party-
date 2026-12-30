# Đánh Giá Dự Án Astro Party

**Repository:** `hungpptit/astro-party-`  
**Ngày kiểm chứng trên codebase:** 30/12/2026  
**Thể loại:** 2D Space Arena – Local Multiplayer  
**Công nghệ:** Python 3.8+, Pygame (`numpy` có import trong `config.py` nhưng chưa sử dụng)  
**Độ phân giải:** 1280 × 720  
**Kiến trúc:** OOP kết hợp `pygame.sprite.Group` Game Loop  
**Lịch sử Git:** 9 commits (commit gần nhất `cf65f4f` ngày `30/07/2025`), chưa có bản Release.

---

## 1. Giai đoạn hiện tại: Playable Alpha (Đã có Core Gameplay)

| Giai đoạn | Mức độ |
|---|---|
| Ý tưởng & Thiết kế | Hoàn thành cơ bản |
| Gameplay Prototype | Hoàn thành cơ bản |
| **Playable Alpha** | **Hiện tại** |
| Beta Testing | Chưa đạt |
| Release | Chưa đạt |

**Nhận định:** Dự án đã vượt qua mức prototype rời rạc, có đầy đủ luồng menu cơ bản và cơ chế chiến đấu đối kháng 2–4 người chơi trên cùng bàn phím. Tuy nhiên, game **chưa hoàn thiện vòng đời một trận đấu** (chưa có điều kiện thắng/thua, tính điểm, reset bàn chơi đầy đủ) và còn một số lỗi kỹ thuật cần xử lý trước khi chuyển sang giai đoạn Beta.

---

## 2. Bảng kiểm tra chức năng (Đã đối chiếu với Source Code)

| Chức năng | Trạng thái | Ghi chú kiểm chứng trong code |
|---|---|---|
| Màn hình khởi động (Menu 1) | Đã có | `Menu1.py`: logo, tiêu đề, chữ nhấp nháy, nhạc nền `menu1.wav`, nhấn `SPACE` để vào Menu 2. |
| Menu Start / Exit (Menu 2) | Đã có | `Menu2.py`: 2 nút `Start` / `Exit`, nhạc nền `music_menu2+.mp3`. |
| Chọn người chơi tối đa 4P (Menu 3) | Đã có | `Menu3.py`: bật/tắt từng người chơi `1P`–`4P`, nút `Back` / `Next`. |
| Multiplayer cùng bàn phím | Đã có | `Player.py`: 4 bộ phím riêng biệt cho P1–P4. |
| Di chuyển, xoay, quán tính, phản lực | Đã có | `Player.py`: tự tiến theo góc xoay, ma sát, wrap-around mép màn hình, giật lùi khi bắn. |
| Kỹ năng tốc biến (Dash / Flash) | Đã có | `Player.py`: nhấn đúp phím xoay trong `< 300ms`, hồi chiêu `1000ms`. |
| Bắn đạn & tự động hồi đạn | Đã có | `Player.py`, `Bullet.py`: tối đa 2 viên (`max_balls = 2`), hồi mỗi `700ms`. |
| Vũ khí đặc biệt (Laser, Kiếm, Bom) | Đã tích hợp | `Laser.py`, `Sword.py` (3 thanh quay quanh tàu), `boom.py`. |
| Vật phẩm đảo hướng điều khiển | Đã có | `Skill.py` (`skill_num == 4`): đảo `player.direction *= -1` cho toàn bộ người chơi. |
| Spawn vật phẩm ngẫu nhiên | Đã có | `gameplay.py`, `Skill.py`: spawn mỗi `7000ms`, hút về phía tàu trong bán kính `100px`. |
| Đổi bản đồ ngẫu nhiên | Đã có | `gameplay.py`, `background.py`: 3 map (`0`, `1`, `2`), đổi mỗi `15000ms`. |
| Chướng ngại vật (Port, Dragonfly, Rock) | Đã tích hợp | `Port.py`, `Dragonfly.py` (tối đa 2 con), `Rock.py`. |
| Hiệu ứng nổ & rung màn hình | Đã có | `explosion.py`, `background.py` (`set_shake_duration`). |
| Âm thanh gameplay & UI | Đã có | `buttons.py`, `Menu1.py`, `Menu2.py`, `Player.py`. |
| Pause / Resume đúng nghĩa | Chưa hoàn thiện | Nhấn `ESC` thoát thẳng về Menu 3 chọn người chơi thay vì tạm dừng trận đấu. |
| Xác định người chiến thắng / Kết quả | Chưa có | `kill_player()` chỉ xóa sprite khỏi `players_group`, không kiểm tra kết thúc round. |
| Hệ thống tính điểm qua từng round | Chưa có | Chưa có biến/bảng điểm và chuyển round mới. |
| AI Bot / Multiplayer Online | Chưa có | Chỉ hỗ trợ Local Multiplayer trên cùng máy. |

---

## 3. Kiến trúc Source Code hiện tại

```text
AstroParty/
├── Main.py          # Entry point, Game controller & vòng lặp sự kiện chính
├── config.py        # Hằng số màn hình (1280x720), khởi tạo pygame/mixer/font
├── menu.py          # Điều phối chuyển trạng thái giữa Menu1, Menu2, Menu3 và gameplay
├── Menu1.py         # Màn hình chờ (Press SPACE)
├── Menu2.py         # Màn hình Start / Exit
├── Menu3.py         # Màn hình chọn số lượng người chơi (1P-4P)
├── buttons.py       # Lớp Button xử lý click chuột & âm thanh click
├── background.py    # Vẽ nền, map và hiệu ứng rung màn hình (screen shake)
├── gameplay.py      # Lớp Playgame: spawn map/skill/quái, update & draw các sprite group
├── Player.py        # Lớp Player: input, vật lý di chuyển, dash, bắn, kỹ năng, kill
├── Bullet.py        # Đạn thường
├── Laser.py         # Tia laser
├── Sword.py         # Kiếm quay quanh tàu
├── boom.py          # Bom nổ
├── Skill.py         # Vật phẩm kỹ năng ngẫu nhiên
├── Dragonfly.py     # Quái chuồn chuồn đuổi theo người chơi
├── Port.py          # Cổng triệu hồi Dragonfly
├── Rock.py          # Thiên thạch bay ngang màn hình
└── explosion.py     # Hiệu ứng vụ nổ
```

**Điểm mạnh:** Mã nguồn được tách module khá rõ ràng theo từng đối tượng (Player, Weapon, Obstacle, Menu, Gameplay), không dồn toàn bộ logic vào `Main.py`, thuận lợi để refactor và mở rộng.

---

## 4. Chi tiết điều khiển & Cơ chế thực tế trong code

### 4.1. Bảng phím điều khiển (`Player.py`)

| Người chơi | Màu tàu | Vị trí khởi tạo | Phím xoay (nhấn đúp để Dash) | Phím tấn công |
|---|---|---|---|---|
| Player 1 | Xanh dương | `(60, 60)` | `1` | `2` |
| Player 2 | Đỏ | `(1200, 670)` | `V` | `B` |
| Player 3 | Xanh lá | `(1200, 60)` | `←` (`K_LEFT`) | `→` (`K_RIGHT`) |
| Player 4 | Tím | `(60, 670)` | `Numpad 8` | `Numpad 9` |

### 4.2. Các cơ chế đã cài đặt
- **Di chuyển (`Player.move`):** Tàu có gia tốc, tốc độ tối đa (`max_speed = 0.3`), ma sát khi xoay, và tự xuất hiện ở cạnh đối diện khi vượt quá biên `1280 × 720`.
- **Vũ khí & Kỹ năng (`Skill.py`, `Player.py`):**
  - `1`: **Laser** — bắn tia năng lượng, có giật lùi và rung màn hình `300ms`.
  - `2`: **Sword** — tạo 3 thanh kiếm quay quanh tàu ở các góc `0°`, `120°`, `240°`.
  - `3`: **Bomb** — đặt bom trên đấu trường.
  - `4`: **Reverse** — đảo chiều xoay của tất cả người chơi đang có mặt.

---

## 5. Các vấn đề kỹ thuật cần khắc phục (Đã xác minh)

1. **Thiếu vòng đời trận đấu (Quan trọng nhất):**
   - `gameplay.py` chưa có logic kiểm tra `len(self.players_group) <= 1` để xác định người thắng round, cộng điểm, hiển thị kết quả và bắt đầu round mới.
2. **Lỗi logic Spawn thiên thạch ở Map 2 (`gameplay.py` lines 113–115):**
   - Trong `main_play()`, mỗi frame khi `map_id == 2` đều gán lại `self.next_spawn_time = current_time` trước khi gọi `self.spawn_rock(current_time)`. Điều này làm mất tác dụng của bộ đếm chờ `self.next_spawn_time += 10000` bên trong `spawn_rock()`.
3. **Khởi tạo trùng lặp `Menu` & `Background` giữa `Main.py` và `gameplay.py`:**
   - `Game.__init__` (`Main.py`) tạo `self.menu`, `self.menu2`, `self.menu3`, `self.background`. Tuy nhiên `Playgame.__init__` (`gameplay.py`) lại khởi tạo thêm một bộ `self.menu`, `self.menu2`, `self.menu3`, `self.background` riêng biệt. Do đó đoạn xử lý phím `ESC` bên trong `gameplay.py` (lines 117–124) thao tác trên `Playgame.menu` chứ không phải `Game.menu`.
4. **Reset trận đấu chưa triệt để:**
   - `Menu3.install_player()` chỉ gọi `clear_players()` (xóa `players_group`), chưa reset `bullets_group`, `laser_group`, `sword_group`, `bomb_group`, `skills_group`, `rocks_group`, `dragonflies_group`, `ports_group`, `explosions_group` và các biến thời gian khi chơi lại từ Menu 3.
5. **Chuẩn hóa Delta Time (`gameplay.py` lines 97–99):**
   - Dùng `self.clock.tick(1000)` và ép `if dt > 10: dt = 2` khiến tốc độ game phụ thuộc vào FPS thực tế của từng máy (máy FPS cao/thấp sẽ cho trải nghiệm tốc độ khác nhau).
6. **Quản lý trạng thái & Kiểm tra số người chơi:**
   - `menu.py` dùng nhiều cờ boolean (`state_menu2`, `state_menu3`, `state_main_play`) song song với biến `state`.
   - `Menu3.py` cho phép bấm `Next` vào trận ngay cả khi chưa chọn đủ tối thiểu 2 người chơi (thậm chí chọn 0 hoặc 1 người).
7. **Vùng spawn vật phẩm & Port bị thu hẹp:**
   - `Skill.py` (lines 19–20) và `Port.py` (lines 9–10) đều random tọa độ trong `(0..750, 0..550)`, bỏ trống phần lớn góc phải/dưới của màn hình `1280 × 720`.
8. **Random Map có thể trùng map hiện tại:**
   - `self.map_id = random.randint(0, 2)` trong `gameplay.py` không loại trừ map đang chơi.
9. **Đường dẫn tương đối & Sai lệch tài liệu:**
   - Code dùng `../AstroParty/lesson1/...` và `./image/...`, bắt buộc phải chạy từ bên trong thư mục `AstroParty/`.
   - `README.md` ghi đổi map mỗi `20 giây` và chạy `python main.py`, trong khi code thực tế là `15 giây` (`MAP_RANDOM_TIME = 15000`) và tên file là `Main.py`.
   - `config.py` có `import numpy as np` nhưng không sử dụng ở bất kỳ file `.py` nào, gây thừa dependency.
10. **Quản lý Git:**
    - Đang track cả thư mục `.idea/` và `__pycache__/` vào repository (nên thêm vào `.gitignore`).

---

## 6. Roadmap đề xuất để hoàn thiện dự án

1. **Giai đoạn 1 – Sửa lỗi kỹ thuật & Chuẩn hóa môi trường (Ưu tiên ngay):**
   - Sửa lỗi `next_spawn_time` ở Map 2, bỏ khởi tạo trùng `Menu` trong `Playgame`, mở rộng vùng spawn `Skill`/`Port` ra toàn màn hình `1280 × 720`.
   - Bỏ `import numpy as np` dư thừa trong `config.py`, thêm `.gitignore` cho `.idea/` và `__pycache__/`, sửa `README.md` khớp với code.
   - Kiểm tra tối thiểu 2 người chơi trước khi cho `Next` ở `Menu3`.
2. **Giai đoạn 2 – Hoàn thiện vòng đời trận đấu (Match & Round Manager):**
   - Thêm đếm ngược `3 - 2 - 1` trước khi vào trận.
   - Kiểm tra điều kiện thắng round (`len(players_group) <= 1`), cộng điểm, hiển thị bảng điểm / màn hình kết thúc trận đấu.
   - Reset toàn bộ sprite groups và timers khi bắt đầu round mới hoặc chơi lại.
   - Tách màn hình Pause / Resume riêng khi nhấn `ESC`.
3. **Giai đoạn 3 – Refactor kiến trúc:**
   - Gom quản lý trạng thái thành Game State Machine rõ ràng.
   - Chuẩn hóa đường dẫn asset theo `os.path.dirname(__file__)` (Asset Manager) và chuẩn hóa Delta Time (`dt` tính theo giây với `clock.tick(60)`).
4. **Giai đoạn 4 – Mở rộng tính năng (Tùy chọn):**
   - Thêm AI Bot để chơi 1 người, chế độ chơi (Team / Survival), cân bằng vũ khí và đóng gói `.exe` để phát hành.

---

## 7. Đánh giá tổng quan mức độ hoàn thiện

| Hạng mục | Ước lượng hoàn thiện |
|---|---|
| Core Gameplay (Di chuyển, va chạm) | ~85% |
| Vũ khí & Kỹ năng | ~80% |
| Bản đồ & Chướng ngại vật | ~75% |
| UI / UX & Menu | ~60% |
| Kiến trúc Source Code | ~55% |
| Quản lý trận đấu (Match/Round/Score) | ~20% |
| Đóng gói & Phát hành | 0% |

**Kết luận:** Nền tảng code hiện tại đủ tốt để tiếp tục phát triển mà không cần viết lại từ đầu. Việc ưu tiên tiếp theo nên là **sửa các lỗi logic nhỏ trong `gameplay.py` / `Menu3.py`** và **xây dựng Match/Round Manager** để hoàn chỉnh một ván chơi trọn vẹn.
