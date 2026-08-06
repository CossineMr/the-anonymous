class_name PocketBar
extends Control

## Hàng vật dụng ở góc dưới bên trái bàn đấu: điện thoại, túi đồ và nhật ký
## hoạt động.
##
## Điện thoại nằm sát góc, túi đồ đứng cạnh nó, còn nhật ký thì nằm trên túi.
## Cả ba đều là ảnh vẽ tay không nền, và tấm ảnh tự đổi sang bản "chạm tay" khi
## con trỏ chỉ vào.
##
## Lớp này chỉ lo mấy cái nút và cửa sổ của túi với nhật ký; ruột chiếc điện
## thoại vẫn nằm ở PhoneUI.

## Người chơi bấm dùng một món trong túi. Bàn đấu nhận lấy và biến nó thành một
## việc của lượt, chứ ở đây không đụng vào dữ liệu ván.
signal use_item(item_id: String)

const MARGIN := 16.0
const GAP := 10.0

## Túi và nhật ký thấp hơn điện thoại để cả ba nhìn ra một nhóm chứ không cái
## nào lấn cái nào — ảnh túi nằm ngang nên cùng chiều cao là nó to gấp đôi.
const SMALL_HEIGHT := 76.0

var player: Player
var phone: PhoneUI

var _window: PocketWindow
var _bag: ArtButton
var _history: ArtButton


func setup(player_: Player, phone_: PhoneUI) -> void:
	player = player_
	phone = phone_
	_window.setup(player_)
	# Cả chồng biểu tượng cao tới đâu thì máy phải bung ra từ phía trên chỗ đó.
	phone.set_bottom_clearance(MARGIN * 2.0 + SMALL_HEIGHT * 2.0 + GAP)


func refresh() -> void:
	# Cửa sổ đang mở thì dựng lại cho khớp trạng thái mới của lượt.
	if _window.is_open():
		_window.queue_redraw()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_window = PocketWindow.new()
	_window.use_item.connect(func(id: String) -> void:
		_window.close()
		use_item.emit(id)
	)
	add_child(_window)

	var launcher := ArtButton.make(Sticker.PHONE, Sticker.PHONE_TOUCH,
		PhoneUI.LAUNCHER_HEIGHT, "Mở điện thoại. Bấm Esc để gập lại.")
	launcher.pressed.connect(func() -> void:
		if phone == null:
			return
		if phone.is_open():
			phone.close()
		else:
			phone.open()
	)
	_place(launcher, MARGIN, MARGIN)
	add_child(launcher)

	var phone_width := PhoneUI.LAUNCHER_HEIGHT * Sticker.aspect(Sticker.PHONE)
	var column := MARGIN + phone_width + GAP

	_bag = ArtButton.make(Sticker.BAG, Sticker.BAG_TOUCH, SMALL_HEIGHT,
		"Túi đồ: xem và dùng những thứ đã mua.")
	_bag.pressed.connect(func() -> void: _open(_window.show_bag))
	_place(_bag, column, MARGIN)
	add_child(_bag)

	# Nhật ký đứng trên túi, canh giữa theo bề ngang của túi cho thẳng hàng.
	_history = ArtButton.make(Sticker.HISTORY, Sticker.HISTORY_TOUCH, SMALL_HEIGHT,
		"Nhật ký hoạt động: xem lại mình đã đi những đâu và gặp những gì.")
	_place(_history,
		column + (_bag.custom_minimum_size.x - _history.custom_minimum_size.x) * 0.5,
		MARGIN + SMALL_HEIGHT + GAP)
	add_child(_history)
	_history.pressed.connect(func() -> void: _open(_window.show_history))


## Ghim một nút vào góc dưới bên trái, cách mép trái `left` và cách đáy `bottom`.
func _place(button: Control, left: float, bottom: float) -> void:
	var span := button.custom_minimum_size
	button.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	button.offset_left = left
	button.offset_right = left + span.x
	button.offset_bottom = -bottom
	button.offset_top = -(bottom + span.y)


## Mở một cửa sổ vật dụng. Điện thoại phải gập lại trước: hai thứ cùng bung ra
## một lúc thì chẳng đọc được cái nào.
func _open(build: Callable) -> void:
	if phone != null and phone.is_open():
		phone.close()
	build.call()
