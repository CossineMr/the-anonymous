class_name FastfoodWork
extends Control

## Màn hình làm việc của Nhân viên Fast Food, thay hẳn chỗ bàn ô trong lúc còn
## hợp đồng với cửa hàng.
##
## Bốn khu, xếp đúng như bản phác của thiết kế:
##
##   ┌─────┬─────────┬────────┐
##   │     │ 2 khay  │ 3 gói  │
##   │  1  ├─────────┴────────┤
##   │ món │      4  đơn      │
##   └─────┴──────────────────┘
##
## Một đơn đi thế này: chọn một thẻ đơn ở khu 4 → kéo đúng món của nó từ khu 1
## lên khay khu 2 → bấm vào khay để chuyển sang đóng gói → căn vòng tròn bốn lần
## ở khu 3 → kéo gói hàng thả vào đúng thẻ đơn ở khu 4. Rồi tới đơn kế tiếp, cho
## tới khi hàng đợi cạn.
##
## Khác Quán ăn ở ba chỗ: hàng đợi KHÔNG có trần, danh sách món đứng yên (không
## phải đổi menu), và đóng gói là vòng tròn co vào tâm chứ không phải thanh gia
## tốc chạy ngang.
##
## Màn hình này không tự ghi gì vào nhân vật; xong ca thì gói lại thành một bản
## báo cáo rồi bắn `shift_reported`.

signal shift_reported(report: Dictionary)
signal changed()

## Người chơi bấm chia sẻ thông tin một thẻ đơn lên BUBBLE.
signal shared_order(order_id: String)

## Mọi tên món và số tiền trên màn này đi qua `Readout` dưới cái tên ấy, để cơ chế
## COS về sau chỉ tay được vào đúng một ô chữ của đúng màn hình này.
const SCOPE := Readout.SCOPE_FASTFOOD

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

const FONT_TITLE := 15
const FONT_BODY := 14
const FONT_NOTE := 12
const FONT_BIG := 19

const MENU_WIDTH := 268.0
const TOP_HEIGHT := 250.0
const ORDER_CARD_WIDTH := 250.0

## Màu của thẻ đơn đang làm dở. Fast Food mỗi lúc chỉ làm một đơn nên chỉ cần
## một màu, không phải cả bảng như Quán ăn.
const PICKED := Color("#f2c531")

var player: Player

## Hàng đơn của lượt này, đúng mảng mà bàn đấu đang giữ.
var orders: Array = []

## Những đơn hàng đã xếp chia sẻ lên BUBBLE trong lượt hiện tại.
var pending_shared: Dictionary = {}

## Đơn đang làm dở, rỗng nếu chưa chọn đơn nào.
var current: String = ""

## Món đã nhặt lên khay khu 2.
var tray: Array[String] = []

## Gói hàng đã đóng xong, chờ kéo xuống thẻ đơn.
var packed: Array[String] = []

## Đã căn xong mấy vòng cho gói đang đóng, và điểm của cả ca.
var pack_scores: Array[int] = []

## Cách người chơi xử lý từng đơn, và món đã bỏ vào gói gửi đi.
var takes: Dictionary = {}
var served: Dictionary = {}

var reported: bool = false
var overtime: bool = false
var overtime_left: float = 0.0

var _menu_box: VBoxContainer
var _tray_panel: PanelContainer
var _tray: TrayPanel
var _tray_note: Label
var _pack_panel: PanelContainer
var _pack: PackPanel
var _parcel: ParcelCard
var _pack_note: Label
var _order_panel: PanelContainer
var _order_strip: HBoxContainer
var _clock: Label
var _flash: Label
var _flash_timer: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	if _order_strip == null:
		_build()


func begin(player_: Player, orders_: Array) -> void:
	if _order_strip == null:
		_build()
	player = player_
	orders = orders_
	current = ""
	tray.clear()
	packed.clear()
	pack_scores.clear()
	takes.clear()
	served.clear()
	reported = false
	overtime = false
	overtime_left = 0.0
	_pack.reset()
	visible = true
	refresh()


