class_name CafeWork
extends Control

## Màn hình đứng quầy của Nhân viên pha chế, thay hẳn chỗ bàn ô trong lúc còn
## hợp đồng với quán cà phê.
##
##   ┌────────┬──────────────────────────────┬──────────┐
##   │        │   PHA   │  ĐÁNH  │    Ủ      │          │
##   │ KỆ     ├──────────────────────────────┤  ĐƠN CỦA │
##   │ NGUYÊN │  THÀNH PHẨM  │     CỐC       │  KHÁCH   │
##   │ LIỆU   │              │               │          │
##   └────────┴──────────────────────────────┴──────────┘
##
## Khác ba quầy kia ở chỗ một ly đi qua HAI chặng: nguyên liệu vào máy ra thành
## phẩm, rồi thành phẩm mới ráp vào cốc — có món còn ráp thêm nguyên liệu sống
## như đá, đường, đào. Mỗi lần chạy máy phải canh một thanh chỉnh: vạch chạy qua
## lại, bấm lúc nó sát tâm nhất thì mẻ ấy được điểm cao.
##
## Màn hình này không tự ghi gì vào nhân vật; xong lượt thì gói lại thành một bản
## báo cáo rồi bắn `shift_reported`.

signal shift_reported(report: Dictionary)
signal changed()

const BG := Color("#12141a")
const PANEL := Color("#1b1f28")
const PANEL_LINE := Color("#333744")
const TEXT := Color("#e6eaf2")
const MUTED := Color("#989daa")
const ACCENT := Color("#f0c674")
const GOOD := Color("#7fc97f")
const BAD := Color("#e0574f")

const FONT_TITLE := 15
const FONT_BODY := 14
const FONT_NOTE := 12

const PANTRY_WIDTH := 230.0
const ORDER_WIDTH := 290.0
const STATION_HEIGHT := 210.0

var player: Player

## Hàng đơn của lượt này, đúng mảng mà bàn đấu đang giữ.
var orders: Array = []

## Thẻ đơn đang làm dở, rỗng nếu chưa chọn đơn nào.
var current: String = ""

## Nguyên liệu đang nằm trong từng máy: mã máy -> mảng mã nguyên liệu.
var bags: Dictionary = {}

## Thành phẩm đã ra ở từng máy, chờ kéo sang khay: mã máy -> mã thành phẩm.
var made: Dictionary = {}

## Khay thành phẩm đã làm xong.
var tray: Array[String] = []

## Những thứ đang nằm trong cốc, gồm cả thành phẩm lẫn nguyên liệu sống.
var cup: Array[String] = []

## Ly đã mang tới từng thẻ đơn: mã đơn -> mã đồ uống.
var served: Dictionary = {}

## Điểm của từng lần canh thanh chỉnh trong cả lượt.
var bar_scores: Array[int] = []

var reported: bool = false
var overtime: bool = false
var overtime_left: float = 0.0

var _pantry_box: VBoxContainer
var _station_row: HBoxContainer
var _tray_box: TrayBox
var _cup_box: CupBox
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
	tray.clear()
	cup.clear()
	served.clear()
	bar_scores.clear()
	reported = false
	overtime = false
	overtime_left = 0.0
	visible = true
	refresh()


func pending_orders() -> int:
	var left := 0
	for order: Dictionary in orders:
		if not served.has(order.get("id", "")):
			left += 1
	return left


func is_done() -> bool:
	return pending_orders() == 0


func report() -> Dictionary:
	var hits: Array = []
	for value: int in bar_scores:
		hits.append(value)
	return {
		"served": served.duplicate(),
		"bar_scores": hits,
		"left": pending_orders(),
	}


func start_overtime() -> void:
	if reported or is_done():
		return
	overtime = true
	overtime_left = CafeEvent.overtime_seconds()
	_flash_note(CafeEvent.say("overtime_note") % int(overtime_left), ACCENT)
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
	title.text = tr("QUẦY PHA CHẾ CÀ PHÊ")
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


func _pantry() -> PanelContainer:
	var panel := _frame()
	panel.custom_minimum_size = Vector2(PANTRY_WIDTH, 0.0)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	column.add_child(_zone_title(CafeEvent.zone_title("pantry")))
	column.add_child(_note(CafeEvent.say("pantry_hint")))

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)

	_pantry_box = VBoxContainer.new()
	_pantry_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pantry_box.add_theme_constant_override("separation", 4)
	scroll.add_child(_pantry_box)
	return panel


