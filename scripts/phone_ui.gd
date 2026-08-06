class_name PhoneUI
extends Control

## Chiếc điện thoại của người chơi, nằm ở góc dưới bên trái bàn đấu.
##
## Lúc gập lại nó chỉ là một biểu tượng nhỏ; bấm vào thì cả cái máy phóng to lên
## từ chính chỗ biểu tượng đó. Khung máy gồm thanh trạng thái (sóng, giờ, pin),
## màn hình chính với các ứng dụng, và một nút về màn hình chính ở dưới cùng.
##
## Lớp này chỉ lo phần vỏ máy và việc chuyển qua lại giữa các ứng dụng. Nội dung
## bên trong mỗi ứng dụng nằm ở tệp riêng của nó.

## Người chơi vừa gọi xe trong ứng dụng: bàn đấu nhận việc còn lại, cho vẽ lộ
## trình ngay trên bàn ô.
signal ride_requested()

## Người chơi vừa đặt một món trong ứng dụng đồ ăn.
signal ordered(item_id: String)

## Máy vừa bung ra hoặc vừa gập lại. Hàng vật dụng nghe hai tín hiệu này để tô
## sáng đúng biểu tượng đang mở, kể cả khi máy gập lại bằng phím Esc.
signal opened()
signal closed()

## Tiền đã hứa cho những việc chưa tới Giai đoạn Thực thi (đơn hàng trong lượt,
## chuyến xe đang vẽ). Bàn đấu cập nhật, ứng dụng nào tiêu tiền thì trừ sẵn.
var pending_cost: int = 0

## Kích thước máy. Chiều cao vừa đủ để cả cột vật dụng ở góc dưới bên trái vẫn
## còn chỗ đứng phía dưới máy — cột đó cao bao nhiêu thì PocketBar báo sang
## bằng set_bottom_clearance().
const PHONE_SIZE := Vector2(330.0, 540.0)
const EDGE_MARGIN := 16.0

## Khoảng chừa sẵn ở đáy trước khi PocketBar báo con số thật.
const DEFAULT_CLEARANCE := 320.0

## Kéo máy ra tới mép thì vẫn phải chừa lại chừng này điểm ảnh còn nhìn thấy,
## nếu không thì máy lọt hẳn ra ngoài và không còn chỗ nào để cầm nó về.
const KEEP_VISIBLE := 80.0

## Máy phóng ra rồi thu lại trong chừng này giây.
const OPEN_SECONDS := 0.18

## Cỡ ban đầu khi bung ra, để thấy rõ là nó lớn lên từ chỗ biểu tượng.
const OPEN_FROM := 0.35

const DIM := Color(0.02, 0.02, 0.03, 0.45)
const SHELL := Color("#0b0d12")
const SHELL_LINE := Color("#333744")
const SCREEN_BG := Color("#12151c")
const TEXT := Color("#e4e7ee")
const MUTED := Color("#8a8d94")
const ACCENT := Color("#f0c674")

const STATUS_HEIGHT := 24.0
const HEADER_HEIGHT := 30.0
const HOMEBAR_HEIGHT := 30.0

## Màn hình chính: mỗi ứng dụng một ô vuông bo góc kèm tên bên dưới. Ứng dụng
## nào có hình vẽ tay riêng thì ghi đường dẫn vào "art" và nền ô để màu nhạt cho
## hình nổi lên.
const APPS: Array[Dictionary] = [
	{"id": "social", "label": "FLOW", "glyph": "chat", "color": Color("#5b9dd9")},
	{"id": "food", "label": "NgonGo", "glyph": "meal", "color": Color("#d97757")},
	{"id": "ride", "label": "ViVu", "art": "res://art/UTILITIES/GREEN_SM.png",
		"color": Color("#dff3ef")},
	{"id": "settings", "label": "Cài đặt", "glyph": "gear", "color": Color("#6d717c")},
	{"id": "arcade", "label": "Ăn Chấm", "glyph": "pacman", "color": Color("#e8c96a")},
]

const HOME := "home"

var player: Player

var _dim: ColorRect
var _frame: PanelContainer
var _status: PhoneStatusBar
var _header: Control
var _header_label: Label
var _back: Button
var _screen: MarginContainer
var _open_tween: Tween

## Trang đang mở: HOME hoặc id của một ứng dụng.
var _page: String = HOME