## Đơn nào còn phải làm: chưa giao xong.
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
	for value: int in pack_scores:
		hits.append(value)
	var revenue := 0
	for order: Dictionary in orders:
		revenue += int(order.get("paid", 0))
	return {
		"takes": takes.duplicate(),
		"served": served.duplicate(true),
		"pack_scores": hits,
		"left": pending_orders(),
		"revenue": revenue,
	}


## Đơn đã gửi hết từ trước nhưng ca chưa chốt thì chốt luôn — xem chú thích
## tương ứng ở `RestaurantWork.start_overtime()`.
func start_overtime() -> void:
	if reported:
		return
	if is_done():
		finish()
		return
	overtime = true
	overtime_left = FastfoodEvent.overtime_seconds()
	_flash_note(FastfoodEvent.say("overtime_note") % int(overtime_left), ACCENT)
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
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_%s" % side, 10)
	add_child(margin)

	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 10)
	margin.add_child(split)

	split.add_child(_build_menu())

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	split.add_child(right)

	var top := HBoxContainer.new()
	top.custom_minimum_size = Vector2(0.0, TOP_HEIGHT)
	top.add_theme_constant_override("separation", 10)
	right.add_child(top)
	top.add_child(_build_tray())
	top.add_child(_build_pack())

	right.add_child(_build_orders())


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
	head.text = I18n.text(title)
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


# --- Khu 1: danh sách món ---------------------------------------------------

func _build_menu() -> Control:
	var parts := _zone(FastfoodEvent.zone_title("pantry"))
	var panel: PanelContainer = parts[0]
	panel.custom_minimum_size = Vector2(MENU_WIDTH, 0.0)
	var column: VBoxContainer = parts[1]
	column.add_child(PhoneData.line(
		FastfoodEvent.say("pantry_hint"), MUTED, FONT_NOTE, true))

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)

	_menu_box = VBoxContainer.new()
	_menu_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu_box.add_theme_constant_override("separation", 5)
	scroll.add_child(_menu_box)
	return panel


## Món nào đang được đơn nào cần: mã món -> mảng màu. Một món nhiều đơn cùng gọi
## thì mang nhiều chấm nhỏ, y như kệ nguyên liệu bên quán cà phê.
func _wanted_marks() -> Dictionary:
	var marks: Dictionary = {}
	for order: Dictionary in orders:
		var id: String = order.get("id", "")
		if served.has(id):
			continue
		var tint := String(order.get("color", "#f2c531"))
		for dish_id: String in order.get("items", []):
			if not marks.has(dish_id):
				marks[dish_id] = []
			var list: Array = marks[dish_id]
			if not list.has(tint):
				list.append(tint)
	return marks


func _fill_menu() -> void:
	for child in _menu_box.get_children():
		_menu_box.remove_child(child)
		child.queue_free()

	# Món của đơn đang làm thì sáng lên, khỏi phải dò tên trong hai mươi ô.
	var wanted: Array = _order_of(current).get("items", [])
	var live := not current.is_empty() and packed.is_empty() and not _pack.running
	var marks := _wanted_marks()
	var tint := _live_color()
	for entry: Dictionary in FastfoodEvent.dishes():
		var id: String = entry.get("id", "")
		var need := wanted.count(id) - tray.count(id)
		var chip := DishChip.make(id, entry.get("name", ""),
			int(entry.get("price", 0)), live, need > 0, need)
		chip.marks = marks.get(id, [])
		chip.tint = tint
		_menu_box.add_child(chip)


## Màu của đơn đang làm dở, dùng cho viền sáng và cho cái gói hàng.
func _live_color() -> Color:
	var order := _order_of(current)
	return Color(String(order.get("color", "#f2c531"))) if not order.is_empty() else PICKED


# --- Khu 2: khay tập hợp món ------------------------------------------------

func _build_tray() -> Control:
	var parts := _zone(FastfoodEvent.zone_title("tray"))
	_tray_panel = parts[0]
	_tray_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column: VBoxContainer = parts[1]

	_tray = TrayPanel.new()
	_tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tray.dropped.connect(_on_dish_dropped)
	_tray.taken_back.connect(_on_dish_taken_back)
	_tray.confirmed.connect(_on_tray_confirmed)
	column.add_child(_tray)

	_tray_note = PhoneData.line("", MUTED, FONT_NOTE, true)
	column.add_child(_tray_note)
	return _tray_panel


