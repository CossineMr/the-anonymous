class_name RestaurantWork
extends Control

## Màn hình làm việc của Nhân viên quán ăn, thay hẳn chỗ bàn ô trong lúc còn hợp
## đồng với quán.
##
## Chia làm năm khu như bản phác của thiết kế:
##
##   ┌─────┬──────────────────┐
##   │     │        2  menu   │
##   │  1  ├─────────┬────────┤
##   │ kho │  3 bếp  │ 5 món  │
##   │     ├─────────┴────────┤
##   │     │      4  đơn      │
##   └─────┴──────────────────┘
##
## Một ca đi như sau: khu 4 xếp các đơn đang chờ thành từng thẻ, cuộn ngang bằng
## con lăn chuột. Với mỗi đơn, người chơi quyết định nhận hay báo sai thanh toán,
## rồi tra cẩm nang mà kéo nguyên liệu từ khu 1 thả vào chảo ở khu 3 — nguyên
## liệu thả vào thì trôi nổi trong chảo. Đủ khít một công thức thì nhóm lửa, canh
## bốn lần, món hiện ra ở khu 5. Rồi kéo chính món ấy thả vào thẻ đơn nào muốn
## gửi. Thả nhầm thẻ là gửi nhầm món — và đó chính là chỗ COS ra tay.
##
## Màn hình này KHÔNG tự ghi gì vào nhân vật. Làm xong nó gói cả ca thành một bản
## báo cáo rồi bắn `shift_reported`; bàn đấu đem bản ấy phát cho cả bàn, và mọi
## máy cùng chạy `RestaurantEvent.resolve_shift()` với đúng bản đó.

## Ca đã khép lại, kèm bản báo cáo để gửi đi.
signal shift_reported(report: Dictionary)

## Người chơi vừa làm xong một việc đáng để bàn đấu vẽ lại cột bên phải.
signal changed()

const BG := Color("#12141a")
const PANEL := Color("#1b1f28")
const PANEL_LINE := Color("#333744")
const LIVE_LINE := Color("#e8c96a")
const CARD := Color("#222735")
const TEXT := Color("#e6eaf2")
const MUTED := Color("#989daa")
const ACCENT := Color("#f0c674")
const GOOD := Color("#7fc97f")
const BAD := Color("#e0574f")
const PRICE := Color("#e8c96a")

## Cỡ chữ dùng chung. Cả màn hình đọc từ đây để không chỗ nào lạc cỡ.
const FONT_TITLE := 15
const FONT_BODY := 14
const FONT_NOTE := 12
const FONT_BIG := 19

const PANTRY_WIDTH := 268.0
const MENU_HEIGHT := 132.0
const ORDER_HEIGHT := 218.0
const ORDER_CARD_WIDTH := 268.0

## Màu riêng của từng đơn đã nhận, theo đúng thứ tự thẻ nằm trong khu 4.
##
## Đơn nhận rồi thì viền thẻ sáng lên bằng màu của nó, và mọi nguyên liệu thuộc
## công thức món ấy cũng toả ra đúng màu đó ở kệ kho. Nguyên liệu nằm trong công
## thức của nhiều đơn thì toả nhiều vòng, mỗi vòng một màu — nhìn kệ là biết ngay
## thứ nào đang cần cho đơn nào, khỏi phải dò tên trong tám mươi lăm ô.
##
## Không có màu đỏ trong bảng này: đỏ khắp màn hình đang dành cho chuyện hỏng —
## tiền không khớp, uy tín tụt — nên lấy nó làm màu một đơn bình thường là gây
## hiểu lầm.
const ORDER_COLORS: Array[Color] = [
	Color("#f2c531"),  ## vàng tươi
	Color("#5ec269"),  ## xanh lục
	Color("#4bb4e6"),  ## xanh dương
]

const ORDER_COLOR_WORDS: Array[String] = ["vàng", "xanh lục", "xanh dương"]

var player: Player

## Hàng đơn của lượt này, đúng mảng mà bàn đấu đang giữ.
var orders: Array = []

## Nguyên liệu đang trôi trong chảo.
var basket: Array[String] = []

## Số lần bốc nhầm nguyên liệu trong ca này.
var fumbles: int = 0

## Cách người chơi đã xử lý từng đơn: id đơn -> TAKE_*.
var takes: Dictionary = {}

## Món đã bỏ vào hộp gửi đi: id đơn -> id món.
var served: Dictionary = {}

## Điểm của từng lần canh lửa trong cả ca.
var cook_scores: Array[int] = []

## Món đang nằm trên khay thành phẩm, rỗng nếu bếp chưa ra món nào.
var plated: String = ""

## Menu vừa đăng trong ca này, rỗng nếu lượt này không phải lượt đổi menu.
var new_menu: Array[String] = []

## Năm món quán yêu cầu cho menu mới.
var wanted: Array[String] = []

## Ca đã gửi báo cáo đi chưa.
var reported: bool = false

## Đang trong 20 giây làm nốt của Giai đoạn Thực thi, và còn mấy giây.
var overtime: bool = false
var overtime_left: float = 0.0

var _pantry: VBoxContainer
var _menu_panel: PanelContainer
var _menu_box: VBoxContainer
var _stove_panel: PanelContainer
var _stove: StovePanel
var _stove_note: Label
var _plate_panel: PanelContainer
var _plate_box: VBoxContainer
var _order_panel: PanelContainer
var _order_strip: HBoxContainer
var _order_scroll: ScrollContainer
var _clock: Label
var _picker: PanelContainer
var _picker_grid: HFlowContainer
var _picker_asked: Label
var _picker_done: Button
var _picker_chosen: Array[String] = []
var _flash: Label
var _flash_timer: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build()


## Mở một ca mới. Gọi mỗi khi người chơi bước vào ca của lượt.
func begin(player_: Player, orders_: Array, wanted_: Array) -> void:
	player = player_
	orders = orders_
	wanted.clear()
	for id: String in wanted_:
		wanted.append(id)
	basket.clear()
	fumbles = 0
	takes.clear()
	served.clear()
	cook_scores.clear()
	plated = ""
	new_menu.clear()
	reported = false
	overtime = false
	overtime_left = 0.0
	_stove.reset()
	visible = true
	refresh()


