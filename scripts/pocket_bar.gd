class_name PocketBar
extends Control

## Hàng vật dụng ở góc dưới bên trái bàn đấu: bảng nhiệm vụ, nhật ký hoạt động,
## túi đồ và điện thoại, xếp thành một cột thẳng từ trên xuống.
##
## Điện thoại nằm dưới cùng sát góc, trên nó là túi, rồi tới nhật ký, trên cùng
## là bảng nhiệm vụ. Cả bốn cùng một chiều cao và cùng canh giữa theo một trục
## dọc, cách nhau một quãng cho khỏi dính nhau.
##
## Bấm một cái là mở, bấm lại là đóng, và cái nào đang mở thì tấm ảnh của nó
## sáng lên — nhìn hàng biểu tượng là biết trong tay đang cầm thứ gì.
##
## Lớp này chỉ lo mấy cái nút và cửa sổ của túi với nhật ký; ruột chiếc điện
## thoại vẫn nằm ở PhoneUI.

## Người chơi bấm dùng một món trong túi. Bàn đấu nhận lấy và biến nó thành một
## việc của lượt, chứ ở đây không đụng vào dữ liệu ván.
signal use_item(item_id: String)

## Người chơi muốn đăng lại một chuyện trong nhật ký lên mạng.
signal post_entry(entry: Dictionary)

## Người chơi bấm tấm bảng nhiệm vụ. Bảng ấy là của bàn đấu, hàng vật dụng chỉ
## đưa cái nút ra chứ không giữ nó.
signal toggle_missions()

const MARGIN := 16.0
const GAP := 14.0

## Chiều cao của tấm ảnh thường trong mỗi biểu tượng.
const ICON_HEIGHT := 88.0

var player: Player
var phone: PhoneUI

var _window: PocketWindow
var _phone_button: ArtButton
var _bag: ArtButton
var _history: ArtButton
var _task: ArtButton

## Cả cột chiếm chừng này chiều cao tính từ đáy màn hình, kể cả lề.
var _stack_height: float = 0.0


func setup(player_: Player, phone_: PhoneUI) -> void:
	player = player_
	phone = phone_
	_window.setup(player_)
	# Cột cao tới đâu thì máy phải bung ra từ phía trên chỗ đó.
	phone.set_bottom_clearance(_stack_height)
	phone.opened.connect(_sync)
	phone.closed.connect(_sync)
	phone.badge_changed.connect(refresh)
	_sync()


## Giấu hoặc hiện ba biểu tượng ở góc màn hình, KHÔNG đụng tới cửa sổ túi và nhật
## ký của chúng.
##
## Màn hình làm việc của quán ăn chiếm trọn chỗ bàn ô, mà ba biểu tượng này thì
## nằm đè lên góc dưới bên trái — đúng vào kệ kho nguyên liệu. Lúc ấy chúng phải
## lui đi, còn đường vào túi, nhật ký và điện thoại thì bàn đấu mở hộ bằng nút
## chữ ở cột bên phải.
func set_bar_visible(shown: bool) -> void:
	_task.visible = shown
	_history.visible = shown
	_bag.visible = shown
	_phone_button.visible = shown


## Tấm bảng nhiệm vụ trong cột. Bàn đấu mượn cái nút này để vẽ chấm báo và để
## thắp sáng nó lúc bảng đang mở — chuyện nhiệm vụ là của bàn đấu, hàng vật dụng
## chỉ giữ chỗ đứng cho cái nút.
func task_button() -> ArtButton:
	return _task


## Gập hết những gì đang bung ra từ cột này. Bàn đấu gọi trước khi mở bảng nhiệm
## vụ: hai cửa sổ cùng bung ra thì chẳng đọc được cái nào.
func fold() -> void:
	_window.close()
	if phone != null and phone.is_open():
		phone.close()
	_sync()


## Đóng hết những gì đang mở trong túi. Bàn đấu gọi khi người chơi bị loại: từ
## lúc ấy họ không còn mở được cái gì của ván nữa.
func close_all() -> void:
	fold()


## Ba đường vào mà bàn đấu gọi hộ khi hàng biểu tượng đang phải lui đi.
func open_bag() -> void:
	_toggle(PocketWindow.VIEW_BAG)


func open_history() -> void:
	_toggle(PocketWindow.VIEW_HISTORY)


func toggle_phone() -> void:
	_toggle_phone()


## Số việc trong máy đang chờ người chơi. Hỏi thẳng chiếc máy chứ không tự đếm:
## trong máy có gì đang chờ là chuyện của máy, hàng vật dụng chỉ vẽ lại con số ấy
## ra ngoài vỏ.
func _waiting() -> int:
	return phone.waiting_count() if phone != null else 0


## Số việc đang chờ lúc lần đổi mới nhất, để biết có phải vừa có thêm một
## thông báo mới hay không — bấm đọc bớt đi thì im lặng, chỉ kêu lúc con số
## nhích lên.
var _last_waiting: int = 0


## Bao nhiêu món vừa về túi mà chưa mở ra xem.
func _fresh() -> int:
	return player.fresh_goods if player != null else 0


## Những dòng nhật ký đã đăng hoặc đã bấm đăng trong lượt này — bàn đấu gọi
## trước `refresh()` để cửa sổ nhật ký khoá đúng nút của đúng dòng.
func set_posted(ids: Dictionary) -> void:
	_window.posted = ids