func _bench() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var top := _frame()
	top.custom_minimum_size = Vector2(0.0, STATION_HEIGHT)
	var top_box := VBoxContainer.new()
	top_box.add_theme_constant_override("separation", 6)
	top.add_child(top_box)
	top_box.add_child(_zone_title(tr("MÁY PHA CHẾ")))

	_station_row = HBoxContainer.new()
	_station_row.add_theme_constant_override("separation", 8)
	_station_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top_box.add_child(_station_row)
	for entry: Dictionary in CafeEvent.stations():
		var station := StationBox.new(entry.get("id", ""))
		station.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		station.dropped.connect(_on_station_drop)
		station.cleared.connect(_on_station_clear)
		station.scored.connect(_on_bar_scored)
		_station_row.add_child(station)
	column.add_child(top)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 10)

	var tray_panel := _frame()
	tray_panel.custom_minimum_size = Vector2(220.0, 0.0)
	var tray_col := VBoxContainer.new()
	tray_col.add_theme_constant_override("separation", 6)
	tray_panel.add_child(tray_col)
	tray_col.add_child(_zone_title(CafeEvent.zone_title("tray")))
	_tray_box = TrayBox.new()
	_tray_box.dropped.connect(_on_tray_drop)
	_tray_box.taken.connect(_on_tray_taken)
	tray_col.add_child(_tray_box)
	bottom.add_child(tray_panel)

	var cup_panel := _frame()
	cup_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cup_col := VBoxContainer.new()
	cup_col.add_theme_constant_override("separation", 6)
	cup_panel.add_child(cup_col)
	cup_col.add_child(_zone_title(CafeEvent.zone_title("cup")))
	_cup_box = CupBox.new()
	_cup_box.dropped.connect(_on_cup_drop)
	_cup_box.emptied.connect(_on_cup_clear)
	cup_col.add_child(_cup_box)
	_cup_note = Label.new()
	_cup_note.add_theme_font_size_override("font_size", FONT_NOTE)
	_cup_note.add_theme_color_override("font_color", MUTED)
	_cup_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cup_col.add_child(_cup_note)
	bottom.add_child(cup_panel)
	column.add_child(bottom)

	# Khung công thức nằm dưới cùng, ngay dưới THÀNH PHẨM và CỐC: mười ba món mà
	# món nào cũng hai chặng thì không ai nhớ nổi, phải có chỗ tra.
	var book := _frame()
	book.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var book_col := VBoxContainer.new()
	book_col.add_theme_constant_override("separation", 6)
	book.add_child(book_col)
	book_col.add_child(_zone_title(CafeEvent.zone_title("recipe")))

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


func _orders() -> PanelContainer:
	var panel := _frame()
	panel.custom_minimum_size = Vector2(ORDER_WIDTH, 0.0)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	column.add_child(_zone_title(CafeEvent.zone_title("order")))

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
	_refresh_tray()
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
			head.text = CafeEvent.drink_name(drink)
			head.add_theme_font_size_override("font_size", FONT_BODY)
			head.add_theme_color_override("font_color", _live_color())
			_recipe_box.add_child(head)
			for line: String in CafeEvent.recipe_lines(drink):
				_recipe_box.add_child(_step(line, TEXT))
			return

	_recipe_box.add_child(_note(CafeEvent.say("recipe_hint")))
	_recipe_box.add_child(_note(CafeEvent.say("recipe_all") % CafeEvent.drinks().size()))
	for entry: Dictionary in CafeEvent.drinks():
		var name_line := Label.new()
		name_line.text = entry.get("name", "")
		name_line.add_theme_font_size_override("font_size", FONT_NOTE)
		name_line.add_theme_color_override("font_color", ACCENT)
		_recipe_box.add_child(name_line)
		for line: String in CafeEvent.recipe_lines(entry.get("id", "")):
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
		var tint := String(order.get("color", "#b5744f"))
		for item: String in CafeEvent.raw_needs(order.get("drink", "")):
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
	# Viền sáng bắt theo ĐƠN đang chọn chứ không theo màu: quầy không có trần đơn
	# mà chỉ có năm màu, nên hàng đợi dài là có hai đơn trùng màu.
	var live := ""
	var wanted: Array = []
	if not current.is_empty():
		var order := _order(current)
		if not order.is_empty():
			live = String(order.get("color", ""))
			wanted = CafeEvent.raw_needs(order.get("drink", ""))
	for entry: Dictionary in CafeEvent.ingredients():
		var item_id: String = entry.get("id", "")
		var chip := ItemChip.new(item_id)
		chip.marks = marks.get(item_id, [])
		chip.live = live
		chip.wanted = wanted.has(item_id)
		_pantry_box.add_child(chip)


