# Phase 8 · Tàu 2.5D, động cơ, âm thanh và trải nghiệm chơi

**Trạng thái** — Kế hoạch đề xuất cho phiên bản 0.9.0. Chưa triển khai hoặc nghiệm thu. Dự kiến 10–15 ngày làm việc nếu hai bên làm song song. Thứ tự ưu tiên là cảm giác lái và bắn, khả năng đọc trận đấu, sau đó hoàn thiện menu và thiết lập.

## 1. Hình ảnh muốn đạt được

Nhìn từ trên xuống, người chơi thấy sống lưng nổi, buồng lái kính, cánh thấp hơn thân, các mặt giáp có độ dày và cụm động cơ thực sự gắn vào đuôi tàu. Khi xoay, điểm sáng lướt qua các mặt giáp. Khi dash, lõi lửa kéo dài, viền màu mở rộng rồi thu lại. Đạn vẫn nổi bật hơn tia lửa.

**Hướng đề xuất** — Dựng hình khối 3D nguyên bản rồi render trực giao thành sprite 2D trong suốt. Dùng ảnh màu thân, mặt nạ vùng đổi màu, bản đồ pháp tuyến và vùng tự phát sáng. Nếu không có công cụ dựng mesh, có thể vẽ các lớp tương đương. Thử ánh sáng cố định theo sân bằng shader canvas_item trên Godot 4.3 GL Compatibility. Xoay hướng sáng về hệ tọa độ tàu khi tính sáng. Giữ bản màu đã có bóng khối làm phương án nhẹ. Không cần chuyển sân, camera hoặc vật lý sang 3D.

- Hình gốc 128×128, chân dung 256×256, kích thước trong sân khoảng 64 px ở 1080p và 43 px ở 720p. Mũi hướng +X, pivot ở tâm thân. Mặt sáng và tối phải đọc được ở kích thước chơi thật.
- Giữ nguyên CharacterBody2D, Hurtbox, tốc độ, hướng bắn, quãng dash và tọa độ va chạm. Nếu thử nghiêng cánh lúc rẽ, chỉ đổi lớp hình ảnh. Không xoay lệch mũi tàu so với hướng đạn.
- Giữ dải nhận diện P1–P4 và dấu đội riêng. Dùng chung hình thân cho lobby, Compare Ships, sân đấu và bóng Phantom. Bóng không phát âm động cơ hoặc tín hiệu tấn công.
- Mỗi mẫu có dữ liệu cục bộ cho tâm kính, vị trí họng súng, từng miệng xả và hướng xả. Không tự suy ra vị trí theo khung PNG có viền trong suốt.

| Mẫu | Hình khối và dấu hiệu nhận biết | Cụm đẩy đề xuất |
|---|---|---|
| Interceptor | Mũi nhọn, sống lưng cao, hai cánh vuốt sau | Hai vòi nhỏ song song, tia dài và gọn |
| Titan | Thân bè, giáp nhiều tầng, vai dày | Hai vòi lớn, luồng rộng, lõi ngắn và sáng |
| Phantom | Hai cánh tách, kính tối, khe sáng mảnh | Một vòi dẹt ở giữa, vệt mỏng tan nhanh để tách khỏi bóng |
| Engineer | Thân mô-đun, hai cụm thiết bị hai bên | Một vòi chính và hai vòi phụ ngắn, phân biệt với luồng hút vật phẩm |

## 2. Hiệu ứng động cơ và chiến đấu

**Động cơ** — Neo lõi trắng vào miệng xả, thêm lớp lửa xanh pha màu slot, quầng sáng cục bộ và ít hạt tắt dần. Tách phần lửa bám tàu khỏi vệt trôi theo không gian sân. Đề xuất ban đầu dưới đây tính theo pixel logic ở 1080p, điều chỉnh sau bản thử.

| Trạng thái | Hình ảnh | Âm thanh |
|---|---|---|
| Lobby, countdown | Miệng xả sáng nhẹ, không vệt dài | Im lặng |
| Bắt đầu bay | Lõi tăng từ 6 lên 16 px theo lực đẩy | Tăng dần âm nền máy |
| Bay ổn định | Luồng 16–28 px, dao động nhỏ, hạt ngắn | Vòng lặp nhẹ, đổi cao độ ít |
| Rẽ hoặc bị đảo chiều | Thay đổi nhẹ lực sáng hai bên theo chiều xoay thực tế | Không kích hoạt lại vòng lặp |
| Dash | Phụt 55–85 px, bùng ở đầu rồi thu trong 0,1–0,2 giây | Một tiếng tăng tốc khi dash thành công |
| Wrap, cổng dịch chuyển | Cắt vệt cũ trước khi đặt lại miệng xả | Một tiếng cổng khi có dịch chuyển |
| Pause, chết, hồi sinh, rematch | Dừng theo game, dọn hạt và khởi tạo lại đúng vị trí | Tạm dừng hoặc giải phóng loop, không nhân đôi |

