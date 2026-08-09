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
##   │ LIỆU   │                           │  KHÁCH   │
##   └────────┴───────────────────────────┴──────────┘
##
## Một ly đi thế này: chọn một thẻ đơn ở khu 7 → nguyên liệu của đơn ấy sáng lên
## ở khu 1 đúng màu của đơn → kéo từng nguyên liệu vào đúng ô thao tác (2, 3, 4
## hoặc 5) → đủ công thức thì ô ấy ra thành phẩm → kéo thành phẩm sang khu 6 để
## thành ly → kéo ly vào đúng thẻ đơn cùng màu ở khu 7.
##
## Màu chỉ để đỡ mắt người chơi, không thay công thức: kéo ly vào nhầm thẻ thì
## quán không nhận, dù màu có trùng hay không.
##
## Màn hình này không tự ghi gì vào nhân vật; xong lượt thì gói lại thành một bản
## báo cáo rồi bắn `shift_reported`.

signal shift_reported(report: Dictionary)
signal changed()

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

## Thành phẩm đã ra ở từng ô thao tác: mã ô -> mã đồ uống.
var made: Dictionary = {}

## Ly đang cầm trên tay ở khu 6, rỗng nếu chưa có ly nào.
var cup: String = ""

## Ly ấy đã khuấy chưa. Thành phẩm mới đổ vào ly còn chưa hoà, phải bấm KHUẤY
## rồi mới bưng ra cho khách được.
var stirred: bool = false

## Ly đã mang tới từng thẻ đơn: mã đơn -> mã đồ uống.
var served: Dictionary = {}

var reported: bool = false
var overtime: bool = false
var overtime_left: float = 0.0

var _pantry_box: VBoxContainer
var _station_row: HBoxContainer
var _cup_slot: CupSlot
var _cup_note: Label
var _stir: Button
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
	cup = ""
	stirred = false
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
	_cup_slot.poured.connect(_on_pour)
	_cup_slot.emptied.connect(_on_cup_clear)
	bottom_box.add_child(_cup_slot)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	bottom_box.add_child(foot)

	_cup_note = Label.new()
	_cup_note.add_theme_font_size_override("font_size", FONT_NOTE)
	_cup_note.add_theme_color_override("font_color", MUTED)
	_cup_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cup_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_cup_note)

	_stir = Button.new()
	_stir.text = TeaStallEvent.say("cup_stir")
	_stir.focus_mode = Control.FOCUS_NONE
	_stir.add_theme_font_size_override("font_size", FONT_BODY)
	_stir.pressed.connect(func() -> void: _on_stir.call_deferred())
	foot.add_child(_stir)
	column.add_child(bottom)
	# Khoảng trống ở dưới cùng, để hai khung trên đừng bị kéo giãn ra hết cột.
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)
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
	_refresh_orders()
	_refresh_clock()
	changed.emit()


## Nguyên liệu nào đang được đơn nào cần: mã nguyên liệu -> mảng màu.
func _wanted_marks() -> Dictionary:
	var marks: Dictionary = {}
	for order: Dictionary in orders:
		var id: String = order.get("id", "")
		if served.has(id):
			continue
		var tint := String(order.get("color", "#e0b84f"))
		for item: String in TeaStallEvent.drink_needs(order.get("drink", "")):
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
			wanted = TeaStallEvent.drink_needs(order.get("drink", ""))
	for entry: Dictionary in TeaStallEvent.ingredients():
		var item_id: String = entry.get("id", "")
		var chip := ItemChip.new(item_id)
		chip.marks = marks.get(item_id, [])
		chip.live = live
		chip.wanted = wanted.has(item_id)
		_pantry_box.add_child(chip)


func _refresh_stations() -> void:
	# Chỉ ô thao tác của đơn đang làm mới ăn màu của đơn ấy. Tô cả bốn ô thì màu
	# hết còn nói lên điều gì.
	var live := ""
	if not current.is_empty():
		live = TeaStallEvent.drink_station(_order(current).get("drink", ""))
	for child in _station_row.get_children():
		var station := child as StationBox
		if station == null:
			continue
		station.items = bags.get(station.station_id, [])
		station.product = String(made.get(station.station_id, ""))
		station.tint = _live_color() if station.station_id == live else PANEL_LINE
		station.queue_redraw()