## Đơn nào còn phải làm: chưa quyết, hoặc đã nhận mà chưa gửi món.
##
## Đơn đã báo sai thanh toán thì không tính: báo là huỷ, quán khỏi nấu.
func pending_orders() -> int:
	var left := 0
	for order: Dictionary in orders:
		var id: String = order.get("id", "")
		if takes.get(id, RestaurantEvent.TAKE_NONE) == RestaurantEvent.TAKE_REPORT:
			continue
		if not served.has(id):
			left += 1
	return left


## Ca này đã xong việc chưa: gửi hết đơn, và nếu có nhiệm vụ menu thì đã đăng.
func is_done() -> bool:
	return pending_orders() == 0 and (wanted.is_empty() or not new_menu.is_empty())


## Bản báo cáo của ca để gửi cho cả bàn.
func report() -> Dictionary:
	var plain: Array = []
	for id: String in new_menu:
		plain.append(id)
	var hits: Array = []
	for value: int in cook_scores:
		hits.append(value)
	return {
		"takes": takes.duplicate(),
		"served": served.duplicate(),
		"cook_scores": hits,
		"fumbles": fumbles,
		"overtime": overtime and pending_orders() > 0,
		"menu": plain,
	}


## Bước vào 20 giây làm nốt trong Giai đoạn Thực thi.
func start_overtime() -> void:
	if reported or is_done():
		return
	overtime = true
	overtime_left = RestaurantEvent.overtime_seconds()
	_flash_note(RestaurantEvent.say("overtime_note") % int(overtime_left), ACCENT)
	refresh()


## Chốt ca và gửi báo cáo đi. Gọi đúng một lần cho mỗi ca.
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
			# Hết giờ mà đơn chưa xong: hệ thống gửi hộ, người chơi chịu phạt.
			finish()


# --- Dựng khung -------------------------------------------------------------

func _build() -> void:
	var back := ColorRect.new()
	back.color = BG
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_%s" % side, 10)
	add_child(margin)

	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 10)
	margin.add_child(split)

	split.add_child(_build_pantry())

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	split.add_child(right)

	right.add_child(_build_menu())

	var middle := HBoxContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_theme_constant_override("separation", 10)
	right.add_child(middle)
	middle.add_child(_build_stove())
	middle.add_child(_build_plate())

	right.add_child(_build_order())

	_picker = _build_picker()
	add_child(_picker)


## Khung một khu: viền, tiêu đề, rồi phần ruột do bên gọi nhét vào.
func _zone(title: String) -> Array:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style(false))

	var pad := MarginContainer.new()
	for side in ["left", "right"]:
		pad.add_theme_constant_override("margin_%s" % side, 10)
	for side in ["top", "bottom"]:
		pad.add_theme_constant_override("margin_%s" % side, 8)
	panel.add_child(pad)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	pad.add_child(column)

	var head := Label.new()
	head.text = title
	head.add_theme_color_override("font_color", ACCENT)
	head.add_theme_font_size_override("font_size", FONT_TITLE)
	column.add_child(head)
	return [panel, column, head]


func _panel_style(live: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.border_color = LIVE_LINE if live else PANEL_LINE
	style.set_border_width_all(2 if live else 1)
	style.set_corner_radius_all(10)
	return style


# --- Khu 1: kho nguyên liệu -------------------------------------------------

func _build_pantry() -> Control:
	var parts := _zone(RestaurantEvent.zone_title("pantry"))
	var panel: PanelContainer = parts[0]
	panel.custom_minimum_size = Vector2(PANTRY_WIDTH, 0.0)
	var column: VBoxContainer = parts[1]

	column.add_child(PhoneData.line(
		RestaurantEvent.say("pantry_hint"), MUTED, FONT_NOTE, true))

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)

	_pantry = VBoxContainer.new()
	_pantry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pantry.add_theme_constant_override("separation", 6)
	scroll.add_child(_pantry)
	return panel


## Màu của đơn thứ mấy trong khu 4.
func order_color(index: int) -> Color:
	return ORDER_COLORS[index % ORDER_COLORS.size()]


## Nguyên liệu nào đang được đơn nào cần: id nguyên liệu -> mảng màu.
##
## Chỉ những đơn ĐÃ NHẬN và chưa gửi mới góp màu vào đây. Nhận đơn xong là cả kệ
## kho tự sáng lên đúng những thứ mình cần — đó là chỗ thay cho việc dò tên.
func _wanted_colors() -> Dictionary:
	var out := {}
	for i in orders.size():
		var order: Dictionary = orders[i]
		var id: String = order.get("id", "")
		if not _order_live(order) or served.has(id):
			continue
		var tint := order_color(i)
		for item: String in RestaurantEvent.recipe(
				order.get("shown_dish", order.get("dish", ""))):
			if not out.has(item):
				out[item] = []
			(out[item] as Array).append(tint)
	return out


## Màu của những đơn đã nhận đang chờ đúng món này.
func _colors_for(dish_id: String) -> Array:
	var out: Array = []
	for i in orders.size():
		var order: Dictionary = orders[i]
		var id: String = order.get("id", "")
		if not _order_live(order) or served.has(id):
			continue
		if order.get("shown_dish", order.get("dish", "")) == dish_id:
			out.append(order_color(i))
	return out


## Đơn này còn phải làm không: đã nhận, và không phải đơn đã báo sai tiền.
##
## Báo sai thanh toán là huỷ đơn — quán không nấu món cho một đơn mà tiền vào
## không khớp, nên nó rời khỏi bếp ngay lúc bấm.
func _order_live(order: Dictionary) -> bool:
	return takes.get(order.get("id", ""), RestaurantEvent.TAKE_NONE) \
		== RestaurantEvent.TAKE_CONFIRM


