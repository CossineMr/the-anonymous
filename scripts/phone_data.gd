class_name PhoneData
extends RefCounted

## Nội dung tĩnh của các ứng dụng trong điện thoại: bài đăng mạng xã hội và
## thực đơn của app đồ ăn. Đọc một lần rồi dùng lại.

const DATA_PATH := "res://data/phone.json"

## Đầu mã của hàng hoá đặt qua ứng dụng đồ ăn.
const GOODS_PREFIX := "food:"

static var _data: Dictionary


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


## Ứng dụng FLOW: tên và phần đuôi tài khoản. Hai mục của nó không nằm ở đây —
## thư của mục INBOX do Inbox bốc ra cho từng người, còn bài của mục BUBBLE thì
## do chính người chơi viết trong lúc chơi, giữ ở Game.feed.
static func flow() -> Dictionary:
	return data().get("flow", {})


static func food() -> Dictionary:
	return data().get("food", {})


## Mã của món thứ `index` trong thực đơn. Mã dựng từ vị trí trong tệp dữ liệu
## nên máy nào đọc cũng ra cùng một món, gửi qua mạng cũng chỉ tốn một chuỗi.
static func goods_id(index: int) -> String:
	return "%s%d" % [GOODS_PREFIX, index]


## Món hàng theo mã, dạng đã gọn lại để bỏ vào túi: chỉ còn tên, giá và tác
## dụng. Mã lạ thì trả về rỗng.
static func goods(item_id: String) -> Dictionary:
	if not item_id.begins_with(GOODS_PREFIX):
		return {}
	var menu: Array = food().get("menu", [])
	var index := int(item_id.trim_prefix(GOODS_PREFIX))
	if index < 0 or index >= menu.size():
		return {}
	var dish: Dictionary = menu[index]
	return {
		"id": item_id,
		"name": dish.get("name", ""),
		"shop": dish.get("shop", ""),
		"price": int(dish.get("price", 0)),
		"hunger": int(dish.get("hunger", 0)),
		"thirst": int(dish.get("thirst", 0)),
	}


## Khung thẻ dùng chung cho mọi danh sách trong điện thoại.
static func card_style(fill: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(10)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


## Một dòng chữ trong thẻ. Gom về một chỗ để mọi ứng dụng cùng cỡ chữ, cùng màu.
static func line(text: String, color: Color, font_size: int, wrap: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", font_size)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


## Vùng cuộn chiếm hết phần màn hình còn lại, bên trong là một cột thẻ.
static func scroll_column(separation: int = 8) -> Array:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", separation)
	scroll.add_child(column)
	return [scroll, column]
