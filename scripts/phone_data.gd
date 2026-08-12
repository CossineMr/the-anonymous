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


## Đầu mã của món do quán ăn đăng lên. Món của quán không nằm trong tệp dữ liệu
## mà do người chơi làm nhân viên quán tự dựng, nên mã của nó mang thẳng id món.
const SHOP_PREFIX := "shop:"

## Đầu mã của món Fast Food. Hai mươi món ấy cố định, nhưng cũng đi qua tay một
## người chơi — nhân viên Fast Food — nên phải phân biệt được với hàng thường.
const FAST_PREFIX := "fast:"

## Đầu mã của đồ uống quán nước vỉa hè và quán cà phê. Hai chỗ này có thực đơn
## chính thức của riêng mình, app đọc thẳng từ đó chứ không chép lại.
const TEA_PREFIX := "tea:"
const CAFE_PREFIX := "cafe:"


static func shop_goods_id(dish_id: String) -> String:
	return "%s%s" % [SHOP_PREFIX, dish_id]


static func fast_goods_id(dish_id: String) -> String:
	return "%s%s" % [FAST_PREFIX, dish_id]


## Mã món ăn của quán nằm trong một mã hàng hoá, rỗng nếu đây là hàng của mấy
## hàng quán cố định chứ không phải của quán ăn.
static func dish_of(goods_id: String) -> String:
	return goods_id.trim_prefix(SHOP_PREFIX) if goods_id.begins_with(SHOP_PREFIX) else ""


## Mã món Fast Food nằm trong một mã hàng hoá, rỗng nếu không phải.
static func fast_dish_of(goods_id: String) -> String:
	return goods_id.trim_prefix(FAST_PREFIX) if goods_id.begins_with(FAST_PREFIX) else ""


## Mã đồ uống quán cà phê nằm trong một mã hàng hoá, rỗng nếu không phải.
static func cafe_drink_of(goods_id: String) -> String:
	return goods_id.trim_prefix(CAFE_PREFIX) if goods_id.begins_with(CAFE_PREFIX) else ""


## Mã đồ uống quán nước nằm trong một mã hàng hoá, rỗng nếu không phải.
static func tea_drink_of(goods_id: String) -> String:
	return goods_id.trim_prefix(TEA_PREFIX) if goods_id.begins_with(TEA_PREFIX) else ""


## Đầu mã của một đơn hàng thật đi qua quầy cà phê / quán nước, để phân biệt với
## đơn quán ăn ("od…") và dòng Fast Food ("fl…") khi đối chiếu món giao sai.
const CAFE_ORDER_PREFIX := "cf"
const TEA_ORDER_PREFIX := "ts"

## Đầu mã của một DÒNG giao hàng Fast Food, xem `GameState._queue_delivery()`.
const FAST_LINE_PREFIX := "fl"


## Tên món/đồ uống tra đúng bảng dữ liệu của quán bán nó, theo đầu mã của đơn
## hàng — dùng để đối chiếu "bạn đặt gì" khi món giao tới không khớp đơn.
static func ordered_name(order_id: String, dish_id: String) -> String:
	if order_id.begins_with(FAST_LINE_PREFIX):
		return FastfoodEvent.dish_name(dish_id)
	if order_id.begins_with(CAFE_ORDER_PREFIX):
		return CafeEvent.drink_name(dish_id)
	if order_id.begins_with(TEA_ORDER_PREFIX):
		return TeaStallEvent.drink_name(dish_id)
	return RestaurantEvent.dish_name(dish_id)


## Giỏ hàng chỉ nhận chừng này MÓN KHÁC NHAU của một công trình mỗi lượt, 0
## nghĩa là không giới hạn. Khớp với luật của quầy nơi đó: quán ăn và quán cà
## phê mỗi đơn chỉ một món nên giỏ cũng chỉ giữ một; quán nước cho tới hai món,
## mỗi món ra một thẻ đơn riêng; Fast Food không giới hạn số món khác nhau.
static func cart_limit(place: String) -> int:
	if place == RestaurantEvent.BUILDING_ID or place == CafeEvent.BUILDING_ID:
		return 1
	if place == TeaStallEvent.BUILDING_ID:
		return 2
	return 0