func _refresh_tray() -> void:
	var order := _order_of(current)
	_tray.items = tray
	_tray.taking = not current.is_empty() and packed.is_empty() and not _pack.running
	_tray.full = not order.is_empty() and FastfoodEvent.bag_matches(order, tray)
	_tray.queue_redraw()
	_tray_panel.add_theme_stylebox_override("panel", _panel_style(_tray.taking))

	if current.is_empty():
		_tray_note.text = I18n.text("Chọn một đơn ở khu dưới trước đã.")
	elif not packed.is_empty():
		_tray_note.text = I18n.text("Gói đã đóng xong, kéo nó xuống thẻ đơn.")
	elif _pack.running:
		_tray_note.text = I18n.text("Đang đóng gói.")
	elif tray.is_empty():
		_tray_note.text = FastfoodEvent.say("tray_empty")
	elif _tray.full:
		_tray_note.text = FastfoodEvent.say("tray_ready")
	else:
		_tray_note.text = I18n.text("Trên khay %d món, đơn cần %d." % [
			tray.size(), (order.get("items", []) as Array).size()])


func _on_dish_dropped(dish_id: String) -> void:
	if current.is_empty() or not packed.is_empty() or _pack.running:
		return
	if tray.size() >= FastfoodEvent.items_max():
		_flash_note(FastfoodEvent.say("tray_full") % FastfoodEvent.items_max(), BAD)
		return
	tray.append(dish_id)
	refresh()


func _on_dish_taken_back(index: int) -> void:
	if index < 0 or index >= tray.size() or not packed.is_empty() or _pack.running:
		return
	tray.remove_at(index)
	refresh()


## Bấm vào khay lần nữa là chốt: chuyển sang khu 3 và bắt đầu căn vòng.
func _on_tray_confirmed() -> void:
	if current.is_empty() or tray.is_empty() or not packed.is_empty() or _pack.running:
		return
	_pack.begin(FastfoodEvent.pack_speed(0))
	refresh()


# --- Khu 3: đóng gói bằng vòng tròn -----------------------------------------

func _build_pack() -> Control:
	var parts := _zone(FastfoodEvent.zone_title("pack"))
	_pack_panel = parts[0]
	_pack_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column: VBoxContainer = parts[1]

	_pack = PackPanel.new()
	_pack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pack.struck.connect(_on_pack_struck)
	column.add_child(_pack)

	# Gói hàng đóng xong là một cái khung THẬT chứ không phải hình vẽ trong khu
	# đóng gói: có khung mới cầm cả khung mà kéo xuống thẻ đơn được, và cái người
	# chơi kéo theo tay cũng là chính cái khung ấy chứ không phải mỗi dòng chữ.
	_parcel = ParcelCard.new()
	_parcel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_parcel.visible = false
	column.add_child(_parcel)

	_pack_note = PhoneData.line("", MUTED, FONT_NOTE, true)
	column.add_child(_pack_note)
	return _pack_panel


func _refresh_pack() -> void:
	var wrapped := not packed.is_empty()
	_pack.visible = not wrapped
	_parcel.visible = wrapped
	if wrapped:
		_parcel.show_parcel(packed, _live_color(), current)
	_pack.queue_redraw()
	_pack_panel.add_theme_stylebox_override("panel",
		_panel_style(_pack.running or wrapped))

	if _pack.running:
		_pack_note.text = FastfoodEvent.say("pack_hint") % (
			FastfoodEvent.pack_rounds() - _pack.done_rounds)
	elif not packed.is_empty():
		_pack_note.text = FastfoodEvent.say("pack_done")
	else:
		_pack_note.text = FastfoodEvent.say("pack_idle")


func _on_pack_struck(radius: float) -> void:
	pack_scores.append(FastfoodEvent.pack_score(radius))
	_pack.done_rounds += 1
	if _pack.done_rounds < FastfoodEvent.pack_rounds():
		_pack.begin(FastfoodEvent.pack_speed(_pack.done_rounds))
		refresh()
		return
	# Đủ bốn vòng: khay thành một gói hoàn chỉnh.
	packed = tray.duplicate()
	tray.clear()
	_pack.reset()
	refresh()