func _fill_pantry() -> void:
	for child in _pantry.get_children():
		_pantry.remove_child(child)
		child.queue_free()

	# Kho chỉ mở khi bếp còn chỗ: đang canh lửa hay khay còn món chưa gửi thì thôi.
	var live := plated.is_empty() and not _stove.running
	var glow := _wanted_colors()
	for group: Dictionary in RestaurantEvent.groups():
		_pantry.add_child(PhoneData.line(group.get("name", ""), MUTED, FONT_NOTE))
		var shelf := HFlowContainer.new()
		shelf.add_theme_constant_override("h_separation", 6)
		shelf.add_theme_constant_override("v_separation", 6)
		_pantry.add_child(shelf)
		for item: Dictionary in group.get("items", []):
			var id: String = item.get("id", "")
			shelf.add_child(Chip.make(id, item.get("name", ""), live, basket.has(id),
				glow.get(id, [])))


# --- Khu 2: menu ------------------------------------------------------------

func _build_menu() -> Control:
	var parts := _zone(RestaurantEvent.zone_title("menu"))
	_menu_panel = parts[0]
	_menu_panel.custom_minimum_size = Vector2(0.0, MENU_HEIGHT)
	_menu_box = parts[1]
	return _menu_panel


func _fill_menu() -> void:
	_clear_after(_menu_box, 1)

	var due := not wanted.is_empty() and new_menu.is_empty()
	_menu_panel.add_theme_stylebox_override("panel", _panel_style(due))

	var board: Array = new_menu if not new_menu.is_empty() else RestaurantEvent.menu()
	var grid := HFlowContainer.new()
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 2)
	for id: String in board:
		grid.add_child(PhoneData.line("%s — %d $" % [
			RestaurantEvent.dish_name(id), RestaurantEvent.official_price(id)],
			TEXT, FONT_BODY))
	_menu_box.add_child(grid)

	if not new_menu.is_empty():
		_menu_box.add_child(PhoneData.line(
			"Menu mới đã đăng, khách sẽ thấy từ lượt sau.", GOOD, FONT_NOTE, true))
		return
	if not due:
		_menu_box.add_child(PhoneData.line(
			RestaurantEvent.say("menu_locked_hint"), MUTED, FONT_NOTE, true))
		return

	var open := Button.new()
	open.text = RestaurantEvent.say("menu_task_hint")
	open.add_theme_font_size_override("font_size", FONT_BODY)
	open.pressed.connect(_open_picker)
	_menu_box.add_child(open)


# --- Khu 3: bếp -------------------------------------------------------------

func _build_stove() -> Control:
	var parts := _zone(RestaurantEvent.zone_title("stove"))
	_stove_panel = parts[0]
	_stove_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column: VBoxContainer = parts[1]

	_stove = StovePanel.new()
	_stove.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stove.dropped.connect(_on_ingredient_dropped)
	_stove.struck.connect(_on_stove_struck)
	_stove.lit_up.connect(_on_stove_lit)
	column.add_child(_stove)

	_stove_note = PhoneData.line("", MUTED, FONT_NOTE, true)
	column.add_child(_stove_note)
	return _stove_panel


func _refresh_stove() -> void:
	var cooking := _stove.running or not cook_scores.is_empty()
	_stove_panel.add_theme_stylebox_override("panel",
		_panel_style(plated.is_empty() and (not basket.is_empty() or cooking)))
	_stove.taking = plated.is_empty() and not _stove.running
	_stove.ready_dish = RestaurantEvent.dish_for_ingredients(basket)
	_stove.rounds_left = RestaurantEvent.cook_rounds() - _stove.done_rounds
	_stove.queue_redraw()

	if not plated.is_empty():
		_stove_note.text = "Khay còn món chưa gửi. Gửi xong mới nấu tiếp được."
	elif _stove.running:
		_stove_note.text = RestaurantEvent.say("stove_hint") % _stove.rounds_left
	elif not _stove.ready_dish.is_empty():
		_stove_note.text = "%s — %s" % [RestaurantEvent.dish_name(_stove.ready_dish),
			RestaurantEvent.say("stove_ready")]
	elif basket.is_empty():
		_stove_note.text = RestaurantEvent.say("stove_idle")
	else:
		_stove_note.text = "Trong chảo %d thứ, chưa khít công thức nào." % basket.size()


func _on_ingredient_dropped(ingredient_id: String) -> void:
	if not plated.is_empty() or _stove.running:
		return
	if basket.has(ingredient_id):
		# Bấm lại thứ đã ở trong chảo thì nhấc nó ra, cho người chơi sửa được tay.
		basket.erase(ingredient_id)
		_stove.take_out(ingredient_id)
		refresh()
		return
	basket.append(ingredient_id)
	_stove.drop_in(ingredient_id)
	refresh()


func _on_stove_lit() -> void:
	if _stove.ready_dish.is_empty():
		_flash_note("Chảo chưa khít công thức nào. Tra lại cẩm nang ở thẻ đơn.", BAD)
		return
	_stove.arm(RestaurantEvent.cook_speed(_stove.done_rounds))


func _on_stove_struck(offset: float) -> void:
	var score := RestaurantEvent.cook_score(offset)
	cook_scores.append(score)
	_stove.done_rounds += 1
	if _stove.done_rounds < RestaurantEvent.cook_rounds():
		_stove.arm(RestaurantEvent.cook_speed(_stove.done_rounds))
		refresh()
		return
	# Đủ bốn lần canh: món ra lò, chảo sạch, bếp sẵn sàng cho nồi sau.
	plated = _stove.ready_dish
	basket.clear()
	_stove.reset()
	refresh()


# --- Khu 5: thành phẩm ------------------------------------------------------

func _build_plate() -> Control:
	var parts := _zone(RestaurantEvent.zone_title("plate"))
	_plate_panel = parts[0]
	_plate_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_plate_box = parts[1]
	return _plate_panel


