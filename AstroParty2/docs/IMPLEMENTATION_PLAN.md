# ASTRO PARTY 2.0 — IMPLEMENTATION PLAN

**Phiên bản:** 1.0 | Godot 4.x stable + GDScript | Windows PC  
**Tài liệu đồng hành:** Astro_Party_2.0_GDD.md | **Nguồn tham chiếu:** https://github.com/hungpptit/astro-party-  
Kế hoạch dành cho 1 developer chính; đặc tả mới, chưa triển khai project Godot hay kiểm thử.

## 1. Chiến lược phát triển
Không sửa Pygame từng phần để rồi chuyển engine. Giữ repo cũ làm baseline, tạo repo mới hoặc nhánh độc lập (đề xuất repo astro-party-2, nếu dùng repo cũ tạo branch feat/godot-rebuild; không xóa main). Tag baseline commit đã review nếu thực sự thao tác Git được phép. Chỉ port logic đã hiểu; tránh copy trực tiếp assets không có license. Chọn một minor/patch Godot stable và export templates cùng version, ghi trong README. Bắt đầu renderer Compatibility vì 2D và đa dạng PC; chỉ chuyển renderer sau benchmark/kiểm tra shader. Không cần backend/database cho local game. Chưa làm online, nhưng thiết kế InputCommand, entity IDs và simulation độc lập UI.

## 2. Cấu trúc repository đề xuất
```text
astro-party-2/
├── project.godot
├── export_presets.cfg
├── README.md
├── LICENSE                     # license code do chủ dự án quyết định
├── .gitignore
├── .gitattributes               # LFS nếu có asset nguồn lớn
├── docs/
│   ├── GDD.md
│   ├── IMPLEMENTATION_PLAN.md
│   ├── architecture.md
│   ├── playtest-log.md
│   └── asset_manifest.csv
├── autoload/
│   ├── app_router.gd
│   ├── settings_store.gd
│   ├── input_registry.gd
│   └── audio_service.gd
├── core/
│   ├── app_root.tscn
│   ├── contracts/
│   │   ├── input_command.gd
│   │   ├── player_slot.gd
│   │   ├── match_config.gd
│   │   ├── hit_event.gd
│   │   ├── round_result.gd
│   │   └── world_snapshot.gd
│   ├── state/
│   │   ├── match_controller.gd
│   │   ├── round_controller.gd
│   │   └── round_state.gd
│   └── utils/
│       ├── seeded_rng.gd
│       └── arena_math.gd
├── game/
│   ├── match/
│   │   ├── match.tscn
│   │   ├── match_world.gd
│   │   ├── combat_resolver.gd
│   │   ├── entity_registry.gd
│   │   ├── spawn_director.gd
│   │   └── event_director.gd
│   ├── modes/
│   │   ├── mode_rule.gd
│   │   ├── training_rule.gd
│   │   ├── free_for_all_rule.gd
│   │   ├── team_rule.gd
│   │   ├── survival_rule.gd
│   │   └── boss_rule.gd
│   ├── input/
│   │   ├── input_provider.gd
│   │   ├── human_input.gd
│   │   └── bot_input.gd
│   ├── entities/
│   │   ├── ship/
│   │   │   ├── ship.tscn
│   │   │   ├── ship.gd
│   │   │   └── components/
│   │   │       ├── movement.gd
│   │   │       ├── health.gd
│   │   │       ├── dash.gd
│   │   │       ├── weapon_controller.gd
│   │   │       └── status_controller.gd
│   │   ├── weapons/
│   │   │   ├── projectile.tscn
│   │   │   ├── prism_beam.tscn
│   │   │   ├── orbit_blades.tscn
│   │   │   └── pulse_mine.tscn
│   │   ├── pickups/pickup.tscn
│   │   ├── hazards/
│   │   ├── enemies/
│   │   └── bosses/helix_warden/
│   ├── arenas/
│   │   ├── arena_base.tscn
│   │   ├── aurora_ring.tscn
│   │   ├── debris_foundry.tscn
│   │   └── rift_basin.tscn
│   ├── events/
│   └── ai/
│       ├── bot_brain.gd
│       ├── bot_perception.gd
│       ├── steering.gd
│       └── threat_evaluator.gd
├── data/
│   ├── definitions/            # class_name ... extends Resource
│   │   ├── ship_stats.gd
│   │   ├── weapon_data.gd
│   │   ├── arena_data.gd
│   │   ├── event_data.gd
│   │   ├── difficulty_data.gd
│   │   └── mode_config.gd
│   ├── ships/*.tres
│   ├── weapons/*.tres
│   ├── arenas/*.tres
│   ├── events/*.tres
│   └── modes/*.tres
├── ui/
│   ├── screens/{title,main_menu,lobby,settings,credits,results}/
│   ├── hud/
│   ├── overlays/{pause,countdown,round_result}/
│   ├── components/
│   └── themes/
├── assets/
│   ├── art/{ships,projectiles,pickups,hazards,enemies,bosses,arenas,vfx,ui}/
│   ├── audio/{music,sfx,ui}/
│   ├── fonts/
│   ├── shaders/
│   └── localization/
├── tests/
│   ├── unit/
│   ├── integration/
│   ├── scenarios/
│   └── run_tests.gd
├── tools/
│   ├── validate_resources.gd
│   └── debug_match_runner.gd
└── build/                     # ignored; CI artifact
```
Dùng snake_case, scene + script cùng thư mục theo feature, typed GDScript/class_name cho contract; tránh script God quá lớn. Ignore .godot/, build/, IDE caches, temp, local debug CSV và secret. Theo dõi .tscn/.tres/.gd/.uid (nếu version sinh file này), .import settings cần thiết; không commit cache. Chọn Git LFS cho file nhị phân nguồn lớn nếu repo cần, không mặc định tất cả PNG. Các thư mục planned chưa nhất thiết tạo trống; tạo khi có feature.