# --- Khu 4: danh sách đơn hàng ----------------------------------------------

func _build_orders() -> Control:
	var parts := _zone(FastfoodEvent.zone_title("order"))
	_order_panel = parts[0]
	_order_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var column: VBoxContainer = parts[1]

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

	# Hàng đợi Fast Food không có trần, nên dải đơn phải cuộn ngang thoải mái.
	var scroll := RestaurantWork.OrderStrip.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)

	_order_strip = HBoxContainer.new()
	_order_strip.add_theme_constant_override("separation", 8)
	scroll.add_child(_order_strip)
	return _order_panel


func _order_of(order_id: String) -> Dictionary:
	for order: Dictionary in orders:
		if order.get("id", "") == order_id:
			return order
	return {}


func _fill_orders() -> void:
	for child in _order_strip.get_children():
		_order_strip.remove_child(child)
		child.queue_free()

	if orders.is_empty():
		_order_strip.add_child(PhoneData.line(
			"Màn hình đơn trống trơn. Lượt này không ai đặt gì.", MUTED, FONT_BODY, true))
		return
	for order: Dictionary in orders:
		_order_strip.add_child(_order_card(order))


func _order_card(order: Dictionary) -> Control:
	var id: String = order.get("id", "")
	var sent: Array = served.get(id, [])
	var mine := current == id
	var tint := Color(String(order.get("color", "#f2c531")))

	var card := OrderCard.new()
	card.order_id = id
	# CHỈ thẻ của đơn đang làm mới nhận gói. Bản trước thiếu vế `mine` nên hễ có
	# gói trên tay là mọi thẻ chưa giao đều sáng lên và đều nhận — người chơi mới
	# đóng xong đơn thứ nhất mà cả hàng cùng sáng.
	card.accepts = mine and sent.is_empty() and not packed.is_empty()
	card.dropped.connect(_on_parcel_dropped)
	card.custom_minimum_size = Vector2(ORDER_CARD_WIDTH, 0.0)

	var style := StyleBoxFlat.new()
	style.bg_color = CARD
	style.set_corner_radius_all(8)
	# Đơn đã giao thì THÔI MÀU HẲN. Màu ở màn này nói "chỗ này còn việc" — giữ màu
	# cho đơn đã giao thì cả hàng cứ sáng rực lên suốt lượt, mắt không nhặt ra nổi
	# đơn nào còn phải làm.
	var settled := not sent.is_empty()
	if settled:
		style.border_color = PANEL_LINE
	else:
		# Mỗi đơn một màu riêng, giữ nguyên màu ấy dù đang chọn hay không — chọn
		# thì chỉ dày viền lên.
		style.border_color = tint
	style.set_border_width_all(2 if settled else (4 if card.accepts else (3 if mine else 2)))
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", style)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	card.add_child(column)

	for dish_id: String in order.get("items", []):
		column.add_child(PhoneData.line("· %s — %s" % [
			Readout.name_of(SCOPE, dish_id, FastfoodEvent.dish_name(dish_id)),
			Readout.money(SCOPE, dish_id, Readout.FIELD_PRICE,
				FastfoodEvent.dish_price(dish_id))],
			TEXT, FONT_BODY))

	# Hai con số của thẻ đơn hỏi Readout, và phép so bên dưới so trên chính con số
	# người chơi ĐỌC ĐƯỢC. Sự thật thì vẫn nằm ở `FastfoodEvent.really_off()`, nên
	# chỗ này không được dùng nó để quyết màu — dùng là lộ ngay cái bị bẻ.
	var shown_total := Readout.amount(SCOPE, id, Readout.FIELD_TOTAL,
		int(order.get("total", 0)))
	var shown_paid := Readout.amount(SCOPE, id, Readout.FIELD_PAID,
		int(order.get("paid", 0)))
	var money := HBoxContainer.new()
	money.add_theme_constant_override("separation", 14)
	money.add_child(PhoneData.line("%s: %s" % [
		FastfoodEvent.say("order_total"), Readout.plain_money(shown_total)],
		PRICE, FONT_NOTE))
	money.add_child(PhoneData.line("%s: %s" % [
		FastfoodEvent.say("order_paid"), Readout.plain_money(shown_paid)],
		PRICE if shown_total == shown_paid else BAD, FONT_NOTE))
	column.add_child(money)
	if shown_total != shown_paid:
		column.add_child(PhoneData.line(
			FastfoodEvent.say("order_mismatch"), BAD, FONT_NOTE))

	if not sent.is_empty():
		var names: PackedStringArray = []
		for dish_id: String in sent:
			names.append(Readout.name_of(SCOPE, dish_id,
				FastfoodEvent.dish_name(dish_id)))
		column.add_child(PhoneData.line("Đã giao: %s" % ", ".join(names), MUTED, FONT_NOTE, true))
	elif mine:
		column.add_child(PhoneData.line(FastfoodEvent.say("order_picked"), tint, FONT_NOTE))
	else:
		var pick := Button.new()
		pick.text = FastfoodEvent.say("order_pick")
		pick.add_theme_font_size_override("font_size", FONT_NOTE)
		pick.pressed.connect(func() -> void: _on_pick_order.call_deferred(id))
		column.add_child(pick)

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