func _fill_plate() -> void:
	_clear_after(_plate_box, 1)
	_plate_panel.add_theme_stylebox_override("panel", _panel_style(not plated.is_empty()))

	if plated.is_empty():
		_plate_box.add_child(PhoneData.line(
			RestaurantEvent.say("plate_empty"), MUTED, FONT_BODY, true))
		if not cook_scores.is_empty():
			_plate_box.add_child(PhoneData.line("Đã canh lửa %d lần trong ca này."
				% cook_scores.size(), MUTED, FONT_NOTE))
		return

	# Khay mang màu của chính đơn đang chờ món này, nên nhìn khay là biết thả vào
	# thẻ nào. Nhiều đơn cùng đặt món ấy thì khay toả nhiều vòng, mỗi vòng một màu.
	var tray := DishTray.make(plated, _colors_for(plated))
	_plate_box.add_child(tray)
	_plate_box.add_child(PhoneData.line(RestaurantEvent.say("plate_hint"),
		MUTED, FONT_NOTE, true))

	var marks: PackedStringArray = []
	var last := cook_scores.slice(maxi(cook_scores.size() - RestaurantEvent.cook_rounds(), 0))
	for value: int in last:
		marks.append(str(value))
	var total := 0
	for value: int in last:
		total += value
	_plate_box.add_child(PhoneData.line("Bếp: %s = %d điểm" % [" + ".join(marks), total],
		GOOD if total >= 300 else (MUTED if total >= 200 else BAD), FONT_NOTE))


# --- Khu 4: đơn của khách ---------------------------------------------------

func _build_order() -> Control:
	var parts := _zone(RestaurantEvent.zone_title("order"))
	_order_panel = parts[0]
	_order_panel.custom_minimum_size = Vector2(0.0, ORDER_HEIGHT)
	var column: VBoxContainer = parts[1]

	# Đồng hồ của ca nằm ngay cạnh tiêu đề khu đơn: đây là chỗ mắt người chơi ở
	# lâu nhất, mà thời gian thì là thứ ép họ nhanh tay.
	var head: Label = parts[2]
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.remove_child(head)
	var row := HBoxContainer.new()
	row.add_child(head)
	_flash = PhoneData.line("", MUTED, FONT_NOTE)
	_flash.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_flash.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_flash)
	_clock = PhoneData.line("", MUTED, FONT_BODY)
	row.add_child(_clock)
	column.add_child(row)

	# Nhiều đơn cùng lúc thì xếp ngang thành một dải, lăn chuột để trượt qua lại.
	_order_scroll = OrderStrip.new()
	_order_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_order_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_order_scroll)

	_order_strip = HBoxContainer.new()
	_order_strip.add_theme_constant_override("separation", 8)
	_order_scroll.add_child(_order_strip)
	return _order_panel


func _fill_orders() -> void:
	for child in _order_strip.get_children():
		_order_strip.remove_child(child)
		child.queue_free()

	if orders.is_empty():
		_order_strip.add_child(PhoneData.line(
			"Máy đặt món im lìm. Lượt này quán không có đơn nào.", MUTED, FONT_BODY, true))
		return
	for i in orders.size():
		_order_strip.add_child(_order_card(orders[i], i))


## Một thẻ đơn: khung chữ nhật riêng, và cũng là chỗ thả món khi gửi hàng.
##
## Đơn đã nhận thì viền thẻ mang màu riêng của nó, và đúng màu ấy toả ra ở kệ kho
## trên những nguyên liệu của món này.
func _order_card(order: Dictionary, index: int) -> Control:
	var id: String = order.get("id", "")
	var shown: String = order.get("shown_dish", order.get("dish", ""))
	var qty := int(order.get("qty", 1))
	var staff := int(order.get("staff_price", 0)) * qty
	var paid := int(order.get("paid", 0))
	var take: String = takes.get(id, RestaurantEvent.TAKE_NONE)
	var sent: String = served.get(id, "")

	var cancelled := take == RestaurantEvent.TAKE_REPORT
	var card := OrderCard.new()
	card.order_id = id
	card.accepts = sent.is_empty() and take == RestaurantEvent.TAKE_CONFIRM
	card.dropped.connect(_on_dish_served)
	card.custom_minimum_size = Vector2(ORDER_CARD_WIDTH, 0.0)
	var tint := order_color(index)
	var style := StyleBoxFlat.new()
	style.bg_color = CARD
	style.set_corner_radius_all(8)
	if cancelled:
		style.border_color = MUTED
	elif not sent.is_empty():
		style.border_color = tint.darkened(0.35)
	elif card.accepts:
		style.border_color = tint
	else:
		style.border_color = PANEL_LINE
	style.set_border_width_all(4 if card.accepts else 2)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", style)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	card.add_child(column)

	column.add_child(PhoneData.line("%s ×%d" % [
		RestaurantEvent.dish_name(shown), qty],
		tint if card.accepts else TEXT, FONT_BIG))
	column.add_child(PhoneData.line(order.get("customer", ""), MUTED, FONT_NOTE))

	column.add_child(PhoneData.line("%s: %d $" % [
		RestaurantEvent.say("order_menu_price"), staff], PRICE, FONT_BODY))
	column.add_child(PhoneData.line("%s: %d $" % [
		RestaurantEvent.say("order_paid"), paid],
		PRICE if staff == paid else BAD, FONT_BODY))
	if staff != paid:
		column.add_child(PhoneData.line(
			RestaurantEvent.say("order_mismatch"), BAD, FONT_BODY))

	if cancelled:
		# Báo sai thanh toán là huỷ đơn: quán không nấu, khách được hoàn tiền và
		# nhận thông báo. Thẻ nằm đó cho người chơi biết mình đã quyết gì thôi.
		column.add_child(PhoneData.line(
			RestaurantEvent.say("order_reported"), MUTED, FONT_BODY, true))
		return card

	if not sent.is_empty():
		column.add_child(PhoneData.line("Đã gửi: %s" % RestaurantEvent.dish_name(sent),
			GOOD, FONT_BODY))
		return card

	if take == RestaurantEvent.TAKE_NONE:
		var buttons := VBoxContainer.new()
		buttons.add_theme_constant_override("separation", 4)
		buttons.add_child(_card_button(RestaurantEvent.say("order_confirm"),
			func() -> void: _on_take(id, RestaurantEvent.TAKE_CONFIRM)))
		buttons.add_child(_card_button(RestaurantEvent.say("order_report"),
			func() -> void: _on_take(id, RestaurantEvent.TAKE_REPORT)))
		column.add_child(buttons)
		return card

	column.add_child(PhoneData.line(
		RestaurantEvent.say("order_confirmed"), MUTED, FONT_NOTE, true))
	column.add_child(PhoneData.line(
		"Nguyên liệu của món này đang toả viền %s ở kho." % _color_word(index),
		tint, FONT_NOTE, true))
	column.add_child(PhoneData.line("Công thức: %s" % _recipe_line(shown),
		MUTED, FONT_NOTE, true))
	return card