## Tên quán hiện trên Ngon Go cho những món do quán ăn đăng.
static func shop_name() -> String:
	return Catalog.shared().building_name(RestaurantEvent.BUILDING_ID)


static func fast_shop_name() -> String:
	return Catalog.shared().building_name(FastfoodEvent.BUILDING_ID)


## Thực đơn của ứng dụng, chia theo CÔNG TRÌNH bán hàng.
##
## Mỗi mục: { id, name, ready, note, items }. `ready` nói công trình ấy đã có gian
## bếp thật trong game hay chưa — mới chỉ Quán ăn là có, và menu của nó do chính
## người chơi làm nhân viên quán đăng lên nên không nằm trong tệp dữ liệu.
static func sections() -> Array:
	var catalog := Catalog.shared()
	var out: Array = []
	for place: String in food().get("sections", []):
		var items: Array = []
		if place == RestaurantEvent.BUILDING_ID:
			for dish_id: String in Game.shop_menu():
				var entry := RestaurantEvent.dish(dish_id)
				if entry.is_empty():
					continue
				items.append({
					"id": shop_goods_id(dish_id),
					"name": entry.get("name", ""),
					"shop": shop_name(),
					"price": int(entry.get("price", 0)),
					"hunger": int(entry.get("hunger", 0)),
					"thirst": int(entry.get("thirst", 0)),
					"note": "Món đang treo trên menu của quán trong lượt này.",
				})
		elif place == FastfoodEvent.BUILDING_ID:
			for entry: Dictionary in FastfoodEvent.dishes():
				items.append({
					"id": fast_goods_id(entry.get("id", "")),
					"name": entry.get("name", ""),
					"shop": fast_shop_name(),
					"price": int(entry.get("price", 0)),
					"hunger": int(entry.get("hunger", 0)),
					"thirst": int(entry.get("thirst", 0)),
					"note": "Nhân viên tại quầy sẽ đóng gói đơn của bạn ở lượt sau.",
				})
		elif place == TeaStallEvent.BUILDING_ID:
			for entry: Dictionary in TeaStallEvent.drinks():
				items.append({
					"id": "%s%s" % [TEA_PREFIX, entry.get("id", "")],
					"name": entry.get("name", ""),
					"shop": catalog.building_name(place),
					"price": int(entry.get("price", 0)),
					"hunger": int(entry.get("hunger", 0)),
					"thirst": int(entry.get("thirst", 0)),
					"note": String(entry.get("group", "")),
				})
		elif place == CafeEvent.BUILDING_ID:
			for entry: Dictionary in CafeEvent.drinks():
				items.append({
					"id": "%s%s" % [CAFE_PREFIX, entry.get("id", "")],
					"name": entry.get("name", ""),
					"shop": catalog.building_name(place),
					"price": int(entry.get("price", 0)),
					"hunger": int(entry.get("hunger", 0)),
					"thirst": int(entry.get("thirst", 0)),
					"note": "",
				})
		else:
			var menu: Array = food().get("menu", [])
			for i in menu.size():
				var dish: Dictionary = menu[i]
				if dish.get("place", "") != place:
					continue
				items.append({
					"id": goods_id(i),
					"name": dish.get("name", ""),
					"shop": dish.get("shop", ""),
					"price": int(dish.get("price", 0)),
					"hunger": int(dish.get("hunger", 0)),
					"thirst": int(dish.get("thirst", 0)),
					"note": dish.get("note", ""),
				})
		var ready := place == RestaurantEvent.BUILDING_ID \
			or place == FastfoodEvent.BUILDING_ID \
			or place == TeaStallEvent.BUILDING_ID \
			or place == CafeEvent.BUILDING_ID
		var note := ""
		if not ready:
			note = String(food().get("pending_note", ""))
		out.append({
			"id": place,
			"name": catalog.building_name(place),
			"ready": ready,
			"note": note,
			"items": items,
		})
	return out


