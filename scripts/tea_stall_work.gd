class_name TeaStallWork
extends Control

## Màn hình đứng quầy của Nhân viên quán nước, thay hẳn chỗ bàn ô trong lúc còn
## hợp đồng với quán.
##
## Bảy khu, xếp đúng như tài liệu thiết kế:
##
##   ┌────────┬───────────────────────────┬──────────┐
##   │        │  2 PHA │ 3 VẮT │ 4 XAY │ 5 ÉP        │
##   │ 1 KỆ   ├───────────────────────────┤  7 ĐƠN   │
##   │ NGUYÊN │          6  LY            │  CỦA     │
##   │ LIỆU   ├───────────────────────────┤  KHÁCH   │
##   │        │        CÔNG THỨC          │          │
##   └────────┴───────────────────────────┴──────────┘
##
## Một ly đi qua HAI CHẶNG, đúng danh sách công thức trong TEA_STALL.txt:
##
##   chọn thẻ đơn ở khu 7 → công thức của món ấy mở ra ở khung dưới, và nguyên
##   liệu của nó sáng lên ở khu 1 đúng màu của đơn → kéo nguyên liệu vào đúng ô
##   thao tác (2, 3, 4 hoặc 5) → đủ công thức thì ô ấy ra THÀNH PHẨM → kéo thành
##   phẩm xuống khu 6, thêm nguyên liệu sống nếu công thức cần → đủ chỗ ấy trong
##   ly là thành món → kéo ly vào đúng thẻ đơn ở khu 7.
##
## Màu chỉ để đỡ mắt người chơi, không thay công thức: kéo ly vào nhầm thẻ thì
## quán không nhận, dù màu có trùng hay không.
##
## CHUỘT TRÁI DÀNH HẲN CHO VIỆC KÉO. Đổ bỏ một ô thao tác hay đổ ly đi làm lại thì
## bấm CHUỘT PHẢI. Trước đây bấm trái là đổ bỏ, mà nhấn giữ chuột trái cũng chính
## là động tác bắt đầu kéo — nên vừa chạm vào thành phẩm là nó biến mất trước khi
## kịp kéo đi đâu.
##
## Màn hình này không tự ghi gì vào nhân vật; xong lượt thì gói lại thành một bản
## báo cáo rồi bắn `shift_reported`.

signal shift_reported(report: Dictionary)
signal changed()

## Mọi tên đồ uống và số tiền trên màn này đi qua `Readout` dưới cái tên ấy, để cơ
## chế COS về sau chỉ tay được vào đúng một ô chữ của đúng màn hình này.
const SCOPE := Readout.SCOPE_TEA_STALL

const BG := Color("#12141a")
const PANEL := Color("#1b1f28")
const PANEL_LINE := Color("#333744")
const CARD := Color("#222735")
const TEXT := Color("#e6eaf2")
const MUTED := Color("#989daa")
const ACCENT := Color("#f0c674")
const GOOD := Color("#7fc97f")
const BAD := Color("#e0574f")

const FONT_TITLE := 15
const FONT_BODY := 14
const FONT_NOTE := 12

const PANTRY_WIDTH := 240.0
const ORDER_WIDTH := 300.0
const STATION_HEIGHT := 190.0

var player: Player

## Hàng đơn của lượt này, đúng mảng mà bàn đấu đang giữ.
var orders: Array = []

## Thẻ đơn đang làm dở, rỗng nếu chưa chọn đơn nào.
var current: String = ""

## Nguyên liệu đang nằm trong từng ô thao tác: mã ô -> mảng mã nguyên liệu.
var bags: Dictionary = {}

## Thành phẩm đã ra ở từng ô thao tác: mã ô -> mã thành phẩm.
var made: Dictionary = {}

## Những thứ đang nằm trong ly ở khu 6, gồm cả thành phẩm lẫn nguyên liệu sống.
var cup: Array[String] = []

## Ly đã mang tới từng thẻ đơn: mã đơn -> mã đồ uống.
var served: Dictionary = {}

