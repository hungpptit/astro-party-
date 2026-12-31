extends RefCounted

const VI := {
	"TRAINING":"LUYỆN TẬP","Training":"Luyện tập","FREE FOR ALL":"ĐẤU ĐƠN",
	"Free for all":"Đấu đơn","Team battle 2v2":"Đấu đội 2v2","TEAM 2V2":"ĐỘI 2V2",
	"SURVIVAL":"SINH TỒN","Survival":"Sinh tồn","Boss battle":"Đấu trùm","BOSS BATTLE":"ĐẤU TRÙM",
	"EXIT":"THOÁT","READY":"SẴN SÀNG","CLICK TO READY":"BẤM ĐỂ SẴN SÀNG","BACK TO LOBBY":"VỀ SẢNH",
	"START MATCH    ›":"VÀO TRẬN    ›","START TRAINING":"TẬP LUYỆN","FILL BOTS":"THÊM BOT",
	"COMPARE SHIPS":"SO SÁNH TÀU","Compare ships":"So sánh tàu","AUTO PILOT":"TỰ LÁI",
	"OPEN SLOT":"CHỖ TRỐNG","CLICK EMPTY TO JOIN":"BẤM TRỐNG ĐỂ THAM GIA",
	"Confirm":"Xác nhận","Cancel":"Hủy","Pause":"Tạm dừng","Paused":"Tạm dừng","Resume":"Tiếp tục",
	"Use bots":"Thay bằng bot","Reconnect gamepad":"Kết nối lại tay cầm","Restart round":"Chơi lại vòng",
	"Return to lobby":"Về sảnh","Rematch":"Chơi lại","Lobby":"Sảnh","Exit game":"Thoát game",
	"STATIONARY TARGET":"BIA CỐ ĐỊNH","Practice controls":"Điều khiển","Turn":"Xoay",
	"Fire or use power":"Bắn hoặc dùng kỹ năng","Reset practice":"Tập lại","Esc   /   Restart round":"Esc   /   Chơi lại vòng",
	"Ships respawn automatically. No score or time limit.":"Tự hồi sinh. Không tính điểm hay giới hạn giờ.",
	"Fastest in a straight line":"Bay thẳng nhanh nhất","Toughest hull, slowest turn":"Giáp dày nhất, xoay chậm nhất",
	"Fastest turn, lowest HP":"Xoay nhanh nhất, ít máu nhất","Best for collecting powerups":"Chuyên thu hút vật phẩm",
	"Select a ship by clicking its name in the lobby":"Bấm tên tàu trong sảnh để chọn",
	"All players must be ready":"Tất cả người chơi phải sẵn sàng","Duplicate gamepad":"Tay cầm bị trùng",
	"Missing or duplicate key":"Thiếu hoặc trùng phím","Select 2 to 4 players":"Chọn từ 2 đến 4 người chơi",
	"Connect the selected gamepad":"Hãy kết nối tay cầm đã chọn","DRAW":"HÒA","MATCH COMPLETE":"KẾT THÚC TRẬN",
	"VICTORY":"CHIẾN THẮNG","DEFEAT":"THẤT BẠI","Settings":"Cài đặt","Credits":"Ghi công",
	"Controls":"Điều khiển","Language":"Ngôn ngữ","Music":"Nhạc","Sound effects":"Hiệu ứng âm thanh",
	"Reduce flash":"Giảm chớp sáng","Screen shake":"Rung màn hình","Apply":"Áp dụng","Reset":"Khôi phục",
	"FIRST TO 5      /      90 SECONDS      /      12 ROUND LIMIT":"5 ĐIỂM    /    90 GIÂY    /    TỐI ĐA 12 VÒNG",
	"SOLO    /    UNTIMED    /    ESC TO PAUSE":"ĐƠN    /    TỰ DO    /    ESC TẠM DỪNG",
	"2V2   •   FIRST TO 3   •   90 SECONDS   •   9 ROUND LIMIT":"2V2   •   3 ĐIỂM   •   90 GIÂY   •   TỐI ĐA 9 VÒNG",
	"1–4 ALLIES   •   10 WAVES   •   90S / WAVE   •   CO-OP REVIVE":"1–4 TÀU   •   10 ĐỢT   •   90 GIÂY MỖI ĐỢT   •   HỒI SINH",
	"HELIX WARDEN   •   3 PHASES   •   180 SECONDS   •   1–4 ALLIES":"HELIX WARDEN   •   3 GIAI ĐOẠN   •   180 GIÂY   •   1–4 TÀU",
	"Hold turn to steer     •     Double-tap to dash     •     Tap fire to shoot":"Giữ để xoay     •     Nhấn đúp để lướt     •     Nhấn bắn để khai hỏa"
}
const PARTS := {"KEYBOARD":"BÀN PHÍM","EMPTY":"TRỐNG","DUMMY":"BIA","MAP ":"SÂN ","MAP:":"SÂN:",
	"EVENTS":"SỰ KIỆN","STRONG":"MẠNH","MILD":"NHẸ","OFF":"TẮT"," ON":" BẬT",
	"EASY":"DỄ","NORMAL":"VỪA","HARD":"KHÓ","TEAM ":"ĐỘI "," WINS":" THẮNG","PILOT":"LÁI",
	"AMMO":"ĐẠN","DASH":"LƯỚT","READY":"SẴN SÀNG","PHASE ":"PHA ","WAVE ":"ĐỢT ","FOES ":"ĐỊCH ",
	"Hold ":"Giữ ","Double-tap ":"Nhấn đúp ","Tap ":"Nhấn "}

static func label(value: String) -> String:
	if TranslationServer.get_locale().get_slice("_",0)!="vi": return value
	if VI.has(value): return VI[value]
	if value.ends_with("?") and VI.has(value.trim_suffix("?")): return VI[value.trim_suffix("?")]+"?"
	var result := value
	for fragment in PARTS:
		if result.contains(fragment): result=result.replace(fragment,PARTS[fragment])
	return result
