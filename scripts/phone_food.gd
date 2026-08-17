class_name PhoneFood
extends VBoxContainer

## Ứng dụng đồ ăn: thực đơn của các hàng quán trong thành phố, kèm giá và mức
## đổi đói khát của từng món.
##
## Đặt món ở đây không ăn ngay, mà cũng không có ngay ở cuối lượt: món phải qua
## bếp rồi qua đường mới tới tay, nên đặt lượt này thì hai lượt nữa mới cầm được.
## Món của quán ăn còn đi qua tay một người chơi khác — nhân viên quán là người
## bốc hộp, và họ bốc nhầm được.
##
## Ba mục trong ứng dụng:
##
##   THỰC ĐƠN  — chọn món, bấm thêm vào giỏ;
##   GIỎ HÀNG  — món đã chọn kèm số lượng, một nút đặt cho cả giỏ;
##   ĐƠN ĐÃ NHẬN — biên nhận của những đơn đã tới.

## Mọi tên món và số tiền trong ứng dụng này đi qua `Readout` dưới cái tên ấy, để
## cơ chế COS về sau chỉ tay được vào đúng một ô chữ của đúng ứng dụng này.
const SCOPE := Readout.SCOPE_NGON_GO

const CARD := Color("#181c24")
const TEXT := Color("#dfe3ea")
const MUTED := Color("#7f838d")
const PRICE := Color("#e8c96a")
const HUNGER := Color("#e0a34f")
const THIRST := Color("#5bc0eb")
const GOOD := Color("#7fc97f")
const BAD := Color("#e0574f")
const ACCENT := Color("#f0c674")

## Thẻ lọc hàng quán: thẻ đang chọn sáng hẳn lên, mấy thẻ kia chìm vào nền.
const TAG_ON := Color("#eef1f5")
const TAG_ON_TEXT := Color("#161a21")
const TAG_OFF := Color("#252a34")
const TAG_HEIGHT := 26.0

## Một nấc con lăn chuột đẩy hàng thẻ đi bao nhiêu.
const TAG_STEP := 48

## Người chơi đặt cả giỏ: mỗi phần tử { id, qty }.
signal ordered(lines: Array)

## Người chơi bấm chia sẻ một biên nhận giao sai lên BUBBLE.
signal shared_wrong_order(receipt_id: String)

const TAB_MENU := "menu"
const TAB_CART := "cart"
const TAB_ORDERS := "orders"

## Những dòng đã bấm đặt trong lượt này nhưng chưa tới Giai đoạn Thực thi: mỗi
## dòng { id, qty }. Bàn đấu cập nhật, mục Đơn đã đặt đọc để hiện chúng ngay —
## bấm xong là thấy đơn của mình chuyển sang bên ấy, không phải chờ hết lượt.
var placed_lines: Array = []

var player: Player

## Tiền của những món đã đặt trong lượt này nhưng chưa tới Giai đoạn Thực thi.
var pending_cost: int = 0

## Những biên nhận giao hàng sai đã xếp đăng lên BUBBLE trong lượt hiện tại.
var pending_receipt_shares: Dictionary = {}

## Giỏ hàng đang gom: id hàng hoá -> số lượng. Giỏ chỉ nằm trong máy, chưa tốn
## đồng nào cho tới khi bấm đặt.
var cart: Dictionary = {}

var _tab: String = TAB_MENU

## Hàng quán đang lọc ở mục Thực đơn, rỗng nghĩa là xem tất cả.
var _place: String = ""

## Chỗ cuộn của từng vùng, giữ lại qua mỗi lần dựng lại trang. Thêm một món vào
## giỏ là cả trang dựng lại từ đầu, mà người chơi thì đang đứng giữa danh sách:
## bật về đầu trang sau mỗi lần bấm thì chọn món thứ hai đã thấy phiền.
##
## Khoá là mã mục cho danh sách dọc, còn hàng thẻ lọc thì dùng KEY_TAGS.
var _scroll_at: Dictionary = {}

## Vùng cuộn của lần dựng gần nhất theo từng khoá: mã khoá -> [vùng cuộn, ngang].
var _live: Dictionary = {}

const KEY_TAGS := "tags"


func setup(player_: Player) -> void:
	player = player_
	_build()


func refresh() -> void:
	_build()


## Giỏ đã bấm đặt rồi thì dọn sạch, khỏi đặt lại lần nữa trong cùng một lượt.
func clear_cart() -> void:
	cart.clear()
	_tab = TAB_MENU
	_build()