func _on_pick_order(order_id: String) -> void:
	if served.has(order_id):
		return
	if not packed.is_empty() or _pack.running:
		_flash_note("Xong gói đang đóng dở đã rồi hẵng đổi đơn.", BAD)
		return
	current = order_id
	takes[order_id] = FastfoodEvent.TAKE_SERVE
	tray.clear()
	refresh()




## Thả gói hàng lên một thẻ đơn. Không kiểm xem có đúng đơn không — thả nhầm thẻ
## là giao nhầm khách, y như bên Quán ăn.
##
## Trong lượt ra quyết định (planning), hoàn thành hết đơn sẽ KHÔNG tự động chốt ca
## để người chơi có thể kiểm tra, chia sẻ bài lên BUBBLE... Cho tới khi bấm Kết thúc lượt
## hoặc hết giờ thì hệ thống mới chốt ca. Trong giờ làm bù (overtime) thì giao xong đơn
## cuối sẽ chốt ca ngay.
func _on_parcel_dropped(order_id: String) -> void:
	if packed.is_empty() or served.has(order_id):
		return
	served[order_id] = packed.duplicate()
	packed.clear()
	if current == order_id:
		current = ""
	refresh()
	if overtime and is_done():
		finish.call_deferred()


# --- Vẽ lại ------------------------------------------------------------------

func refresh() -> void:
	if player == null:
		return
	_fill_menu()
	_refresh_tray()
	_refresh_pack()
	_fill_orders()
	_refresh_clock()
	changed.emit()


func _refresh_clock() -> void:
	if not is_instance_valid(_clock):
		return
	if reported:
		_clock.text = I18n.text("Đã chốt ca")
		_clock.add_theme_color_override("font_color", MUTED)
		return
	if overtime:
		_clock.text = I18n.text("LÀM BÙ: %d giây · %d đơn"
			% [ceili(overtime_left), pending_orders()])
		_clock.add_theme_color_override("font_color", BAD)
		return
	if is_done():
		_clock.text = I18n.text("Đã xong đơn · Bấm Kết thúc lượt để chốt ca")
		_clock.add_theme_color_override("font_color", ACCENT)
		return
	_clock.text = I18n.text("Còn %d giây · %d đơn chờ"
		% [ceili(Lobby.planning_left), pending_orders()])
	_clock.add_theme_color_override("font_color",
		BAD if Lobby.planning_left <= 10.0 else MUTED)


func _flash_note(text: String, color: Color) -> void:
	if not is_instance_valid(_flash):
		return
	_flash.text = text
	_flash.add_theme_color_override("font_color", color)
	_flash_timer = 3.5


# --- Thẻ một món trên danh sách ---------------------------------------------