func _refresh_stations() -> void:
	for child in _station_row.get_children():
		var station := child as StationBox
		if station == null:
			continue
		station.items = bags.get(station.station_id, [])
		station.product = String(made.get(station.station_id, ""))
		station.armed = CafeEvent.made_from(station.station_id, station.items) != ""
		station.round_index = bar_scores.size()
		station.queue_redraw()


func _refresh_tray() -> void:
	_tray_box.items = tray
	_tray_box.queue_redraw()


func _refresh_cup() -> void:
	_cup_box.items = cup
	_cup_box.drink = CafeEvent.cup_of(cup)
	_cup_box.tint = _live_color()
	_cup_box.queue_redraw()
	if cup.is_empty():
		_cup_note.text = CafeEvent.say("cup_idle")
	elif _cup_box.drink.is_empty():
		var names: PackedStringArray = []
		for item: String in cup:
			names.append(CafeEvent.item_name(item))
		_cup_note.text = "%s  ·  %s" % [
			CafeEvent.say("cup_building") % ", ".join(names), CafeEvent.say("cup_unknown")]
	else:
		_cup_note.text = CafeEvent.say("cup_ready") % CafeEvent.drink_name(_cup_box.drink)


func _refresh_orders() -> void:
	for child in _order_box.get_children():
		_order_box.remove_child(child)
		child.queue_free()
	if orders.is_empty():
		_order_box.add_child(_note(tr("Chưa có khách nào gọi đồ.")))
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
	return Color(String(order.get("color", "#b5744f"))) if not order.is_empty() else ACCENT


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


func _on_station_drop(station_id: String, item_id: String) -> void:
	if reported or made.has(station_id):
		return
	var bag: Array = (bags.get(station_id, []) as Array).duplicate()
	bag.append(item_id)
	bags[station_id] = bag
	refresh()


func _on_station_clear(station_id: String) -> void:
	if reported:
		return
	bags[station_id] = []
	made.erase(station_id)
	refresh()


## Canh xong một mẻ: ghi điểm rồi cho ra thành phẩm.
func _on_bar_scored(station_id: String, score: int) -> void:
	if reported:
		return
	var drink := CafeEvent.made_from(station_id, bags.get(station_id, []))
	if drink.is_empty():
		return
	bar_scores.append(score)
	made[station_id] = drink
	bags[station_id] = []
	_flash_note("%s · %d điểm" % [CafeEvent.item_name(drink), score],
		GOOD if score >= 75 else ACCENT)
	refresh()


func _on_tray_drop(station_id: String) -> void:
	if reported or not made.has(station_id):
		return
	tray.append(String(made[station_id]))
	made.erase(station_id)
	refresh()


func _on_tray_taken(index: int) -> void:
	if reported or index < 0 or index >= tray.size():
		return
	tray.remove_at(index)
	refresh()


## Thả một thứ vào cốc: thành phẩm lấy từ khay, hoặc nguyên liệu sống lấy thẳng
## từ kệ như đá, đường, đào.
func _on_cup_drop(item_id: String, from_tray: bool) -> void:
	if reported:
		return
	if from_tray:
		var at := tray.find(item_id)
		if at < 0:
			return
		tray.remove_at(at)
	cup.append(item_id)
	refresh()


func _on_cup_clear() -> void:
	if reported:
		return
	cup.clear()
	refresh()


func _on_order_given(order_id: String, drink_id: String) -> void:
	if reported:
		return
	var order := _order(order_id)
	if order.is_empty() or served.has(order_id) or drink_id.is_empty():
		return
	if not CafeEvent.cup_matches(order, drink_id):
		_flash_note(CafeEvent.say("order_mismatch"), BAD)
		return
	served[order_id] = drink_id
	cup.clear()
	if current == order_id:
		current = ""
	refresh()
	if is_done():
		finish()


# --- Kệ nguyên liệu ---------------------------------------------------------

