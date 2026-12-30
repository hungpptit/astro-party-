# ASTRO PARTY 2.0 — GAME DESIGN DOCUMENT (GDD)

**Phiên bản tài liệu:** 1.0 | **Trạng thái:** Thiết kế đề xuất / Pre-production  
**Nền tảng:** Windows PC | **Engine:** Godot 4.x stable | **Ngôn ngữ:** GDScript  
**Dự án gốc:** https://github.com/hungpptit/astro-party- (nhánh main)

## 1. Tầm nhìn và phạm vi sản phẩm

Astro Party 2.0 là game đấu trường không gian 2D nguyên bản, phát triển từ dự án Python/Pygame của nhóm. Trải nghiệm trung tâm: dễ học điều khiển hai phím nhưng khó thành thạo quán tính, góc bắn, tốc biến và cách ứng phó biến cố đấu trường. Chơi được một mình với bot hoặc 2–4 người trên cùng PC, không cần tài khoản hay Internet.

### 1.1. Trụ cột thiết kế
- Easy to learn, hard to master: tự động tiến, người chơi tập trung xoay và tấn công.
- Đối kháng công bằng: vũ khí mạnh có dấu hiệu cảnh báo và cách né; không phụ thuộc nâng cấp trả phí.
- Random có kiểm soát: sự kiện, vật phẩm và môi trường thay đổi nhưng luôn có hành lang an toàn.
- Khả năng chơi lại: nhiều lớp tàu, chế độ, bản đồ, bot, luật tùy chỉnh.
- Nhận diện riêng: hình ảnh, âm thanh, nội dung, màn chơi nguyên bản. Chỉ dùng asset cũ nếu xác nhận quyền sử dụng, thay thế asset không rõ bản quyền.

### 1.2. Phạm vi phát hành
| Release | Nội dung |
|---|---|
| Vertical Slice | 1 map, 2–4 slot, 1 tàu cơ bản, đạn, dash, 1 bot, FFA có round và kết quả, UI tối thiểu |
| 1.0 | 4 tàu, 4 powerup + đạn, 3 map, Training, FFA, Team 2v2, Survival, Boss Battle; 3 cấp bot, sự kiện, pause, settings, save offline, Windows x64 |
| 1.1 | Roguelite Arena, nâng cấp giữa round, map/ship mới, tăng độ đa dạng |
| Tương lai | Online multiplayer; không phải điều kiện phát hành 1.0 |

Không xây account, xếp hạng online, shop, giao dịch, cloud save, cốt truyện dài hay trình chỉnh map ở bản 1.0. Chưa quyết định tên thương mại cuối cùng; tên hiện tại là tên làm việc do người dùng chọn.

## 2. Đối chiếu dự án cũ
Kết quả kiểm tra tĩnh nhánh main trước đó: commit mới nhất cf65f4f (30/07/2025), code chính tại 6ed0989. Chưa chạy bản cũ để kiểm tra runtime.

| Module cũ | Logic đã quan sát | Thiết kế Godot |
|---|---|---|
| Main.py/menu.py/Menu3.py | luồng menu, lựa chọn 4 slot, ESC về menu chọn | AppRoot, SceneRouter, Lobby, PauseOverlay |
| Player.py | tự tiến, quán tính, wrap, hai phím, dash, 2 đạn và hồi 700 ms | Ship, Movement, Health, Weapon, Ability, InputCommand |
| gameplay.py | group đối tượng, map random 15 s, skill mỗi 7 s, spawn port/rock | MatchController, RoundController, Arena, EventDirector |
| Skill.py | random laser, kiếm, bom, reverse; hút vật phẩm trong 100 px | Pickup, WeaponData, StatusEffect |
| Bullet.py/Laser.py/Sword.py/boom.py | nhóm vũ khí đã đấu nối, chưa audit hết code con | weapon scene, Hit/Damage protocol |
| Dragonfly.py/Rock.py/Port.py | nhóm chướng ngại đã đấu nối | enemy/hazard scene |
| config.py | 1280×720, pygame, NumPy | project.godot, typed Resource |

Khắc phục: thiếu xử lý kết thúc round, reset toàn bộ trạng thái, pause đúng nghĩa, kiểm tra số slot, dt dựa vào frame, spawn vật phẩm không phủ cả sân, README lệch timing và chưa có release. Port hành vi có chủ đích, không chuyển từng dòng Python.