## Máy đang mở hay đã gập, không kể nhịp hoạt ảnh còn chạy dở.
var _open: bool = false

## Người chơi đang cầm máy kéo đi, và khoảng lệch giữa tay với góc máy.
var _dragging: bool = false
var _grab_offset: Vector2 = Vector2.ZERO

## Máy đã bị dời khỏi chỗ mặc định chưa. Dời rồi thì thôi ghim vào góc nữa.
var _moved: bool = false

## Các trang đã dựng, giữ lại để quay ra quay vào không mất trạng thái đang dở
## — nhất là ván Ăn Chấm đang chơi.
var _pages: Dictionary = {}


func setup(player_: Player) -> void:
	player = player_
	_status.player = player_
	for id: String in _pages:
		var page: Control = _pages[id]
		if page.has_method("setup"):
			page.call("setup", player_)
	# Dựng lại trang đang mở để phần chữ lấy theo nhân vật vừa nhận được.
	_show_page(_page)
	refresh()


## Trang không hiện thì bị gỡ khỏi cây để nó thôi chạy và thôi nghe phím, nhưng
## vẫn được giữ lại trong `_pages`. Máy tắt hẳn thì phải dọn nốt chỗ đó.
func _exit_tree() -> void:
	for id: String in _pages:
		var page: Control = _pages[id]
		if is_instance_valid(page) and page.get_parent() == null:
			page.queue_free()


func refresh() -> void:
	_status.queue_redraw()
	var page: Control = _pages.get(_page, null)
	if page == null:
		return
	# Ứng dụng nào tiêu tiền thì phải biết phần tiền đã hứa cho lượt này.
	if page is PhoneFood:
		(page as PhoneFood).pending_cost = pending_cost
	if page.has_method("refresh"):
		page.call("refresh")


## Máy còn nằm trên tay hay đã gập lại. Hỏi cái cờ riêng chứ không hỏi khung
## máy: lúc gập, khung còn phải hiện thêm một nhịp cho hoạt ảnh thu nhỏ chạy
## hết, mà với người chơi thì máy đã gập từ lúc bấm rồi.
func is_open() -> bool:
	return _open


## Chừa sẵn chừng này khoảng trống ở đáy màn hình cho hàng vật dụng. Máy bung ra
## phải nằm hẳn phía trên chúng, không đè lên cái túi hay cuốn nhật ký.
func set_bottom_clearance(pixels: float) -> void:
	# Người chơi đã tự dời máy đi rồi thì tôn trọng chỗ họ đặt.
	if _moved:
		return
	_frame.offset_bottom = -pixels
	_frame.offset_top = _frame.offset_bottom - PHONE_SIZE.y


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# Lúc máy gập lại thì lớp phủ này không được ăn chuột, nếu không cả bàn ô
	# phía dưới sẽ không bấm được nữa.
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_dim = ColorRect.new()
	_dim.color = DIM
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.visible = false
	add_child(_dim)

	_build_frame()


func _process(_delta: float) -> void:
	# Đồng hồ trên thanh trạng thái nhích từng phút nên vẽ lại đều đặn, nhưng
	# chỉ khi máy đang mở.
	if _frame.visible:
		_status.queue_redraw()


## Bấm Esc là gập máy lại, khỏi phải rê chuột xuống nút.
func _input(event: InputEvent) -> void:
	if not _open:
		return
	if event is InputEventKey and (event as InputEventKey).pressed \
			and (event as InputEventKey).keycode == KEY_ESCAPE:
		accept_event()
		close()


# --- Cầm máy lên mà dời chỗ ------------------------------------------------

## Kéo thanh trạng thái thì cả chiếc máy đi theo tay.
##
## Máy vốn được ghim vào góc dưới bên trái bằng lề; kéo lần đầu là đổi sang toạ
## độ tự do, và từ đó nó nằm yên ở chỗ người chơi đặt cho tới hết ván — gập vào
## mở ra vẫn đúng chỗ ấy.
func _on_grip_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index != MOUSE_BUTTON_LEFT:
			return
		_dragging = button.pressed
		if _dragging:
			_grab_offset = _frame.global_position - button.global_position
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_move_frame_to((event as InputEventMouseMotion).global_position + _grab_offset)
		accept_event()