## Một món trong danh sách khu 1. Kéo nó thả lên khay là cách duy nhất đưa món
## vào đơn.
class DishChip extends Button:
	const PULSE_SECONDS := 1.8

	var dish_id: String = ""

	## Đơn đang làm còn thiếu thứ này không. Thiếu thì viên nhấp nháy viền màu của
	## chính đơn ấy.
	var wanted: bool = false

	## Màu của những đơn đang cần món này, và màu của đơn đang làm dở.
	var marks: Array = []
	var tint: Color = Color("#f2c531")

	var _time: float = 0.0

	static func make(id: String, name_: String, price: int, live: bool,
			wanted_: bool, left: int) -> DishChip:
		var chip := DishChip.new()
		chip.dish_id = id
		chip.wanted = wanted_ and live
		chip.text = "%s — %s%s" % [
			Readout.name_of(Readout.SCOPE_FASTFOOD, id, name_),
			Readout.money(Readout.SCOPE_FASTFOOD, id, Readout.FIELD_PRICE, price),
			"   ×%d" % left if wanted_ and left > 1 else ""]
		chip.alignment = HORIZONTAL_ALIGNMENT_LEFT
		chip.add_theme_font_size_override("font_size", 13)
		chip.disabled = not live
		if chip.wanted:
			# Chừa lề trong cho vòng sáng, y như viên nguyên liệu bên Quán ăn:
			# vẽ ra ngoài thì viền tràn khỏi khung cuộn.
			var style := StyleBoxFlat.new()
			style.bg_color = Color("#2a3140")
			style.set_corner_radius_all(4)
			style.content_margin_left = 12
			style.content_margin_right = 10
			style.content_margin_top = 7
			style.content_margin_bottom = 7
			for slot in ["normal", "hover", "pressed", "disabled"]:
				chip.add_theme_stylebox_override(slot, style)
		return chip

	func _process(delta: float) -> void:
		if not wanted or not is_visible_in_tree():
			return
		_time += delta
		queue_redraw()

	func _draw() -> void:
		# Chấm màu của những đơn đang cần món này, xếp từ phải sang — một món hai
		# đơn cùng gọi thì hai chấm, chứ không phủ hai màu lên cả viên.
		for i in marks.size():
			var at := Vector2(size.x - 12.0 - float(i) * 13.0, size.y * 0.5)
			draw_circle(at, 5.0, Color(String(marks[i])))
		if not wanted:
			return
		var swell := sin(fmod(_time, PULSE_SECONDS) / PULSE_SECONDS * PI)
		var glow := tint
		glow.a = 0.35 + 0.65 * swell
		draw_rect(Rect2(Vector2(1.5, 1.5), size - Vector2(3.0, 3.0)), glow, false, 3.0)

	func _get_drag_data(_at: Vector2) -> Variant:
		if disabled:
			return null
		var ghost := Label.new()
		ghost.text = Readout.name_of(Readout.SCOPE_FASTFOOD, dish_id,
			FastfoodEvent.dish_name(dish_id))
		ghost.add_theme_font_size_override("font_size", 13)
		ghost.add_theme_color_override("font_color", Color("#f0c674"))
		set_drag_preview(ghost)
		return {"fastfood_dish": dish_id}


# --- Khu 2: cái khay --------------------------------------------------------