class ItemChip extends Control:
	const HEIGHT := 32.0
	const DOT := 5.0

	var item_id: String
	var marks: Array = []
	var live: String = ""
	var wanted: bool = false

	func _init(item_id_: String) -> void:
		item_id = item_id_
		custom_minimum_size = Vector2(0.0, HEIGHT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		tooltip_text = CafeEvent.item_name(item_id)

	func _draw() -> void:
		var font := get_theme_default_font()
		var box := Rect2(Vector2.ZERO, size)
		var glow := wanted and not live.is_empty()
		draw_rect(box, Color("#222735"))
		draw_rect(box, Color(live) if glow else Color("#3a3f4c"), false, 2.0 if glow else 1.0)
		draw_string(font, Vector2(10.0, size.y * 0.68), CafeEvent.item_name(item_id),
			HORIZONTAL_ALIGNMENT_LEFT, size.x - 60.0, 13,
			Color("#e6eaf2") if glow else Color("#b9bec9"))
		for i in marks.size():
			var at := Vector2(size.x - 12.0 - float(i) * (DOT * 2.0 + 3.0), size.y * 0.5)
			draw_circle(at, DOT, Color(String(marks[i])))

	func _get_drag_data(_at: Vector2) -> Variant:
		var ghost := Label.new()
		ghost.text = CafeEvent.item_name(item_id)
		ghost.add_theme_font_size_override("font_size", 13)
		ghost.add_theme_color_override("font_color", Color("#f0c674"))
		set_drag_preview(ghost)
		return {"cafe_item": item_id}


# --- Máy pha chế, kèm thanh canh chỉnh --------------------------------------

## Một máy: nhận nguyên liệu thả vào, đủ công thức thì bấm để chạy thanh canh
## chỉnh, bấm lần nữa để chốt. Thành phẩm ra rồi thì kéo sang khay.
class StationBox extends Control:
	signal dropped(station_id: String, item_id: String)
	signal cleared(station_id: String)
	signal scored(station_id: String, score: int)

	const BAR_HEIGHT := 14.0

	var station_id: String
	var items: Array = []
	var product: String = ""
	var armed: bool = false
	var round_index: int = 0

	## Vạch đang chạy: vị trí 0..1 và chiều đi.
	var running: bool = false
	var at: float = 0.0
	var going: float = 1.0

	func _init(station_id_: String) -> void:
		station_id = station_id_
		custom_minimum_size = Vector2(110.0, 140.0)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _process(delta: float) -> void:
		if not running:
			return
		at += going * CafeEvent.bar_speed(round_index) * delta
		if at >= 1.0:
			at = 1.0
			going = -1.0
		elif at <= 0.0:
			at = 0.0
			going = 1.0
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
			return
		accept_event()
		if running:
			running = false
			scored.emit(station_id, CafeEvent.bar_score(absf(at - 0.5) * 2.0))
			return
		if not product.is_empty():
			return
		if armed:
			running = true
			at = 0.0
			going = 1.0
			return
		if not items.is_empty():
			cleared.emit(station_id)

	func _can_drop_data(_at: Vector2, payload: Variant) -> bool:
		return product.is_empty() and not running and payload is Dictionary \
			and (payload as Dictionary).has("cafe_item")

	func _drop_data(_at: Vector2, payload: Variant) -> void:
		dropped.emit(station_id, String((payload as Dictionary)["cafe_item"]))

	func _get_drag_data(_at: Vector2) -> Variant:
		if product.is_empty():
			return null
		var ghost := Label.new()
		ghost.text = CafeEvent.item_name(product)
		ghost.add_theme_font_size_override("font_size", 13)
		ghost.add_theme_color_override("font_color", Color("#7fc97f"))
		set_drag_preview(ghost)
		return {"cafe_made": station_id}

	func _draw() -> void:
		var font := get_theme_default_font()
		var box := Rect2(Vector2.ZERO, size)
		draw_rect(box, Color("#1a1e27"))
		var done := not product.is_empty()
		draw_rect(box, Color("#7fc97f") if done else
			(Color("#f0c674") if armed or running else Color("#3a3f4c")), false,
			2.0 if done or armed or running else 1.0)
		draw_string(font, Vector2(8.0, 20.0), CafeEvent.station_name(station_id),
			HORIZONTAL_ALIGNMENT_LEFT, size.x - 16.0, 13, Color("#f0c674"))

		if done:
			draw_string(font, Vector2(8.0, 44.0), CafeEvent.item_name(product),
				HORIZONTAL_ALIGNMENT_LEFT, size.x - 16.0, 13, Color("#7fc97f"))
			draw_string(font, Vector2(8.0, size.y - 10.0), tr("Kéo sang khay"),
				HORIZONTAL_ALIGNMENT_LEFT, size.x - 16.0, 11, Color("#989daa"))
			return

		for i in items.size():
			draw_string(font, Vector2(8.0, 44.0 + float(i) * 17.0),
				"• %s" % CafeEvent.item_name(items[i]),
				HORIZONTAL_ALIGNMENT_LEFT, size.x - 16.0, 12, Color("#e6eaf2"))

		if running:
			_draw_bar()
			draw_string(font, Vector2(8.0, size.y - 10.0), CafeEvent.say("station_running"),
				HORIZONTAL_ALIGNMENT_LEFT, size.x - 16.0, 11, Color("#f0c674"))
		elif armed:
			draw_string(font, Vector2(8.0, size.y - 10.0), CafeEvent.say("station_ready"),
				HORIZONTAL_ALIGNMENT_LEFT, size.x - 16.0, 11, Color("#f0c674"))
		elif items.is_empty():
			draw_string(font, Vector2(8.0, 44.0), tr("trống"),
				HORIZONTAL_ALIGNMENT_LEFT, size.x - 16.0, 12, Color("#6d7280"))

	## Thanh ngang có vùng đích ở chính giữa, vạch chạy qua lại trên đó.
	func _draw_bar() -> void:
		var track := Rect2(8.0, size.y - 40.0, size.x - 16.0, BAR_HEIGHT)
		draw_rect(track, Color("#11141b"))
		draw_rect(track, Color("#3a3f4c"), false, 1.0)
		# Ba vùng điểm nở dần ra hai phía từ tâm.
		for band: Array in [
				[float(CafeEvent.work().get("bar_near", 0.175)), Color(0.94, 0.78, 0.45, 0.18)],
				[float(CafeEvent.work().get("bar_good", 0.1)), Color(0.5, 0.79, 0.5, 0.28)],
				[float(CafeEvent.work().get("bar_core", 0.045)), Color(0.5, 0.79, 0.5, 0.6)]]:
			var half: float = float(band[0]) * 0.5 * track.size.x
			draw_rect(Rect2(track.position.x + track.size.x * 0.5 - half, track.position.y,
				half * 2.0, track.size.y), band[1])
		var x := track.position.x + track.size.x * at
		draw_line(Vector2(x, track.position.y), Vector2(x, track.position.y + track.size.y),
			Color("#f2c531"), 2.0)


# --- Khay thành phẩm --------------------------------------------------------

class TrayBox extends Control:
	signal dropped(station_id: String)
	signal taken(index: int)

	const SLOT := 28.0

	var items: Array = []

	func _init() -> void:
		custom_minimum_size = Vector2(0.0, 112.0)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _slot(index: int) -> Rect2:
		return Rect2(6.0, 6.0 + float(index) * (SLOT + 4.0), maxf(size.x - 12.0, 40.0), SLOT)

	func _gui_input(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_RIGHT:
			return
		accept_event()
		for i in items.size():
			if _slot(i).has_point(click.position):
				taken.emit(i)
				return

	func _can_drop_data(_at: Vector2, payload: Variant) -> bool:
		return payload is Dictionary and (payload as Dictionary).has("cafe_made")

	func _drop_data(_at: Vector2, payload: Variant) -> void:
		dropped.emit(String((payload as Dictionary)["cafe_made"]))

	func _get_drag_data(at: Vector2) -> Variant:
		for i in items.size():
			if not _slot(i).has_point(at):
				continue
			var ghost := Label.new()
			ghost.text = CafeEvent.item_name(items[i])
			ghost.add_theme_font_size_override("font_size", 13)
			ghost.add_theme_color_override("font_color", Color("#7fc97f"))
			set_drag_preview(ghost)
			return {"cafe_tray": items[i]}
		return null

	func _draw() -> void:
		var font := get_theme_default_font()
		if items.is_empty():
			draw_string(font, Vector2(8.0, 26.0), CafeEvent.say("tray_idle"),
				HORIZONTAL_ALIGNMENT_LEFT, size.x - 16.0, 12, Color("#6d7280"))
			return
		for i in items.size():
			var box := _slot(i)
			draw_rect(box, Color("#222735"))
			draw_rect(box, Color("#7fc97f"), false, 1.0)
			draw_string(font, box.position + Vector2(10.0, SLOT * 0.68),
				CafeEvent.item_name(items[i]),
				HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 20.0, 13, Color("#e6eaf2"))


# --- Cốc --------------------------------------------------------------------

## Nhận thành phẩm từ khay và nguyên liệu sống từ kệ. Đủ đúng một công thức thì
## thành ly và kéo được xuống thẻ đơn. Bấm vào cốc là đổ bỏ.
class CupBox extends Control:
	signal dropped(item_id: String, from_tray: bool)
	signal emptied()

	var items: Array = []
	var drink: String = ""
	var tint: Color = Color("#f0c674")

	func _init() -> void:
		custom_minimum_size = Vector2(0.0, 112.0)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
			return
		accept_event()
		if not items.is_empty():
			emptied.emit()

	## Cốc không khoá lại khi vừa khớp một món. Espresso là một ly hoàn chỉnh, mà
	## cũng là nửa đường của Cappuccino — khoá ở đây thì không ai ráp nổi món thứ
	## hai. Ly chỉ thành hình lúc người chơi kéo nó xuống thẻ đơn.
	func _can_drop_data(_at: Vector2, payload: Variant) -> bool:
		if not (payload is Dictionary):
			return false
		var bag := payload as Dictionary
		return bag.has("cafe_tray") or bag.has("cafe_item")

	func _drop_data(_at: Vector2, payload: Variant) -> void:
		var bag := payload as Dictionary
		if bag.has("cafe_tray"):
			dropped.emit(String(bag["cafe_tray"]), true)
		else:
			dropped.emit(String(bag["cafe_item"]), false)

	func _get_drag_data(_at: Vector2) -> Variant:
		if drink.is_empty():
			return null
		var ghost := Label.new()
		ghost.text = "☕ %s" % CafeEvent.drink_name(drink)
		ghost.add_theme_font_size_override("font_size", 13)
		ghost.add_theme_color_override("font_color", Color("#f0c674"))
		set_drag_preview(ghost)
		return {"cafe_cup": drink}

	func _draw() -> void:
		var font := get_theme_default_font()
		var box := Rect2(Vector2.ZERO, size)
		draw_rect(box, Color("#1a1e27"))
		var full := not drink.is_empty()
		draw_rect(box, tint if full else Color("#3a3f4c"), false, 2.0 if full else 1.0)
		if full:
			draw_string(font, Vector2(12.0, size.y * 0.58),
				"☕ %s" % CafeEvent.drink_name(drink),
				HORIZONTAL_ALIGNMENT_LEFT, size.x - 24.0, 16, Color("#e6eaf2"))
			return
		for i in items.size():
			draw_string(font, Vector2(12.0, 24.0 + float(i) * 18.0),
				"• %s" % CafeEvent.item_name(items[i]),
				HORIZONTAL_ALIGNMENT_LEFT, size.x - 24.0, 13, Color("#b9bec9"))


# --- Thẻ đơn ----------------------------------------------------------------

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
			and (payload as Dictionary).has("cafe_cup")

	func _drop_data(_at: Vector2, payload: Variant) -> void:
		given.emit(order.get("id", ""), String((payload as Dictionary)["cafe_cup"]))

	func _draw() -> void:
		var font := get_theme_default_font()
		# Lùi vào một chút rồi mới vẽ: nét viền vẽ đúng mép thì một nửa bề dày nằm
		# ngoài khung, và cạnh trên cạnh dưới bị thẻ bên cạnh với mép vùng cuộn ăn
		# mất — nhìn ra thành thẻ hở viền.
		var pad := 2.0
		var box := Rect2(pad, pad, size.x - pad * 2.0, size.y - pad * 2.0)
		var tint := Color(String(order.get("color", "#b5744f")))
		draw_rect(box, Color("#222735"))
		if done:
			draw_rect(box, Color("#3a3f4c"), false, 1.0)
		else:
			draw_rect(box, tint, false, 3.0 if picked else 2.0)
			if picked:
				draw_rect(Rect2(box.position, Vector2(5.0, box.size.y)), tint)
		draw_string(font, Vector2(14.0, 24.0), String(order.get("customer", "Khách")),
			HORIZONTAL_ALIGNMENT_LEFT, size.x - 28.0, 13,
			Color("#6d7280") if done else Color("#e6eaf2"))
		draw_string(font, Vector2(14.0, 46.0), CafeEvent.drink_name(order.get("drink", "")),
			HORIZONTAL_ALIGNMENT_LEFT, size.x - 90.0, 14,
			Color("#6d7280") if done else tint)
		var tail := CafeEvent.say("order_done") if done \
			else (CafeEvent.say("order_picked") if picked
				else "%d $" % int(order.get("price", 0)))
		draw_string(font, Vector2(14.0, size.y - 10.0), tail,
			HORIZONTAL_ALIGNMENT_RIGHT, size.x - 28.0, 12,
			Color("#7fc97f") if done else Color("#989daa"))
