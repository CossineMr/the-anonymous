class_name CafeWork
extends Control

## Màn hình đứng quầy của Nhân viên pha chế, thay hẳn chỗ bàn ô trong lúc còn
## hợp đồng với quán cà phê.
##
##   ┌────────┬──────────────────────────────┬──────────┐
##   │        │   PHA   │  ĐÁNH  │    Ủ      │          │
##   │ KỆ     ├──────────────────────────────┤  ĐƠN CỦA │
##   │ NGUYÊN │            CỐC               │  KHÁCH   │
##   │ LIỆU   ├──────────────────────────────┤          │
##   │        │         CÔNG THỨC            │          │
##   └────────┴──────────────────────────────┴──────────┘
##
## Khác ba quầy kia ở chỗ một ly đi qua HAI chặng: nguyên liệu vào máy ra thành
## phẩm, rồi thành phẩm mới ráp vào cốc — có món còn ráp thêm nguyên liệu sống
## như đá, đường, đào. Mỗi lần chạy máy phải canh một thanh chỉnh: vạch chạy qua
## lại, bấm lúc nó sát tâm nhất thì mẻ ấy được điểm cao.
##
## CỐC là chỗ duy nhất gom hàng: thành phẩm kéo THẲNG từ máy xuống cốc, nguyên
## liệu sống kéo thẳng từ kệ xuống cốc. Bản trước còn một khay THÀNH PHẨM đứng
## giữa hai chặng ấy, nhưng nó chỉ là một trạm trung chuyển không có luật gì của
## riêng nó — người chơi phải kéo hai lần cho một thứ, và cái tên "khay" thì
## chẳng chỉ vào đâu trên màn hình cả.
##
## Đổ bỏ thì bấm CHUỘT PHẢI. Chuột trái để dành hẳn cho việc kéo.
##
## Màn hình này không tự ghi gì vào nhân vật; xong lượt thì gói lại thành một bản
## báo cáo rồi bắn `shift_reported`.

signal shift_reported(report: Dictionary)
signal changed()

## Người chơi bấm chia sẻ thông tin một thẻ đơn lên BUBBLE.
signal shared_order(order_id: String)

## Mọi tên đồ uống và số tiền trên màn này đi qua `Readout` dưới cái tên ấy, để cơ
## chế COS về sau chỉ tay được vào đúng một ô chữ của đúng màn hình này.
const SCOPE := Readout.SCOPE_CAFE

const BG := Color("#12141a")
const PANEL := Color("#1b1f28")
const PANEL_LINE := Color("#333744")
const TEXT := Color("#e6eaf2")
const MUTED := Color("#989daa")
const ACCENT := Color("#f0c674")
const GOOD := Color("#7fc97f")
const BAD := Color("#e0574f")

const FONT_TITLE := 16
const FONT_BODY := 15
const FONT_NOTE := 13

## Khung CÔNG THỨC là chỗ người chơi đọc nhiều nhất trong lúc pha — chữ ở đây
## phải to hơn hẳn phần còn lại của màn hình, không đi chung cỡ FONT_NOTE nữa.
const FONT_RECIPE_HEAD := 16
const FONT_RECIPE_STEP := 14

const PANTRY_WIDTH := 230.0
const ORDER_WIDTH := 290.0
const STATION_HEIGHT := 210.0

var player: Player

## Hàng đơn của lượt này, đúng mảng mà bàn đấu đang giữ.
var orders: Array = []

## Những đơn hàng đã xếp chia sẻ lên BUBBLE trong lượt hiện tại.
var pending_shared: Dictionary = {}

## Thẻ đơn đang làm dở, rỗng nếu chưa chọn đơn nào.
var current: String = ""

## Nguyên liệu đang nằm trong từng máy: mã máy -> mảng mã nguyên liệu.
var bags: Dictionary = {}

## Thành phẩm đã ra ở từng máy, chờ kéo thẳng xuống cốc: mã máy -> mã thành phẩm.
var made: Dictionary = {}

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
	if _order_box == null:
		_build()