## 3. Gameplay cốt lõi

### 3.1. Game loop người chơi
Chọn chế độ → thiết lập người chơi/bot, tàu, map, luật → đếm ngược 3 giây → đấu, né, nhặt vật phẩm → sự kiện có cảnh báo → kết thúc round → điểm số → round mới hoặc kết quả → rematch/lobby.
Round đối kháng tối đa 90 giây mặc định; FFA mục tiêu 4–8 phút/trận; các mode khác 5–10 phút. Các thông số là giả thuyết thiết kế, cần playtest.

### 3.2. Điều khiển
| Slot | Xoay | Tấn công |
|---|---|---|
| P1 | 1 | 2 |
| P2 | V | B |
| P3 | ← | → |
| P4 | Numpad 8 | Numpad 9 |
Có thể đổi nút; mỗi gamepad có hai action tương đương (L shoulder và A), gán theo thiết bị. ESC mở pause.
- Tàu tự động tiến, giữ Turn để xoay theo chiều kim đồng hồ. Reverse đảo chiều xoay trong thời gian hiệu lực.
- Hai cạnh nhấn Turn cách nhau tối đa 250 ms kích hoạt Dash. Không dùng sự kiện lặp phím, không đợi lần nhấn thứ hai mới xoay.
- Dash 0,15 s; cooldown 1,2 s (trừ Interceptor). Vận tốc 750 px/s, không bất tử, vượt mép nếu map wrap. Kết thúc dash giới hạn về tốc độ bình thường.
- Fire mỗi lần nhấn; ưu tiên kích hoạt powerup đang cầm, nếu không thì đạn thường. Không có nút skill thứ ba.
- Khi countdown, pause hoặc chết thì không nhận lệnh chiến đấu.
- Keyboard ghosting là giới hạn phần cứng có thể gặp khi 4 người dùng chung bàn phím. Kiểm thử bàn phím thật, cho đổi phím hoặc dùng gamepad; khi ngắt gamepad, pause và cho gán lại/đổi bot.

### 3.3. Vật lý, va chạm, HP
Sân logic 1920×1080, 60 physics tick/s, delta tính theo giây. Giữ tỉ lệ khi đổi kích thước cửa sổ, letterbox; HUD không che vùng spawn. Forward f=(cos góc,sin góc); velocity += f×accel×dt; giảm tốc theo dt, clamp tốc độ; angle += turn_rate×dt. CharacterBody2D motion floating; map đóng có tường vật lý, map wrap chuyển tâm qua cạnh đối diện và giữ phần vượt biên. Tàu chồng nhẹ/tách mềm, không mất HP vì va chạm tàu với tàu ở luật mặc định. Bán kính thân ~24 px. Đạn wrap tối đa 1 lần rồi hết hạn; đạn vào tường map đóng bị hủy. AI/spawn dùng khoảng cách wrap nếu cần.
- HP và shield: shield chịu trước, HP=0 chết; một sự kiện chết duy nhất; không sát thương âm. Mỗi hit ID chỉ áp dụng 1 lần (kiếm có cooldown theo mục tiêu).
- Chết: tắt điều khiển/hurtbox, VFX; loại khỏi round. Spawn protection 1 s, kết thúc khi tấn công; hồi sinh Survival 2 s.
- Giảm HP, cooldown và trạng thái có chỉ báo đọc được. Không thêm bất tử chung khiến vũ khí liên tục mất tác dụng.

### 3.4. Lớp tàu (giá trị cân bằng ban đầu)
| Tàu | HP | Speed px/s | Accel px/s² | Turn °/s | Passive |
|---|---:|---:|---:|---:|---|
| Interceptor | 90 | 420 | 880 | 230 | Dash cooldown 0,9 s |
| Titan | 130 | 300 | 560 | 155 | Shield 25 lúc đầu round, không tự hồi |
| Phantom | 80 | 390 | 800 | 245 | Dash tạo ảnh mồi/trail 0,25 s, không bất tử |
| Engineer | 105 | 350 | 650 | 185 | Tầm hút vật phẩm +15% |