## 3. Kiến trúc runtime
```mermaid
flowchart TD
    App[AppRoot / SceneRouter] --> Lobby[Lobby + validation]
    Lobby -->|MatchConfig| Match[MatchController]
    Match --> Round[RoundController]
    Round --> Mode[ModeRule]
    Round --> World[MatchWorld]
    Human[HumanInput] --> Cmd[InputCommand per slot/tick]
    Bot[BotBrain + perception] --> Cmd
    Cmd --> World
    World --> Entities[Ship / Weapon / Hazard / Enemy]
    Entities -->|HitEvent| Resolve[CombatResolver]
    Resolve --> Health[Health + status]
    Health -->|Death records| Round
    World --> Spawn[SpawnDirector / EventDirector]
    Round -->|RoundResult| Match
    Match -->|read-only snapshot + signals| UI[HUD / Results]
    App --> Service[Settings / Input / Audio]
```
Ownership: AppRoot quản vòng đời scene; MatchController duy nhất sở hữu match config/score/round sequence; RoundController sở hữu phase/timer/result; MatchWorld sở hữu entity registry, simulation, spawn và event; ModeRule chỉ quyết định luật, không sở hữu UI hoặc process loop. HUD nhận snapshot và signal, không sửa health/score. AudioService, InputRegistry, SettingsStore, AppRouter là Autoload xuyên scene; không biến toàn bộ manager thành singleton. Không lưu Node reference lâu trong Autoload. Signal kết nối khi scene tạo, disconnect hoặc để Godot giải phóng khi scene free; không tạo connect nhiều lần mỗi round.

### 3.1. Node tree
```text
AppRoot (Node)
├── ScreenHost (Node)
│   └── Match (Node)
│       ├── MatchController (Node)
│       ├── RoundController (Node)
│       ├── WorldHost (Node2D)
│       │   └── MatchWorld (Node2D, pausable)
│       │       ├── Arena (Node2D)
│       │       ├── Entities (Node2D)
│       │       │   ├── Ships
│       │       │   ├── Projectiles
│       │       │   ├── Pickups
│       │       │   ├── Enemies
│       │       │   └── Hazards
│       │       ├── SpawnDirector
│       │       ├── EventDirector
│       │       ├── CombatResolver
│       │       └── Camera2D
│       └── HUD (CanvasLayer)
└── OverlayHost (CanvasLayer, when_paused/always as appropriate)
    └── Pause / Countdown / Result Controls
Ship (CharacterBody2D, motion_mode FLOATING)
├── VisualRoot (Node2D)
│   ├── Sprite2D
│   ├── Thruster / AnimationPlayer
│   └── Shield / Status visual
├── CollisionShape2D (solid wall)
├── Hurtbox (Area2D + CircleShape2D)
├── Movement, Weapon, Health, Dash, Status (Nodes)
└── InputProvider (human or bot)
```
Tạo MatchWorld mới mỗi round. Khi teardown: set active=false, khóa spawn/hit, hủy timer/effect, disconnect callback ngoại scene, queue_free world, chờ tree_exited trước instantiate world mới. Validate generation_id để bỏ callback trễ. Không dùng object pooling cho đến khi profiler chứng minh cần; nếu dùng phải reset đầy đủ owner, collision, timer, direction và generation.

### 3.2. State machine
```mermaid
stateDiagram-v2
    [*] --> Lobby
    Lobby --> Setup: valid config
    Setup --> Countdown: world ready
    Countdown --> Playing: 3s elapsed
    Playing --> Paused: ESC/focus lost
    Paused --> Playing: resume countdown done
    Paused --> Setup: restart confirmed
    Playing --> Resolving: end condition
    Resolving --> RoundResult: batch complete
    RoundResult --> Setup: next round
    RoundResult --> MatchResult: win threshold or round cap
    MatchResult --> Setup: rematch
    MatchResult --> Lobby: change settings
    Paused --> Lobby: quit confirmed
```
Countdown/round result transition do controller tick; pause overlay luôn process, world và round timer pausable. Có thể dùng scene tree pause; giữ trạng thái trước pause và đếm resume trong overlay; UI không được bật gameplay physics trước resume hoàn tất. Chỉ resolver/controller transition state; không để projectile gọi main menu. Rule duy nhất xác định win/loss; MatchController commit round_id vào set đã xử lý trước cộng điểm.