func begin(player_: Player, orders_: Array) -> void:
	if _order_box == null:
		_build()
	player = player_
	orders = orders_
	current = ""
	bags.clear()
	made.clear()
	cup.clear()
	served.clear()
	bar_scores.clear()
	reported = false
	overtime = false
	overtime_left = 0.0
	visible = true
	refresh()
	if is_done():
		finish.call_deferred()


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


## Đơn đã gửi hết từ trước nhưng lượt chưa chốt thì chốt luôn — xem chú thích
## tương ứng ở `RestaurantWork.start_overtime()`.
func start_overtime() -> void:
	if reported:
		return
	if is_done():
		finish()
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

	# CỐC chiếm trọn bề ngang: nó là chỗ duy nhất gom hàng, cả thành phẩm từ máy
	# lẫn nguyên liệu sống từ kệ.
	var cup_panel := _frame()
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
	column.add_child(cup_panel)

	# Khung công thức nằm dưới cùng, ngay dưới CỐC: mười ba món mà món nào cũng
	# hai chặng thì không ai nhớ nổi, phải có chỗ tra.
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
			head.text = I18n.text(Readout.name_of(SCOPE, current, CafeEvent.drink_name(drink)))
			head.add_theme_font_size_override("font_size", FONT_RECIPE_HEAD)
			head.add_theme_color_override("font_color", _live_color())
			_recipe_box.add_child(head)
			for line: String in CafeEvent.recipe_lines(drink):
				_recipe_box.add_child(_step(line, TEXT))
			return

	_recipe_box.add_child(_note(CafeEvent.say("recipe_hint")))
	_recipe_box.add_child(_note(CafeEvent.say("recipe_all") % CafeEvent.drinks().size()))
	for entry: Dictionary in CafeEvent.drinks():
		var name_line := Label.new()
		name_line.text = I18n.text(entry.get("name", ""))
		name_line.add_theme_font_size_override("font_size", FONT_RECIPE_HEAD)
		name_line.add_theme_color_override("font_color", ACCENT)
		_recipe_box.add_child(name_line)
		for line: String in CafeEvent.recipe_lines(entry.get("id", "")):
			_recipe_box.add_child(_step(line, MUTED))


## Một dòng của công thức, thụt vào cho dễ đọc. Cỡ chữ riêng, lớn hơn hẳn phần
## còn lại của màn hình — đây là chỗ người chơi đọc nhiều nhất trong lúc pha.
func _step(text: String, tint: Color) -> Label:
	var label := Label.new()
	label.text = "   %s" % I18n.text(text)
	label.add_theme_font_size_override("font_size", FONT_RECIPE_STEP)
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


## Bước phải làm NGAY BÂY GIỜ cho món của đơn đang chọn — cùng luật với
## `TeaStallWork._active_step()`. Máy đã đủ nguyên liệu mà chưa canh thanh chỉnh
## thì `raw` rỗng nhưng `station` vẫn trỏ đúng máy đó, để máy còn sáng viền chờ
## người chơi bấm chạy.
func _active_step(drink_id: String) -> Dictionary:
	var out := {"raw": [], "station": "", "cup": false}
	if drink_id.is_empty():
		return out
	for item: String in CafeEvent.drink_cup(drink_id):
		if cup.has(item):
			continue
		var made_entry := CafeEvent.product(item)
		if made_entry.is_empty():
			# Nguyên liệu sống ráp thẳng vào cốc, không qua máy nào.
			out["raw"] = [item]
			out["cup"] = true
			return out
		var station_id: String = made_entry.get("station", "")
		if String(made.get(station_id, "")) == item:
			# Thành phẩm đã sẵn ở máy, chỉ còn việc kéo nó xuống cốc.
			out["station"] = station_id
			out["cup"] = true
			return out
		# Thành phẩm chưa ra: bước hiện tại là máy này, dù còn thiếu nguyên liệu
		# hay đã đủ và chỉ còn chờ canh thanh chỉnh.
		var bag: Array = bags.get(station_id, [])
		var missing: Array = []
		for need_id: String in made_entry.get("needs", []):
			if not bag.has(need_id):
				missing.append(need_id)
		out["raw"] = missing
		out["station"] = station_id
		return out
	return out