Cùng cơ chế bắn cơ bản; không mở khóa bằng tiền; khác silhouette và đặc tính, không chỉ màu. Slot P1–P4 có màu và ký hiệu riêng. ShipStats Resource định nghĩa chỉ số; playtest để chỉnh cân bằng.

## 4. Vũ khí, vật phẩm và status
Đạn thường: damage 25; tốc độ 850 px/s + thành phần vận tốc tàu có giới hạn; spawn cách mũi 30 px; lifetime 1,6 s; 2 viên tối đa; hồi 1 viên mỗi 0,7 s; khoảng cách giữa 2 phát tối thiểu 0,16 s. Recoil 55 px/s ngược hướng chỉ khi bắn thực sự.

| Powerup | Luật hoạt động | Counterplay |
|---|---|---|
| Prism Beam | cảnh báo đường tia 0,3 s, tầm 1050 px, 55 damage/mục tiêu/lần, hình tia 0,2 s | ra khỏi đường tia, núp sau vật cản |
| Orbit Blades | 3 lưỡi quay bán kính 70, 4 s, 20 damage/mục tiêu mỗi 0,7 s | giữ ngoài quỹ đạo |
| Pulse Mine | đặt mìn, arm 0,6 s, bán kính kích hoạt 85, nổ 145, 60 damage, tồn tại tối đa 7 s | né vòng cảnh báo |
| Polarity Flip | kẻ địch trong 320 px bị đảo chiều xoay 3 s, không damage, không ảnh hưởng bản thân/đồng đội | giữ khoảng cách, để ý HUD |

Một slot powerup, 1 lần dùng; nếu đã có skill thì không nhặt thêm, vật phẩm ở lại sân. Hai người nhặt đúng cùng physics tick: server gameplay local chọn theo thứ tự ổn định slot ID. Spawn mặc định mỗi 7 s, tối đa 2, hết hạn sau 15 s, hút trong 100 px, tỉ lệ ban đầu bằng nhau. Spawn thử hữu hạn điểm hợp lệ xa tàu, tường, hazard và UI; fallback marker an toàn; không hợp lệ thì bỏ lượt. Dùng RNG seed riêng cho map, sự kiện, vật phẩm, bot.

Friendly fire off trong mode đồng đội; ownership theo slot/team ID, không phụ thuộc Node đã chết. Không tự sát thương từ các vũ khí cá nhân trong 1.0, kể cả mìn của chủ. Mìn còn sau khi chủ chết đến khi hết hạn; blade biến mất theo chủ. Mọi vũ khí xóa khi kết thúc round. Polarity không cộng dồn; refresh thời gian còn hiệu lực đến max. Mỗi hit có source/cause; hazard không cộng kill. Sát thương cùng tick xử lý batch trước xét thắng để chấp nhận hòa nếu toàn bộ cùng chết.

## 5. Thiết kế bản đồ và sự kiện
| Map nguyên bản | Topology | Đặc trưng |
|---|---|---|
| Aurora Ring | wrap | sân mở, 4 mốc nhận diện, ưu tiên kỹ năng điều khiển |
| Debris Foundry | closed | cụm vật cản lệch nhau, hai hành lang rộng, đá theo luồng |
| Rift Basin | closed | hai đảo vật cản, cổng rift theo cặp, cooldown qua cổng 0,8 s |

Map có bounds, marker spawn, hazard anchors, objective anchors, compatibility theo mode. Survival/Boss cần đủ không gian và luồng spawn; mode không tương thích bị vô hiệu ở lobby. Không đổi map đột ngột giữa round như repo cũ; thay bằng biến cố; có tùy chọn random map giữa các round không lặp ngay.

EventDirector: mỗi 18–25 s chọn biến cố theo trọng số, báo trước 2 s; chỉ 1 sự kiện lớn đồng thời; không trong countdown/kết quả/8 giây cuối; mức độ tùy chỉnh, mặc định mild, có thể tắt. Không lặp sự kiện tức thời. Revert modifier đúng khi hết hạn hoặc reset.
| Event | Hiệu lực | Cảnh báo/đối sách |
|---|---|---|
| Debris Drift | 8 s, tối đa 6 đá chuyển động theo lane | vệt lane báo trước, luôn còn lane an toàn |
| Rift Surge | 8 s, 2 cổng kết nối | màu/ký hiệu nối cặp, cooldown tránh teleport lặp |
| Flux Well | 7 s, vùng hút bán kính 230, lực capped | vòng mở rộng, dash thoát |
| Supply Burst | thêm tối đa 2 pickup, cap 4 tạm thời | marker drop |
| Overcharge | 6 s, hồi đạn ×0,65 cho mọi người | banner HUD |
| Zone Pressure | 12 s, vòng an toàn co dần, ngoài vòng 8 damage/s, chỉ competitive | biên vòng và timer |