### 3.3. Contracts
| Contract | Fields/behavior |
|---|---|
| PlayerSlot | slot_id, team_id, controller_type, device_id, bind profile, ship_id, bot difficulty, ready |
| MatchConfig | mode_id, map_id/list, seed, slots, rounds_to_win, round_cap, round_duration, events_enabled, friendly_fire=false, ruleset_version |
| InputCommand | tick, slot_id, turn_held, turn_pressed, fire_pressed, dash_requested (double tap interpreted once) |
| HitEvent | hit_id, tick, attacker_slot_id/team_id (nullable hazard), target_entity_id, amount, damage_kind, source_entity_id, round_generation |
| WorldSnapshot | tick, time_left, array player states (HP, position, angle, ammo, skill, cooldown, alive), visible threats, current event, wave |
| RoundResult | round_id, winner slot/team or draw, reason, stats, round_end_tick |
Rule interface: validate(config) -> errors; on_round_start(world); tick(snapshot); evaluate(snapshot, death_batch) -> nullable result; on_round_end(result). Rule never calls damage/music/UI. Survival and Boss use objectives/wave stats, not count last ship.
ShipStats, WeaponData, EventData, ModeConfig Resource chứa immutable config (runtime health/timers thuộc instance; không sửa shared .tres). Resource validator kiểm ID unique, max/min hợp lệ, map compatibility, prefab path, required collision shapes. Seed riêng từ match seed + round index và stream ID; không dùng global random cho gameplay. Ghi seed/ruleset_version và input trace (debug) để tái hiện gần đúng; Godot Physics không được giả định deterministic bit-for-bit qua máy/phiên bản.

### 3.4. Simulation order (60 Hz)
1. Input provider sample command; bot đọc snapshot trước tick.
2. Update world clock và cooldown/status bằng delta giây (chỉ đang Playing).
3. Apply turn/dash/movement; spawn weapon nếu hợp lệ và tiêu ammo.
4. Physics/collision: projectile speed cao dùng swept segment/raycast tránh tunneling, Area2D cho overlap; không dựa vào ordering signal. Collect hit candidates và pickup candidates trong buffer, gắn generation.
5. CombatResolver resolve hit batch theo target & hit ID, shield rồi HP, ghi death tại cuối batch. Không xét thắng bên trong callback hit đầu tiên.
6. Process pickup arbitration, spawn/events trong bounds và cap; nếu round đang kết thúc không spawn mới. Thứ tự pickup sau damage: tàu chết không nhặt.
7. Rule evaluate sau khi physics callbacks của tick đó đã ổn định, commit result một lần; emit UI snapshot. Nếu engine signal về sau hơn, buffer tick và đóng batch ở physics boundary kế tiếp; không vô tình chấm thắng trước khi mọi hit của cùng batch được xử lý. Kiểm thử simultaneous kills bằng fixture.
Sử dụng _physics_process(delta) cho gameplay, _process cho presentation nếu cần. Hạn chế per-frame allocations; cache resource; không load PNG/SFX trong hit loop.

### 3.5. Collision layers
| Layer bit | Nhóm | Mask chính |
|---|---|---|
| 1 | Wall | ship body, projectile/beam query |
| 2 | Ship body | Wall (không block ship khác) |
| 3 | Ship hurtbox | projectile/weapon/hazard/pickup detection |
| 4 | Enemy hurtbox | player weapon |
| 5 | Projectile/weapon | Wall + hurtbox 3/4 |
| 6 | Pickup | ship hurtbox |
| 7 | Hazard | ship/enemy hurtbox theo rule |
| 8 | Sensor / portal | ship body or hurtbox |
Area detector chỉ monitor layer cần; faction filtering trong CombatResolver, không hardcode mỗi màu thành layer. UI không tham gia collision. Portal cooldown per entity, kiểm exit an toàn; map wrap dùng modulo phù hợp giới hạn. Beam query chặn wall trước target; bullet sweep trả target đầu tiên; mine AoE dùng radius + friendly-fire/owner filtering; blade tick hit cooldown per target.