## Đặt máy vào một chỗ trên màn hình, nhưng luôn chừa lại một mẩu nhìn thấy
## được: kéo máy ra hẳn ngoài mép rồi thì không còn gì để kéo nó về nữa.
func _move_frame_to(where: Vector2) -> void:
	var room := size - Vector2(KEEP_VISIBLE, KEEP_VISIBLE)
	var placed := Vector2(
		clampf(where.x, KEEP_VISIBLE - _frame.size.x, room.x),
		clampf(where.y, 0.0, room.y))
	_frame.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_frame.offset_left = placed.x
	_frame.offset_top = placed.y
	_frame.offset_right = placed.x + PHONE_SIZE.x
	_frame.offset_bottom = placed.y + PHONE_SIZE.y
	_moved = true


# --- Vỏ máy ---------------------------------------------------------------

func _build_frame() -> void:
	_frame = PanelContainer.new()
	_frame.add_theme_stylebox_override("panel", _shell_style())
	_frame.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_frame.offset_left = EDGE_MARGIN
	_frame.offset_right = EDGE_MARGIN + PHONE_SIZE.x
	_frame.offset_bottom = -DEFAULT_CLEARANCE
	_frame.offset_top = _frame.offset_bottom - PHONE_SIZE.y
	_frame.visible = false
	add_child(_frame)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_%s" % side, 10)
	_frame.add_child(margin)

	var screen := PanelContainer.new()
	screen.add_theme_stylebox_override("panel", _screen_style())
	margin.add_child(screen)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	screen.add_child(column)

	_status = PhoneStatusBar.new()
	_status.custom_minimum_size = Vector2(0.0, STATUS_HEIGHT)
	# Thanh trạng thái kiêm luôn chỗ cầm máy: giữ chuột ở đó rồi kéo là cả cái
	# máy đi theo tay.
	_status.mouse_filter = Control.MOUSE_FILTER_STOP
	_status.gui_input.connect(_on_grip_input)
	_status.tooltip_text = "Giữ chuột ở đây rồi kéo để dời cả chiếc máy."
	column.add_child(_status)

	_build_header(column)

	_screen = MarginContainer.new()
	_screen.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		_screen.add_theme_constant_override("margin_%s" % side, 10)
	column.add_child(_screen)

	_build_home_bar(column)
	_show_page(HOME)


## Hàng tên ứng dụng kèm nút quay lại. Ở màn hình chính thì nút quay lại ẩn đi
## và chỗ đó ghi tên chủ máy.
func _build_header(column: VBoxContainer) -> void:
	_header = HBoxContainer.new()
	_header.custom_minimum_size = Vector2(0.0, HEADER_HEIGHT)
	(_header as HBoxContainer).add_theme_constant_override("separation", 4)
	column.add_child(_header)

	_back = Button.new()
	_back.custom_minimum_size = Vector2(HEADER_HEIGHT, HEADER_HEIGHT)
	_back.flat = true
	_back.tooltip_text = "Quay lại màn hình chính"
	_back.pressed.connect(func() -> void: _show_page(HOME))
	_back.draw.connect(func() -> void:
		Glyph.draw_glyph(_back, "back", Rect2(Vector2.ZERO, _back.size).grow(-8.0),
			ACCENT if _back.is_hovered() else MUTED)
	)
	_back.mouse_entered.connect(_back.queue_redraw)
	_back.mouse_exited.connect(_back.queue_redraw)
	_header.add_child(_back)

	_header_label = Label.new()
	_header_label.add_theme_color_override("font_color", TEXT)
	_header_label.add_theme_font_size_override("font_size", 14)
	_header_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_header_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header.add_child(_header_label)


func _build_home_bar(column: VBoxContainer) -> void:
	var bar := Button.new()
	bar.custom_minimum_size = Vector2(0.0, HOMEBAR_HEIGHT)
	bar.flat = true
	bar.tooltip_text = "Về màn hình chính, đang ở đó rồi thì gập máy lại"
	bar.pressed.connect(func() -> void:
		if _page == HOME:
			close()
		else:
			_show_page(HOME)
	)
	# Vạch ngang kiểu thanh Home, sáng lên khi rê chuột.
	bar.draw.connect(func() -> void:
		var width := bar.size.x * 0.32
		var line := Rect2((bar.size.x - width) * 0.5, bar.size.y * 0.5 - 2.0, width, 4.0)
		bar.draw_rect(line, ACCENT if bar.is_hovered() else MUTED)
	)
	bar.mouse_entered.connect(bar.queue_redraw)
	bar.mouse_exited.connect(bar.queue_redraw)
	column.add_child(bar)


