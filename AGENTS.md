# Quản lý bản build Astro Party

- Chỉ xuất hoặc đóng gói bản Windows khi người dùng yêu cầu.
- Trong `build/`, chỉ giữ bản ZIP Windows mới nhất đã kiểm thử thành công. Giữ bản đang dùng cho đến khi bản thay thế vượt qua kiểm thử, rồi xóa các ZIP AstroParty2 cũ.
- Dọn bản sao thử nghiệm, ảnh, video và tệp trung gian do tác vụ tạo sau khi kiểm tra, trừ khi người dùng yêu cầu giữ lại. Không xóa dữ liệu khác.