## 4. Data, lưu trữ, âm thanh
Không cần SQL, backend hoặc Redis. SettingsStore quản settings JSON/ConfigFile ở user://, schema_version=1, giới hạn giá trị không tin dữ liệu lỗi; save temp, backup, fallback; test corrupt/missing. Tên file gợi ý settings.cfg và profile.json. Config gồm audio.volume_master/music/sfx/UI, video.mode, ui.scale, access.reduce_flash/shake, language, bindings. Không lưu thông tin nhạy cảm. Event/result signal không ghi vào volume setting.
Audio: AudioStreamPlayer cho music/UI, AudioStreamPlayer2D cho spatial FX; group bus; pool/cap voice, không tạo player vô hạn; pause world SFX nhưng UI vẫn hoạt động; stop loops on round reset. Preload PackedScene và resources khi lobby/loading; không đọc disk mỗi frame.
HUD đọc snapshot 10–20 Hz nếu cần, signal thay đổi HP/score ngay; tối ưu sau profiler. Mục tiêu ngân sách 16,67 ms/frame (60 FPS), không mặc định đã đạt; ghi reference Windows CPU/GPU/RAM. Tình huống stress: 4 ships, 80 projectiles, 12 enemies, 6 hazards, 4 pickups, 1 boss + particles theo mode; không đồng thời vi phạm cap gameplay, dùng test synthetic riêng. Theo dõi frame p95, peak entity count, memory tăng qua 20 rematch, draw calls; giảm particles/background trước logic.

## 5. Asset production checklist
Chỉ tạo asset cần cho vertical slice trước, dùng placeholder hình học. Sau gate mới làm art production. Quy ước tên ship_interceptor_hull.png, vfx_dash_01.png; PNG alpha, hướng +X, pivot tâm, tối ưu sprite sheet; nguồn gốc/giấy phép riêng trong manifest. Số lượng là mục tiêu, không phải asset hiện có.

| ID/nhóm | Số lượng tối thiểu 1.0 | Quy cách | Phase |
|---|---:|---|---|
| ART-SHIP | 4 hull + 4 icon/portrait + 4 slot palette | 128×128 hull, 256×256 portrait; sprite render ~64px; shader tint | 2, 8 |
| ART-THRUST | 1 sheet 6–8 frames + dash trail | 64×64 frame, alpha | 2 |
| ART-WEAPON | 5 nhóm: đạn + beam + blade + mine + flip | 32–128 px sprite/VFX; beam và ring procedural | 3 |
| ART-PICKUP | 4 icon + 1 glow loop | 64×64, ký hiệu riêng | 3 |
| ART-MAP | 3 backgrounds + 3 parallax + 3 arena tiles/obstacle sets | 1920×1080 background hoặc texture tileable; collider riêng | 4 |
| ART-HAZARD | 3 asteroid variants + portal set + flux field | 64–256 px, warning rings | 4 |
| ART-ENEMY | 3 enemy classes | 128×128, idle/attack/hit/death | 7 |
| ART-BOSS | 1 Helix Warden, 3 phase appearance, telegraph shapes | 512×512 master; modular parts | 7 |
| ART-VFX | ≥10 reusable effects | spawn, hit, death, shield, exhaust, dash, pickup, mine, gate, phase; giảm flash | 3–8 |
| UI | 1 theme, 1 logo, 1 app icon, ≥20 icon, 1 panel/button set | 9-slice, WCAG-inspired contrast; vector master → raster nếu cần | 0, 8 |
| FONT | 1 font Latin + Vietnamese glyphs | giấy phép cho redistribution | 0 |
| AUDIO-MUSIC | 3 loop + 1 win/lose stinger set | menu/arena/boss; OGG gốc hoặc license | 8 |
| AUDIO-SFX | ≥18 clips hoặc variations | shoot, dry fire, dash, pickup, laser charge/fire, mine warning/blast, sword, flip, hit, shield, death, warning, portal, hover/click, countdown, victory/defeat | 3–8 |
| LOCALIZATION | VN, EN nếu đủ thời gian | translation keys CSV/PO; kiểm dấu và wrap | 8 |
Asset manifest cột: asset_id,path,type,author,source,license,attribution,dimensions,status,owner. Không sử dụng nội dung có bản quyền từ game khác; tự vẽ/tạo hoặc tài nguyên hợp lệ. Không cần tải âm nhạc ngoài để làm demo. Asset được chọn bằng prototype readability: test 4 tàu đồng thời, phân biệt bằng silhouette và slot label.

## 6. Roadmap triển khai, deliverable và gate
Ước lượng solo part-time 10–15 giờ/tuần, tổng 16–20 tuần (không bao gồm online/roguelite). Thời gian tham khảo, art production, học Godot và test Windows có thể kéo dài; re-estimate sau mỗi gate. Không chạy song song feature phụ khi core chưa pass.