func _shell_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = SHELL
	style.border_color = SHELL_LINE
	style.set_border_width_all(2)
	style.set_corner_radius_all(24)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	style.shadow_size = 12
	return style


func _screen_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = SCREEN_BG
	style.set_corner_radius_all(16)
	return style


# --- Mở, gập và chuyển trang ----------------------------------------------

func open() -> void:
	if _open:
		return
	_open = true
	_dim.visible = true
	_frame.visible = true
	opened.emit()
	refresh()
	# Máy lớn dần lên từ đúng góc dưới bên trái, tức là từ chỗ biểu tượng.
	_frame.pivot_offset = Vector2(0.0, _frame.size.y)
	if _open_tween != null and _open_tween.is_valid():
		_open_tween.kill()
	_frame.scale = Vector2(OPEN_FROM, OPEN_FROM)
	_frame.modulate.a = 0.0
	_open_tween = create_tween().set_parallel(true)
	_open_tween.tween_property(_frame, "scale", Vector2.ONE, OPEN_SECONDS) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_open_tween.tween_property(_frame, "modulate:a", 1.0, OPEN_SECONDS)


func close() -> void:
	if not _open:
		return
	_open = false
	_dim.visible = false
	closed.emit()
	if _open_tween != null and _open_tween.is_valid():
		_open_tween.kill()
	_open_tween = create_tween().set_parallel(true)
	_open_tween.tween_property(_frame, "scale", Vector2(OPEN_FROM, OPEN_FROM), OPEN_SECONDS) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_open_tween.tween_property(_frame, "modulate:a", 0.0, OPEN_SECONDS)
	_open_tween.chain().tween_callback(func() -> void: _frame.visible = false)


## Đổi trang đang hiện. Trang được dựng ở lần mở đầu tiên rồi giữ lại, nên thoát
## ra vào lại vẫn thấy đúng chỗ mình đang dở.
func _show_page(page_id: String) -> void:
	_page = page_id
	for child in _screen.get_children():
		_screen.remove_child(child)

	var page := _page_node(page_id)
	_screen.add_child(page)
	if page.has_method("refresh"):
		page.call("refresh")

	_back.visible = page_id != HOME
	if page_id == HOME:
		_header_label.text = player.display_name if player != null else ""
		_header_label.add_theme_color_override("font_color", MUTED)
	else:
		for app: Dictionary in APPS:
			if app["id"] == page_id:
				_header_label.text = app["label"]
		_header_label.add_theme_color_override("font_color", TEXT)


func _page_node(page_id: String) -> Control:
	if _pages.has(page_id):
		return _pages[page_id]

	var page: Control
	match page_id:
		"social":
			page = PhoneSocial.new()
		"food":
			var food := PhoneFood.new()
			food.ordered.connect(func(id: String) -> void: ordered.emit(id))
			page = food
		"ride":
			var ride := PhoneRide.new()
			ride.call_ride.connect(func() -> void: ride_requested.emit())
			page = ride
		"settings":
			page = PhoneSettings.new()
		"arcade":
			page = PhoneArcade.new()
		_:
			page = _build_home_page()
	if page.has_method("setup"):
		page.call("setup", player)
	_pages[page_id] = page
	return page


## Màn hình chính: lưới biểu tượng ứng dụng.
func _build_home_page() -> Control:
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 14)

	var grid := GridContainer.new()
	grid.columns = 2
	# Lưới co đúng bằng bề ngang của các biểu tượng nên phải tự canh giữa, nếu
	# không cả nhúm ứng dụng dồn hết về mép trái màn hình.
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 16)
	wrap.add_child(grid)

	for app: Dictionary in APPS:
		var slot := VBoxContainer.new()
		slot.add_theme_constant_override("separation", 4)

		var icon := PhoneAppIcon.new()
		icon.glyph = app.get("glyph", "")
		icon.art = app.get("art", "")
		icon.tint = app["color"]
		var id: String = app["id"]
		icon.pressed.connect(func() -> void: _show_page(id))
		slot.add_child(icon)

		var label := Label.new()
		label.text = app["label"]
		label.add_theme_color_override("font_color", TEXT)
		label.add_theme_font_size_override("font_size", 12)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot.add_child(label)

		grid.add_child(slot)

	return wrap