## Tên gọi dân dã của màu đơn, để dòng nhắc ở thẻ đọc ra thành tiếng người.
func _color_word(index: int) -> String:
	return ORDER_COLOR_WORDS[index % ORDER_COLOR_WORDS.size()]


func _card_button(text: String, on_press: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", FONT_NOTE)
	button.pressed.connect(func() -> void: on_press.call_deferred())
	return button


## Công thức in ra cho người chơi đối chiếu, đánh dấu thứ đã nằm trong chảo.
func _recipe_line(dish_id: String) -> String:
	var parts: PackedStringArray = []
	for id: String in RestaurantEvent.recipe(dish_id):
		var name_ := RestaurantEvent.ingredient_name(id)
		parts.append("[%s]" % name_ if basket.has(id) else name_)
	return ", ".join(parts)


func _on_take(order_id: String, choice: String) -> void:
	if takes.has(order_id):
		return
	takes[order_id] = choice
	refresh()
	# Huỷ nốt đơn cuối cùng cũng là hết việc của ca.
	if is_done():
		finish()


## Thả khay thành phẩm lên một thẻ đơn: món trong khay đi vào hộp của đơn ấy.
##
## Không kiểm xem có đúng món không. Thả nhầm thẻ là gửi nhầm món, và người mua
## sẽ thấy điều đó khi mở túi ra — đó là cái giá của việc tin vào con chữ trên
## màn hình mình đang nhìn.
func _on_dish_served(order_id: String) -> void:
	# Đơn chưa nhận thì chưa gửi được: phải quyết chuyện tiền nong trước đã.
	if plated.is_empty() or served.has(order_id) or not takes.has(order_id):
		return
	served[order_id] = plated
	plated = ""
	refresh()
	if is_done():
		finish()


# --- Cửa sổ chọn menu -------------------------------------------------------

func _build_picker() -> PanelContainer:
	var holder := PanelContainer.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.visible = false
	var dim := StyleBoxFlat.new()
	dim.bg_color = Color(0.02, 0.02, 0.03, 0.78)
	holder.add_theme_stylebox_override("panel", dim)
	return holder


func _open_picker() -> void:
	for child in _picker.get_children():
		_picker.remove_child(child)
		child.queue_free()
	_picker_chosen.clear()

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_picker.add_child(center)
	var board := PanelContainer.new()
	board.add_theme_stylebox_override("panel", _panel_style(true))
	board.custom_minimum_size = Vector2(680.0, 0.0)
	center.add_child(board)

	var pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_%s" % side, 16)
	board.add_child(pad)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	pad.add_child(column)
	column.add_child(PhoneData.line(RestaurantEvent.say("menu_picker_title"), ACCENT, 18))
	column.add_child(PhoneData.line(
		RestaurantEvent.say("menu_picker_hint") % wanted.size(), MUTED, FONT_NOTE, true))

	_picker_asked = PhoneData.line("", TEXT, FONT_BODY, true)
	column.add_child(_picker_asked)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0.0, 320.0)
	column.add_child(scroll)
	_picker_grid = HFlowContainer.new()
	_picker_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_picker_grid.add_theme_constant_override("h_separation", 6)
	_picker_grid.add_theme_constant_override("v_separation", 6)
	scroll.add_child(_picker_grid)

	_picker_done = Button.new()
	_picker_done.text = RestaurantEvent.say("menu_picker_done")
	_picker_done.add_theme_font_size_override("font_size", FONT_BODY)
	_picker_done.pressed.connect(_on_menu_posted)
	column.add_child(_picker_done)

	_redraw_picker()
	_picker.visible = true


## Vẽ lại ô yêu cầu và lưới món. Mỗi lần bấm một món là dựng lại cả lưới, nên nút
## vừa bấm tự xoá chính mình — vì thế mọi cú bấm đều đẩy sang khung hình sau.
func _redraw_picker() -> void:
	if not is_instance_valid(_picker_grid):
		return
	var asks: PackedStringArray = []
	for id: String in wanted:
		asks.append("%s %s" % ["✔" if _picker_chosen.has(id) else "☐",
			RestaurantEvent.dish_name(id)])
	_picker_asked.text = "Quán yêu cầu: %s" % "   ".join(asks)
	_picker_done.disabled = _picker_chosen.size() != wanted.size()

	for child in _picker_grid.get_children():
		_picker_grid.remove_child(child)
		child.queue_free()
	for entry: Dictionary in RestaurantEvent.dishes():
		var id: String = entry.get("id", "")
		var button := Button.new()
		button.toggle_mode = true
		button.button_pressed = _picker_chosen.has(id)
		button.text = "%s — %d $" % [entry.get("name", ""), int(entry.get("price", 0))]
		button.add_theme_font_size_override("font_size", FONT_NOTE)
		button.custom_minimum_size = Vector2(210.0, 0.0)
		button.pressed.connect(func() -> void: _toggle_dish.call_deferred(id))
		_picker_grid.add_child(button)


func _toggle_dish(dish_id: String) -> void:
	if _picker_chosen.has(dish_id):
		_picker_chosen.erase(dish_id)
	elif _picker_chosen.size() < wanted.size():
		_picker_chosen.append(dish_id)
	_redraw_picker()