func _build() -> void:
	_save_scroll()
	for child in get_children():
		remove_child(child)
		child.queue_free()

	add_theme_constant_override("separation", 8)

	var wallet := PanelContainer.new()
	wallet.add_theme_stylebox_override("panel", PhoneData.card_style(Color("#1d222c")))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	column.add_child(PhoneData.line(tr("Còn tiêu được: %d $") % _left(), PRICE, 13))
	column.add_child(PhoneData.line(
		tr("Đặt lượt này thì hai lượt nữa hàng mới vào túi: quán phải làm, shipper phải chạy."),
		MUTED, 10, true))
	wallet.add_child(column)
	add_child(wallet)

	add_child(_tabs())

	match _tab:
		TAB_CART:
			_build_cart()
		TAB_ORDERS:
			_build_orders()
		_:
			_build_menu()


func _tabs() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	for entry: Array in [
			[TAB_MENU, tr("Thực đơn")],
			[TAB_CART, tr("Giỏ hàng")],
			[TAB_ORDERS, tr("Đơn đã đặt")]]:
		var id: String = entry[0]
		var button := Button.new()
		button.toggle_mode = true
		button.button_pressed = _tab == id
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 11)
		button.pressed.connect(func() -> void: _switch.call_deferred(id))

		if id == TAB_CART and _cart_count() > 0:
			button.text = ""
			var hbox := HBoxContainer.new()
			hbox.alignment = BoxContainer.ALIGNMENT_CENTER
			hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			hbox.add_theme_constant_override("separation", 4)

			var title_label := Label.new()
			title_label.text = I18n.text(entry[1])
			title_label.add_theme_font_size_override("font_size", 11)
			hbox.add_child(title_label)

			var count_badge := Label.new()
			count_badge.name = "CartCountBadge"
			count_badge.text = str(_cart_count())
			count_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			count_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			count_badge.add_theme_font_size_override("font_size", 10)
			count_badge.add_theme_color_override("font_color", Color("#ffffff"))

			var badge_style := StyleBoxFlat.new()
			badge_style.bg_color = Color("#e0574f")
			badge_style.set_corner_radius_all(6)
			badge_style.content_margin_left = 5
			badge_style.content_margin_right = 5
			badge_style.content_margin_top = 1
			badge_style.content_margin_bottom = 1
			count_badge.add_theme_stylebox_override("normal", badge_style)

			hbox.add_child(count_badge)
			button.add_child(hbox)
		else:
			button.text = I18n.text(entry[1])

		row.add_child(button)
	return row


func _switch(tab: String) -> void:
	_tab = tab
	_build()


## Nhặt chỗ cuộn của mọi vùng đang hiện. Gọi ngay trước khi dọn cây, và phải
## nhặt vào đúng khoá của lần dựng trước — lúc ấy `_tab` có thể đã là mục mới.
func _save_scroll() -> void:
	for key: String in _live:
		var entry: Array = _live[key]
		var scroll: ScrollContainer = entry[0]
		if is_instance_valid(scroll):
			_scroll_at[key] = scroll.scroll_horizontal if entry[1] else scroll.scroll_vertical
	_live.clear()


## Nhớ một vùng cuộn vừa dựng, rồi trả nó về đúng chỗ cũ.
##
## Phải chờ hết một khung hình mới gán được: ngay sau khi thêm thẻ vào cột, vùng
## cuộn chưa biết cột dài bao nhiêu nên số nào gán vào cũng bị kẹp về 0.
func _hold_scroll(scroll: ScrollContainer, key: String, sideways: bool = false) -> void:
	_live[key] = [scroll, sideways]
	var offset := int(_scroll_at.get(key, 0))
	if offset <= 0 or not is_inside_tree():
		return
	await get_tree().process_frame
	# Trang có thể đã dựng lại lần nữa trong lúc chờ; chỉ vùng đang hiện mới được
	# kéo về.
	if not is_instance_valid(scroll) or (_live.get(key, [null]) as Array)[0] != scroll:
		return
	if sideways:
		scroll.scroll_horizontal = offset
	else:
		scroll.scroll_vertical = offset


# --- Thực đơn ---------------------------------------------------------------

