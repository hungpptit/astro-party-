# Phase 3 • Combat 0.3.1

## Bản sửa 0.3.1

Trên 0.3.0, các ca bổ sung tái hiện 12 lỗi kiểm tra gameplay và một lỗi hiển thị. Các con số này đếm tình huống thử, thuộc bốn nhóm sau.

- Prism Beam dùng chung các đoạn tia cho cảnh báo, hiển thị và tính sát thương. GDD chưa quy định riêng cách tia đi qua mép, nên bản này cho tia đi tiếp trên sân Wrap với tổng tầm 1050 px. Kiểm tra bốn hướng, góc, điểm xuất phát sát mép, vật cản sau mép và giới hạn tầm.
- Orbit Blades gia hạn thời gian tồn tại nhưng giữ góc và thời điểm được phép gây sát thương tiếp theo cho từng tàu.
- Ô trạng thái và HUD chính kiểm tra vùng che tàu riêng. Đo độ sáng điểm ảnh của hàng khiên trên nền trắng khi có và không có tàu ở gần.
- Bot ước tính vị trí đối thủ khi tia phát hoặc mìn sẵn sàng theo vận tốc hiện tại. Vẫn có thể đoán sai khi mục tiêu đổi hướng hoặc dash.

Godot 4.3 chạy đủ 145 kiểm tra Phase 3, 312 kiểm tra Phase 2, smoke, Sprint 1, chuyển động, tái đấu và giao diện ở ba độ phân giải. Không có lỗi. Bài tải 1080p đạt 120 FPS, p95 10,493 ms. Sau 20 lần tái đấu, chênh 0 object và 144 byte bộ nhớ tĩnh.

## Mốc 0.3.0

Kiểm thử trên Windows với Godot 4.3 stable, GL Compatibility và RTX 3050 Laptop. Từ thư mục gốc chạy `./AstroParty2/tools/check_phase_two.ps1 -Godot 'D:\Godot_4.3\Godot_v4.3-stable_win64_console.exe' -Graphics -Exclusive`. Script kiểm cả lỗi GDScript và dòng kết thúc, tránh nhầm mã thoát 0 khi test bị ngắt.

| Ticket | Thực hiện và kiểm tra |
|---|---|
| WPN-01 | Cấu hình riêng cho súng và bốn kỹ năng trong data/weapons. Thời gian kỹ năng theo tick vật lý 60 Hz. Đã kiểm tra nạp tài nguyên trên bản sao sạch và bản xuất. |
| WPN-02 | T05, kiểm tra bắn khô, nạp và giật lùi. Dùng kỹ năng không trừ đạn, phát kế tiếp quay về súng. |
| WPN-03 | T08, T14. Chu kỳ 420 tick, tối đa 2 vật phẩm, hết hạn sau 900 tick. Cùng seed cho cùng lần sinh. Ưu tiên ID thấp khi cùng chạm. Loại tàu chết và tàu đang giữ kỹ năng. |
| WPN-04 | T16 phần tia. Cố định hướng lúc kích hoạt. Tường vật lý chặn tia. 18 tick báo trước và 12 tick hiển thị. Kiểm tra tầm, xuyên nhiều mục tiêu, không nhân sát thương. |
| WPN-05 | Ba lưỡi quay một vòng mỗi giây. Mỗi mục tiêu có bộ đếm riêng 42 tick. Dùng lại gia hạn vòng kiếm, giữ thời gian chờ. Chủ chết thì xóa ngay. |
| WPN-06 | Xác minh mốc 36 và 420 tick, ngưỡng 85/145 px, nổ một lần và ghi nhận chủ sau khi chết. Mìn hết hạn tự biến mất. |
| WPN-07 | T09. Kiểm tra đảo chiều xuyên biên, làm mới 180 tick, hết hiệu lực, tạm dừng và reset. |
| WPN-08 | Chọn cả bốn lớp trong lobby bằng sự kiện chuột mô phỏng. Kiểm tra chỉ số, trừ khiên trước HP, dash Phantom, tầm hút Engineer và khôi phục khiên Titan. |
| WPN-09 | T06–07. Dùng đội giả lập để kiểm tra cả năm vũ khí. Giữ nguồn sát thương, chống hit lặp, cùng chết trong một tick. Chế độ Team chưa thuộc bản này. |

## Kết quả

- 111 phép kiểm tra Phase 3 qua, gồm 4 phép kiểm tra kết thúc vòng chạy bổ sung. Smoke, Sprint 1, 312 kiểm tra Phase 2 và test di chuyển 30/60/120 FPS đều qua.
- T12–13. Sau 20 tái đấu có chờ giải phóng, 54 node toàn cây test, chênh 0 object và 0 byte bộ nhớ tĩnh trong lượt đo. Trận 4 bot seed 1053 kết thúc ở vòng 12, điểm 2–5–2–1.
- T20. UI qua ở 1280×720, 1680×720 và 1920×1080. Ảnh trong build/phase3-review là tình huống dàn dựng bằng test giao diện.
- T22. Bài tải ép bắn và kích hoạt kỹ năng định kỳ với 4 lớp tàu, 420 khung hình sau khởi động ở 1080p. Trung bình 120 FPS, p95 10,795 ms, đỉnh 15 đạn. Không suy rộng cho máy khác.
- Windows. Gói cục bộ build/AstroParty2-0.3.0-win64.zip, SHA-256 `181FECFE55068B80D906D84D0A12B4EECEAD8694BBAD1F303986EB4EA1743B09`. So sánh EXE và PCK trước/sau giải nén. Khởi động và chạy test UI 720p từ bản xuất đều trả mã 0.

## Giới hạn

Thiếu rcedit khi gắn metadata Windows. Chưa thử trên máy Windows sạch, bàn phím nhiều người hoặc tay cầm thật. Phân bổ kỹ năng ngẫu nhiên đều, hiệu ứng hình học và thông số cần playtest. Bot cơ bản biết dùng kỹ năng nhưng chưa tìm đường săn vật phẩm. Chưa kiểm tra tương tác với hazard hoặc bản đồ Phase 4.
