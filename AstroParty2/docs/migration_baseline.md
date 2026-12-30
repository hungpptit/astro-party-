# Baseline Migration Table (Python/Pygame -> Godot 4)

**Baseline nhánh `main`:** commit `cf65f4f` (30/07/2025), mã nguồn chính `6ed0989`.  
**Nguyên tắc:** Chỉ port thiết kế hành vi đã kiểm chứng; không copy trực tiếp asset cũ chưa rõ bản quyền; không giữ các bug kiến trúc cũ.

| Module Python (`AstroParty/`) | Chức năng cũ | Mục tiêu trong `AstroParty2` | Vấn đề cũ cần khắc phục |
|---|---|---|---|
| `Main.py`, `menu.py`, `Menu1..3.py`, `buttons.py` | Vòng lặp chính, menu 3 bước, chọn 1P–4P | `core/app_root.tscn`, `autoload/app_router.gd`, `ui/screens/*` | Bỏ 4 cờ boolean rời rạc; kiểm tra điều kiện slot trước khi vào trận; tách Pause overlay khỏi Menu3 |
| `config.py` | Hằng số `1280×720`, font, mixer, import `numpy` thừa | `project.godot` (`1920×1080`, `60 Hz`), `data/definitions/*` | Bỏ dependency thừa; chuẩn hóa đường dẫn `res://` và `user://` |
| `gameplay.py` | Vòng lặp trận, spawn skill `7s`, đổi map `15s`, spawn Port/Rock | `game/match/match_world.gd`, `spawn_director.gd`, `event_director.gd` | Sửa `dt` (`clock.tick(1000)` + `dt=2`), sửa bug `next_spawn_time` Map 2, bỏ `Menu` trùng lặp trong `Playgame`, bổ sung Match/Round/Score & teardown sạch |
| `Player.py` | Tự tiến, xoay, quán tính, wrap, dash `<300ms`, 2 đạn hồi `700ms` | `game/entities/ship/` (`movement.gd`, `dash.gd`, `weapon_controller.gd`, `health.gd`) | Tách thành component + `ShipStats` Resource; bỏ đạn/cooldown hardcode lẫn lộn |
| `Skill.py`, `Bullet.py`, `Laser.py`, `Sword.py`, `boom.py` | 4 powerup (Laser, Sword, Bomb, Reverse) + đạn | `game/entities/weapons/`, `pickups/`, `combat_resolver.gd` | Sửa vùng spawn `750×550` thành toàn sân an toàn; Reverse chỉ ảnh hưởng địch; không nhặt đè skill đang có; xử lý hit theo batch |
| `Dragonfly.py`, `Port.py`, `Rock.py`, `explosion.py` | Quái & chướng ngại vật | `game/entities/enemies/`, `hazards/` | Sửa vùng spawn `Port` `750×550`; thêm cảnh báo trước hazard |
| `background.py` | Nền, 3 map, screen shake | `game/arenas/*`, camera shake (accessibility-aware) | Không đổi map đột ngột giữa round; dùng Event có cảnh báo |