Không kết hợp Flux Well + Zone Pressure. Không có event hazard chết ngay trên người chơi; spawn cảnh báo, giới hạn entity, dọn dẹp khi end. Giảm rung/flash theo accessibility.

## 6. Chế độ chơi
| Mode | Slot | Luật thắng/thua |
|---|---|---|
| Training | 1 người, dummy tùy chọn | luyện, reset thủ công, thoát bất cứ lúc nào |
| Free For All | 2–4 human/bot | sống cuối +1; first to 5; timeout 90 s: HP ratio cao nhất duy nhất +1; tie hòa |
| Team Battle | 4 slot, 2v2 | đội sống cuối +1; first to 3; timeout so tổng HP còn/tổng HP tối đa của cả đội; tie hòa |
| Survival | 1–4 đồng minh | vượt 10 wave thắng; tất cả chết hoặc wave quá 90 s thua |
| Boss Battle | 1–4 đồng minh | giết Helix Warden thắng; toàn đội chết hoặc quá 180 s thua; chết đồng thời boss và đội = hòa |

FFA tất cả chết trong tick → hòa, không điểm. Match cap 12 round FFA hoặc 9 round Team, nếu hết cap lấy người/đội cao điểm; bằng nhau hòa chung cuộc. Chết đóng góp 0 HP. Mỗi round chỉ cộng điểm một lần dựa round_id. Kết quả round hiển thị 4 s, reset tất cả HP, shield, vị trí, đạn, cooldown, status, vật phẩm, projectile, hazard, event và timer; giữ slot cấu hình và score. Seed round dẫn xuất từ match seed. Rematch dùng cấu hình cũ với seed mới; có tùy chọn dùng lại seed khi debug.

### 6.1. Survival
Wave budget = (3 + 2×(wave-1)) × (1+0,5×(số slot-1)), làm tròn lên. Scout cost 1, Chaser cost 2, Turret cost 3; tối đa 12 enemy đồng thời; spawn theo đợt an toàn. Clear khi đã spawn hết budget và enemy sống=0. Nghỉ 5 s, đồng minh chết hồi sinh 50% HP, sống hồi 20% HP tối đa (clamp); không revive nếu cả đội đã chết. Tăng độ khó từ budget và phối hợp pattern, không tăng đột ngột tốc độ đạn.

### 6.2. Boss Battle
Helix Warden (boss nguyên bản): HP gốc 900 × (1+0,65×(slot-1)); phase 1 HP >70% bắn quạt có cảnh báo, phase 2 35–70% tạo rift quay, phase 3 ≤35% xen kẽ burst nhắm và triệu hồi quái. Mỗi phase có dấu hiệu chuyển rõ, mỗi đòn báo trước 0,8–1,5 s và có hành lang né. Giới hạn minion; không vô địch không lý do. Boss HP UI, phase banner.

### 6.3. Roguelite Arena (stretch 1.1)
6 round; giữa round 12 s chọn 1/3 nâng cấp seeded (hồi đạn, dash, shield, tốc độ xoay), auto chọn nếu AFK; giới hạn tác động tổng mỗi chỉ số ±25%, không lặp lựa chọn nếu chưa đủ pool, không mang upgrade sang PvP thường. Xây sau khi 1.0 đạt gate.

