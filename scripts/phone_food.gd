class_name PhoneFood
extends VBoxContainer

## Ứng dụng đồ ăn: thực đơn của các hàng quán trong thành phố, kèm giá và mức
## hạ đói hạ khát của từng món.
##
## Đặt món ở đây không ăn ngay: đơn được ghi vào lượt, tới Giai đoạn Thực thi
## mới trừ tiền và giao hàng vào túi đồ. Muốn ăn thì mở túi ra dùng. Đi đường
## vòng như vậy vì mọi thay đổi phải xảy ra cùng lúc trên mọi máy — bấm nhanh
## hơn người khác không đem lại lợi thế nào.

const CARD := Color("#181c24")
const TEXT := Color("#dfe3ea")
const MUTED := Color("#7f838d")
const PRICE := Color("#e8c96a")
const HUNGER := Color("#e0a34f")
const THIRST := Color("#5bc0eb")

## Người chơi đặt một món. Bàn đấu nhận lấy và ghi nó vào quyết định của lượt.
signal ordered(item_id: String)

var player: Player

## Tiền của những món đã đặt trong lượt này nhưng chưa tới Giai đoạn Thực thi.
## Ví chưa vơi đi thật, nhưng bảng giá phải trừ sẵn phần đó, nếu không người
## chơi sẽ đặt tràn rồi cả đơn hàng bị từ chối.
var pending_cost: int = 0


func setup(player_: Player) -> void:
	player = player_
	_build()


func refresh() -> void:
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
		tr("Hàng đặt xong sẽ vào túi đồ ở cuối lượt, mở túi ra mới dùng được."),
		MUTED, 10, true))
	wallet.add_child(column)
	add_child(wallet)

	var parts := PhoneData.scroll_column()
	add_child(parts[0])
	var menu: Array = PhoneData.food().get("menu", [])
	for i in menu.size():
		(parts[1] as VBoxContainer).add_child(_card(menu[i], PhoneData.goods_id(i)))


## Số tiền còn thật sự tiêu được: ví trừ đi phần đã hứa cho những món đặt trong
## lượt và cho chuyến xe đang vẽ dở.
func _left() -> int:
	return maxi((player.money if player != null else 0) - pending_cost, 0)


func _card(dish: Dictionary, item_id: String) -> PanelContainer:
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
	if int(dish.get("hunger", 0)) > 0:
		effects.add_child(PhoneData.line(
			tr("Đói −%d") % int(dish["hunger"]), HUNGER, 11))
	if int(dish.get("thirst", 0)) > 0:
		effects.add_child(PhoneData.line(
			tr("Khát −%d") % int(dish["thirst"]), THIRST, 11))
	column.add_child(effects)

	column.add_child(PhoneData.line(dish.get("note", ""), MUTED, 10, true))

	var order := Button.new()
	order.text = tr("Đặt món")
	order.disabled = not afford
	# Đặt xong là cả trang dựng lại để trừ tiền trên bảng giá, nên tín hiệu bắn
	# ở khung hình sau, không thì cái nút tự xoá mình giữa lúc đang bấm.
	order.pressed.connect(func() -> void: ordered.emit.call_deferred(item_id))
	column.add_child(order)
	return card