Game tự tiến. Không buộc người chơi bấm thêm phím ga. Dùng vận tốc chiếu lên hướng mũi và trạng thái dash thực tế, tránh tăng lửa do bị giật lùi hoặc bị Flux Well kéo. Giảm vệt Line2D cũ khi đã có luồng phụt. Không để hạt che đạn, vòng bảo vệ hoặc cảnh báo boss.

**Bắn và va chạm** — Mỗi lần bắn thành công có một chớp tại họng súng khoảng 40–70 ms, một tiếng bắn và vệt đạn. Khi trúng mục tiêu có tia lửa, phản hồi khiên hoặc giáp. Đạn đập tường dùng hiệu ứng riêng. Đạn hết hạn hoặc bị xóa khi reset không tạo vụ nổ. Khi tàu bị hạ, tạo một vụ nổ và mảnh vỡ ngắn. Tùy chọn giảm chớp và tắt rung vẫn giữ dấu hiệu trúng đạn. Phân biệt đạn phe người chơi, quái và boss bằng hình dáng lẫn màu.

## 3. Phân công và thứ tự triển khai

| Mốc | Codex | Gemini | Điều kiện chuyển bước |
|---|---|---|---|
| 8A · ngày 1–2 | Đo FPS/p95 trước thay đổi. Định nghĩa dữ liệu trạng thái và tín hiệu. Kiểm tra nguồn asset cũ. | Dựng Interceptor, 2 vòi xả, ánh sáng và 1 hiệu ứng bắn thử trong Training. | Duyệt ảnh đúng cỡ và đoạn bay ngắn trước khi làm ba mẫu còn lại. |
| 8B · ngày 3–5 | Nối tín hiệu bắn, đạn va chạm, dash, khiên, chết, hồi sinh và cổng. Viết test đếm sự kiện. | Hoàn thiện 4 thân, 4 chân dung, màu slot và đội, động cơ, bóng Phantom, chớp súng. | Bốn tàu cùng sân, xoay đủ vòng, không lệch họng súng, không kéo vệt qua biên. |
| 8C · ngày 3–8, song song | AUD-01/02. Tạo hoặc chọn âm thanh có quyền sử dụng, nhạc gốc, bus, pool, mức âm, giới hạn tiếng đồng thời. | VFX chiến đấu, kỹ năng, quái, boss và tín hiệu cảnh báo khớp âm thanh. | Nghe rõ bắn, trúng, nổ và báo nguy khi 4 tàu cùng hoạt động. Không có âm lặp sau restart. |
| 8D · ngày 6–11 | UX-02/05/06/08. Lưu cấu hình, remap, xử lý trùng phím, dịch VN/EN, thiết lập giảm hiệu ứng. | UX-01/03/04/07. Title, Play, Training, Settings, Credits, Exit, lobby, HUD, kết quả và focus tay cầm. | Đổi ngôn ngữ, âm lượng, hiển thị và phím ngay trong game, khởi động lại vẫn đúng. |
| 8E · ngày 12–15 | Chạy hồi quy, T20–22, đo 20 rematch, kiểm tra ảnh và âm thanh Gemini. | Kiểm tra độc lập signal, thiết lập, âm thanh và các tình huống lỗi. Sửa UI/Art sau đối chiếu. | Hai bên ghi kết quả, ART-01 đủ nguồn asset, đánh dấu riêng các ca chưa kiểm tra thật. |

### Ranh giới file

- Codex quản lý logic trong `game/arenas/flight_lab.gd`, `game/entities/weapons/`, `game/match/`, phần âm thanh, cấu hình, tests và đăng ký trong `project.godot`. Không đổi luật chơi để tạo cảm giác mạnh hơn.
- Gemini quản lý `ui/`, `game/arenas/arena_visuals.gd`, lớp ShipVisual, scene hiển thị và tài nguyên đồ họa. Trong `ship.gd`, chỉ thay phần vẽ cũ sau khi có lớp thay thế. Tách vẽ bóng khỏi `abilities.gd` qua một điểm tích hợp đã thống nhất. Không sửa simulate, damage, cooldown hoặc hitbox.
- Hai bên thống nhất trước khi cùng sửa một file. Codex tổng hợp `docs/asset_manifest.csv` từ danh sách nguồn mà mỗi bên cung cấp. Tài nguyên cũ trong AstroParty chỉ dùng khi xác minh được quyền sử dụng. Không sao chép cả thư mục.
- Các tên sau là đề xuất cho 8A, chưa phải API hiện có. Tín hiệu một lần gồm `shot_fired`, `projectile_impact`, `damage_applied`, `ship_destroyed`, `dash_started` và `respawned`. Dùng lại `director.teleported` và cảnh báo PvE hiện có. Dữ liệu cần generation, tick, ID nguồn, vị trí, hướng, loại và ID đạn hoặc mục tiêu nếu có. Không phát từ nút bấm hoặc trực tiếp trong hàm vẽ. Trạng thái liên tục đọc từ tàu, không gửi âm thanh mới mỗi frame.