var reported: bool = false
var overtime: bool = false
var overtime_left: float = 0.0

var _pantry_box: VBoxContainer
var _station_row: HBoxContainer
var _cup_slot: CupSlot
var _cup_note: Label
var _recipe_box: VBoxContainer
var _order_box: VBoxContainer
var _clock: Label
var _flash: Label
var _flash_timer: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build()


func begin(player_: Player, orders_: Array) -> void:
	player = player_
	orders = orders_
	current = ""
	bags.clear()
	made.clear()
	cup.clear()
	served.clear()
	reported = false
	overtime = false
	overtime_left = 0.0
	visible = true
	refresh()


## Còn mấy khách chưa có nước.
func pending_orders() -> int:
	var left := 0
	for order: Dictionary in orders:
		if not served.has(order.get("id", "")):
			left += 1
	return left


func is_done() -> bool:
	return pending_orders() == 0


func report() -> Dictionary:
	return {
		"served": served.duplicate(),
		"left": pending_orders(),
	}


func start_overtime() -> void:
	if reported or is_done():
		return
	overtime = true
	overtime_left = TeaStallEvent.overtime_seconds()
	_flash_note(TeaStallEvent.say("overtime_note") % int(overtime_left), ACCENT)
	refresh()


func finish() -> void:
	if reported:
		return
	reported = true
	shift_reported.emit(report())


func _process(delta: float) -> void:
	if not visible:
		return
	if _flash_timer > 0.0:
		_flash_timer = maxf(_flash_timer - delta, 0.0)
		if _flash_timer <= 0.0 and is_instance_valid(_flash):
			_flash.text = ""
	if overtime and not reported:
		overtime_left = maxf(overtime_left - delta, 0.0)
		_refresh_clock()
		if overtime_left <= 0.0:
			finish()


# --- Dựng khung -------------------------------------------------------------

func _build() -> void:
	var back := ColorRect.new()
	back.color = BG
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_%s" % side, 12)
	add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)
	column.add_child(_head())

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)

	body.add_child(_pantry())
	body.add_child(_bench())
	body.add_child(_orders())


func _head() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)

	var title := Label.new()
	title.text = tr("QUẦY PHA CHẾ")
	title.add_theme_font_size_override("font_size", FONT_TITLE)
	title.add_theme_color_override("font_color", ACCENT)
	row.add_child(title)

	_flash = Label.new()
	_flash.add_theme_font_size_override("font_size", FONT_NOTE)
	_flash.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_flash)

	_clock = Label.new()
	_clock.add_theme_font_size_override("font_size", FONT_BODY)
	_clock.add_theme_color_override("font_color", MUTED)
	row.add_child(_clock)
	return row


## Khu 1 — kệ nguyên liệu.
func _pantry() -> PanelContainer:
	var panel := _frame()
	panel.custom_minimum_size = Vector2(PANTRY_WIDTH, 0.0)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	column.add_child(_zone_title(TeaStallEvent.zone_title("pantry")))
	column.add_child(_note(TeaStallEvent.say("pantry_hint")))

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)

	_pantry_box = VBoxContainer.new()
	_pantry_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pantry_box.add_theme_constant_override("separation", 5)
	scroll.add_child(_pantry_box)
	return panel