## Đăng menu vừa chọn. Menu này chưa thay bảng ngay — nó chỉ được ghi vào bản báo
## cáo, và tới lúc ca khép lại mới thành menu công khai của lượt sau.
func _on_menu_posted() -> void:
	new_menu.clear()
	for id: String in _picker_chosen:
		new_menu.append(id)
	_picker.visible = false
	refresh()
	if is_done():
		finish()


# --- Vẽ lại ------------------------------------------------------------------

## Xoá mọi con từ vị trí `keep` trở đi, giữ lại phần đầu đã dựng sẵn.
func _clear_after(box: Control, keep: int) -> void:
	for i in range(box.get_child_count() - 1, keep - 1, -1):
		var child := box.get_child(i)
		box.remove_child(child)
		child.queue_free()


func refresh() -> void:
	if player == null:
		return
	_fill_pantry()
	_fill_menu()
	_refresh_stove()
	_fill_plate()
	_fill_orders()
	_refresh_clock()
	changed.emit()


## Đồng hồ của ca. Trong lượt suy nghĩ thì đây là đồng hồ chung của cả bàn; sang
## Giai đoạn Thực thi thì nó là 20 giây làm nốt của riêng người chơi.
func _refresh_clock() -> void:
	if not is_instance_valid(_clock):
		return
	if reported:
		_clock.text = "Đã chốt ca"
		_clock.add_theme_color_override("font_color", MUTED)
		return
	if overtime:
		_clock.text = "LÀM NỐT: %d giây" % ceili(overtime_left)
		_clock.add_theme_color_override("font_color", BAD)
		return
	_clock.text = "Còn %d giây · %d đơn chờ" % [ceili(Lobby.planning_left), pending_orders()]
	_clock.add_theme_color_override("font_color",
		BAD if Lobby.planning_left <= 10.0 else MUTED)


func _flash_note(text: String, color: Color) -> void:
	if not is_instance_valid(_flash):
		return
	_flash.text = text
	_flash.add_theme_color_override("font_color", color)
	_flash_timer = 3.5


# --- Viên nguyên liệu kéo được ----------------------------------------------

## Một viên nguyên liệu trên kệ kho. Kéo nó thả vào bếp là cách duy nhất đưa
## nguyên liệu vào chảo.
class Chip extends Button:
	## Vòng sáng nở ra rồi tắt trong chừng này giây. Chậm vừa đủ để mắt bắt kịp
	## chứ không nhấp nháy loạn lên.
	const PULSE_SECONDS := 1.8

	## Bề dày một vòng và khoảng cách giữa hai vòng liền nhau.
	const RING_WIDTH := 2.0
	const RING_GAP := 3.0

	var ingredient_id: String = ""

	## Màu của những đơn đang cần thứ này. Rỗng thì viên nằm im.
	var tints: Array = []

	var _time: float = 0.0

	static func make(id: String, name_: String, live: bool, used: bool,
			tints_: Array) -> Chip:
		var chip := Chip.new()
		chip.ingredient_id = id
		chip.text = name_
		chip.tints = tints_
		chip.add_theme_font_size_override("font_size", 13)
		chip.disabled = not live or used
		if used:
			chip.modulate = Color(0.55, 0.8, 0.55)
		if not tints_.is_empty():
			# Vòng sáng vẽ Ở TRONG viên chứ không toả ra ngoài: kệ kho nằm trong
			# một khung cuộn, mà vẽ ra ngoài mép viên thì vòng tràn cả ra ngoài
			# khung, đè lên viên bên cạnh và lòi khỏi cửa sổ.
			#
			# Nên viên tự nở ra để chứa chỗ ấy, và mấy vòng nằm gọn bên trong.
			chip.add_theme_stylebox_override("normal", Chip.room(tints_.size()))
			chip.add_theme_stylebox_override("hover", Chip.room(tints_.size()))
			chip.add_theme_stylebox_override("pressed", Chip.room(tints_.size()))
			chip.add_theme_stylebox_override("disabled", Chip.room(tints_.size()))
		return chip

	## Nền của viên đang sáng, chừa sẵn lề trong đủ cho `count` vòng.
	static func room(count: int) -> StyleBoxFlat:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#242a36")
		style.set_corner_radius_all(4)
		var pad := Chip.ring_room(count)
		style.content_margin_left = pad + 6.0
		style.content_margin_right = pad + 6.0
		style.content_margin_top = pad + 2.0
		style.content_margin_bottom = pad + 2.0
		return style

	static func ring_room(count: int) -> float:
		return float(count) * (RING_WIDTH + RING_GAP)

	func _process(delta: float) -> void:
		if tints.is_empty() or not is_visible_in_tree():
			return
		_time += delta
		queue_redraw()

	func _draw() -> void:
		if tints.is_empty():
			return
		# Mỗi màu một vòng, vòng ngoài cùng sát mép viên rồi lần lượt thụt vào.
		# Cả chùm cùng đậm lên rồi cùng nhạt đi theo một nhịp, nên nhìn ra ngay là
		# một khối chứ không phải mấy đường viền rời rạc.
		var beat := fmod(_time, PULSE_SECONDS) / PULSE_SECONDS
		var swell := sin(beat * PI)
		for i in tints.size():
			var pad := RING_WIDTH * 0.5 + float(i) * (RING_WIDTH + RING_GAP)
			var ring := Rect2(Vector2(pad, pad), size - Vector2(pad, pad) * 2.0)
			if ring.size.x <= 0.0 or ring.size.y <= 0.0:
				break
			var tint: Color = tints[i]
			tint.a = 0.35 + 0.65 * swell
			draw_rect(ring, tint, false, RING_WIDTH)

	func _get_drag_data(_at: Vector2) -> Variant:
		if disabled:
			return null
		var ghost := Label.new()
		ghost.text = text
		ghost.add_theme_font_size_override("font_size", 13)
		ghost.add_theme_color_override("font_color", Color("#f0c674"))
		set_drag_preview(ghost)
		return {"ingredient": ingredient_id}