## Khay tập hợp món: nhận cú thả từ khu 1, bấm vào một món để nhấc nó ra, bấm
## vào chỗ trống của khay để chốt và chuyển sang đóng gói.
class TrayPanel extends Control:
	signal dropped(dish_id: String)
	signal taken_back(index: int)
	signal confirmed()

	const SLOT_HEIGHT := 42.0
	const SLOT_GAP := 8.0

	var items: Array[String] = []
	var taking: bool = false
	var full: bool = false

	func _init() -> void:
		custom_minimum_size = Vector2(0.0, 150.0)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(event: InputEvent) -> void:
		if not (event is InputEventMouseButton):
			return
		var click := event as InputEventMouseButton
		if not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
			return
		accept_event()
		if not taking:
			return
		# Bấm trúng một món trên khay là nhấc nó ra; bấm chỗ khác là chốt khay.
		for i in items.size():
			if _slot(i).has_point(click.position):
				taken_back.emit(i)
				return
		confirmed.emit()

	func _can_drop_data(_at: Vector2, payload: Variant) -> bool:
		return taking and payload is Dictionary \
			and (payload as Dictionary).has("fastfood_dish")

	func _drop_data(_at: Vector2, payload: Variant) -> void:
		dropped.emit(String((payload as Dictionary)["fastfood_dish"]))

	func _slot(index: int) -> Rect2:
		return Rect2(10.0, 8.0 + float(index) * (SLOT_HEIGHT + SLOT_GAP),
			maxf(size.x - 20.0, 40.0), SLOT_HEIGHT)

	func _draw() -> void:
		var font := get_theme_default_font()
		if items.is_empty():
			var box := Rect2(10.0, 8.0, maxf(size.x - 20.0, 40.0), SLOT_HEIGHT)
			draw_rect(box, Color("#e8c96a" if taking else "#3a3f4c"), false, 2.0)
			return
		for i in items.size():
			var box := _slot(i)
			draw_rect(box, Color(0.16, 0.19, 0.26, 0.95))
			draw_rect(box, Color("#e8c96a") if taking else Color("#3a3f4c"), false, 2.0)
			draw_string(font, box.position + Vector2(10.0, SLOT_HEIGHT * 0.62),
				Readout.name_of(Readout.SCOPE_FASTFOOD, items[i],
					FastfoodEvent.dish_name(items[i])),
				HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 20.0, 14, Color("#e6eaf2"))
		if full:
			draw_string(font,
				Vector2(10.0, 8.0 + float(items.size()) * (SLOT_HEIGHT + SLOT_GAP) + 22.0),
				"▸ Bấm vào khay để đóng gói", HORIZONTAL_ALIGNMENT_LEFT,
				maxf(size.x - 20.0, 40.0), 14, Color("#9fd39f"))


# --- Khu 3: vòng tròn đóng gói ----------------------------------------------

## Minigame đóng gói: một vòng tròn co dần từ vành ngoài vào tâm.
##
## Càng để nó co sát tâm rồi mới bấm thì điểm càng cao — nhưng chạm tâm là vòng
## bung trở lại vành ngoài và cú bấm ấy chỉ còn điểm vét. Tốc độ co không đều,
## lúc nhanh lúc chậm, nên không canh bằng nhịp đếm được.
class PackPanel extends Control:
	signal struck(radius: float)

	var running: bool = false
	var done_rounds: int = 0

	## Bán kính còn lại, 1.0 là vành ngoài và 0.0 là tâm.
	var radius: float = 1.0
	var speed: float = 0.5
	var _time: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(0.0, 150.0)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func reset() -> void:
		running = false
		done_rounds = 0
		radius = 1.0
		queue_redraw()

	func begin(speed_: float) -> void:
		speed = speed_
		running = true
		radius = 1.0
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_time += delta
		if running:
			# Nhịp co không đều: nhân thêm một sóng chậm nên lúc trôi nhanh lúc
			# gần như đứng lại, không đếm nhịp mà canh được.
			var wobble := 0.65 + 0.7 * (0.5 + 0.5 * sin(_time * 2.3))
			radius -= speed * wobble * delta
			if radius <= 0.0:
				radius = 1.0
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if not (event is InputEventMouseButton) or not (event as InputEventMouseButton).pressed:
			return
		if (event as InputEventMouseButton).button_index != MOUSE_BUTTON_LEFT:
			return
		accept_event()
		if running:
			running = false
			struck.emit(radius)

	func _draw() -> void:
		var font := get_theme_default_font()
		var middle := size * 0.5
		var span := minf(size.x, size.y) * 0.42

		if not running:
			draw_arc(middle, span, 0.0, TAU, 48, Color("#3a3f4c"), 2.0)
			return

		# Vùng điểm vẽ thành mấy vòng đồng tâm, vòng trong cùng là chỗ ăn điểm nhất.
		var bands: Array = FastfoodEvent.work().get("pack_bands", [])
		for i in range(bands.size() - 1, -1, -1):
			var band: Dictionary = bands[i]
			var tint := Color("#9fd39f") if i == 0 else (
				Color("#5c8a56") if i == 1 else Color("#3d4a3d"))
			draw_circle(middle, span * float(band.get("radius", 1.0)), tint)
		draw_arc(middle, span, 0.0, TAU, 48, Color("#5c6270"), 2.0)

		# Vòng đang co.
		draw_arc(middle, maxf(span * radius, 1.0), 0.0, TAU, 48, Color("#f2c531"), 4.0)
		draw_string(font, Vector2(0.0, size.y - 4.0),
			"%d điểm" % FastfoodEvent.pack_score(radius),
			HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, Color("#f2d9a8"))