func _build_menu() -> void:
	var sections := PhoneData.sections()
	add_child(_tag_row(sections))

	var parts := PhoneData.scroll_column()
	var scroll: ScrollContainer = parts[0]
	add_child(scroll)
	_hold_scroll(scroll, _tab)
	var column: VBoxContainer = parts[1]
	# Hàng chia theo công trình bán nó, để người mua biết mình đang đặt của ai —
	# và để chỗ nào đã có gian bếp thật trong game thì nói rõ ra.
	for section: Dictionary in sections:
		if not _place.is_empty() and section.get("id", "") != _place:
			continue
		column.add_child(_section_head(section))
		var items: Array = section.get("items", [])
		if items.is_empty():
			column.add_child(PhoneData.line(
				tr("Chỗ này đang không bán gì."), MUTED, 10, true))
			continue
		for dish: Dictionary in items:
			column.add_child(_card(dish))


## Hàng thẻ lọc theo hàng quán, cuộn ngang. Bốn nơi gộp vào một dải thì dài quá:
## ai đã biết mình muốn ăn ở đâu thì bấm đúng thẻ của nơi đó, khỏi cuộn qua thực
## đơn của ba nơi kia.
func _tag_row(sections: Array) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.custom_minimum_size = Vector2(0.0, TAG_HEIGHT)
	# Hàng thẻ rộng hơn màn hình mà thanh cuộn thì giấu đi, nên phải tự lái con
	# lăn chuột sang ngang: không có nó thì mấy thẻ cuối không cách nào với tới.
	scroll.gui_input.connect(func(event: InputEvent) -> void: _tag_wheel(scroll, event))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.add_child(_tag("", tr("Tất cả")))
	for section: Dictionary in sections:
		row.add_child(_tag(section.get("id", ""), section.get("name", "")))
	scroll.add_child(row)
	# Bấm một thẻ là dựng lại cả hàng, mà thẻ vừa bấm thì phải còn nguyên chỗ cũ
	# chứ không được trôi ra khỏi màn hình.
	_hold_scroll(scroll, KEY_TAGS, true)
	return scroll


func _tag_wheel(scroll: ScrollContainer, event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed:
		return
	var step := 0
	match button.button_index:
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT:
			step = -TAG_STEP
		MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT:
			step = TAG_STEP
		_:
			return
	scroll.scroll_horizontal += step
	scroll.accept_event()


func _tag(place: String, label: String) -> Button:
	var button := Button.new()
	button.text = label
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 11)
	var on := _place == place
	for state: String in ["normal", "hover", "pressed", "focus"]:
		button.add_theme_stylebox_override(state, _tag_style(on))
	button.add_theme_color_override("font_color", TAG_ON_TEXT if on else TEXT)
	button.add_theme_color_override("font_hover_color", TAG_ON_TEXT if on else ACCENT)
	button.add_theme_color_override("font_pressed_color", TAG_ON_TEXT if on else ACCENT)
	button.pressed.connect(func() -> void: _pick_place.call_deferred(place))
	return button


func _tag_style(on: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = TAG_ON if on else TAG_OFF
	style.set_corner_radius_all(9)
	style.content_margin_left = 11
	style.content_margin_right = 11
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	return style


func _pick_place(place: String) -> void:
	if _place == place:
		return
	_place = place
	# Đổi hàng quán là đổi hẳn danh sách bên dưới, giữ chỗ cuộn cũ chẳng còn nghĩa
	# gì nữa: thực đơn mới phải hiện từ món đầu tiên. Quên luôn vùng cuộn đang
	# sống, kẻo _save_scroll() chép lại chỗ cũ vào. Hàng thẻ ở trên thì ngược lại,
	# nó không đổi nên cứ để nguyên chỗ người chơi vừa kéo tới.
	_live.erase(TAB_MENU)
	_scroll_at[TAB_MENU] = 0
	_build()


## Dòng tên một công trình trong thực đơn.
func _section_head(section: Dictionary) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	var name_line := PhoneData.line(String(section.get("name", "")).to_upper(), ACCENT, 12)
	name_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_line)
	head.add_child(PhoneData.line(
		tr("Đang mở") if section.get("ready", false) else tr("Sắp có"),
		GOOD if section.get("ready", false) else MUTED, 10))
	box.add_child(head)
	if not String(section.get("note", "")).is_empty():
		box.add_child(PhoneData.line(section["note"], MUTED, 10, true))
	return box


## Số tiền còn thật sự tiêu được: ví trừ đi phần đã hứa cho những món đặt trong
## lượt, cho chuyến xe đang vẽ, và cho chính cái giỏ đang gom dở.
func _left() -> int:
	return maxi((player.money if player != null else 0) - pending_cost - _cart_cost(), 0)