func _refresh_cup() -> void:
	_cup_slot.drink = cup
	_cup_slot.stirred = stirred
	_cup_slot.tint = _live_color()
	_cup_slot.queue_redraw()
	_stir.disabled = cup.is_empty() or stirred
	if cup.is_empty():
		_cup_note.text = TeaStallEvent.say("cup_idle")
	elif not stirred:
		_cup_note.text = TeaStallEvent.say("cup_unstirred") % TeaStallEvent.drink_name(cup)
	else:
		_cup_note.text = TeaStallEvent.say("cup_ready") % TeaStallEvent.drink_name(cup)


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
	var drink := TeaStallEvent.brewed(station_id, bag)
	if not drink.is_empty():
		made[station_id] = drink
		bags[station_id] = []
		_flash_note(TeaStallEvent.drink_name(drink), GOOD)
	refresh()


## Bấm vào một ô thao tác để đổ bỏ chỗ đang làm dở.
func _on_station_clear(station_id: String) -> void:
	if reported:
		return
	bags[station_id] = []
	made.erase(station_id)
	refresh()


## Kéo thành phẩm từ ô thao tác sang khu 6.
func _on_pour(station_id: String) -> void:
	if reported or not made.has(station_id):
		return
	if not cup.is_empty():
		_flash_note(TeaStallEvent.say("cup_ready") % TeaStallEvent.drink_name(cup), ACCENT)
		return
	cup = String(made[station_id])
	# Vừa đổ vào ly thì chưa hoà: phải khuấy đã.
	stirred = false
	made.erase(station_id)
	refresh()


## Bấm KHUẤY: ly hoà xong và từ đây mới bưng ra cho khách được.
func _on_stir() -> void:
	if reported or cup.is_empty() or stirred:
		return
	stirred = true
	refresh()


func _on_cup_clear() -> void:
	if reported:
		return
	cup = ""
	stirred = false
	refresh()


## Kéo ly vào một thẻ đơn.
func _on_order_given(order_id: String, drink_id: String) -> void:
	if reported:
		return
	var order := _order(order_id)
	if order.is_empty() or served.has(order_id):
		return
	# Kéo thì đã bị chặn ở khu 6 rồi, nhưng luật vẫn phải tự đứng được một mình:
	# ly chưa khuấy thì không ra khỏi quầy bằng đường nào cả.
	if not stirred:
		_flash_note(TeaStallEvent.say("cup_not_stirred"), BAD)
		return
	if not TeaStallEvent.cup_matches(order, drink_id):
		# Giao nhầm thì quán không nhận: ly vẫn nằm trên tay người chơi.
		_flash_note(TeaStallEvent.say("order_mismatch"), BAD)
		return
	served[order_id] = drink_id
	cup = ""
	stirred = false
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
		tooltip_text = TeaStallEvent.ingredient_name(item_id)

	func _draw() -> void:
		var font := get_theme_default_font()
		var box := Rect2(Vector2.ZERO, size)
		var glow := wanted and not live.is_empty()
		draw_rect(box, Color("#222735"))
		draw_rect(box, Color(live) if glow else Color("#3a3f4c"), false, 2.0 if glow else 1.0)
		draw_string(font, Vector2(10.0, size.y * 0.66),
			TeaStallEvent.ingredient_name(item_id),
			HORIZONTAL_ALIGNMENT_LEFT, size.x - 60.0, 13,
			Color("#e6eaf2") if glow else Color("#b9bec9"))
		# Chấm màu của những đơn đang cần nguyên liệu này, xếp từ phải sang.
		for i in marks.size():
			var at := Vector2(size.x - 12.0 - float(i) * (DOT * 2.0 + 3.0), size.y * 0.5)
			draw_circle(at, DOT, Color(String(marks[i])))

	func _get_drag_data(_at: Vector2) -> Variant:
		var ghost := Label.new()
		ghost.text = TeaStallEvent.ingredient_name(item_id)
		ghost.add_theme_font_size_override("font_size", 13)
		ghost.add_theme_color_override("font_color", Color("#f0c674"))
		set_drag_preview(ghost)
		return {"tea_item": item_id}


# --- Khu 2, 3, 4, 5: một ô thao tác -----------------------------------------