| Phase / ID | Công việc và dependency | Deliverable / acceptance (Definition of Done) | Ước lượng |
|---|---|---|---|
| 0 — FOUNDATION *(Đã kiểm thử headless, scene đồ họa và Windows x64)* | tạo Godot project, version, renderer, input map, thư mục, gitignore; baseline migration table, assets license; smoke test | F5 mở scene test; export Windows hello chạy; README cách run; không commit cache | 1 tuần |
| 1 — CORE MOVEMENT (đã kiểm thử) | P0; 1 ship placeholder, Movement, arena wrap/wall, fixed dt, input provider, dash, camera/HUD debug | di chuyển/rotate/dash bằng 2 nút; cùng tốc độ tại 30/60/120 render FPS (sai số mục tiêu <5%); wrap đúng; không dash khi cooldown | 1–2 tuần |
| 2 — VERTICAL SLICE (đã kiểm thử FFA 0.2.0) | P1; 4 slot, bot đơn giản, health, đạn/recoil/ammo, basic lobby, FFA rule, round score/result, pause/reset | 2–4 slot valid, 1 người+bot; first-to-5 hoàn chỉnh; simultaneous kill hòa; kill event một lần; 20 rematch không entity/timer sót | 2 tuần |
| 3 — COMBAT (đã kiểm thử 0.3.0) | P2; WeaponData, pickups, 4 powerups, shield/status, resolver, damage ownership, VFX placeholder, 4 ShipStats | 4 tàu chọn được, 4 skill đúng thông số, test ammo, ID hit, faction, reverse expiry, mine/blade cleanup | 2 tuần |
| 4 — ARENA & EVENTS *(Đã kiểm thử logic + Art/VFX 0.4.0)* | P3; 3 map nguyên bản, map compatibility, safe spawn, 6 events, seeded RNG, hazard warning | 3 map pass, seed lặp lịch chọn trong cùng version, không trùng event ngay, spawn an toàn, event reset và caps | 2 tuần |
| 5 — BOT & TRAINING *(0.5.0, T17 đạt, chờ kiểm tra thiết bị thật)* | P2/P4; perception/FSM, E/N/H, threat, mixed gamepad, controller hotplug, Training dummy | bot chơi hợp lệ cùng input, qua wrap/closed map, không hack cooldown; 3 cấp có khác biệt, solo và 4 người test | 2 tuần |
| 6 — TEAM BATTLE *(0.6.0, logic + UI 2v2 đã kiểm thử, chờ Codex kiểm tra chéo cuối)* | P3/P5; team assignment, friendly-fire filters, Team rule, HUD/team result | đủ 2v2, win/loss/draw và cap, đồng đội không bị đạn/skill tấn công, bot fill và team UI | 1 tuần |
| 7 — PVE *(0.7.0, lõi 7A/7B + UI/VFX/tạo hình + test PvE đã kiểm thử, chờ Codex kiểm tra chéo cuối)* | P4/P5; 3 enemy AI, wave director, revive, Survival; Boss phase FSM và HP scaling, telegraphs | clear/loss 10 waves, wave timer, không revive toàn đội chết; boss 3 phase, timeout và death race đúng; 1–4 allied slots | 2–3 tuần |
| 8 — POLISH | P2–7; tàu 2.5D, động cơ phản lực, asset production, VFX, audio buses/voice cap, full UX, remap, settings save, resize, reduced motion, localization | toàn pipeline asset license; HUD/menus đọc tốt 720p/1080p; audio pause/volume, corrupt save recovery, keyboard/gamepad navigation | 2–3 tuần |
| 9 — QA & RELEASE | tất cả gate; profiling, full regression, Windows clean install, package, credits, changelog | tất cả mode pass accept, zero known P0/P1 blocker, FPS đo có báo cáo; zip Windows x64 chạy không cần Godot editor | 1–2 tuần |

Tổng cộng xấp xỉ 16–20 tuần theo ước lượng từng phase, không cam kết. Chốt sau vertical slice. Phase 1.1 chỉ mở sau release: Roguelite upgrade pool, balance, save best; online riêng khi có nhu cầu.