## Giá một suất NHƯ NGƯỜI CHƠI ĐỌC ĐƯỢC trên máy mình.
##
## Mọi con số tiền của ứng dụng này phải nhân lên từ đây, không được lấy thẳng từ
## dữ liệu: người mua nhìn thấy 10 $ một suất rồi cộng nhẩm hai suất ra 40 $ là
## biết ngay máy mình đang nói dối. Và đây cũng đúng là số tiền sẽ bị trừ khỏi ví
## — họ trả đúng cái giá họ đọc được, xem `GameState._apply_orders()`.
func _unit_price(item_id: String) -> int:
	return Readout.amount(SCOPE, item_id, Readout.FIELD_PRICE,
		int(PhoneData.goods(item_id).get("price", 0)))


func _cart_cost() -> int:
	var total := 0
	for id: String in cart:
		total += _unit_price(id) * int(cart[id])
	return total


func _cart_count() -> int:
	var total := 0
	for id: String in cart:
		total += int(cart[id])
	return total


func _card(dish: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", PhoneData.card_style(CARD))

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	card.add_child(column)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	var id := String(dish.get("id", ""))
	var name_line := PhoneData.line(
		Readout.name_of(SCOPE, id, String(dish.get("name", ""))), TEXT, 12)
	name_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_line)
	# Món đắt hơn số tiền còn tiêu được thì giá viết mờ đi, nhìn là biết chưa với
	# tới. Phép so chạy trên GIÁ NGƯỜI CHƠI ĐỌC ĐƯỢC, vì đó cũng đúng là số tiền
	# sẽ bị trừ khỏi ví: người mua trả cái giá họ nhìn thấy. Nhờ vậy màn hình của
	# họ không bao giờ tự mâu thuẫn với chính nó — mâu thuẫn chỉ nổ ra ở phía quán.
	var price := _unit_price(id)
	var afford := _left() >= price
	head.add_child(PhoneData.line(Readout.plain_money(price),
		PRICE if afford else MUTED, 12))
	column.add_child(head)

	column.add_child(PhoneData.line(dish.get("shop", ""), MUTED, 10))

	var effects := HBoxContainer.new()
	effects.add_theme_constant_override("separation", 10)
	if int(dish.get("hunger", 0)) != 0:
		effects.add_child(PhoneData.line(
			PhoneData.vital_note(tr("Đói"), int(dish["hunger"])), HUNGER, 11))
	# Món mặn thì hạ đói nhưng lại kéo khát lên, nên con số âm cũng phải nói ra —
	# giấu nó đi là người chơi ăn xong mới ngã ngửa.
	if int(dish.get("thirst", 0)) != 0:
		effects.add_child(PhoneData.line(
			PhoneData.vital_note(tr("Khát"), int(dish["thirst"])), THIRST, 11))
	column.add_child(effects)

	column.add_child(PhoneData.line(dish.get("note", ""), MUTED, 10, true))

	# Quầy của quán này chỉ nhận chừng này món khác nhau mỗi đơn (0 = không giới
	# hạn) — quán ăn và quán cà phê chỉ một, quán nước tới hai. Giỏ đã có sẵn món
	# khác của cùng quán rồi thì khoá nút lại, buộc chọn một trong số đó.
	var place := PhoneData.place_of(id)
	var limit := PhoneData.cart_limit(place)
	var maxed := limit > 0 and not cart.has(id) and _cart_distinct(place) >= limit
	if maxed:
		column.add_child(PhoneData.line(
			tr("Giỏ chỉ nhận %d món khác nhau của quán này mỗi lượt.") % limit, BAD, 10, true))

	var add := Button.new()
	add.text = tr("Thêm vào giỏ")
	add.disabled = not afford or maxed
	add.pressed.connect(func() -> void: _add_to_cart.call_deferred(id))
	column.add_child(add)
	return card


## Giỏ đang giữ mấy món KHÁC NHAU của một công trình — dùng để khoá nút thêm
## khi quán đó đã chạm trần món mỗi đơn, xem `PhoneData.cart_limit()`.
func _cart_distinct(place: String) -> int:
	var count := 0
	for id: String in cart:
		if PhoneData.place_of(id) == place:
			count += 1
	return count


func _add_to_cart(item_id: String) -> void:
	cart[item_id] = int(cart.get(item_id, 0)) + 1
	_build()


# --- Giỏ hàng ---------------------------------------------------------------

