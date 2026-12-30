# Phase 2 • FFA 0.2.0

Kiểm tra trên Windows, Godot 4.3 stable, GL Compatibility, RTX 3050 Laptop. Chạy từ thư mục gốc theo README với `tools/check_phase_two.ps1 -Graphics -Exclusive`. Mã thoát khác 0, lỗi script, cảnh báo rò rỉ hoặc thiếu dòng kết thúc đều làm lượt kiểm tra thất bại. Chạy bộ đồ họa khi máy không bận. Exclusive yêu cầu màn hình 1920×1080.

## Phạm vi đã kiểm tra

| Ticket | Kiểm tra và bằng chứng |
|---|---|
| MAT-01 | Chấp nhận 2–4 ô. Chặn 1, 5, ID trùng, phím hoặc tay cầm trùng, tay cầm thiếu, người chưa sẵn sàng. |
| MAT-02 | Cả 8 phím, mô phỏng tay cầm, người đấu bot, bốn bot. Bot lấy thông tin trước tick và dùng cùng InputCommand, đạn và hồi chiêu với người. |
| MAT-03 | T01–05, T16 phần đạn. Hết đạn không giật, hồi ở tick 42 và 84, đạn gặp tường, chỉ qua biên một lần, chọn địch gần nhất. |
| MAT-04 | T06. Trùng ID trong và giữa batch, nhiều đòn cùng tick, một lần phát tín hiệu chết, HP không âm, hai bên hạ nhau hòa. |
| MAT-05 | Đếm ngược 180 tick, chơi 5400 tick, bảng kết quả 240 tick. Không nhận lệnh trong countdown. |
| MAT-06 | T10–11 phần FFA. Một người sống, không còn người sống, hết giờ theo tỉ lệ HP, đồng hạng, không tính hai lần. P1 đạt 5 điểm bằng đạn thật trong mô phỏng. Giới hạn 12 vòng kiểm tra cả hòa và thắng. |
| MAT-07 | T13. Chặn hit cũ, reset đạn, cooldown, máu, đồng hồ, điểm. Hai vòng khởi động rồi 20 lần tái đấu có chờ giải phóng. 52 node trong cây test, chênh 0 object và 0 byte bộ nhớ tĩnh trong lần đo cuối. |
| MAT-08 | T12 phần FFA. Dừng 300 tick giữ vị trí, đạn, thời gian sống, hồi đạn và RNG. Resume 60 tick. Kiểm tra mất focus, mất pad, thay bot, hủy và xác nhận restart. |
| MAT-09 | HUD 4 tàu, điểm, kết quả vòng, kết quả trận và tái đấu. Chạy T20 bằng cửa sổ 1280×720, 1680×720 và 1920×1080 độc quyền. |
| MAT-10 | Enter bắt đầu, chuột thay ô, chặn chưa ready, chơi bốn ô với bot, quay về lobby. |

## Kết quả đo và rủi ro

- Smoke test, Sprint 1, 312 phép kiểm tra trong phase_two.gd và các bộ UI, soak, render đều qua. T03 đo 30,2 / 60,5 / 120,5 FPS. Sai lệch lớn nhất của vector vị trí và vận tốc dưới 0,001%.
- T14, T17 phần hiện có. Bốn bot tự chơi seed 1053 trong 11.416 tick, đủ 12 vòng, điểm 3–4–1–3. So sánh 300 tick đầu khi dùng lại seed trên cùng máy. Chưa đảm bảo mô phỏng giống từng bit giữa các máy.
- T22. Bài tải tổng hợp 420 khung hình sau khởi động, 4 tàu, ép bắn trong giới hạn súng, tối đa 16 đạn đồng thời. Đo 120 FPS, p95 10,102 ms ở 1080p. Đây là số đo trên máy phát triển.
- Rủi ro P1 về điểm trùng, hit cũ và pause được kiểm tra bằng các tình huống trên. Phép đo tức thời khi chạy dồn nhiều vòng không chờ khung hình tăng khoảng 72 KB. Sau khi chờ hai khung hình mỗi lượt, không thấy xu hướng tăng trong mẫu 20 lần. Chưa phải kiểm thử nhiều giờ.
- Rủi ro phần cứng. Các phím và sự kiện ngắt pad trong test là mô phỏng. Cần thử giữ đồng thời 4 bộ phím trên bàn phím thật, rút cắm tay cầm, kiểm tra ID sau khi kết nối lại và Alt-Tab. Có thể dùng bot nếu ID đổi.
- Rủi ro cân bằng. Một trận bot dài khoảng 190 giây, dưới mục tiêu trải nghiệm 4–8 phút. Cần đo nhiều trận người thật trước khi đổi chỉ số. Bot hiện chỉ có một mức và không phải chuẩn so sánh người chơi.
- T07–09, Team của T11, mine/beam/event của T12, lịch vật phẩm và hazard T14–16, nhiều cấp bot T17, T18–19, đổi phím T20, lưu cấu hình T21 và QA phát hành đầy đủ T23 thuộc các phase sau. Không tính là đã qua.

## Gói thử Windows

`build/AstroParty2-0.2.0-win64.zip` được lưu cục bộ. SHA-256 của gói thử là `EA5AD2A57A8DC494D0CA51A2077888A9A99E8565977B1C609711D26BC868AE2D`. So sánh checksum EXE và PCK trước/sau giải nén. Chạy bản đã giải nén hai lần, mỗi lần 90 frame, mã thoát 0 trên máy phát triển. Thiếu rcedit khi đặt metadata của EXE. File chưa ký. Chưa thử trên máy Windows sạch.
