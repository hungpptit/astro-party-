# Phase 8 · Bàn giao phần lõi cho Gemini

Mốc nội bộ 0.8.0. Bản 0.9.0 chỉ nghiệm thu sau khi tích hợp hình ảnh, âm thanh, menu và kiểm tra chéo. Xem thêm [kế hoạch chi tiết](PHASE_8_PLAN.md).

## Thứ tự thực hiện

1. Dùng Training và Interceptor làm mẫu 2.5D. Chỉ thay hình hiển thị, giữ mô phỏng, va chạm và thời gian hành động. Duyệt mẫu ở kích thước chơi thật trước khi triển khai ba tàu còn lại.
2. Sau khi duyệt, làm 4 tàu, chân dung, bóng Phantom, động cơ, chớp súng, va chạm và VFX. Dùng một nguồn sự kiện cho cả âm thanh lẫn hình ảnh.
3. Làm Settings và điều hướng. Tích hợp các lựa chọn giảm hiệu ứng, tỷ lệ UI và hoàn thiện câu chữ VN/EN. Kiểm tra text động, HUD, PvE, so sánh tàu, kết quả và nút nhỏ trên 720p.
4. Báo lại Codex seed, tick, map, ảnh và kết quả. Không đổi luật bắn, hitbox, RNG hay tạo AudioStreamPlayer trong hàm vẽ.

## Hợp đồng gameplay

`game.world.feedback(event)` phát Dictionary đồng bộ. Kết nối một lần khi có world mới. Nếu đã lưu dữ liệu để chạy hiệu ứng sau đó, bỏ dữ liệu cũ khi đổi generation hoặc thoát trận. Dùng `game.changed` để xử lý pause, resume, kết quả và lobby.

Trường chung gồm kind (StringName), generation, tick, source, target, position, angle (radian), id và amount. Tọa độ sân 1920 × 1080, mũi tàu +X. ID phi công 1–4, kẻ địch từ 100, môi trường 0.

| kind | Cách dùng |
|---|---|
| shot_fired | position là tâm tàu khi bắn. Cộng offset họng súng đã xoay theo angle. id là mã viên đạn. |
| enemy_shot | Một lần mỗi loạt, kể cả quạt nhiều tia. Dữ liệu cảnh báo chính xác đọc từ PvE Director. |
| projectile_impact | Tâm viên đạn ở lần tiếp xúc đầu tiên. target bằng 0 khi gặp tường. Tạo tia lửa tại vị trí này. Không phát thêm âm thanh. |
| damage_applied, shield | Tổng HP hoặc khiên thực mất trong tick cho từng target. Cả hai có thể cùng xảy ra. Dùng cho phản hồi trên thân. |
| ship_destroyed | Một lần khi HP về 0, gồm cả NPC. Lưu position ngay vì đối tượng có thể biến mất cuối tick. |
| dash_started, respawned, portal | Tăng lực đẩy, tạo hiệu ứng hồi sinh, cắt vệt cũ. Cổng đã có hiệu ứng trong arena_visuals.gd. |
| beam, blades, mine, flip, pickup, reload | Kích hoạt kỹ năng, nhặt vật phẩm hoặc nạp đạn. Giữ nguyên thời gian báo trước của gameplay. |
| warning, phase | Cảnh báo sự kiện hoặc đòn boss và đổi giai đoạn. Không tự phát tiếng thứ hai. |

Tính độ đẩy từ `clampf(ship.velocity.dot(Vector2.from_angle(ship.rotation))/ship.stats.speed,0,1)`. Dùng `ship.dash.remaining > 0` cho luồng phụt dài. Không tạo lại luồng âm thanh. Tắt hạt ở dummy, tàu chết và lúc pause. Cắt vệt khi vị trí nhảy qua mép sân. Miệng xả và họng súng thuộc định nghĩa hình ảnh từng tàu.

## Settings và audio

- AppRoot có `settings` và `audio`. FFA screen nhận cùng đối tượng qua `preferences` và `audio`. Hàm settings() cũ của lobby vẫn tạo MatchConfig.
- `preferences.values` chứa master, music, sfx, ui (0–1), language (en/vi), video (windowed/fullscreen/borderless), scale (0.8–1.25), reduce_flash, shake, particles (0–1). Dùng update(key,value) cho preview và save() khi xác nhận. Kiểm tra mã lỗi lưu. Dùng restore() để khôi phục mặc định, sau đó save() nếu xác nhận.
- Nối giao diện với changed. Tránh dựng lại slider đang kéo. Lớp hình ảnh phải tự áp dụng các tùy chọn giảm chớp, rung, mật độ hạt và scale. Giữ tín hiệu cảnh báo nguy hiểm kể cả khi tắt hạt.
- `preferences.remap("p1_fire",physical_keycode)` trả chuỗi rỗng khi hợp lệ, invalid nếu cấm, hoặc tên action đang chiếm phím. Xin xác nhận trước khi gọi lại với tham số thứ ba true để hoán đổi. Chỉ thay binding bàn phím của 8 hành động. Không gán lại Esc và F3. Cho đổi phím ở lobby sau khi nhả phím.
- Dùng LocaleText.label cho chuỗi tiếng Anh, bổ sung bản dịch còn thiếu trong core/locale_text.gd. Ưu tiên dịch mẫu trước khi gắn số. Nút từ button() đã có âm click.
- Audio manager dùng Master, Music, SFX, UI. 24 voice SFX gồm 4 động cơ, 17 hiệu ứng thường và 3 cảnh báo hoặc vụ nổ. Âm tương tác được tạo một lần lúc mở game từ core/sfx_bank.gd. F5 ưu tiên res://assets/audio/menu.ogg. Khi thiếu tệp này, Godot Editor phát thử ../AstroParty/lesson1/sound/music_menu2+.mp3 nếu có. Bản xuất không dùng MP3 cũ vì chưa rõ giấy phép. Cần bổ sung menu.ogg, arena.ogg và pve.ogg có quyền dùng vào assets/audio và cập nhật manifest. Test --capture đo tín hiệu sau điểm lặp, vẫn cần nghe để đánh giá độ mượt.

## Kiểm tra chéo

Từ thư mục AstroParty2 chạy `godot --path . --script res://tests/phase_eight.gd -- --capture` với thiết bị âm thanh hoạt động. Test đo mẫu trên bus SFX, không ghi micro. Chạy thêm `./tools/check_phase_two.ps1 -Godot <Godot-console.exe> -Graphics -Exclusive`. Kiểm tra spam bắn khi hết đạn, tường, khiên, đồng đội, chết cùng tick, portal, dash đang hồi, 20 rematch, volume bằng 0 và tạm dừng. Chạy VN/EN, kiểm tra bằng người chơi thật trước khi chốt chất lượng âm thanh và độ rõ của hiệu ứng.