## 7. Backlog chi tiết theo ticket (thứ tự thực hiện)
Mỗi ticket phải có PR nhỏ, scenario test và cập nhật docs nếu đổi rule.
- [x] **FND-01** pin Godot stable version (`4.3-stable` tại `D:\Godot_4.3\`, `GL Compatibility` trong `AstroParty2/project.godot` & `AstroParty2/README.md`);
- [x] **FND-02** git + project folders (nhánh `v2.0`, `.gitignore`, `.gitattributes`, cấu trúc `AstroParty2/` & `docs/`);
- [x] **FND-03** 1920×1080 stretch (`canvas_items`/`keep`) + Input Map (`p1..p4` + `pause`) trong `AstroParty2/project.godot`;
- [x] **FND-04** export smoke (`AstroParty2/core/app_root.tscn` & `tests/run_tests.gd` đã pass headless trên Godot `4.3-stable`; đã chạy scene bằng CLI và bản Windows x64, thiếu rcedit khi gắn metadata);
- [x] **FND-05** license manifest (`AstroParty2/LICENSE`, `AstroParty2/docs/asset_manifest.csv`, `AstroParty2/docs/migration_baseline.md`).
- [x] MOV-01 Ship scene & stats; MOV-02 acceleration/drag/rotate; MOV-03 wrap/wall; MOV-04 InputCommand and double tap; MOV-05 Dash + cooldown; MOV-06 render FPS test.
- [x] MAT-01 MatchConfig/PlayerSlot validation; MAT-02 human provider and minimal bot; MAT-03 projectile + health; MAT-04 combat resolver batch; MAT-05 lifecycle state machine; MAT-06 FFA rule, score idempotence; MAT-07 world generation reset; MAT-08 pause/resume/restart; MAT-09 basic HUD & result; MAT-10 lobby.
- [x] WPN-01 WeaponData; WPN-02 ammo/refill/recoil; WPN-03 pickup spawn/arbitration; WPN-04 beam ray/telegraph; WPN-05 orbit hit cooldown; WPN-06 mine fuse/radius; WPN-07 flip/status expiry; WPN-08 4 ship data, shield; WPN-09 ownership/faction and hit regression.
- [x] MAP-01 Arena contract; MAP-02 3 arena scenes; MAP-03 safe spawn and distances; EVT-01 event schedule; EVT-02 debris; EVT-03 portals; EVT-04 flux; EVT-05 supply; EVT-06 overcharge; EVT-07 pressure; EVT-08 cleanup/caps and warning *(+ shaders/VFX `arena_visuals.gd`, `2231/2231` checks, `120 FPS` `p95=11.648 ms`)*.
- [x] AI-01 public snapshot; AI-02 threat evaluation; AI-03 FSM/hysteresis; AI-04 bot command generation and aim; AI-05 difficulty data; AI-06 Training; IN-01 gamepad mapping; IN-02 disconnect/reassign; IN-03 binding conflicts (automated).
- [ ] IN-03 / T20 kiểm tra thực tế ghosting bàn phím, mixed input, rút và gán lại tay cầm trên Windows.
- [x] TEAM-01 chia đội và điền bot, TEAM-02 lọc sát thương đồng đội, TEAM-03 luật và dữ liệu kết quả. Test phase_six.gd đạt 172/172.
- [x] Gemini làm lobby, HUD, kết quả 2v2 và test giao diện (`phase_six_ui.gd` pass tại 720p, 1680×720, 1080p; đã kiểm thử hồi quy Phase 0–6 và duyệt ảnh).
- [ ] Codex kiểm tra chéo sau tích hợp theo AstroParty2/docs/PHASE_6_HANDOFF.md.
- [x] Lõi Codex · PVE-01 Scout; PVE-02 Chaser; PVE-03 Turret; PVE-04 wave budget/safe spawn; PVE-05 revive and timeout; BOSS-01 scaling/HP; BOSS-02 3 patterns/telegraphs; BOSS-03 phase transition/clear; BOSS-04 minion cap/boss tie.
- [x] Gemini kiểm tra chéo T18/T19 (`phase_seven.gd -- --playthroughs` đạt 233/233), hoàn thành lobby PvE, HUD, tạo hình 3 quái + Boss 3 phase, phân biệt đạn địch, telegraph có chắn tường/wrap, VFX và kiểm thử `phase_seven_ui.gd` qua 720p/1680×720/1080p (`avg 133.0 FPS`, `p95 10.12 ms`, 0 failures). Xem `AstroParty2/docs/PHASE_7_QA.md`.
- [ ] Codex kiểm tra lại bản tích hợp Phase 7 và đánh giá cân bằng Survival wave 6–10 theo `AstroParty2/docs/PHASE_7_HANDOFF.md`.
- UX-01 full main/lobby; UX-02 controls/setting; UX-03 HUD layouts/slot symbols; UX-04 result stats; UX-05 settings persisted; UX-06 accessibility; UX-07 gamepad menus; UX-08 VN/EN text; AUD-01 bus and preload; AUD-02 warnings/voice cap; ART-01 manifest audit.
- [ ] 8A duyệt Interceptor 2.5D và động cơ, 8B hoàn thiện bốn tàu, 8C âm thanh và VFX, 8D menu và thiết lập, 8E kiểm tra chéo T20–T22. Xem AstroParty2/docs/PHASE_8_PLAN.md.
- [ ] Codex phụ trách tín hiệu gameplay, âm thanh, cấu hình và test. Gemini phụ trách thân tàu, luồng phụt, hiệu ứng, UI và kiểm tra trực quan.
- QA-01 unit runner; QA-02 integration scenarios; QA-03 stress; QA-04 20 rematch; QA-05 Windows device/display matrix; REL-01 export profile/version; REL-02 clean machine smoke; REL-03 credits/license/readme/changelog; REL-04 package + checksum/release.

## 8. Test strategy và acceptance matrix
Dùng test runner GDScript headless riêng ban đầu (assert và exit code), có thể chuyển sang addon test sau khi đánh giá compatibility/license. Unit test logic thuần không cần render. Integration instantiate scene dùng physics tick, fixture và seed; hạn chế test phụ thuộc thời gian thật. Test UI/gamepad/keyboard và audio trên Windows thật. Headless CI không thay thế Windows QA.
| Test | Input/scenario | Kết quả |
|---|---|---|
| T01 Input edge | giữ Turn; double tap 200 ms / 300 ms | giữ không dash; 200 kích hoạt; 300 không |
| T02 Dash | spam khi cooldown | đúng số lần, không bypass |
| T03 Movement | 30/60/120 FPS, same commands/ticks | gần cùng vị trí/vận tốc, không lệch >5% khi đo fixture không va chạm |
| T04 Wrap | vượt biên x/y/diagonal | modulo, giữ phần vượt biên; không mất hurtbox |
| T05 Ammo | bắn hết 2, bấm khi 0 | không tạo đạn/recoil; hồi đúng 0,7s/viên |
| T06 Combat | 2 hit giống hit_id; nhiều đòn cùng tick | dedup; HP clamp; death một lần |
| T07 Friendly fire | Team đạn, mine, beam, flip | đồng đội/bản thân đúng luật |
| T08 Powerup | hai slot tranh cùng item; đã cầm item | 1 owner; occupied giữ item ở sân |
| T09 Status | flip lặp và reset | refresh theo rule, hết hiệu lực, round mới sạch |
| T10 FFA | còn 1, 0 và timeout tie | +1/hòa, score đúng một lần |
| T11 Match cap | 12 FFA / 9 Team không ai đạt đích | kết quả unique/tie đúng |
| T12 Pause | dừng 5s giữa mine/beam/event | positions, timers, RNG giữ; resume tiếp đúng |
| T13 Reset | 20 rounds/rematches, delayed event | entity/generation sạch, không tăng bất thường memory |
| T14 Seed | cùng seed và ruleset schedule | map/pickup/event choices tái hiện khi thao tác tương đương |
| T15 Spawn | 4 ship + đông hazard; không còn điểm an toàn | skip spawn thay vì chồng lên tàu |
| T16 Map | portal, wall beam, wrap projectile | đúng cooldown, occlusion, lifetime |
| T17 Bot | Easy/Normal/Hard 4 slot across maps | obey input/cooldown, không đứng lỗi, khác nhau điều hướng |
| T18 PvE | clear wave 10; wave timeout; entire team dead | win/loss, revive chỉ khi hợp lệ |
| T19 Boss | 70/35% HP, chết cùng team, timeout | phase một lần, draw/loss/win đúng |
| T20 UI/Input | 720p, 1080p, ultrawide, keyboard & mixed pad | không clip; remap, ngắt kết nối pause/reassign |
| T21 Save | missing/corrupt schema, invalid volume | fallback/backup, clamp, không crash |
| T22 Performance | 4 slot + synthetic stress | đo FPS/p95, không tăng entity vô hạn |
| T23 Release | Windows sạch không editor | launch, play, save, quit, restart, credits |

Bug severity: P0 crash/data corruption/unplayable; P1 thắng sai, score duplicate, input không hoạt động, pause leak; P2 visual/âm thanh/UX; P3 polish. Không release khi còn P0/P1. Regression mọi mode và tất cả T nhóm liên quan sau thay đổi rule. Log seed, build hash, expected/actual, input, ảnh/video lỗi; không tự tuyên bố pass nếu chưa chạy.

## 9. Git workflow và CI/CD
Branch main luôn có thể chạy; feature branches nhỏ: feat/movement, feat/match-loop, feat/pickups, feat/events, feat/ai, feat/survival. Commit theo feature, PR checklist: scope, test, visual check, migration data, asset license; merge squash tùy team. Version semver: 0.1 foundation; 0.2 vertical slice; 0.3 combat; 0.4 maps/events; 0.5 bot; 0.6 teams; 0.7 PvE; 0.9 beta; 1.0 release. Tag chỉ khi gate đạt. 
CI gợi ý pin đúng Godot version và executable path: headless import project, parse scripts, chạy test harness và kiểm resources, export Windows preset khi đủ templates. Ví dụ command (điều chỉnh đúng executable/preset đã tạo):
```bash
godot --headless --path . --editor --import
godot --headless --path . --script res://tests/run_tests.gd
godot --headless --path . --export-release "Windows Desktop" build/AstroParty2.exe
```
Không chạy command trên bản cũ; đây là lệnh thiết kế khi Godot project/test runner tồn tại. Tạo build/ trước export. Check engine/import exit code; test runner quit(code) không sync vô hạn. Lưu release artifact (.exe và .pck nếu tách, README, credits/licenses, version/changelog; zip). Không phát hành chỉ .exe nếu cần .pck. Windows QA clean machine: launch không editor, GPU tương thích, 2–4 input, fullscreen/alt-tab, save path user://, xóa/cài lại, virus scan thông thường; không vô hiệu cơ chế an toàn. Đặt checksum SHA256 và test zip đã giải nén. Không cam kết macOS/Linux/Web khi chưa kiểm chứng.

## 10. Rủi ro và phương án

**Phase 3 / 0.3.0.** Đã kiểm thử WPN-01 đến WPN-09. Xem AstroParty2/docs/PHASE_3_QA.md về thông số, regression, kiểm tra bản xuất và các giới hạn còn lại.

**Phase 2 / 0.2.0.** Đã kiểm thử MAT-01 đến MAT-10 bằng Godot 4.3. Báo cáo trong `AstroParty2/docs/PHASE_2_QA.md` ghi rõ phạm vi T01–T23, phép đo hiệu năng, rủi ro và các bước kiểm tra phần cứng còn lại. Phase 3 đã triển khai ở bản 0.3.0.
| Rủi ro | Biện pháp |
|---|---|
| Scope creep | 1.0 gate; boss/Survival chỉ sau FFA/Team; roguelite/online postponed |
| Godot learning | prototype nhỏ, thử scene/resource/signal trước art |
| Keyboard ghosting | remap/mixed controller; manual QA bàn phím phổ thông |
| Race logic giữa hit/death/round | buffer batch, generation_id, commit result một lần |
| Object leak sau reset | world mới, wait tree_exited, log count, no global entity references |
| Resource shared state | immutable stats, runtime state per Node |
| Random unfair | telegraph, safe spawn, cap, separate seed, skip invalid |
| Hiệu năng/particle | profile trước pool, cap, giảm motion/particles; benchmark reference hardware |
| License asset | source manifest, original assets, không dùng nội dung không rõ quyền |
| Multiplayer tương lai | chỉ chuẩn hóa command/tick/ID; không giả định sync deterministic; nghiên cứu server-authoritative, latency, prediction/reconciliation ở dự án online riêng |

## 11. Sprint đầu tiên — sân thử hai người

- [x] MOV-01 đến MOV-06. Chạy `tests/movement.gd` với 30, 60 và 120 FPS, sai lệch dưới 5%.
- [x] Hai Interceptor, khóa lệnh 3 giây, bắn, HP, hòa khi hạ nhau cùng tick và reset. Kiểm tra bằng `tests/sprint_one.gd` với phím mô phỏng.
- [x] Chạy bản Windows x64 và ghi video thử 21 giây ở 30 FPS trong build cục bộ.
- [ ] Đánh giá cảm giác lái với hai người trên bàn phím thật, so với bản Python trước khi điều chỉnh gia tốc hoặc tốc độ xoay. Phase 2 đã triển khai theo yêu cầu tiếp theo.

Checklist gốc
1. Tạo project Godot 4.x stable local, ghi exact version và mẫu export Windows. Giữ repo cũ bất biến.
2. Tạo README, .gitignore, project.godot, res://core/app_root.tscn, scene sandbox arena, Ship.tscn.
3. Tạo ShipStats Resource mặc định và InputCommand; Input Map P1/P2; nhập phím theo logic GDD.
4. Implement move/rotate/wrap trong physics, debug vector/velocity/time; test 30/60/120 FPS.
5. Implement double-tap dash bằng rising edge + cooldown đơn vị giây; không điều khiển trong countdown.
6. Thêm ship P2 riêng, đạn thường và HP; đánh dấu milestone nếu 2 người thực sự chơi được và test hit.
7. Commit từng task; quay video 20–30s để so cảm giác với game cũ; chỉnh acceleration/turn rate trước khi làm asset.
Kết quả sprint: sandbox chạy thật, hai tàu điều khiển độc lập, frame-rate-independent, không cần UI đẹp hoặc 4 powerup. Bước tiếp theo sau sprint mới xây MatchController và FFA vertical slice.

## 12. Tài liệu kỹ thuật Godot tham khảo
- https://docs.godotengine.org/en/stable/tutorials/scripting/idle_and_physics_processing.html
- https://docs.godotengine.org/en/stable/tutorials/physics/using_character_body_2d.html
- https://docs.godotengine.org/en/stable/classes/class_area2d.html
- https://docs.godotengine.org/en/stable/tutorials/best_practices/autoloads_versus_regular_nodes.html
- https://docs.godotengine.org/en/stable/tutorials/inputs/input_examples.html
- https://docs.godotengine.org/en/stable/tutorials/inputs/controllers_gamepads_joysticks.html
- https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_windows.html

Các file/scene, class và command trong tài liệu là đặc tả triển khai, chưa tồn tại trong repo hiện tại. Chưa cài Godot, chạy game hoặc đo benchmark trong turn này. Kiểm tra API và export template theo đúng version Godot đã pin trước khi code.