## Khu 2, 3, 4, 5 ở trên và khu 6 ở dưới.
func _bench() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var top := _frame()
	top.custom_minimum_size = Vector2(0.0, STATION_HEIGHT)
	var top_box := VBoxContainer.new()
	top_box.add_theme_constant_override("separation", 6)
	top.add_child(top_box)
	top_box.add_child(_zone_title(tr("Ô THAO TÁC")))

	_station_row = HBoxContainer.new()
	_station_row.add_theme_constant_override("separation", 8)
	_station_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top_box.add_child(_station_row)
	for entry: Dictionary in TeaStallEvent.stations():
		var station := StationBox.new(entry.get("id", ""))
		station.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		station.dropped.connect(_on_station_drop)
		station.cleared.connect(_on_station_clear)
		_station_row.add_child(station)
	column.add_child(top)

	var bottom := _frame()
	var bottom_box := VBoxContainer.new()
	bottom_box.add_theme_constant_override("separation", 6)
	bottom.add_child(bottom_box)
	bottom_box.add_child(_zone_title(TeaStallEvent.zone_title("cup")))

	_cup_slot = CupSlot.new()
	_cup_slot.dropped.connect(_on_cup_drop)
	_cup_slot.emptied.connect(_on_cup_clear)
	bottom_box.add_child(_cup_slot)

	_cup_note = Label.new()
	_cup_note.add_theme_font_size_override("font_size", FONT_NOTE)
	_cup_note.add_theme_color_override("font_color", MUTED)
	_cup_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bottom_box.add_child(_cup_note)
	column.add_child(bottom)

	# Khung công thức nằm dưới cùng. Mười ba món mà món nào cũng hai chặng thì
	# không ai nhớ nổi — đây là chỗ tra, và cũng là chỗ thay hẳn cho lối gợi ý cũ
	# vốn chỉ có mấy chấm màu trên kệ mà không nói cách làm.
	var book := _frame()
	book.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var book_col := VBoxContainer.new()
	book_col.add_theme_constant_override("separation", 6)
	book.add_child(book_col)
	book_col.add_child(_zone_title(TeaStallEvent.zone_title("recipe")))

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	book_col.add_child(scroll)
	_recipe_box = VBoxContainer.new()
	_recipe_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_recipe_box.add_theme_constant_override("separation", 3)
	scroll.add_child(_recipe_box)
	column.add_child(book)
	return column


## Khu 7 — thẻ đơn của khách.
func _orders() -> PanelContainer:
	var panel := _frame()
	panel.custom_minimum_size = Vector2(ORDER_WIDTH, 0.0)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	column.add_child(_zone_title(TeaStallEvent.zone_title("order")))

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)

	_order_box = VBoxContainer.new()
	_order_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_order_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_order_box)
	return panel


func _frame() -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.border_color = PANEL_LINE
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	for side: String in ["left", "right", "top", "bottom"]:
		style.set("content_margin_%s" % side, 10.0)
	panel.add_theme_stylebox_override("panel", style)
	return panel