func _build_cart() -> void:
	var parts := PhoneData.scroll_column()
	var scroll: ScrollContainer = parts[0]
	add_child(scroll)
	_hold_scroll(scroll, _tab)
	var column: VBoxContainer = parts[1]

	if cart.is_empty():
		column.add_child(PhoneData.line(
			tr("Giỏ đang trống. Chọn món ở mục Thực đơn rồi thêm vào đây."),
			MUTED, 11, true))
		return

	# Giỏ cũng xếp theo công trình như thực đơn: mua của bốn nơi thì đó là bốn
	# đơn khác nhau, không phải một mớ lẫn lộn.
	for section: Dictionary in PhoneData.sections():
		var mine: Array = []
		for id: String in cart:
			if PhoneData.place_of(id) == section.get("id", ""):
				mine.append(id)
		if mine.is_empty():
			continue
		column.add_child(_section_head(section))
		for id: String in mine:
			column.add_child(_cart_row(id, int(cart[id])))

	var total := _cart_cost()
	column.add_child(PhoneData.line(tr("Tổng cộng: %d $") % total, PRICE, 13))

	var place := Button.new()
	place.text = tr("ĐẶT HÀNG · %d $") % total
	place.disabled = total > maxi((player.money if player != null else 0) - pending_cost, 0)
	place.pressed.connect(_place_order)
	column.add_child(place)
	column.add_child(PhoneData.line(
		tr("Đặt xong tiền trừ ngay ở cuối lượt, còn hàng thì hai lượt nữa mới về túi."),
		MUTED, 10, true))


func _cart_row(item_id: String, count: int) -> PanelContainer:
	var goods := PhoneData.goods(item_id)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", PhoneData.card_style(CARD))

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	card.add_child(column)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	# Thành tiền nhân lên từ giá một suất đã đọc được — xem chú thích ở `_unit_price()`.
	var unit := _unit_price(item_id)
	var name_line := PhoneData.line(
		Readout.name_of(SCOPE, item_id, String(goods.get("name", ""))), TEXT, 12)
	name_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_line)
	head.add_child(PhoneData.line(Readout.plain_money(unit * count), PRICE, 12))
	column.add_child(head)
	column.add_child(PhoneData.line(goods.get("shop", ""), MUTED, 10))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var less := Button.new()
	less.text = "−"
	less.pressed.connect(func() -> void: _bump.call_deferred(item_id, -1))
	row.add_child(less)
	var amount := PhoneData.line("×%d" % count, TEXT, 13)
	amount.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(amount)
	var more := Button.new()
	more.text = "+"
	more.disabled = _left() < unit
	more.pressed.connect(func() -> void: _bump.call_deferred(item_id, 1))
	row.add_child(more)
	column.add_child(row)
	return card


func _bump(item_id: String, delta: int) -> void:
	var count := int(cart.get(item_id, 0)) + delta
	if count <= 0:
		cart.erase(item_id)
	else:
		cart[item_id] = count
	_build()


func _place_order() -> void:
	var lines: Array = []
	for id: String in cart:
		lines.append({"id": id, "qty": int(cart[id])})
	if lines.is_empty():
		return
	# Bấm xong là giỏ trống ngay và mở sang mục Đơn đã đặt: người chơi phải thấy
	# đơn của mình đã chuyển chỗ, chứ không đứng nhìn cái giỏ y nguyên mà đoán.
	_tab = TAB_ORDERS
	ordered.emit.call_deferred(lines)


# --- Đơn đã nhận ------------------------------------------------------------

## Mục Đơn đã đặt: đơn vừa bấm trong lượt, đơn đang trên đường, rồi tới đơn đã
## tới tay. Ba nhóm xếp theo đúng đường đi của một đơn hàng.
func _build_orders() -> void:
	var parts := PhoneData.scroll_column()
	var scroll: ScrollContainer = parts[0]
	add_child(scroll)
	_hold_scroll(scroll, _tab)
	var column: VBoxContainer = parts[1]

	var flying := Game.deliveries_for(player.id) if player != null else []
	var fresh := placed_lines
	var arrived := player.receipts if player != null else []

	if fresh.is_empty() and flying.is_empty() and arrived.is_empty():
		column.add_child(PhoneData.line(
			tr("Chưa đặt đơn nào. Chọn món ở mục Thực đơn rồi bấm đặt hàng."),
			MUTED, 11, true))
		return

	for line: Dictionary in fresh:
		column.add_child(_placed_card(line))
	for delivery: Dictionary in flying:
		column.add_child(_flying_card(delivery))

	for receipt: Dictionary in arrived:
		column.add_child(_receipt_card(receipt))