## Khay thành phẩm: kéo được, và chỗ thả là một thẻ đơn ở khu 4.
class DishTray extends PanelContainer:
	const RING_WIDTH := 3.0
	const RING_GAP := 4.0

	var dish_id: String = ""

	## Màu của những đơn đang chờ đúng món này, vẽ thành mấy vòng trong lòng khay.
	var tints: Array = []

	var _time: float = 0.0

	static func make(id: String, tints_: Array) -> DishTray:
		var tray := DishTray.new()
		tray.dish_id = id
		tray.tints = tints_
		var pad := float(maxi(tints_.size(), 1)) * (RING_WIDTH + RING_GAP)
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#2b3242")
		# Khay mang màu của đơn đang chờ nó; không đơn nào chờ thì để màu trung
		# tính, và đó cũng là dấu hiệu người chơi vừa nấu một món chẳng ai đặt.
		style.border_color = tints_[0] if not tints_.is_empty() else Color("#7f838d")
		style.set_border_width_all(2)
		style.set_corner_radius_all(8)
		style.content_margin_left = pad + 10.0
		style.content_margin_right = pad + 10.0
		style.content_margin_top = pad + 8.0
		style.content_margin_bottom = pad + 8.0
		tray.add_theme_stylebox_override("panel", style)

		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 2)
		column.add_child(PhoneData.line(RestaurantEvent.dish_name(id),
			Color("#e6eaf2"), 19))
		column.add_child(PhoneData.line(
			"Kéo thả vào thẻ đơn cùng màu để gửi" if not tints_.is_empty()
				else "Món này không đơn nào đang chờ",
			Color("#989daa"), 12))
		tray.add_child(column)
		return tray

	func _process(delta: float) -> void:
		if tints.is_empty() or not is_visible_in_tree():
			return
		_time += delta
		queue_redraw()

	func _draw() -> void:
		if tints.is_empty():
			return
		var swell := sin(fmod(_time, Chip.PULSE_SECONDS) / Chip.PULSE_SECONDS * PI)
		for i in tints.size():
			var pad := RING_WIDTH * 0.5 + float(i) * (RING_WIDTH + RING_GAP)
			var ring := Rect2(Vector2(pad, pad), size - Vector2(pad, pad) * 2.0)
			if ring.size.x <= 0.0 or ring.size.y <= 0.0:
				break
			var tint: Color = tints[i]
			tint.a = 0.4 + 0.6 * swell
			draw_rect(ring, tint, false, RING_WIDTH)

	func _get_drag_data(_at: Vector2) -> Variant:
		var ghost := Label.new()
		ghost.text = RestaurantEvent.dish_name(dish_id)
		ghost.add_theme_font_size_override("font_size", 17)
		ghost.add_theme_color_override("font_color",
			tints[0] if not tints.is_empty() else Color("#f0c674"))
		set_drag_preview(ghost)
		return {"dish": dish_id}


## Thẻ một đơn hàng. Nhận cú thả của khay thành phẩm.
class OrderCard extends PanelContainer:
	signal dropped(order_id: String)

	var order_id: String = ""
	var accepts: bool = false

	func _can_drop_data(_at: Vector2, payload: Variant) -> bool:
		return accepts and payload is Dictionary and (payload as Dictionary).has("dish")

	func _drop_data(_at: Vector2, _payload: Variant) -> void:
		dropped.emit(order_id)


## Dải đơn nằm ngang: con lăn chuột trượt ngang thay vì trượt dọc.
class OrderStrip extends ScrollContainer:
	const WHEEL_STEP := 90

	func _gui_input(event: InputEvent) -> void:
		if not (event is InputEventMouseButton):
			return
		var click := event as InputEventMouseButton
		if not click.pressed:
			return
		if click.button_index == MOUSE_BUTTON_WHEEL_DOWN \
				or click.button_index == MOUSE_BUTTON_WHEEL_RIGHT:
			scroll_horizontal += WHEEL_STEP
			accept_event()
		elif click.button_index == MOUSE_BUTTON_WHEEL_UP \
				or click.button_index == MOUSE_BUTTON_WHEEL_LEFT:
			scroll_horizontal -= WHEEL_STEP
			accept_event()


# --- Bếp lửa ----------------------------------------------------------------