func _refresh_pantry() -> void:
	for child in _pantry_box.get_children():
		_pantry_box.remove_child(child)
		child.queue_free()
	var marks := _wanted_marks()
	# Viền sáng bắt theo ĐƠN đang chọn chứ không theo màu: quầy không có trần đơn
	# mà chỉ có năm màu, nên hàng đợi dài là có hai đơn trùng màu.
	var live := ""
	var wanted: Array = []
	var step := {}
	if not current.is_empty():
		var order := _order(current)
		if not order.is_empty():
			live = String(order.get("color", ""))
			var drink: String = order.get("drink", "")
			wanted = CafeEvent.raw_needs(drink)
			step = _active_step(drink)
	var active_raw: Array = step.get("raw", [])
	for entry: Dictionary in CafeEvent.ingredients():
		var item_id: String = entry.get("id", "")
		var chip := ItemChip.new(item_id)
		chip.marks = marks.get(item_id, [])
		chip.live = live
		chip.wanted = wanted.has(item_id)
		chip.active = active_raw.has(item_id)
		_pantry_box.add_child(chip)


func _refresh_stations() -> void:
	var active_station := ""
	if not current.is_empty():
		var drink: String = _order(current).get("drink", "")
		active_station = String(_active_step(drink).get("station", ""))
	for child in _station_row.get_children():
		var station := child as StationBox
		if station == null:
			continue
		station.items = bags.get(station.station_id, [])
		station.product = String(made.get(station.station_id, ""))
		station.armed = CafeEvent.made_from(station.station_id, station.items) != ""
		station.round_index = bar_scores.size()
		station.active = station.station_id == active_station
		station.queue_redraw()


func _refresh_cup() -> void:
	_cup_box.items = cup
	_cup_box.drink = CafeEvent.cup_of(cup)
	_cup_box.active = not current.is_empty() \
		and bool(_active_step(_order(current).get("drink", "")).get("cup", false))
	_cup_box.tint = _live_color()
	_cup_box.queue_redraw()
	if cup.is_empty():
		_cup_note.text = CafeEvent.say("cup_idle")
	elif _cup_box.drink.is_empty():
		var names: PackedStringArray = []
		for item: String in cup:
			names.append(CafeEvent.item_name(item))
		_cup_note.text = "%s  ·  %s" % [
			String(CafeEvent.say("cup_building")) % ", ".join(names),
			CafeEvent.say("cup_unknown")]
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
		_order_box.add_child(_order_card(order))


## Một thẻ đơn, cùng khuôn với Quán ăn / Fast Food / Quán nước: món gọi, giá
## niêm yết, số tiền khách đã trả. Bấm vào thẻ để chọn nó, kéo cốc thả
## vào để giao — không có nút báo lỗi nào ở đây.
func _order_card(order: Dictionary) -> Control:
	var id: String = order.get("id", "")
	var done := served.has(id)
	var picked := id == current
	var tint := Color(String(order.get("color", "#b5744f")))

	var card := OrderCard.new(order)
	card.picked = picked
	card.done = done
	card.chosen.connect(_on_order_chosen)
	card.given.connect(_on_order_given)

	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.set_corner_radius_all(8)
	style.border_color = PANEL_LINE if done else tint
	style.set_border_width_all(3 if picked else (2 if done else 1))
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", style)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	card.add_child(column)

	var qty := int(order.get("qty", 1))
	var official := int(order.get("price", 0)) * qty
	var paid := int(order.get("paid", official))
	column.add_child(PhoneData.line("%s ×%d" % [CafeEvent.drink_name(order.get("drink", "")), qty],
		MUTED if done else TEXT, FONT_BODY))
	column.add_child(PhoneData.line("Giá niêm yết: %s" % Readout.plain_money(official),
		MUTED, FONT_NOTE))
	column.add_child(PhoneData.line("Khách đã trả: %s" % Readout.plain_money(paid),
		MUTED if official == paid else BAD, FONT_NOTE))

	if done:
		column.add_child(PhoneData.line(CafeEvent.say("order_done"), GOOD, FONT_NOTE, true))
	elif picked:
		column.add_child(PhoneData.line(CafeEvent.say("order_picked"), tint, FONT_NOTE, true))

	if Cos.order_has_error(order):
		var is_shared := bool(order.get("bubble_shared", false)) or pending_shared.has(id)
		var share := Button.new()
		share.text = tr("Đã chia sẻ lên BUBBLE") if is_shared else tr("Chia sẻ lên BUBBLE")
		share.disabled = is_shared
		share.add_theme_font_size_override("font_size", FONT_NOTE)
		if not is_shared:
			share.pressed.connect(func() -> void: shared_order.emit.call_deferred(id))
		column.add_child(share)
	return card