## Đơn vừa bấm đặt trong lượt này, chưa tới Giai đoạn Thực thi nên chưa trừ tiền.
func _placed_card(line: Dictionary) -> PanelContainer:
	var goods := PhoneData.goods(line.get("id", ""))
	var count := maxi(int(line.get("qty", 1)), 1)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", PhoneData.card_style(CARD))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	card.add_child(column)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	var pending_id := String(goods.get("id", ""))
	var name_line := PhoneData.line("%s ×%d" % [
		Readout.name_of(SCOPE, pending_id, String(goods.get("name", ""))), count], TEXT, 12)
	name_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_line)
	head.add_child(PhoneData.line(
		Readout.plain_money(_unit_price(pending_id) * count), PRICE, 12))
	column.add_child(head)
	column.add_child(PhoneData.line(goods.get("shop", ""), MUTED, 10))
	column.add_child(PhoneData.line(
		tr("Đang chờ chốt lượt. Bỏ cả lượt thì đơn này cũng huỷ theo."), ACCENT, 11, true))
	return card


## Đơn đang trên đường, kèm số lượt nữa mới cầm được.
func _flying_card(delivery: Dictionary) -> PanelContainer:
	var goods: Dictionary = delivery.get("goods", {})
	var count := maxi(int(delivery.get("count", 1)), 1)
	var left := int(delivery.get("turns_left", 0))
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", PhoneData.card_style(CARD))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	card.add_child(column)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	var flying_id := String(goods.get("id", ""))
	var name_line := PhoneData.line("%s ×%d" % [
		Readout.name_of(SCOPE, flying_id, String(goods.get("name", ""))), count], TEXT, 12)
	name_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_line)
	head.add_child(PhoneData.line(Readout.money(SCOPE, flying_id, Readout.FIELD_PAID,
		int(delivery.get("paid", 0))), PRICE, 12))
	column.add_child(head)
	column.add_child(PhoneData.line(goods.get("shop", ""), MUTED, 10))
	column.add_child(PhoneData.line(
		tr("Quán đang làm, còn %d lượt nữa hàng về túi.") % left if left > 1
			else tr("Đang trên đường giao, lượt sau hàng về túi."), ACCENT, 11, true))
	return card


func _receipt_card(receipt: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", PhoneData.card_style(CARD))

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	card.add_child(column)

	var ordered_id: String = receipt.get("ordered", "")
	var sent_id: String = receipt.get("sent", "")
	var wrong := not ordered_id.is_empty() and sent_id != ordered_id

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	var name_line := PhoneData.line("%s ×%d" % [
		Readout.name_of(SCOPE, ordered_id, String(receipt.get("name", ""))),
		int(receipt.get("count", 1))], TEXT, 12)
	name_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_line)
	head.add_child(PhoneData.line(Readout.money(SCOPE, ordered_id, Readout.FIELD_PAID,
		int(receipt.get("paid", 0))), PRICE, 12))
	column.add_child(head)

	# Lời báo "vừa giao" chỉ sống đúng cái lượt hàng về tới. Sang lượt sau nó biến
	# mất, còn tờ biên nhận thì ở lại.
	if int(receipt.get("round", -1)) == Game.round_number:
		column.add_child(PhoneData.line(
			tr("✔ Vừa được giao vào túi đồ của bạn."), GOOD, 11, true))

	if wrong:
		column.add_child(PhoneData.line(tr("Bạn đặt: %s")
			% PhoneData.ordered_name(receipt.get("order_id", ""), ordered_id), MUTED, 11))
		column.add_child(PhoneData.line(tr("⚠️ Món nhận được không đúng đơn"), BAD, 11))
		var receipt_id: String = receipt.get("order_id", "")
		if receipt.get("shared", false) or pending_receipt_shares.has(receipt_id):
			column.add_child(PhoneData.line(tr("Đã chia sẻ lên BUBBLE."), MUTED, 10, true))
		else:
			var share := Button.new()
			share.text = tr("Chia sẻ lên BUBBLE")
			share.pressed.connect(func() -> void:
				shared_wrong_order.emit.call_deferred(receipt_id))
			column.add_child(share)
	else:
		column.add_child(PhoneData.line(tr("Đơn khớp với thứ bạn đặt."), GOOD, 11))

	return card
