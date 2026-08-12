class_name Statuses
extends RefCounted

## Danh mục trạng thái bất lợi: tên, mức độ, số lượt nằm viện, phí điều trị, và
## cái hạn mà trạng thái bắt đầu ăn vào điểm mạng.
##
## Nhân vật chỉ giữ MÃ trạng thái trong `Player.statuses`; mọi chữ nghĩa và con số
## đi kèm thì tra ở đây. Nhờ vậy đổi tên hay đổi phí là sửa dữ liệu, không phải
## lần theo mã.

const DATA_PATH := "res://data/statuses.json"

## Màu để lúc nào cũng nhận ra một mức độ lạ giữa bảng — dữ liệu ghi sai tên mức
## thì dòng ấy hiện màu này chứ không lặng lẽ giống hệt những dòng còn lại.
const UNKNOWN_LEVEL_COLOR := "#9aa0aa"

static var _data: Dictionary
static var _table: Dictionary


static func data() -> Dictionary:
	if _data.is_empty():
		var text := FileAccess.get_file_as_string(DATA_PATH)
		if text.is_empty():
			push_error("Không đọc được %s (mã lỗi %d)" % [DATA_PATH, FileAccess.get_open_error()])
			return {}
		var parsed: Variant = JSON.parse_string(text)
		if typeof(parsed) != TYPE_DICTIONARY:
			push_error("Nội dung %s không phải một đối tượng JSON hợp lệ" % DATA_PATH)
			return {}
		_data = parsed
	return _data


static func all() -> Array:
	return data().get("list", [])


static func entry(status_id: String) -> Dictionary:
	if _table.is_empty():
		for item: Dictionary in all():
			_table[item.get("id", "")] = item
	return _table.get(status_id, {})


static func exists(status_id: String) -> bool:
	return not entry(status_id).is_empty()


## Tên hiển thị. Mã lạ thì trả về chính cái mã, để thiếu sót lộ ra trên màn hình
## chứ không lặng lẽ mất tiêu.
static func name_of(status_id: String) -> String:
	return entry(status_id).get("name", status_id)


static func level_of(status_id: String) -> String:
	return entry(status_id).get("level", "")


## Mã nhóm nguyên nhân: "tai_nan", "benh_dich" hoặc "xui_xeo".
static func category_of(status_id: String) -> String:
	return entry(status_id).get("category", "")


## Tên hiển thị của một nhóm nguyên nhân. Mã lạ thì trả về chính cái mã.
static func category_name(category_id: String) -> String:
	return data().get("categories", {}).get(category_id, category_id)


## Trạng thái này cần nằm viện mấy lượt.
static func turns_of(status_id: String) -> int:
	return int(entry(status_id).get("turns", 1))


static func fee_of(status_id: String) -> int:
	return int(entry(status_id).get("fee", 0))


## Còn cầm cự được mấy lượt trước khi trạng thái này bắt đầu ăn vào điểm mạng.
## Càng nghiêm trọng thì con số càng nhỏ — đó là quỹ thời gian để tới Bệnh viện.
static func grace_of(status_id: String) -> int:
	return int(entry(status_id).get("grace", 0))


## Hết hạn mà chưa chữa thì mất bấy nhiêu điểm mạng — luôn là bội số nguyên của
## một trái tim (`Player.HEART`), không còn phần lẻ.
static func damage_of(status_id: String) -> int:
	return int(entry(status_id).get("damage", 0))


## Hết hạn mà chưa chữa thì mất bấy nhiêu trái tim NGUYÊN.
static func hearts_of(status_id: String) -> int:
	return damage_of(status_id) / Player.HEART


## Mỗi lượt còn mang trạng thái này mà chưa tới Bệnh viện thì đói và khát cùng
## tăng thêm bấy nhiêu điểm — tách biệt với chuyện mất tim lúc hết hạn (grace/
## damage), đây là cái giá phải trả từng lượt trong lúc chờ hạn đó tới.
static func tick_of(status_id: String) -> int:
	return int(entry(status_id).get("tick", 0))


## Màu của một mức độ, để giao diện nói được "nặng tới đâu" mà không cần đọc chữ.
static func level_color(level: String) -> String:
	return data().get("levels", {}).get(level, UNKNOWN_LEVEL_COLOR)


static func color_of(status_id: String) -> String:
	return level_color(level_of(status_id))


## Tên của cả mớ trạng thái đang mang, ghép thành một dòng đọc được.
static func names(list: Array) -> String:
	var out: PackedStringArray = []
	for id: String in list:
		out.append(name_of(id))
	return ", ".join(out)


## Chữa cả mớ này mất bao nhiêu lượt.
##
## KHÔNG cộng dồn: bệnh viện xử lý đồng thời, nên mất đúng bằng trạng thái lâu
## nhất. Dính hai thứ trong cùng một biến cố thì không vì thế mà bị phạt gấp đôi.
static func treat_turns(list: Array) -> int:
	var most := 0
	for id: String in list:
		most = maxi(most, turns_of(id))
	return most


## Lời cảnh báo của một trạng thái: còn mấy lượt nữa, và không kịp thì mất gì.
##
## Người chơi phải đọc ra được mức nguy hiểm mà không phải tự nhẩm, nên câu này
## nói đủ ba điều — mức độ nằm ở màu chữ, hạn và hậu quả nằm ở đây.
static func deadline_text(status_id: String, left: int) -> String:
	var harm := hearts_of(status_id)
	if harm <= 0:
		return ""
	return "còn %d lượt để điều trị, không kịp thì mất %d♥" % [maxi(left, 0), harm]


## Bảng cảnh báo của cả mớ trạng thái đang mang: tên, mức độ, màu của mức độ,
## hạn còn lại và mất bao nhiêu điểm mạng nếu không kịp. Cái gấp nhất xếp lên đầu.
##
## Người chơi phải thấy đủ ba điều — nặng tới đâu, còn mấy lượt, mất bao nhiêu —
## chứ không được ngồi tự nhẩm, nên chỗ tính nằm ở đây một lần cho cả giao diện,
## bệnh án ở Bệnh viện lẫn lời dẫn văn bản.
static func alerts(list: Array, clock: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in list:
		var left := int(clock.get(id, grace_of(id)))
		out.append({
			"id": id,
			"name": name_of(id),
			"level": level_of(id),
			"color": color_of(id),
			"left": left,
			"damage": damage_of(id),
			"hearts": hearts_of(id),
			"text": deadline_text(id, left),
		})
	# Hạn ngắn nhất lên đầu; cùng hạn thì cái ăn nhiều điểm mạng hơn đứng trước.
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["left"]) != int(b["left"]):
			return int(a["left"]) < int(b["left"])
		return int(a["damage"]) > int(b["damage"]))
	return out


## Chữa cả mớ này tốn bao nhiêu tiền.
##
## Phí thì CÓ cộng, khác với thời gian: bệnh viện chữa từng thứ một, mỗi thứ một
## khoản. Nằm cùng một đợt chỉ tiết kiệm được thời gian, không tiết kiệm tiền.
static func treat_fee(list: Array) -> int:
	var total := 0
	for id: String in list:
		total += fee_of(id)
	return total