func _refresh_clock() -> void:
	if not is_instance_valid(_clock):
		return
	if reported:
		_clock.text = I18n.text("Đã chốt ca")
		_clock.add_theme_color_override("font_color", MUTED)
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


## Thả một thứ vào cốc: thành phẩm kéo THẲNG từ máy xuống, hoặc nguyên liệu sống
## lấy thẳng từ kệ như đá, đường, đào.
##
## `from_station` phân biệt hai đường ấy: đường thứ nhất mang mã MÁY chứ không
## mang mã thành phẩm, vì thứ phải nhấc đi là mẻ đang nằm trong máy đó.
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


## Giao ly cuối tự động chốt ca — xem `RestaurantWork._on_dish_served()`.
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
		finish.call_deferred()


# --- Kệ nguyên liệu ---------------------------------------------------------

class ItemChip extends Control:
	const HEIGHT := 32.0
	const DOT := 5.0
	const PULSE_SECONDS := 0.85

	var item_id: String
	var marks: Array = []
	var live: String = ""
	var wanted: bool = false

	## Đây có đúng là thứ CẦN NGAY BÂY GIỜ cho bước đang làm dở không — khác
	## `wanted`, vốn chỉ nói "có trong công thức", không nói "cần lúc này". Chỉ
	## nguyên liệu của bước hiện tại mới nhấp nháy.
	var active: bool = false

	var _time: float = 0.0

	func _init(item_id_: String) -> void:
		item_id = item_id_
		custom_minimum_size = Vector2(0.0, HEIGHT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		tooltip_text = CafeEvent.item_name(item_id)

	func _process(delta: float) -> void:
		if not active or not is_visible_in_tree():
			return
		_time += delta
		queue_redraw()

	func _draw() -> void:
		var font := get_theme_default_font()
		var box := Rect2(Vector2.ZERO, size)
		var glow := wanted and not live.is_empty()
		draw_rect(box, Color("#222735"))
		var line_color := Color(live) if glow else Color("#3a3f4c")
		if active and glow:
			# Bước đang cần đúng nguyên liệu này: viền nhấp nháy để mắt bắt được
			# ngay, không phải dò cả kệ.
			var swell := sin(fmod(_time, PULSE_SECONDS) / PULSE_SECONDS * PI)
			line_color.a = 0.2 + 0.8 * swell
			draw_rect(box, line_color, false, 4.0)
		else:
			draw_rect(box, line_color, false, 2.0 if glow else 1.0)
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
	const PULSE_SECONDS := 0.85

	var station_id: String
	var items: Array = []
	var product: String = ""
	var armed: bool = false
	var round_index: int = 0

	## Máy này có đang là chỗ của bước hiện tại không — xem chú thích ở
	## `ItemChip.active`.
	var active: bool = false

	## Vạch đang chạy: vị trí 0..1 và chiều đi.
	var running: bool = false
	var at: float = 0.0
	var going: float = 1.0

	var _time: float = 0.0

	func _init(station_id_: String) -> void:
		station_id = station_id_
		custom_minimum_size = Vector2(110.0, 140.0)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _process(delta: float) -> void:
		# Nhấp nháy chỉ chạy lúc CHƯA canh thanh chỉnh — vạch đang chạy đã đủ bắt
		# mắt rồi, hai hiệu ứng chồng lên nhau chỉ rối thêm.
		if active and not running and is_visible_in_tree():
			_time += delta
			queue_redraw()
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
		if click == null or not click.pressed:
			return
		# Đổ bỏ đi lối chuột phải, để chuột trái còn nguyên cho hai việc của máy:
		# chạy thanh canh chỉnh, và nhấc thành phẩm đã xong xuống cốc.
		if click.button_index == MOUSE_BUTTON_RIGHT:
			accept_event()
			if not items.is_empty() or not product.is_empty():
				cleared.emit(station_id)
			return
		if click.button_index != MOUSE_BUTTON_LEFT:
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
		if active and not done and not running:
			# Máy này là chỗ của bước hiện tại, và chưa xong: viền nhấp nháy.
			var swell := sin(fmod(_time, PULSE_SECONDS) / PULSE_SECONDS * PI)
			var line_color := Color("#f0c674")
			line_color.a = 0.2 + 0.8 * swell
			draw_rect(box, line_color, false, 4.0)
		else:
			draw_rect(box, Color("#7fc97f") if done else
				(Color("#f0c674") if armed or running else Color("#3a3f4c")), false,
				2.0 if done or armed or running else 1.0)
		draw_string(font, Vector2(8.0, 20.0), CafeEvent.station_name(station_id),
			HORIZONTAL_ALIGNMENT_LEFT, size.x - 16.0, 13, Color("#f0c674"))

		if done:
			draw_string(font, Vector2(8.0, 44.0), CafeEvent.item_name(product),
				HORIZONTAL_ALIGNMENT_LEFT, size.x - 16.0, 13, Color("#7fc97f"))
			draw_string(font, Vector2(8.0, size.y - 10.0), CafeEvent.say("station_done"),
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
		else:
			draw_string(font, Vector2(8.0, size.y - 10.0), CafeEvent.say("station_clear"),
				HORIZONTAL_ALIGNMENT_LEFT, size.x - 16.0, 11, Color("#6d7280"))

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


# --- Cốc --------------------------------------------------------------------

## Chỗ duy nhất gom hàng: nhận thành phẩm kéo thẳng từ máy xuống, và nguyên liệu
## sống kéo thẳng từ kệ. Đủ đúng một công thức thì thành ly và kéo được xuống thẻ
## đơn. Đổ cốc đi làm lại thì bấm CHUỘT PHẢI — chuột trái để dành cho việc kéo,
## nếu không thì vừa chạm vào ly đã xong là nó đổ đi mất.
class CupBox extends Control:
	signal dropped(item_id: String, from_station: bool)
	signal emptied()

	const PULSE_SECONDS := 0.85

	var items: Array = []
	var drink: String = ""
	var tint: Color = Color("#f0c674")

	## Bước hiện tại đang cần thả một thứ THẲNG vào cốc (nguyên liệu sống, hoặc
	## thành phẩm đã sẵn ở một máy) — xem chú thích ở `ItemChip.active`.
	var active: bool = false

	var _time: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(0.0, 112.0)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _process(delta: float) -> void:
		if not active or not is_visible_in_tree():
			return
		_time += delta
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_RIGHT:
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
		return bag.has("cafe_made") or bag.has("cafe_item")

	func _drop_data(_at: Vector2, payload: Variant) -> void:
		var bag := payload as Dictionary
		if bag.has("cafe_made"):
			dropped.emit(String(bag["cafe_made"]), true)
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
		if active and not full:
			var swell := sin(fmod(_time, PULSE_SECONDS) / PULSE_SECONDS * PI)
			var line_color := tint
			line_color.a = 0.2 + 0.8 * swell
			draw_rect(box, line_color, false, 4.0)
		else:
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

## Thẻ đơn của một khách: bấm để chọn, và nhận cú thả của cái cốc. Nội dung dựng
## bằng con chứ không tự vẽ — xem `CafeWork._order_card()`.
class OrderCard extends PanelContainer:
	signal chosen(order_id: String)
	signal given(order_id: String, drink_id: String)

	var order: Dictionary
	var picked: bool = false
	var done: bool = false

	func _init(order_: Dictionary) -> void:
		order = order_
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