## 7. AI, cân bằng, thống kê
Bot nhận cùng InputCommand, không gọi trực tiếp movement/health. Observation: vị trí/vận tốc, nguy hiểm nhìn thấy, pickup, môi trường công khai; không đọc input riêng đối thủ. FSM Search/Attack/Dodge/Collect/Escape với ưu tiên nguy hiểm → đường bắn → pickup → đuổi, hysteresis 0,2 s. Think interval Easy 0,30 s, Normal 0,18, Hard 0,10; thêm sai số góc và reaction delay. Hard dự đoán intercept tối đa 0,35 s, vẫn dùng cùng đạn/dash. Với một chiều Turn, cân nhắc thời gian xoay theo status hiện hành. PvE enemy dùng AI steering và pattern riêng. Test mọi map và mode.
Debug CSV cục bộ: seed, mode, thời lượng, ship, win/draw, hit, damage, pickup, event death; không chứa thông tin cá nhân. Mục tiêu ban đầu: round FFA 35–65 s, hòa <15% khi playtest; 4 tàu cân bằng không tàu nào >35% win trong thử nghiệm bốn bên cân bằng (không coi mẫu nhỏ là bằng chứng chắc chắn).

## 8. UI/UX và lưu trữ
Luồng: Boot → Title → Main Menu (Play/Training/Settings/Credits/Exit) → chọn mode → Lobby (human/bot/empty, thiết bị, tàu, ready, map, luật) → Countdown → Gameplay → Round Result → Match Result → Rematch/lobby.
- Lobby kiểm tra FFA ≥2; Team đủ 4 chia đều; PvE ≥1; không start khi input trùng hoặc slot chưa ready. Gamepad navigation, một chủ menu để tránh xung đột.
- HUD bốn panel HP/đạn/skill/dash, icon slot, round score, timer, event banner; Boss HP và Survival wave; không che khu vực combat. Timer format mm:ss.
- Pause đóng băng physics, combat timers, RNG, SFX loop trong world; pause UI vẫn hoạt động; khi mất focus hoặc disconnect controller tự pause. Resume đếm 1 s; restart round có xác nhận, reset toàn bộ; quit xác nhận.
- Results: winner/draw/victory/defeat, kills/damage, score từng round, rematch/change mode/main menu. Tooltip hướng dẫn.
- Accessibility: remap, chữ VN/EN theo translation keys (hoàn thiện ngôn ngữ đã chọn), ký hiệu không chỉ màu, giảm rung 0–100%, giảm flash, UI scale 100/125/150%, volume từng bus, windowed/fullscreen, keyboard-only.
- Save cục bộ user:// với schema_version: settings, input mappings, tutorial, optional personal best. Không có account; file lỗi dùng backup/default; ghi tạm và replace, lưu khi apply và quit. Không ghi vào thư mục cài đặt.

## 9. Art direction và audio
Neon sci-fi, sân tối xanh tím, hazard cam, interactable cyan; ưu tiên silhouette rõ, slot phân biệt ký hiệu/màu. Sprites nguyên bản: PNG trong suốt, mũi theo +X, pivot tâm, hull master 128×128 render ~64×64; shader tint/palette để 4 skin slot. Projectile/pickup dễ nhận từ xa. Parallax nhẹ; không dùng hình/nhạc từ game thương mại chưa có phép.
VFX: exhaust, dash trail, hit, death, shield, beam/mine warning, portal, spawn, pickup, event, boss phase. Giảm flash/shake tùy chọn. Music/SFX nguyên bản hoặc license hợp lệ: menu, arena, boss/survival, stinger; OGG loop, WAV/OGG effect; Master/Music/SFX/UI buses; voice cap tránh spam. Warning có âm thanh và hình, không phụ thuộc audio. Asset manifest lưu path, tác giả, source/license, attribution, kích thước, trạng thái. Kế hoạch số lượng chi tiết ở Implementation Plan.

## 10. Điều kiện phát hành 1.0
- Hoàn tất các mode bắt buộc với win/loss/draw đúng; rematch không còn entity/timer cũ.
- Keyboard/gamepad và mixed input hoạt động; bot fill; ngắt kết nối/đổi bind đã test.
- UI không tràn ở 1280×720, 1920×1080, ultrawide; mục tiêu 60 FPS trên Windows reference machine đã ghi cấu hình.
- Không blocker, crash, score trùng, hazard vô hình, spawn không an toàn hoặc pause leak trong acceptance.
- Asset có quyền sử dụng, credits đầy đủ, build x64 chạy trên Windows sạch.
Toàn bộ chỉ số và thời lượng là đề xuất ban đầu, không phải kết quả chạy game. Chủ dự án chốt scope/art trước sản xuất.

Tài liệu kỹ thuật đi kèm: Astro_Party_2.0_Implementation_Plan.md.