## Thẻ đơn của Fast Food. Khác thẻ của Quán ăn ở chỗ nó nhận GÓI HÀNG chứ không
## nhận một hộp món lẻ — trước đây ô này mượn thẳng thẻ của Quán ăn, mà thẻ ấy chỉ
## nhận payload "dish", nên gói hàng kéo xuống bao nhiêu lần cũng không thả được.
class OrderCard extends PanelContainer:
	signal dropped(order_id: String)

	var order_id: String = ""
	var accepts: bool = false

	func _can_drop_data(_at: Vector2, payload: Variant) -> bool:
		return accepts and payload is Dictionary and (payload as Dictionary).has("parcel")

	func _drop_data(_at: Vector2, _payload: Variant) -> void:
		dropped.emit(order_id)


## Gói hàng đã đóng xong: một cái khung thật, cầm cả khung mà kéo xuống thẻ đơn.
##
## Trước đây gói chỉ là hình vẽ bên trong khu đóng gói, và khu ấy gửi đi một gói
## dữ liệu mà thẻ đơn không nhận — kéo bao nhiêu cũng không thả được. Giờ chính
## cái khung này là chỗ cầm, và cái chạy theo tay cũng là bản sao của nó.
class ParcelCard extends PanelContainer:
	var items: Array = []
	var tint: Color = Color("#f2c531")

	## Đơn mà gói này đang đóng cho. Chỉ dùng làm chỗ chỉ tay của `Readout`: dòng
	## tổng tiền trên gói là một ô chữ, mà ô chữ nào cũng phải gọi được tên.
	var parcel_id: String = ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		size_flags_vertical = Control.SIZE_SHRINK_CENTER


	func show_parcel(items_: Array, tint_: Color, order_id: String = "") -> void:
		items = items_.duplicate()
		tint = tint_
		parcel_id = order_id
		add_theme_stylebox_override("panel", _skin())
		for child in get_children():
			remove_child(child)
			child.queue_free()
		add_child(_body())
		tooltip_text = "Kéo cả gói này xuống thẻ đơn đang sáng ở dưới."


	func _skin() -> StyleBoxFlat:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#2b3242")
		style.border_color = tint
		style.set_border_width_all(3)
		style.set_corner_radius_all(8)
		for side: String in ["left", "right", "top", "bottom"]:
			style.set("content_margin_%s" % side, 12.0)
		return style


	func _body() -> VBoxContainer:
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 3)
		# Cộng trên GIÁ THẬT, chỉ con chữ mới đi qua Readout: tổng của gói cũng là
		# một ô chữ bẻ được, nên nó có số riêng chứ không phải tổng của mấy con số
		# bên trên cộng lại.
		var total := 0
		for id: String in items:
			total += FastfoodEvent.dish_price(id)
			column.add_child(PhoneData.line("· %s — %s" % [
				Readout.name_of(Readout.SCOPE_FASTFOOD, id, FastfoodEvent.dish_name(id)),
				Readout.money(Readout.SCOPE_FASTFOOD, id, Readout.FIELD_PRICE,
					FastfoodEvent.dish_price(id))],
				Color("#e6eaf2"), 13))
		column.add_child(PhoneData.line("Tổng: %s"
			% Readout.money(Readout.SCOPE_FASTFOOD, parcel_id, Readout.FIELD_TOTAL, total),
			Color("#e8c96a"), 15))
		return column


	func _get_drag_data(_at: Vector2) -> Variant:
		if items.is_empty():
			return null
		# Cái chạy theo tay là một bản sao của chính cái khung, không phải một dòng
		# chữ trần.
		var ghost := ParcelCard.new()
		ghost.custom_minimum_size = size
		ghost.show_parcel(items, tint, parcel_id)
		ghost.modulate.a = 0.9
		set_drag_preview(ghost)
		return {"parcel": true}
