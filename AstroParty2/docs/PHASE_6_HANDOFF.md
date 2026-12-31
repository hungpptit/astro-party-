# Phase 6 · Team Battle 2v2

## Phân công và thứ tự kiểm tra

| Bước | Người thực hiện | Sản phẩm cần kiểm tra |
|---|---|---|
| 1 | Codex | TEAM-01, TEAM-02 và logic TEAM-03. Cấu hình, xếp đội, bot, luật trận, điểm, test headless. |
| 2 | Gemini | Kiểm tra độc lập logic ở bước 1, làm lobby, HUD và kết quả 2v2. Bổ sung test tương tác UI. |
| 3 | Codex | Kiểm tra lại bản tích hợp bằng ảnh render, thao tác lobby, đối chiếu HUD với lịch sử, chạy hồi quy và stress. |

Trạng thái bàn giao chỉ bao gồm phần lõi. Chưa mở Team Battle trong giao diện. Giữ nguyên FFA và Training khi thêm chế độ mới.

## API cho Gemini

Trong lobby, tạo Config mới mỗi lần dựng cấu hình. Mỗi slot hoạt động có slot_id riêng từ 1 đến 4, team_id bằng 1 hoặc 2. Gán theo lựa chọn của người chơi. Đừng suy ra đội từ màu hoặc thứ tự trong mảng. Với FFA và Training, team_id bằng 0. Không đổi team_id khi trận đã bắt đầu.

```gdscript
var cfg := Config.new()
cfg.mode_id = &"team"
cfg.map_id = &"rift_basin"
var human := Slot.new(1,Slot.KEYBOARD)
human.team_id = 1
cfg.slots.append(human)
var error := cfg.fill_team_bots(&"normal")
if error.is_empty():
    error = game.start(cfg)
```

- Chỉ gọi `fill_team_bots(level)` nếu người chơi chọn điền bot. Các mức là easy, normal, hard. Hàm giữ slot hiện hữu, thêm bot cho đội còn chỗ, sắp xếp theo slot_id. Phản ánh slot mới về lobby nếu người chơi còn được sửa đội. Không tự đổi đội khi cấu hình 3v1. Bỏ qua ô trống khi dựng cfg.slots.
- `cfg.validate()` và `game.start(cfg)` trả chuỗi rỗng khi hợp lệ. Đưa thông báo lỗi ra lobby nếu thiếu người, sai đội, trùng thiết bị, chưa ready hoặc bật friendly fire. Giữ 90 giây mặc định. Đặt mode tự chọn mốc 3 điểm và giới hạn 9 vòng.
- Thay chỗ đọc `board.scores[id]` theo slot trong `ui/ffa_screen.gd` bằng `board.score_for_slot(slot.slot_id)` hoặc vẽ điểm một lần cho mỗi đội. Trong 2v2, `board.scores` chỉ có khóa 1 và 2. Dùng `board.config.rounds_to_win`, `round_cap` và `round_duration` thay cho các nhãn FFA cố định.
- `world.snapshot()` trả id, team_id, hp, max_hp và dữ liệu tàu. Giữ ký hiệu P1–P4 để phân biệt đồng đội, thêm dấu hiệu đội ngoài màu. Các điểm xuất phát đội 1 bên trái, đội 2 bên phải. Aurora Ring có xuyên biên.
- `game.changed` báo chuyển trạng thái. `board.history.back()` chứa round_id, winner, reason, round_end_tick, scores và trong Team có hp, capacity theo đội. Dùng số liệu đã chốt để vẽ kết quả vòng. `board.winner` là kết quả chung cuộc. Trong Team, winner bằng 0 là hòa, 1 hoặc 2 là mã đội. Kết quả chung cuộc có thể khác kết quả vòng cuối.
- Không cộng điểm, giải quyết sát thương hay tự tạo timer trong UI. Dùng pause, restart_current, rematch, lobby và reassign hiện có của MatchController.

## Gemini kiểm tra độc lập trước khi bàn giao lại

1. Chạy `godot --headless --fixed-fps 60 --script res://tests/phase_six.gd` từ AstroParty2. Kiểm tra cả lỗi script, mã thoát và dòng tổng kết. Đọc lại T07 và luật GDD, ghi riêng kết quả mong đợi trước khi chạy.
2. Qua lobby thử P1 + P4 đấu P2 + P3, đổi đội, 3v1, thiếu ô, hai người cùng đội tự điền bot, một người đấu cùng bot, bốn bot, bốn người. Xác nhận ready, tàu, độ khó và thiết bị được giữ đúng. Chuyển lại FFA và Training.
3. Cho đồng đội đứng giữa đường bắn. Đạn và beam đi qua đồng đội để trúng địch. Thử mine sau khi chủ chết, blades và flip. Kiểm tra hazard vẫn gây sát thương cả hai bên. Bot bỏ qua mục tiêu và đạn cùng đội.
4. Bắn hạ một đồng đội bằng hỏa lực địch, vòng vẫn tiếp tục. Khi cả hai đội chết cùng tick phải hòa. Khi hết giờ, đội còn 90/220 thua đội còn 80/160. Thử tỷ lệ bằng nhau. Khi hòa không cộng điểm.
5. Thử 3 trận thắng vòng liên tiếp, 9 vòng hòa và trường hợp đội dẫn điểm ở vòng 9. Kiểm tra reset, rematch, pause, mất tay cầm và thay bằng bot giữ nguyên đội.
6. Chụp lobby, gameplay, round result, match result ở 720p, 1080p và 1680×720. Đối chiếu P3/P4, điểm hai đội, HUD khi tàu ở mép sân và thông báo sự kiện. Trả lại kết quả kèm seed, cấu hình và bước tái hiện nếu lỗi.

## Codex kiểm tra lại sau UI

Chạy `./tools/check_phase_two.ps1 -Godot <Godot-console.exe> -Graphics -Exclusive` và các test UI mới của Gemini. Đối chiếu kết quả trên cả ba map, kiểm tra FPS/p95 và vòng đời node sau rematch. Chỉ chốt Phase 6 sau khi kiểm tra bản tích hợp. Ghi rõ phần nào mô phỏng, phần nào kiểm tra thiết bị thật. Không xuất bản Windows trong đợt kiểm tra này.