## Khu bếp: cái chảo nhận nguyên liệu thả vào, ngọn lửa hoạt ảnh, và thanh gia
## tốc để canh vạch.
##
## Nguyên liệu thả vào thì TRÔI NỔI trong chảo — mỗi thứ một quỹ đạo riêng, dập
## dềnh quanh miệng chảo — chứ không xếp thành danh sách. Nhìn cái chảo là thấy
## ngay mình đã bỏ vào những gì.
class StovePanel extends Control:
	signal dropped(ingredient_id: String)
	signal struck(offset: float)
	signal lit_up()

	const BAR_HEIGHT := 28.0
	const BAR_MARGIN := 16.0
	const FLOAT_FONT := 13

	var taking: bool = false        ## đang nhận nguyên liệu thả vào
	var running: bool = false       ## vạch đang chạy
	var ready_dish: String = ""     ## chảo đang khít công thức nào
	var done_rounds: int = 0        ## đã canh xong mấy lần cho nồi này
	var rounds_left: int = 0

	## Vị trí vạch và tâm vùng đích, tính theo phần chiều dài thanh.
	var marker: float = 0.0
	var target: float = 0.5
	var speed: float = 0.9
	var _dir: float = 1.0
	var _time: float = 0.0

	## Nguyên liệu đang trôi: mỗi thứ một { id, name, tâm, biên độ, nhịp, pha }.
	var _floating: Array[Dictionary] = []

	func _init() -> void:
		custom_minimum_size = Vector2(0.0, 220.0)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func reset() -> void:
		running = false
		done_rounds = 0
		marker = 0.0
		_dir = 1.0
		_floating.clear()
		queue_redraw()

	## Một thứ vừa rơi vào chảo: cho nó một quỹ đạo riêng để không thứ nào trôi
	## giống thứ nào.
	func drop_in(id: String) -> void:
		var slot := _floating.size()
		_floating.append({
			"id": id,
			"name": RestaurantEvent.ingredient_name(id),
			"x": 0.18 + fmod(float(slot) * 0.37, 0.64),
			"y": 0.16 + fmod(float(slot) * 0.23, 0.52),
			"sway": 0.02 + fmod(float(slot) * 0.011, 0.03),
			"beat": 0.7 + fmod(float(slot) * 0.31, 1.1),
			"phase": float(slot) * 1.7,
		})
		queue_redraw()

	func take_out(id: String) -> void:
		for i in _floating.size():
			if _floating[i].get("id", "") == id:
				_floating.remove_at(i)
				queue_redraw()
				return

	## Nạp lại thanh cho lần canh tiếp theo.
	func arm(speed_: float) -> void:
		speed = speed_
		running = true
		marker = 0.0
		_dir = 1.0
		target = randf_range(0.2, 0.8)
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_time += delta
		if running:
			marker += _dir * speed * delta
			if marker >= 1.0:
				marker = 1.0
				_dir = -1.0
			elif marker <= 0.0:
				marker = 0.0
				_dir = 1.0
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if not (event is InputEventMouseButton) or not (event as InputEventMouseButton).pressed:
			return
		if (event as InputEventMouseButton).button_index != MOUSE_BUTTON_LEFT:
			return
		accept_event()
		if running:
			running = false
			struck.emit(absf(marker - target))
			return
		lit_up.emit()

	func _can_drop_data(_at: Vector2, payload: Variant) -> bool:
		return taking and payload is Dictionary and (payload as Dictionary).has("ingredient")

	func _drop_data(_at: Vector2, payload: Variant) -> void:
		dropped.emit(String((payload as Dictionary)["ingredient"]))

	func _draw() -> void:
		var middle := Vector2(size.x * 0.5, size.y * 0.5)
		_draw_flame(middle)
		_draw_floating()
		if running:
			_draw_bar()

	## Ngọn lửa vẽ thẳng bằng đa giác, không cần tấm tranh nào: ba lưỡi lửa cao
	## thấp lệch nhau, mỗi lưỡi phập phồng theo một nhịp riêng.
	func _draw_flame(at: Vector2) -> void:
		var alive := running or not ready_dish.is_empty()
		var base := 34.0 if alive else 20.0
		var hot := Color("#e8703a") if alive else Color("#4a4f5c")
		var core := Color("#f0c96a") if alive else Color("#5c6270")
		for i in 3:
			var offset := float(i - 1) * base * 0.55
			var wobble := 1.0 + 0.22 * sin(_time * (5.0 + float(i) * 1.7) + float(i))
			var high := base * (1.5 if i == 1 else 1.05) * wobble
			var wide := base * (0.5 if i == 1 else 0.36)
			_draw_blade(at + Vector2(offset, 0.0), wide, high, hot)
			_draw_blade(at + Vector2(offset, 0.0), wide * 0.5, high * 0.55, core)
		draw_rect(Rect2(at.x - base * 1.5, at.y + 6.0, base * 3.0, 5.0), Color("#3a3f4c"))

	func _draw_blade(at: Vector2, wide: float, high: float, color: Color) -> void:
		draw_colored_polygon(PackedVector2Array([
			at + Vector2(0.0, 0.0),
			at + Vector2(-wide, -high * 0.35),
			at + Vector2(-wide * 0.4, -high * 0.8),
			at + Vector2(0.0, -high),
			at + Vector2(wide * 0.4, -high * 0.8),
			at + Vector2(wide, -high * 0.35),
		]), color)

	## Mấy thứ đang trôi trong chảo: viên bo góc mang tên nguyên liệu, dập dềnh
	## quanh chỗ của mình.
	func _draw_floating() -> void:
		var font := get_theme_default_font()
		for item: Dictionary in _floating:
			var sway: float = float(item["sway"])
			var beat: float = float(item["beat"])
			var phase: float = float(item["phase"])
			var at := Vector2(
				(float(item["x"]) + sway * sin(_time * beat + phase)) * size.x,
				(float(item["y"]) + sway * 1.6 * cos(_time * beat * 0.8 + phase)) * size.y)
			var label: String = item["name"]
			var span := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, FLOAT_FONT)
			var box := Rect2(at, span + Vector2(14.0, 8.0))
			draw_rect(box, Color(0.16, 0.19, 0.26, 0.92), true, -1.0)
			draw_rect(box, Color("#e8a35a"), false, 1.0)
			draw_string(font, at + Vector2(7.0, span.y + 1.0), label,
				HORIZONTAL_ALIGNMENT_LEFT, -1, FLOAT_FONT, Color("#f2d9a8"))

	## Thanh gia tốc: nền, vùng đích ba lớp, rồi cái vạch đang chạy.
	func _draw_bar() -> void:
		var top := size.y - BAR_HEIGHT - 8.0
		var left := BAR_MARGIN
		var wide := maxf(size.x - BAR_MARGIN * 2.0, 40.0)
		draw_rect(Rect2(left, top, wide, BAR_HEIGHT), Color("#0e1015"))

		var bands := [
			[float(RestaurantEvent.work().get("cook_near", 0.175)), Color("#3d4a3d")],
			[float(RestaurantEvent.work().get("cook_good", 0.1)), Color("#5c8a56")],
			[float(RestaurantEvent.work().get("cook_core", 0.045)), Color("#9fd39f")],
		]
		for band: Array in bands:
			var half: float = band[0]
			var from := clampf(target - half, 0.0, 1.0)
			var to := clampf(target + half, 0.0, 1.0)
			draw_rect(Rect2(left + from * wide, top, (to - from) * wide, BAR_HEIGHT), band[1])

		draw_rect(Rect2(left + marker * wide - 2.0, top - 4.0, 4.0, BAR_HEIGHT + 8.0),
			Color("#f0c674"))
