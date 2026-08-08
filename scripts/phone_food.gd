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
##   ĐƠN ĐÃ NHẬN — biên nhận của những đơn đã tới, kèm nút báo lỗi khi quán gửi
##                 nhầm món.

const CARD := Color("#181c24")
const TEXT := Color("#dfe3ea")
const MUTED := Color("#7f838d")
const PRICE := Color("#e8c96a")
const HUNGER := Color("#e0a34f")
const THIRST := Color("#5bc0eb")
const GOOD := Color("#7fc97f")
const BAD := Color("#e0574f")

## Người chơi đặt cả giỏ: mỗi phần tử { id, qty }.
signal ordered(lines: Array)

## Người chơi báo một đơn đã nhận là quán gửi sai món.
signal claimed(order_id: String)

const TAB_MENU := "menu"
const TAB_CART := "cart"
const TAB_ORDERS := "orders"

var player: Player

## Tiền của những món đã đặt trong lượt này nhưng chưa tới Giai đoạn Thực thi.
var pending_cost: int = 0

## Giỏ hàng đang gom: id hàng hoá -> số lượng. Giỏ chỉ nằm trong máy, chưa tốn
## đồng nào cho tới khi bấm đặt.
var cart: Dictionary = {}

var _tab: String = TAB_MENU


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
			[TAB_CART, tr("Giỏ hàng (%d)") % _cart_count()],
			[TAB_ORDERS, tr("Đơn đã nhận")]]:
		var button := Button.new()
		button.text = entry[1]
		button.toggle_mode = true
		button.button_pressed = _tab == entry[0]
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 11)
		var id: String = entry[0]
		button.pressed.connect(func() -> void: _switch.call_deferred(id))
		row.add_child(button)
	return row


func _switch(tab: String) -> void:
	_tab = tab
	_build()


# --- Thực đơn ---------------------------------------------------------------

func _build_menu() -> void:
	var parts := PhoneData.scroll_column()
	add_child(parts[0])
	for dish: Dictionary in PhoneData.listing():
		(parts[1] as VBoxContainer).add_child(_card(dish))


## Số tiền còn thật sự tiêu được: ví trừ đi phần đã hứa cho những món đặt trong
## lượt, cho chuyến xe đang vẽ, và cho chính cái giỏ đang gom dở.
func _left() -> int:
	return maxi((player.money if player != null else 0) - pending_cost - _cart_cost(), 0)


func _cart_cost() -> int:
	var total := 0
	for id: String in cart:
		total += int(PhoneData.goods(id).get("price", 0)) * int(cart[id])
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
	var name_line := PhoneData.line(dish.get("name", ""), TEXT, 12)
	name_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_line)
	# Món đắt hơn số tiền còn tiêu được thì giá viết mờ đi, nhìn là biết chưa
	# với tới.
	var price := int(dish.get("price", 0))
	var afford := _left() >= price
	head.add_child(PhoneData.line("%d $" % price, PRICE if afford else MUTED, 12))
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

	var id: String = dish.get("id", "")
	var add := Button.new()
	add.text = tr("Thêm vào giỏ")
	add.disabled = not afford
	add.pressed.connect(func() -> void: _add_to_cart.call_deferred(id))
	column.add_child(add)
	return card


func _add_to_cart(item_id: String) -> void:
	cart[item_id] = int(cart.get(item_id, 0)) + 1
	_build()


# --- Giỏ hàng ---------------------------------------------------------------

func _build_cart() -> void:
	var parts := PhoneData.scroll_column()
	add_child(parts[0])
	var column: VBoxContainer = parts[1]

	if cart.is_empty():
		column.add_child(PhoneData.line(
			tr("Giỏ đang trống. Chọn món ở mục Thực đơn rồi thêm vào đây."),
			MUTED, 11, true))
		return

	for id: String in cart:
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
	var name_line := PhoneData.line(goods.get("name", ""), TEXT, 12)
	name_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_line)
	head.add_child(PhoneData.line("%d $" % (int(goods.get("price", 0)) * count), PRICE, 12))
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
	more.disabled = _left() < int(goods.get("price", 0))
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
	ordered.emit.call_deferred(lines)


# --- Đơn đã nhận ------------------------------------------------------------

func _build_orders() -> void:
	var parts := PhoneData.scroll_column()
	add_child(parts[0])
	var column: VBoxContainer = parts[1]

	if player == null or player.receipts.is_empty():
		column.add_child(PhoneData.line(
			tr("Chưa có đơn nào tới nơi. Đơn vừa đặt cần hai lượt để về tới túi."),
			MUTED, 11, true))
		return

	column.add_child(PhoneData.line(
		tr("Quán gửi nhầm món thì báo lỗi ở đây để được hoàn tiền. Báo bừa thì mất uy tín."),
		MUTED, 10, true))
	for receipt: Dictionary in player.receipts:
		column.add_child(_receipt_card(receipt))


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
		receipt.get("name", ""), int(receipt.get("count", 1))], TEXT, 12)
	name_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_line)
	head.add_child(PhoneData.line("%d $" % int(receipt.get("paid", 0)), PRICE, 12))
	column.add_child(head)

	if wrong:
		column.add_child(PhoneData.line(tr("Bạn đặt: %s")
			% RestaurantEvent.dish_name(ordered_id), MUTED, 11))
		column.add_child(PhoneData.line(tr("⚠️ Món nhận được không đúng đơn"), BAD, 11))
	else:
		column.add_child(PhoneData.line(tr("Đơn khớp với thứ bạn đặt."), GOOD, 11))

	# Chỉ đơn của quán ăn mới báo lỗi được: hàng của mấy hàng cố định không qua
	# tay ai cả nên chẳng có ai để mà khiếu nại.
	var order_id: String = receipt.get("order_id", "")
	if order_id.is_empty():
		return card
	if receipt.get("reported", false):
		column.add_child(PhoneData.line(tr("Đã gửi báo lỗi cho đơn này."), MUTED, 10))
		return card

	var claim := Button.new()
	claim.text = tr("BÁO LỖI ĐƠN HÀNG")
	claim.pressed.connect(func() -> void: claimed.emit.call_deferred(order_id))
	column.add_child(claim)
	return card