## Ô thao tác: nhận nguyên liệu thả vào, đủ công thức thì ra thành phẩm, rồi
## chính thành phẩm ấy kéo được sang khu LY. Bấm vào ô là đổ bỏ làm lại.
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
		if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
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
		ghost.text = TeaStallEvent.drink_name(product)
		ghost.add_theme_font_size_override("font_size", 13)
		ghost.add_theme_color_override("font_color", Color("#7fc97f"))
		set_drag_preview(ghost)
		return {"tea_brew": station_id}

	func _draw() -> void:
		var font := get_theme_default_font()
		var box := Rect2(Vector2.ZERO, size)
		draw_rect(box, Color("#1a1e27"))
		var ready := not product.is_empty()
		draw_rect(box, Color("#7fc97f") if ready else tint, false, 2.0 if ready else 1.0)
		draw_string(font, Vector2(8.0, 20.0), TeaStallEvent.station_name(station_id),
			HORIZONTAL_ALIGNMENT_LEFT, size.x - 16.0, 13, Color("#f0c674"))
		if ready:
			draw_string(font, Vector2(8.0, 46.0), TeaStallEvent.drink_name(product),
				HORIZONTAL_ALIGNMENT_LEFT, size.x - 16.0, 13, Color("#7fc97f"))
			draw_string(font, Vector2(8.0, size.y - 10.0), tr("Kéo sang LY"),
				HORIZONTAL_ALIGNMENT_LEFT, size.x - 16.0, 11, Color("#989daa"))
			return
		if items.is_empty():
			draw_string(font, Vector2(8.0, 46.0), tr("trống"),
				HORIZONTAL_ALIGNMENT_LEFT, size.x - 16.0, 12, Color("#6d7280"))
			return
		for i in items.size():
			draw_string(font, Vector2(8.0, 46.0 + float(i) * 18.0),
				"• %s" % TeaStallEvent.ingredient_name(items[i]),
				HORIZONTAL_ALIGNMENT_LEFT, size.x - 16.0, 12, Color("#e6eaf2"))


# --- Khu 6: cái ly ----------------------------------------------------------

## Nhận thành phẩm từ ô thao tác rồi giữ một ly hoàn chỉnh, và chính cái ly ấy
## kéo được xuống thẻ đơn. Bấm vào ly là đổ bỏ.
class CupSlot extends Control:
	signal poured(station_id: String)
	signal emptied()

	var drink: String = ""
	var stirred: bool = false
	var tint: Color = Color("#f0c674")

	func _init() -> void:
		custom_minimum_size = Vector2(0.0, 92.0)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
			return
		accept_event()
		if not drink.is_empty():
			emptied.emit()

	func _can_drop_data(_at: Vector2, payload: Variant) -> bool:
		return drink.is_empty() and payload is Dictionary \
			and (payload as Dictionary).has("tea_brew")

	func _drop_data(_at: Vector2, payload: Variant) -> void:
		poured.emit(String((payload as Dictionary)["tea_brew"]))

	## Ly chưa khuấy thì không nhấc lên được: khách không nhận ly còn lợn cợn.
	func _get_drag_data(_at: Vector2) -> Variant:
		if drink.is_empty() or not stirred:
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
		if drink.is_empty():
			draw_rect(box, Color("#3a3f4c"), false, 1.0)
			return
		draw_rect(box, tint if stirred else Color("#6d7280"), false, 2.0)
		draw_string(font, Vector2(12.0, size.y * 0.58),
			"🥤 %s" % TeaStallEvent.drink_name(drink),
			HORIZONTAL_ALIGNMENT_LEFT, size.x - 24.0, 16,
			Color("#e6eaf2") if stirred else Color("#989daa"))
		if not stirred:
			draw_string(font, Vector2(12.0, size.y - 12.0),
				TeaStallEvent.say("cup_not_stirred"),
				HORIZONTAL_ALIGNMENT_LEFT, size.x - 24.0, 11, Color("#e0a34f"))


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
		draw_string(font, Vector2(14.0, 46.0),
			TeaStallEvent.drink_name(order.get("drink", "")),
			HORIZONTAL_ALIGNMENT_LEFT, size.x - 90.0, 14,
			Color("#6d7280") if done else tint)
		var tail := TeaStallEvent.say("order_done") if done \
			else (TeaStallEvent.say("order_picked") if picked else "%d $" % int(order.get("price", 0)))
		draw_string(font, Vector2(14.0, size.y - 10.0), tail,
			HORIZONTAL_ALIGNMENT_RIGHT, size.x - 28.0, 12,
			Color("#7fc97f") if done else Color("#989daa"))