## 4. Âm thanh, menu và thiết lập

- Bus Master, Music, SFX và UI. Dùng pool AudioStreamPlayer2D cho âm trong sân. Khởi điểm thử tối đa 24 tiếng SFX gồm tối đa 4 loop máy và chỗ dự phòng cho cảnh báo boss. Ưu tiên cảnh báo, trúng đạn, kỹ năng, sau đó mới đến tiếng nền. Tắt SFX vẫn nhìn được cảnh báo. Pause dừng âm trong sân, menu vẫn phản hồi.
- Danh mục âm thanh gồm động cơ, dash, bắn thường, nạp, đập tường, khiên, trúng thân, nổ, bốn kỹ năng, nhặt vật phẩm, cổng, sự kiện, quái, boss, countdown và UI. Nhạc gốc hoặc có giấy phép cho menu, arena, PvE và tín hiệu thắng thua. Kiểm tra đường nối vòng lặp. Ghi tác giả, nguồn, giấy phép và attribution.
- Settings lưu ở `user://settings.cfg`, schema_version 1. Ghi tạm, sao lưu, kiểm tra dữ liệu và khôi phục an toàn. Có mức âm từng bus, chế độ cửa sổ, tỷ lệ UI, ngôn ngữ, binding, giảm chớp, rung và mật độ hạt. Hiện xác nhận trước khi thay phím trùng. Giữ đường thoát khi mất tay cầm.
- Điều hướng bàn phím và tay cầm qua tất cả menu. Kiểm tra tiêu đề, nút và dòng mô tả tiếng Việt có dấu. HUD phân biệt đội, slot, HP, đạn, kỹ năng, wave và phase boss. Kết quả PvE không dùng nhãn thắng theo P1/P2.

## 5. Kịch bản nghiệm thu và kiểm tra chéo

| Nhóm | Cách thử | Kết quả cần đạt |
|---|---|---|
| Tàu và động cơ | Chụp 4 mẫu cùng tỷ lệ ở 0°, 45°, 90°, 180°. Quay 10–15 giây gồm di chuyển, bắn, rẽ, dash, wrap, portal. | Nhận ra mũi, đuôi và mẫu tàu ngay ở 720p. Lửa bám đúng vòi, không xuyên thân, không có đường nối ngang sân. |
| Chiến đấu | Hết đạn, spam bắn, dash đang hồi, đạn hết hạn, trúng tường, trúng khiên, bắn đồng đội, chết cùng tick. | Số tiếng và VFX khớp kết quả gameplay. Không phát hai lần, không báo trúng giả. |
| Âm thanh | Thu đầu ra game ở mức âm hiện tại. Thử từng bus, mute trong game, pause, 4 động cơ, 4 tàu bắn, cảnh báo boss và 20 rematch. | Không rè hoặc mất cảnh báo do vượt giới hạn. Không còn loop của trận cũ. |
| T20 | 1280×720, 1920×1080, 1680×720, đổi kích thước, VN/EN, keyboard và gamepad, đổi phím, rút cắm, ghosting. | Không cắt chữ, không kẹt focus. Phần cứng thật ghi riêng với input mô phỏng. |
| T21 | Thiếu file, file hỏng, sai schema, âm lượng ngoài miền, binding lỗi, backup còn tốt. | Không crash, dùng giá trị hợp lệ và có thể lưu lại. Không đụng dữ liệu thật khi test. |
| T22 | Cùng seed và máy trước/sau. Chạy cả 5 mode, 3 map. Thử riêng 4 tàu, 80 đạn, 12 quái, hazard, boss bằng kịch bản tổng hợp. | Mục tiêu 60 FPS với p95 ≤16,67 ms ở 1080p trên máy tham chiếu. Báo riêng mức 120 FPS. Không tăng node, hạt hoặc voice vô hạn. |
| ART-01 | Đối chiếu tài nguyên thực dùng với manifest và Credits. | Không thiếu nguồn, không để asset thử thừa. |

Chạy hồi quy Phase 0–7 và bổ sung test Phase 8 vào runner. Gemini gửi ảnh, clip ngắn và lỗi theo seed/tick. Codex đối chiếu lại các điểm nóng, lưu kết quả trong PHASE_8_QA.md khi thực hiện. Chỉ giữ minh chứng người dùng yêu cầu. T23 và đóng gói Windows thuộc đợt phát hành riêng.
