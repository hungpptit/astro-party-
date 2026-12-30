# Phase 4 · Bàn giao cho Gemini

Mở project bằng Godot 4.3, GL Compatibility, F5. Chọn MAP và EVENTS ở lobby. Bản này hỗ trợ FFA. Sân dùng tọa độ 1920 × 1080, 60 tick/giây. Mọi thời điểm dưới đây tính theo thời gian chơi, dừng khi pause.

## Nối phần hình ảnh

- Điểm tích hợp là `game/arenas/flight_lab.gd`. Thay lớp chỉ dẫn tạm `arena_debug.gd` khi hình ảnh mới đã thể hiện đủ vùng nguy hiểm và cảnh báo. Giữ nguyên collision và logic trong world.
- Đọc `world.arena` khi gắn vào trận và nhận `world.arena_changed(arena)` khi đổi sân. Bỏ tham chiếu sân cũ. Dùng `arena_id`, `obstacles` (Rect2, layer 1), `gates` (cổng cố định), `lanes`, `spawns`, `anchors`, `objectives`. Aurora Ring xuyên biên, Debris Foundry có tường và cụm chắn, Rift Basin có hai đảo và cặp cổng cố định kể cả khi tắt sự kiện.
- Đăng ký `world.director.warning(info)`, `activated(info)`, `ended(kind)` và `teleported(slot, entry, exit)`. Khi gắn giữa trận, lấy `director.snapshot()`. Đọc `info.event` gồm kind, warn, start, end, center, points và lanes khi có sự kiện. Khi event rỗng, xóa chỉ dẫn. Dọn hiệu ứng cả khi đổi generation hoặc rời trận. Cảnh báo có thể bị hủy nếu vị trí mất an toàn.
- Lấy trạng thái động từ `director.rocks` (id, pos, velocity), `director.gates`, `director.zone_radius` và `director.last_tick`. Tàu qua cổng có cooldown riêng 48 tick. Không dùng RNG gameplay để tạo hạt. Không dùng timer đồ họa để gây sát thương hay tạo vật phẩm.

## Hiệu ứng cần đối chiếu

Cảnh báo trước 120 tick. Các lần bắt đầu cách nhau 18–25 giây. Tám giây cuối không có sự kiện. Random tránh lặp sân giữa hai vòng liên tiếp của trận.

| ID | Thời lượng | Kiểm tra hình ảnh với luật |
|---|---|---|
| debris | 8 giây | Chỉ báo các đường ngang trong lanes. Chừa một làn. Tối đa 6 đá, bán kính 30, sát thương 25. |
| rift | 8 giây | Báo points rồi vẽ cặp cổng tạm từ director.gates, bán kính 40. Giữ cổng cố định khi sự kiện hết. |
| flux | 7 giây | Vùng hút bán kính 230 quanh center. Dash thoát lực hút. Kiểm tra hai mép trên sân xuyên biên. |
| supply | 6 giây | Báo points, sau đó đọc world.pickups.items. Có thể rơi ít hơn hai nếu vị trí bị chiếm. Tối đa 4 vật phẩm. |
| overcharge | 6 giây | Thời gian hồi đạn nhân 0,65 cho tất cả tàu. |
| pressure | 12 giây | Vòng an toàn co từ 1120 xuống 320. Ngoài vòng mất 8 HP mỗi giây trước giảm sát thương. |

Các tham số cần chơi thử để cân bằng gồm bố cục vật cản, sát thương đá, thời gian vật phẩm thưởng và mức Strong (đá cách nhau 72 thay vì 90 tick, lực hút tối đa tăng 40%).

## Kiểm tra chéo

Từ thư mục AstroParty2 với Godot trong PATH, chạy `godot --headless --fixed-fps 60 --script res://tests/phase_four.gd`. Xác nhận dòng tổng kết failures=0 và không có lỗi script.

- T14 kiểm tra cùng seed và thao tác cho cùng map, lịch sự kiện và vật phẩm.
- T15 kiểm tra bốn tàu, vùng cấm dày, bỏ lượt khi hết chỗ và loại vị trí nguy hiểm.
- T16 kiểm tra cổng riêng từng tàu, lối ra bị chặn, beam gặp tường và đạn qua biên một lần.

Sau khi thêm VFX, thử pause giữa cảnh báo, chơi lại giữa sự kiện, đổi sân, quay về lobby và đo lại FPS. Test tự động chưa đánh giá độ rõ của tín hiệu hình ảnh hoặc độ cân bằng khi chơi thật.