func _zone_title(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", FONT_NOTE)
	label.add_theme_color_override("font_color", ACCENT)
	return label


func _note(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", FONT_NOTE)
	label.add_theme_color_override("font_color", MUTED)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


# --- Vẽ lại theo trạng thái -------------------------------------------------

func refresh() -> void:
	_refresh_pantry()
	_refresh_stations()
	_refresh_cup()
	_refresh_recipe()
	_refresh_orders()
	_refresh_clock()
	changed.emit()


## Khung công thức: đang làm đơn nào thì mở đúng công thức của món ấy, chưa chọn
## đơn nào thì trải hết mười ba món ra cho người chơi đọc trước.
func _refresh_recipe() -> void:
	for child in _recipe_box.get_children():
		_recipe_box.remove_child(child)
		child.queue_free()

	if not current.is_empty():
		var order := _order(current)
		var drink: String = order.get("drink", "")
		if not drink.is_empty():
			var head := Label.new()
			head.text = Readout.name_of(SCOPE, current, TeaStallEvent.drink_name(drink))
			head.add_theme_font_size_override("font_size", FONT_BODY)
			head.add_theme_color_override("font_color", _live_color())
			_recipe_box.add_child(head)
			for line: String in TeaStallEvent.recipe_lines(drink):
				_recipe_box.add_child(_step(line, TEXT))
			return

	_recipe_box.add_child(_note(TeaStallEvent.say("recipe_hint")))
	_recipe_box.add_child(_note(TeaStallEvent.say("recipe_all") % TeaStallEvent.drinks().size()))
	for entry: Dictionary in TeaStallEvent.drinks():
		var name_line := Label.new()
		name_line.text = entry.get("name", "")
		name_line.add_theme_font_size_override("font_size", FONT_NOTE)
		name_line.add_theme_color_override("font_color", ACCENT)
		_recipe_box.add_child(name_line)
		for line: String in TeaStallEvent.recipe_lines(entry.get("id", "")):
			_recipe_box.add_child(_step(line, MUTED))


## Một dòng của công thức, thụt vào cho dễ đọc.
func _step(text: String, tint: Color) -> Label:
	var label := Label.new()
	label.text = "   %s" % text
	label.add_theme_font_size_override("font_size", FONT_NOTE)
	label.add_theme_color_override("font_color", tint)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


## Nguyên liệu nào đang được đơn nào cần: mã nguyên liệu -> mảng màu. Tính cả
## nguyên liệu nằm sâu trong thành phẩm, vì người chơi phải lấy chúng từ kệ.
func _wanted_marks() -> Dictionary:
	var marks: Dictionary = {}
	for order: Dictionary in orders:
		var id: String = order.get("id", "")
		if served.has(id):
			continue
		var tint := String(order.get("color", "#e0b84f"))
		for item: String in TeaStallEvent.raw_needs(order.get("drink", "")):
			if not marks.has(item):
				marks[item] = []
			var list: Array = marks[item]
			if not list.has(tint):
				list.append(tint)
	return marks


func _refresh_pantry() -> void:
	for child in _pantry_box.get_children():
		_pantry_box.remove_child(child)
		child.queue_free()
	var marks := _wanted_marks()
	# Nguyên liệu của đơn đang làm được tô đậm; mấy đơn kia chỉ để lại một chấm
	# nhỏ, đúng như thiết kế dặn — nhiều đơn cần cùng một thứ thì nhiều chấm, chứ
	# không phủ nhiều màu lên cả nguyên liệu.
	#
	# Phần tô đậm bắt theo ĐƠN đang chọn chứ không theo màu của nó: quầy không có
	# trần đơn mà chỉ có năm màu, nên hàng đợi dài là có hai đơn trùng màu. Bắt
	# theo màu thì nguyên liệu của cái đơn kia cũng sáng lên oan.
	var live := ""
	var wanted: Array = []
	if not current.is_empty():
		var order := _order(current)
		if not order.is_empty():
			live = String(order.get("color", ""))
			wanted = TeaStallEvent.raw_needs(order.get("drink", ""))
	for entry: Dictionary in TeaStallEvent.ingredients():
		var item_id: String = entry.get("id", "")
		var chip := ItemChip.new(item_id)
		chip.marks = marks.get(item_id, [])
		chip.live = live
		chip.wanted = wanted.has(item_id)
		_pantry_box.add_child(chip)


func _refresh_stations() -> void:
	# Ô nào của đơn đang làm thì ăn màu của đơn ấy. Một món có thể phải chạy hai ô
	# khác nhau — Trà tắc vừa PHA vừa VẮT — nên chỗ này hỏi cả công thức chứ không
	# hỏi một ô duy nhất như bản trước.
	var live: Array = []
	if not current.is_empty():
		live = _stations_of(_order(current).get("drink", ""))
	for child in _station_row.get_children():
		var station := child as StationBox
		if station == null:
			continue
		station.items = bags.get(station.station_id, [])
		station.product = String(made.get(station.station_id, ""))
		station.tint = _live_color() if live.has(station.station_id) else PANEL_LINE
		station.queue_redraw()


## Những ô thao tác mà công thức của món này phải chạy qua.
func _stations_of(drink_id: String) -> Array:
	var out: Array = []
	for item: String in TeaStallEvent.drink_cup(drink_id):
		var made_entry := TeaStallEvent.product(item)
		if made_entry.is_empty():
			continue
		var station: String = made_entry.get("station", "")
		if not out.has(station):
			out.append(station)
	return out


func _refresh_cup() -> void:
	_cup_slot.items = cup
	_cup_slot.drink = TeaStallEvent.cup_of(cup)
	_cup_slot.tint = _live_color()
	_cup_slot.queue_redraw()
	if cup.is_empty():
		_cup_note.text = TeaStallEvent.say("cup_idle")
	elif _cup_slot.drink.is_empty():
		var names: PackedStringArray = []
		for item: String in cup:
			names.append(TeaStallEvent.item_name(item))
		_cup_note.text = "%s  ·  %s" % [
			TeaStallEvent.say("cup_building") % ", ".join(names),
			TeaStallEvent.say("cup_unknown")]
	else:
		_cup_note.text = TeaStallEvent.say("cup_ready") % TeaStallEvent.drink_name(_cup_slot.drink)


func _refresh_orders() -> void:
	for child in _order_box.get_children():
		_order_box.remove_child(child)
		child.queue_free()
	if orders.is_empty():
		_order_box.add_child(_note(tr("Chưa có khách nào gọi nước.")))
		return
	for order: Dictionary in orders:
		var card := OrderCard.new(order)
		card.picked = order.get("id", "") == current
		card.done = served.has(order.get("id", ""))
		card.chosen.connect(_on_order_chosen)
		card.given.connect(_on_order_given)
		_order_box.add_child(card)


func _refresh_clock() -> void:
	if not is_instance_valid(_clock):
		return
	if overtime:
		_clock.text = tr("Làm bù: %0.1f giây") % overtime_left
		_clock.add_theme_color_override("font_color", BAD)
		return
	_clock.text = tr("Còn %d khách chờ") % pending_orders()
	_clock.add_theme_color_override("font_color", MUTED)


func _live_color() -> Color:
	if current.is_empty():
		return ACCENT
	var order := _order(current)
	return Color(String(order.get("color", "#e0b84f"))) if not order.is_empty() else ACCENT


func _order(order_id: String) -> Dictionary:
	for order: Dictionary in orders:
		if order.get("id", "") == order_id:
			return order
	return {}


func _flash_note(text: String, tint: Color) -> void:
	if not is_instance_valid(_flash):
		return
	_flash.text = text
	_flash.add_theme_color_override("font_color", tint)
	_flash_timer = 2.6


# --- Người chơi thao tác ----------------------------------------------------

func _on_order_chosen(order_id: String) -> void:
	current = "" if current == order_id else order_id
	refresh()


## Kéo một nguyên liệu vào một ô thao tác.
func _on_station_drop(station_id: String, item_id: String) -> void:
	if reported:
		return
	if made.has(station_id):
		_flash_note(TeaStallEvent.say("station_ready"), ACCENT)
		return
	var bag: Array = (bags.get(station_id, []) as Array).duplicate()
	bag.append(item_id)
	bags[station_id] = bag
	# Đủ đúng một công thức của ô này thì thành phẩm ra ngay, không phải bấm gì.
	var product := TeaStallEvent.made_from(station_id, bag)
	if not product.is_empty():
		made[station_id] = product
		bags[station_id] = []
		_flash_note(TeaStallEvent.item_name(product), GOOD)
	refresh()


## Chuột phải vào một ô thao tác để đổ bỏ chỗ đang làm dở.
func _on_station_clear(station_id: String) -> void:
	if reported:
		return
	bags[station_id] = []
	made.erase(station_id)
	refresh()


## Thả một thứ vào ly: thành phẩm kéo từ ô thao tác xuống, hoặc nguyên liệu sống
## lấy thẳng từ kệ như đá, đường, nước lọc.
func _on_cup_drop(item_id: String, from_station: bool) -> void:
	if reported:
		return
	if from_station:
		if not made.has(item_id):
			return
		cup.append(String(made[item_id]))
		made.erase(item_id)
	else:
		cup.append(item_id)
	refresh()


func _on_cup_clear() -> void:
	if reported:
		return
	cup.clear()
	refresh()


## Kéo ly vào một thẻ đơn.
func _on_order_given(order_id: String, drink_id: String) -> void:
	if reported:
		return
	var order := _order(order_id)
	if order.is_empty() or served.has(order_id) or drink_id.is_empty():
		return
	if not TeaStallEvent.cup_matches(order, drink_id):
		# Giao nhầm thì quán không nhận: ly vẫn nằm trên tay người chơi.
		_flash_note(TeaStallEvent.say("order_mismatch"), BAD)
		return
	served[order_id] = drink_id
	cup.clear()
	if current == order_id:
		current = ""
	refresh()
	if is_done():
		finish()


# --- Khu 1: một nguyên liệu trên kệ -----------------------------------------

## Nguyên liệu kéo được. `marks` là màu của những đơn đang cần nó — nhiều đơn thì
## nhiều chấm nhỏ chứ không phủ nhiều màu lên cả thẻ.
class ItemChip extends Control:
	const HEIGHT := 34.0
	const DOT := 5.0

	var item_id: String
	var marks: Array = []

	## Màu của đơn đang làm, và nguyên liệu này có nằm trong công thức của đơn ấy
	## không. Hai thứ tách nhau ra vì hai đơn có thể trùng màu.
	var live: String = ""
	var wanted: bool = false

	func _init(item_id_: String) -> void:
		item_id = item_id_
		custom_minimum_size = Vector2(0.0, HEIGHT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		tooltip_text = TeaStallEvent.item_name(item_id)

	func _draw() -> void:
		var font := get_theme_default_font()
		var box := Rect2(Vector2.ZERO, size)
		var glow := wanted and not live.is_empty()
		draw_rect(box, Color("#222735"))
		draw_rect(box, Color(live) if glow else Color("#3a3f4c"), false, 2.0 if glow else 1.0)
		draw_string(font, Vector2(10.0, size.y * 0.66),
			TeaStallEvent.item_name(item_id),
			HORIZONTAL_ALIGNMENT_LEFT, size.x - 60.0, 13,
			Color("#e6eaf2") if glow else Color("#b9bec9"))
		# Chấm màu của những đơn đang cần nguyên liệu này, xếp từ phải sang.
		for i in marks.size():
			var at := Vector2(size.x - 12.0 - float(i) * (DOT * 2.0 + 3.0), size.y * 0.5)
			draw_circle(at, DOT, Color(String(marks[i])))

	func _get_drag_data(_at: Vector2) -> Variant:
		var ghost := Label.new()
		ghost.text = TeaStallEvent.item_name(item_id)
		ghost.add_theme_font_size_override("font_size", 13)
		ghost.add_theme_color_override("font_color", Color("#f0c674"))
		set_drag_preview(ghost)
		return {"tea_item": item_id}


# --- Khu 2, 3, 4, 5: một ô thao tác -----------------------------------------

## Ô thao tác: nhận nguyên liệu thả vào, đủ công thức thì ra thành phẩm, rồi
## chính thành phẩm ấy kéo được xuống khu LY.
##
## Đổ bỏ làm lại thì bấm CHUỘT PHẢI. Chuột trái phải để dành hẳn cho việc kéo:
## nhấn giữ chuột trái vừa là động tác bắt đầu kéo vừa là một cú bấm, nên ô này
## mà đổ bỏ theo chuột trái thì thành phẩm bốc hơi ngay lúc người chơi định nhấc
## nó lên — không tài nào kéo đi đâu được.
class StationBox extends Control:
	signal dropped(station_id: String, item_id: String)
	signal cleared(station_id: String)

	var station_id: String
	var items: Array = []
	var product: String = ""
	var tint: Color = Color("#f0c674")

	func _init(station_id_: String) -> void:
		station_id = station_id_
		custom_minimum_size = Vector2(96.0, 120.0)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_RIGHT:
			return
		accept_event()
		if not items.is_empty() or not product.is_empty():
			cleared.emit(station_id)

	func _can_drop_data(_at: Vector2, payload: Variant) -> bool:
		return product.is_empty() and payload is Dictionary \
			and (payload as Dictionary).has("tea_item")

	func _drop_data(_at: Vector2, payload: Variant) -> void:
		dropped.emit(station_id, String((payload as Dictionary)["tea_item"]))

	func _get_drag_data(_at: Vector2) -> Variant:
		if product.is_empty():
			return null
		var ghost := Label.new()
		ghost.text = TeaStallEvent.item_name(product)
		ghost.add_theme_font_size_override("font_size", 13)
		ghost.add_theme_color_override("font_color", Color("#7fc97f"))
		set_drag_preview(ghost)
		return {"tea_made": station_id}

	func _draw() -> void:
		var font := get_theme_default_font()
		var box := Rect2(Vector2.ZERO, size)
		draw_rect(box, Color("#1a1e27"))
		var ready := not product.is_empty()
		draw_rect(box, Color("#7fc97f") if ready else tint, false, 2.0 if ready else 1.0)
		draw_string(font, Vector2(8.0, 20.0), TeaStallEvent.station_name(station_id),
			HORIZONTAL_ALIGNMENT_LEFT, size.x - 16.0, 13, Color("#f0c674"))
		if ready:
			draw_string(font, Vector2(8.0, 46.0), TeaStallEvent.item_name(product),
				HORIZONTAL_ALIGNMENT_LEFT, size.x - 16.0, 13, Color("#7fc97f"))
			draw_string(font, Vector2(8.0, size.y - 10.0), TeaStallEvent.say("station_ready"),
				HORIZONTAL_ALIGNMENT_LEFT, size.x - 16.0, 11, Color("#989daa"))
			return
		if items.is_empty():
			draw_string(font, Vector2(8.0, 46.0), tr("trống"),
				HORIZONTAL_ALIGNMENT_LEFT, size.x - 16.0, 12, Color("#6d7280"))
			return
		for i in items.size():
			draw_string(font, Vector2(8.0, 46.0 + float(i) * 18.0),
				"• %s" % TeaStallEvent.item_name(items[i]),
				HORIZONTAL_ALIGNMENT_LEFT, size.x - 16.0, 12, Color("#e6eaf2"))
		draw_string(font, Vector2(8.0, size.y - 10.0), TeaStallEvent.say("station_clear"),
			HORIZONTAL_ALIGNMENT_LEFT, size.x - 16.0, 11, Color("#6d7280"))


# --- Khu 6: cái ly ----------------------------------------------------------

## Nhận thành phẩm kéo từ ô thao tác xuống và nguyên liệu sống kéo thẳng từ kệ.
## Đủ đúng một công thức thì thành ly, và chính cái ly ấy kéo được xuống thẻ đơn.
## Đổ ly đi làm lại thì bấm CHUỘT PHẢI — xem chú thích của `StationBox` về việc vì
## sao chuột trái phải để dành cho việc kéo.
class CupSlot extends Control:
	signal dropped(item_id: String, from_station: bool)
	signal emptied()

	var items: Array = []
	var drink: String = ""
	var tint: Color = Color("#f0c674")

	func _init() -> void:
		custom_minimum_size = Vector2(0.0, 92.0)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_RIGHT:
			return
		accept_event()
		if not items.is_empty():
			emptied.emit()

	## Ly KHÔNG khoá lại khi vừa khớp một món. Cà phê sữa đá là một ly hoàn chỉnh,
	## mà cũng đúng là nửa đường của Bạc xỉu — khoá ở đây thì không ai ráp nổi món
	## thứ hai.
	func _can_drop_data(_at: Vector2, payload: Variant) -> bool:
		if not (payload is Dictionary):
			return false
		var bag := payload as Dictionary
		return bag.has("tea_made") or bag.has("tea_item")

	func _drop_data(_at: Vector2, payload: Variant) -> void:
		var bag := payload as Dictionary
		if bag.has("tea_made"):
			dropped.emit(String(bag["tea_made"]), true)
		else:
			dropped.emit(String(bag["tea_item"]), false)

	func _get_drag_data(_at: Vector2) -> Variant:
		if drink.is_empty():
			return null
		var ghost := Label.new()
		ghost.text = "🥤 %s" % TeaStallEvent.drink_name(drink)
		ghost.add_theme_font_size_override("font_size", 13)
		ghost.add_theme_color_override("font_color", Color("#f0c674"))
		set_drag_preview(ghost)
		return {"tea_cup": drink}

	func _draw() -> void:
		var font := get_theme_default_font()
		var box := Rect2(Vector2.ZERO, size)
		draw_rect(box, Color("#1a1e27"))
		var full := not drink.is_empty()
		draw_rect(box, tint if full else Color("#3a3f4c"), false, 2.0 if full else 1.0)
		if full:
			draw_string(font, Vector2(12.0, size.y * 0.58),
				"🥤 %s" % TeaStallEvent.drink_name(drink),
				HORIZONTAL_ALIGNMENT_LEFT, size.x - 24.0, 16, Color("#e6eaf2"))
			return
		for i in items.size():
			draw_string(font, Vector2(12.0, 22.0 + float(i) * 18.0),
				"• %s" % TeaStallEvent.item_name(items[i]),
				HORIZONTAL_ALIGNMENT_LEFT, size.x - 24.0, 13, Color("#b9bec9"))


# --- Khu 7: một thẻ đơn -----------------------------------------------------

## Thẻ đơn của một khách: bấm để chọn, và nhận cú thả của cái ly.
class OrderCard extends Control:
	signal chosen(order_id: String)
	signal given(order_id: String, drink_id: String)

	var order: Dictionary
	var picked: bool = false
	var done: bool = false

	func _init(order_: Dictionary) -> void:
		order = order_
		custom_minimum_size = Vector2(0.0, 74.0)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
			return
		accept_event()
		if not done:
			chosen.emit(order.get("id", ""))

	func _can_drop_data(_at: Vector2, payload: Variant) -> bool:
		return not done and payload is Dictionary \
			and (payload as Dictionary).has("tea_cup")

	func _drop_data(_at: Vector2, payload: Variant) -> void:
		given.emit(order.get("id", ""), String((payload as Dictionary)["tea_cup"]))

	func _draw() -> void:
		var font := get_theme_default_font()
		var box := Rect2(Vector2.ZERO, size)
		var tint := Color(String(order.get("color", "#e0b84f")))
		draw_rect(box, Color("#222735"))
		if done:
			draw_rect(box, Color("#3a3f4c"), false, 1.0)
		else:
			# Đơn đang làm thì viền dày lên và có một vệt sáng chạy dọc mép trái,
			# đúng màu của đơn.
			draw_rect(box, tint, false, 3.0 if picked else 1.0)
			if picked:
				draw_rect(Rect2(0.0, 0.0, 5.0, size.y), tint)
		draw_string(font, Vector2(14.0, 24.0), String(order.get("customer", "Khách")),
			HORIZONTAL_ALIGNMENT_LEFT, size.x - 28.0, 13,
			Color("#6d7280") if done else Color("#e6eaf2"))
		var id := String(order.get("id", ""))
		draw_string(font, Vector2(14.0, 46.0),
			Readout.name_of(Readout.SCOPE_TEA_STALL, id,
				TeaStallEvent.drink_name(order.get("drink", ""))),
			HORIZONTAL_ALIGNMENT_LEFT, size.x - 90.0, 14,
			Color("#6d7280") if done else tint)
		var tail := TeaStallEvent.say("order_done") if done \
			else (TeaStallEvent.say("order_picked") if picked
				else Readout.money(Readout.SCOPE_TEA_STALL, id, Readout.FIELD_TOTAL,
					int(order.get("price", 0))))
		draw_string(font, Vector2(14.0, size.y - 10.0), tail,
			HORIZONTAL_ALIGNMENT_RIGHT, size.x - 28.0, 12,
			Color("#7fc97f") if done else Color("#989daa"))