func refresh() -> void:
	# Có thư mới hay vừa đọc xong một bức thì cái chấm trên vỏ máy phải đổi theo.
	var waiting := _waiting()
	if waiting > _last_waiting:
		Sfx.play_notify()
	_last_waiting = waiting
	# Đặt badge_count sau cùng: chính nút mới là chỗ quyết định có lắc liên tục
	# hay không, cứ còn chờ (>0) là còn lắc, đọc hết mới thôi.
	_phone_button.badge_count = waiting
	# Có món vừa về túi mà chưa mở ra xem thì chấm báo trên vỏ túi cũng phải
	# vẽ lại theo.
	_bag.queue_redraw()
	# Cửa sổ đang mở thì dựng lại cho khớp trạng thái mới của lượt.
	match _window.view:
		PocketWindow.VIEW_BAG:
			# Túi đang mở thì hàng vừa về coi như đã xem luôn, khỏi báo lại.
			if player != null:
				player.clear_fresh_goods()
			_window.show_bag()
		PocketWindow.VIEW_HISTORY:
			_window.show_history()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_window = PocketWindow.new()
	# Dùng một món xong thì túi VẪN MỞ: người chơi thường lấy liền mấy thứ một
	# lúc, đóng sập cửa sổ sau mỗi lần bấm thì phải mở đi mở lại.
	_window.use_item.connect(func(id: String) -> void:
		use_item.emit(id)
	)
	_window.post_entry.connect(func(entry: Dictionary) -> void:
		# Cửa sổ VẪN MỞ sau khi đăng, cùng lý do với dùng đồ trong túi: người chơi
		# hay đọc lại nhiều dòng một lúc, và ở lại thì mới thấy ngay dòng vừa đăng
		# đã khoá nút.
		post_entry.emit(entry)
	)
	_window.closed.connect(_sync)
	add_child(_window)

	_task = ArtButton.make(Sticker.TASK, "", ICON_HEIGHT,
		"Bảng nhiệm vụ: những việc bạn đang được giao.")
	_task.pressed.connect(func() -> void: toggle_missions.emit())

	_history = ArtButton.make(Sticker.HISTORY, Sticker.HISTORY_TOUCH, ICON_HEIGHT,
		"Nhật ký hoạt động: xem lại mình đã đi những đâu và gặp những gì.")
	_history.pressed.connect(func() -> void: _toggle(PocketWindow.VIEW_HISTORY))

	_bag = ArtButton.make(Sticker.BAG, Sticker.BAG_TOUCH, ICON_HEIGHT,
		"Túi đồ: xem và dùng những thứ đã mua.")
	_bag.pressed.connect(func() -> void: _toggle(PocketWindow.VIEW_BAG))
	# Chấm báo hàng mới về, cùng một kiểu với chấm báo thư mới trên vỏ điện thoại:
	# nhìn góc màn hình là biết có gì vừa vào túi mà chưa mở ra xem.
	_bag.draw.connect(func() -> void:
		Badge.draw_on(_bag, Rect2(Vector2.ZERO, _bag.size),
			_fresh(), get_theme_default_font())
	)

	_phone_button = ArtButton.make(Sticker.PHONE, Sticker.PHONE_TOUCH, ICON_HEIGHT,
		"Mở điện thoại. Bấm lần nữa hoặc bấm Esc để gập lại.")
	_phone_button.pressed.connect(_toggle_phone)

	_stack([_task, _history, _bag, _phone_button])


## Xếp cả cột: phần tử cuối nằm sát đáy, các phần tử trước chồng dần lên trên.
## Biểu tượng nào hẹp hơn thì được đẩy vào cho cân với biểu tượng rộng nhất, để
## cả cột thẳng một trục dọc.
func _stack(buttons: Array) -> void:
	var widest := 0.0
	for button: ArtButton in buttons:
		widest = maxf(widest, button.custom_minimum_size.x)

	var bottom := MARGIN
	for i in range(buttons.size() - 1, -1, -1):
		var button: ArtButton = buttons[i]
		var span := button.custom_minimum_size
		button.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		button.offset_left = MARGIN + (widest - span.x) * 0.5
		button.offset_right = button.offset_left + span.x
		button.offset_bottom = -bottom
		button.offset_top = -(bottom + span.y)
		add_child(button)
		bottom += span.y + GAP

	_stack_height = bottom - GAP + MARGIN


## Bấm túi hay nhật ký: đang mở đúng cái đó thì đóng lại, không thì mở nó ra.
## Điện thoại phải gập lại trước — hai thứ cùng bung ra thì chẳng đọc được cái
## nào.
func _toggle(view: String) -> void:
	if _window.view == view:
		_window.close()
		return
	if phone != null and phone.is_open():
		phone.close()
	# Mở túi ra là đã xem hàng mới, chấm báo tắt.
	if view == PocketWindow.VIEW_BAG and player != null:
		player.clear_fresh_goods()
		_bag.queue_redraw()
	_window.show_view(view)
	_sync()


func _toggle_phone() -> void:
	if phone == null:
		return
	_window.close()
	if phone.is_open():
		phone.close()
	else:
		phone.open()
	_sync()


## Biểu tượng nào đang mở thì sáng lên.
func _sync() -> void:
	_phone_button.active = phone != null and phone.is_open()
	_bag.active = _window.view == PocketWindow.VIEW_BAG
	_history.active = _window.view == PocketWindow.VIEW_HISTORY
	# Mở máy ra đọc thường làm con số chờ tụt xuống ngay; cập nhật lại chấm báo
	# ở đây, nhưng không kêu — kêu là chuyện của thông báo mới, không phải của
	# việc vừa đọc xong.
	_last_waiting = _waiting()
	_phone_button.badge_count = _last_waiting