## Công trình mà một món hàng thuộc về.
static func place_of(goods_id_: String) -> String:
	if goods_id_.begins_with(SHOP_PREFIX):
		return RestaurantEvent.BUILDING_ID
	if goods_id_.begins_with(FAST_PREFIX):
		return FastfoodEvent.BUILDING_ID
	if goods_id_.begins_with(TEA_PREFIX):
		return TeaStallEvent.BUILDING_ID
	if goods_id_.begins_with(CAFE_PREFIX):
		return CafeEvent.BUILDING_ID
	if not goods_id_.begins_with(GOODS_PREFIX):
		return ""
	var menu: Array = food().get("menu", [])
	var index := int(goods_id_.trim_prefix(GOODS_PREFIX))
	return menu[index].get("place", "") if index >= 0 and index < menu.size() else ""


## Toàn bộ thực đơn gộp lại thành một dải, khi bên gọi không cần chia mục.
static func listing() -> Array:
	var out: Array = []
	for section: Dictionary in sections():
		out.append_array(section.get("items", []))
	return out


## Món hàng theo mã, dạng đã gọn lại để bỏ vào túi: chỉ còn tên, giá và tác
## dụng. Mã lạ thì trả về rỗng.
static func goods(item_id: String) -> Dictionary:
	if item_id.begins_with(TEA_PREFIX):
		var sip := TeaStallEvent.drink(item_id.trim_prefix(TEA_PREFIX))
		if sip.is_empty():
			return {}
		return {
			"id": item_id,
			"name": sip.get("name", ""),
			"shop": Catalog.shared().building_name(TeaStallEvent.BUILDING_ID),
			"price": int(sip.get("price", 0)),
			"hunger": int(sip.get("hunger", 0)),
			"thirst": int(sip.get("thirst", 0)),
		}
	if item_id.begins_with(CAFE_PREFIX):
		var cup := CafeEvent.drink(item_id.trim_prefix(CAFE_PREFIX))
		if cup.is_empty():
			return {}
		return {
			"id": item_id,
			"name": cup.get("name", ""),
			"shop": Catalog.shared().building_name(CafeEvent.BUILDING_ID),
			"price": int(cup.get("price", 0)),
			"hunger": int(cup.get("hunger", 0)),
			"thirst": int(cup.get("thirst", 0)),
		}
	if item_id.begins_with(FAST_PREFIX):
		var fast := FastfoodEvent.dish(item_id.trim_prefix(FAST_PREFIX))
		if fast.is_empty():
			return {}
		return {
			"id": item_id,
			"name": fast.get("name", ""),
			"shop": fast_shop_name(),
			"price": int(fast.get("price", 0)),
			"hunger": int(fast.get("hunger", 0)),
			"thirst": int(fast.get("thirst", 0)),
		}
	if item_id.begins_with(SHOP_PREFIX):
		var entry := RestaurantEvent.dish(item_id.trim_prefix(SHOP_PREFIX))
		if entry.is_empty():
			return {}
		return {
			"id": item_id,
			"name": entry.get("name", ""),
			"shop": shop_name(),
			"price": int(entry.get("price", 0)),
			"hunger": int(entry.get("hunger", 0)),
			"thirst": int(entry.get("thirst", 0)),
		}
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


## Một dòng tác dụng của món ăn lên thanh đói hoặc thanh khát.
##
## Số dương là hạ thanh ấy xuống, số âm là đẩy nó lên — món mặn hạ đói nhưng lại
## làm khát thêm, và người chơi phải đọc được điều đó trước khi đặt món.
static func vital_note(label: String, amount: int) -> String:
	return "%s %s%d" % [label, "−" if amount > 0 else "+", absi(amount)]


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
	label.text = I18n.text(text)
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
