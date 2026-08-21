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

## Người chơi vừa bấm đặt cả giỏ hàng trong ứng dụng đồ ăn. Mỗi dòng { id, qty }.
signal ordered(lines: Array)

## Người chơi vừa bấm chia sẻ một biên nhận giao sai lên BUBBLE.
signal shared_wrong_order(receipt_id: String)

## Người chơi bấm nút gọi cấp cứu.
signal emergency_called()

## Người chơi vừa trả lời một bức thư trong hộp thư INBOX: nhận việc, từ chối
## hoặc lấy thưởng.
signal mail_answered(letter_id: String, act: String)
signal mission_answered(mission_id: String, act: String)

## Người chơi vừa phản đối một bài trên BUBBLE.
signal disliked(post_id: String)

## Người chơi tán thành một bài trên BUBBLE.
signal liked(post_id: String)

## Người chơi bấm vào toạ độ trong một bài: gập máy lại và soi ô ấy trên bản đồ.
signal show_place(at: Vector2i)
signal cos_sabotage_publish_requested(at: Vector2i)

## Người chơi xác nhận cuối cùng một báo cáo gửi tới Bộ Công an.
signal player_report_requested(target_id: String)
signal self_scan_requested()

## Máy vừa bung ra hoặc vừa gập lại. Hàng vật dụng nghe hai tín hiệu này để tô
## sáng đúng biểu tượng đang mở, kể cả khi máy gập lại bằng phím Esc.
signal opened()
signal closed()
signal badge_changed()

## Tiền đã hứa cho những việc chưa tới Giai đoạn Thực thi (đơn hàng trong lượt,
## chuyến xe đang vẽ). Bàn đấu cập nhật, ứng dụng nào tiêu tiền thì trừ sẵn.
var pending_cost: int = 0

## Những đơn đã bấm đặt trong lượt nhưng chưa tới Giai đoạn Thực thi, mỗi dòng
## { id, qty }. Ứng dụng đồ ăn hiện chúng ở mục Đơn đã đặt.
var placed_lines: Array = []

## Những bức thư đã trả lời trong lượt nhưng chưa tới Giai đoạn Thực thi:
## letter_id -> cách trả lời. Bàn đấu cập nhật, hộp thư đọc để thôi mời trả lời
## lần nữa.
var pending_mail: Dictionary = {}

## Những biên nhận giao hàng sai đã xếp đăng lên BUBBLE trong lượt hiện tại.
var pending_receipt_shares: Dictionary = {}
var cos_sabotage_post_pending: bool = false

## Kích thước máy. Chiều cao vừa đủ để cả cột vật dụng ở góc dưới bên trái vẫn
## còn chỗ đứng phía dưới máy — cột đó cao bao nhiêu thì PocketBar báo sang
## bằng set_bottom_clearance().
const PHONE_SIZE := Vector2(330.0, 540.0)
const EDGE_MARGIN := 16.0

## Khoảng chừa sẵn ở đáy trước khi PocketBar báo con số thật.
const DEFAULT_CLEARANCE := 320.0

## Cả chiếc máy luôn phải nằm trọn trong màn hình — kéo đi đâu, phóng to cỡ nào
## cũng vậy. Hở ra một mẩu ngoài mép là mẩu ấy đúng vào chỗ hiểm: thanh kéo, nút
## quay lại và hai nút thu phóng đều nằm trên đầu máy, mất chúng là mất luôn
## đường đưa máy về.

## Máy phóng ra rồi thu lại trong chừng này giây.
const OPEN_SECONDS := 0.18

## Cỡ ban đầu khi bung ra, để thấy rõ là nó lớn lên từ chỗ biểu tượng.
const OPEN_FROM := 0.35

## Thu phóng cả chiếc máy. Màn hình to nhỏ khác nhau, mà chữ trong máy thì nhỏ
## sẵn — ai thấy khó đọc thì phóng lên, ai thấy máy che mất bàn ô thì thu lại.
##
## ZOOM_MAX chỉ là mức trần tuyệt đối; cỡ lớn nhất thật sự còn phải vừa màn hình,
## xem `_max_zoom()`.
const ZOOM_MIN := 0.7
const ZOOM_MAX := 2.0
const ZOOM_STEP := 0.15

## Cỡ máy lúc chưa ai chỉnh gì — to hơn 330x540 gốc một mức rõ rệt để đọc chữ
## dễ hơn ngay từ lần mở đầu tiên.
const ZOOM_DEFAULT := 1.4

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

## Chú thích của cả vùng cầm máy: thanh trạng thái và hàng tên ứng dụng đều nhận
## đủ ba thao tác này.
const GRIP_HINT := "Kéo để dời cả chiếc máy. Lăn chuột để thu phóng, " \
	+ "bấm đúp để đưa máy về góc."

## Màn hình chính: mỗi ứng dụng một ô vuông bo góc kèm tên bên dưới. Ứng dụng
## nào có hình vẽ tay riêng thì ghi đường dẫn vào "art" và nền ô để màu nhạt cho
## hình nổi lên.
## FLOW giữ hộp thư riêng của người chơi; BUBBLE là bảng tin cộng đồng riêng.
const APP_SOCIAL := "social"
const APP_BUBBLE := "bubble"

## Nút gọi cấp cứu. Không phải một ứng dụng có trang riêng: bấm là gọi xe luôn,
## và nó chỉ sáng khi trong người đang có thương tích hoặc bệnh.
const APP_SOS := "sos"
const APP_REPORT := "report"

const APPS: Array[Dictionary] = [
	{"id": APP_SOCIAL, "label": "FLOW", "glyph": "chat", "color": Color("#5b9dd9")},
	{"id": APP_BUBBLE, "label": "BUBBLE", "art": "res://art/UTILITIES/bubble.png",
		"color": Color("#64c2a7"), "art_inset": 0.10},
	{"id": "food", "label": "NgonGo", "glyph": "meal", "color": Color("#d97757")},
	{"id": "ride", "label": "ViVu", "art": "res://art/UTILITIES/GREEN_SM.png",
		"color": Color("#dff3ef")},
	{"id": APP_SOS, "label": "Cấp cứu", "glyph": "medical", "color": Color("#e0574f")},
	{"id": APP_REPORT, "label": "ReportCOS", "glyph": "shield",
		"color": Color("#d59a55")},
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

## Cỡ máy người chơi đã chỉnh. Giữ nguyên suốt ván, gập vào mở ra vẫn đúng cỡ ấy.
var _zoom: float = ZOOM_DEFAULT

## Máy đang mở hay đã gập, không kể nhịp hoạt ảnh còn chạy dở.
var _open: bool = false

## Người chơi đang cầm máy kéo đi, và khoảng lệch giữa tay với góc máy.
var _dragging: bool = false
var _grab_offset: Vector2 = Vector2.ZERO

## Máy đã bị dời khỏi chỗ mặc định chưa. Dời rồi thì thôi ghim vào góc nữa.
var _moved: bool = false

## Khoảng chừa ở đáy cho hàng vật dụng. Giữ lại để lúc đưa máy về góc còn biết
## đặt nó ngay trên chỗ nào.
var _clearance: float = DEFAULT_CLEARANCE

## Các trang đã dựng, giữ lại để quay ra quay vào không mất trạng thái đang dở
## — nhất là ván Ăn Chấm đang chơi.
var _pages: Dictionary = {}

## Biểu tượng FLOW và BUBBLE trên màn hình chính để gắn chấm báo.
var _social_icon: PhoneAppIcon
var _bubble_icon: PhoneAppIcon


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
	I18n.language_changed.disconnect(_on_language_changed)
	for id: String in _pages:
		var page: Control = _pages[id]
		if is_instance_valid(page) and page.get_parent() == null:
			page.queue_free()


func refresh() -> void:
	_status.queue_redraw()
	_refresh_badge()
	var page: Control = _pages.get(_page, null)
	if page == null:
		return
	# Ứng dụng nào tiêu tiền thì phải biết phần tiền đã hứa cho lượt này.
	if page is PhoneFood:
		(page as PhoneFood).pending_cost = pending_cost
		(page as PhoneFood).placed_lines = placed_lines
		(page as PhoneFood).pending_receipt_shares = pending_receipt_shares
	if page is PhoneSocial:
		(page as PhoneSocial).pending = pending_mail
		(page as PhoneSocial).cos_sabotage_post_pending = cos_sabotage_post_pending
	if page.has_method("refresh"):
		page.call("refresh")


## Dọn giỏ hàng của ứng dụng đồ ăn sau khi cả giỏ đã được ghi vào lượt.
func clear_cart() -> void:
	var page: Control = _pages.get("food", null)
	if page is PhoneFood:
		(page as PhoneFood).clear_cart()


func show_report_result(result: Dictionary) -> void:
	_show_page(APP_REPORT)
	var page: Control = _pages.get(APP_REPORT, null)
	if page is PhoneReport:
		(page as PhoneReport).show_result(result)


func show_scan_registration(result: Dictionary) -> void:
	_show_page(APP_REPORT)
	var page: Control = _pages.get(APP_REPORT, null)
	if page is PhoneReport:
		(page as PhoneReport).show_scan_registration(result)


## Số việc đang chờ trong FLOW (inbox): thư chưa đọc, chưa trả lời, hoặc việc đã
## xong mà chưa đi lấy thưởng.
func inbox_waiting_count() -> int:
	return Inbox.attention_count(player) if player != null else 0


## Số bài đăng mới trên BUBBLE mà người chơi chưa đọc.
func bubble_waiting_count() -> int:
	return player.unread_bubble_count(Game.feed) if player != null and Game != null else 0


## Tổng số việc đang chờ trong máy (FLOW + BUBBLE). PocketBar đọc con số này để
## hiện chấm báo ngoài vỏ máy.
func waiting_count() -> int:
	return inbox_waiting_count() + bubble_waiting_count()


## Gắn chấm báo lên các biểu tượng ở màn hình chính.
func _refresh_badge() -> void:
	if is_instance_valid(_social_icon):
		_social_icon.waiting = inbox_waiting_count()
	if is_instance_valid(_bubble_icon):
		_bubble_icon.waiting = bubble_waiting_count()
	badge_changed.emit()


## Máy còn nằm trên tay hay đã gập lại. Hỏi cái cờ riêng chứ không hỏi khung
## máy: lúc gập, khung còn phải hiện thêm một nhịp cho hoạt ảnh thu nhỏ chạy
## hết, mà với người chơi thì máy đã gập từ lúc bấm rồi.
func is_open() -> bool:
	return _open


## Chừa sẵn chừng này khoảng trống ở đáy màn hình cho hàng vật dụng. Máy bung ra
## phải nằm hẳn phía trên chúng, không đè lên cái túi hay cuốn nhật ký.
func set_bottom_clearance(pixels: float) -> void:
	_clearance = pixels
	# Người chơi đã tự dời máy đi rồi thì tôn trọng chỗ họ đặt.
	if _moved:
		return
	_dock()


## Đưa máy về đúng chỗ mặc định: góc dưới bên trái, ngay trên hàng vật dụng.
func _dock() -> void:
	_frame.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_frame.offset_left = EDGE_MARGIN
	_frame.offset_right = EDGE_MARGIN + PHONE_SIZE.x
	_frame.offset_bottom = -_clearance
	_frame.offset_top = _frame.offset_bottom - PHONE_SIZE.y
	_keep_on_screen()


## Đưa máy về cả chỗ cũ lẫn cỡ cũ. Đây là lối thoát cho ai lỡ tay kéo máy đi đâu
## mất hoặc phóng to quá tay: bấm đúp lên thanh đầu máy là mọi thứ về như cũ.
func reset_placement() -> void:
	_zoom = ZOOM_DEFAULT
	_apply_zoom()
	_moved = false
	_dock()


## Góc trên bên trái NHÌN THẤY của máy, tính trong hệ toạ độ của lớp này.
##
## Máy nở ra từ góc dưới bên trái nên lúc phóng to, cái đầu máy nằm cao hơn hẳn
## khung chưa phóng — mọi phép ghì máy trong màn hình đều phải đo theo chỗ nhìn
## thấy này chứ không phải theo khung.
func _visual_top_left() -> Vector2:
	return _frame.position + Vector2(0.0, PHONE_SIZE.y * (1.0 - _zoom))


## Ghì máy lại cho nó nằm trọn trong màn hình, giữ nguyên kiểu neo đang có.
func _keep_on_screen() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var span := PHONE_SIZE * _zoom
	var corner := _visual_top_left()
	var shift := Vector2(
		clampf(corner.x, 0.0, maxf(size.x - span.x, 0.0)),
		clampf(corner.y, 0.0, maxf(size.y - span.y, 0.0))) - corner
	if shift == Vector2.ZERO:
		return
	_frame.offset_left += shift.x
	_frame.offset_right += shift.x
	_frame.offset_top += shift.y
	_frame.offset_bottom += shift.y


func _ready() -> void:
	I18n.language_changed.connect(_on_language_changed)
	# Cả lề chứ không riêng điểm neo: lớp này phải phủ trọn màn hình thì mọi phép
	# ghì chiếc máy trong màn hình mới đo đúng khổ.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Lúc máy gập lại thì lớp phủ này không được ăn chuột, nếu không cả bàn ô
	# phía dưới sẽ không bấm được nữa.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Cửa sổ đổi khổ thì máy phải theo: chưa dời thì bám lại vào góc, dời rồi thì
	# ít nhất cũng đừng để nó nằm ngoài màn hình mới.
	resized.connect(func() -> void:
		if _moved:
			_keep_on_screen()
		else:
			_dock()
	)

	_dim = ColorRect.new()
	_dim.color = DIM
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.visible = false
	# Máy đang mở thì lớp nền mờ này phủ trọn màn hình, nằm dưới khung máy.
	# Bấm vào bất kỳ chỗ nào trống — tức là bấm trúng lớp này chứ không phải
	# trúng khung máy — thì gập máy lại, khỏi phải rê chuột xuống thanh Home.
	_dim.gui_input.connect(_on_dim_input)
	add_child(_dim)

	_build_frame()


func _on_language_changed(_locale: String) -> void:
	# Trang chủ được dựng bằng code nên thay bản cache; các ứng dụng còn lại tự
	# dựng lại nội dung qua refresh() mà vẫn giữ trạng thái đang thao tác.
	if _page == HOME:
		var old_home: Control = _pages.get(HOME, null)
		_pages.erase(HOME)
		_show_page(HOME)
		if old_home != null and is_instance_valid(old_home) and old_home.get_parent() == null:
			old_home.queue_free()
	else:
		_show_page(_page)
	_status.tooltip_text = I18n.text(GRIP_HINT)
	_header.tooltip_text = I18n.text(GRIP_HINT)


func _process(_delta: float) -> void:
	# Đồng hồ trên thanh trạng thái nhích từng phút nên vẽ lại đều đặn, nhưng
	# chỉ khi máy đang mở.
	if _frame.visible:
		_status.queue_redraw()


## Bấm Esc là gập máy lại, khỏi phải rê chuột xuống nút.
##
## Giữ Ctrl rồi lăn chuột trên máy thì thu phóng. Phải giữ Ctrl vì trong máy có
## những danh sách dài — lăn chuột trơn là để cuộn chúng, cướp mất thao tác ấy
## thì đọc bảng tin không nổi.
func _input(event: InputEvent) -> void:
	if not _open:
		return
	if event is InputEventKey and (event as InputEventKey).pressed \
			and (event as InputEventKey).keycode == KEY_ESCAPE:
		accept_event()
		close()
		return
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if not button.pressed or not button.ctrl_pressed:
			return
		if not _frame_holds(button.global_position):
			return
		if button.button_index == MOUSE_BUTTON_WHEEL_UP:
			accept_event()
			zoom_by(ZOOM_STEP)
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			accept_event()
			zoom_by(-ZOOM_STEP)


## Bấm chuột vào lớp nền mờ, tức là bấm ra ngoài khung máy: gập máy lại. Khung
## máy nằm đè lên trên lớp này nên bấm trúng khung thì sự kiện dừng ở đó, không
## rơi xuống tới đây.
func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		close()


## Điểm này có nằm trên chiếc máy không. Khung máy có thu phóng nên phải đổi toạ
## độ về hệ của chính nó rồi mới đo, chứ khung chữ nhật ngoài đời đã khác.
func _frame_holds(global_point: Vector2) -> bool:
	if not _frame.visible:
		return false
	var local := _frame.get_global_transform().affine_inverse() * global_point
	return Rect2(Vector2.ZERO, _frame.size).has_point(local)


## Phóng to hay thu nhỏ máy thêm một nấc, rồi ghì lại cho máy vẫn nằm trọn trong
## màn hình — phóng to mà cái đầu máy trôi ra ngoài thì hết cả đường thu lại.
func zoom_by(delta: float) -> void:
	var wanted := clampf(_zoom + delta, ZOOM_MIN, _max_zoom())
	if is_equal_approx(wanted, _zoom):
		return
	_zoom = wanted
	_apply_zoom()
	_keep_on_screen()


## Cỡ lớn nhất mà chiếc máy còn nằm vừa màn hình. Khổ máy 330x540 mà khung nhìn
## của ván cao 900, nên chiều cao mới là chỗ chặn, không phải mức trần.
func _max_zoom() -> float:
	if size.x <= 0.0 or size.y <= 0.0:
		return ZOOM_MAX
	return clampf(minf(size.x / PHONE_SIZE.x, size.y / PHONE_SIZE.y), ZOOM_MIN, ZOOM_MAX)


## Áp cỡ máy hiện tại lên khung. Máy lớn lên từ góc dưới bên trái nên đáy máy nằm
## yên một chỗ: phóng to là nở lên trên và sang phải, đúng hướng còn chỗ trống.
func _apply_zoom() -> void:
	_frame.pivot_offset = Vector2(0.0, PHONE_SIZE.y)
	_frame.scale = Vector2(_zoom, _zoom)


# --- Cầm máy lên mà dời chỗ ------------------------------------------------

## Cầm vào thanh đầu máy — thanh trạng thái hoặc hàng tên ứng dụng — rồi kéo thì
## cả chiếc máy đi theo tay. Lăn chuột ở đó là thu phóng, bấm đúp là đưa máy về
## chỗ cũ.
##
## Máy vốn được ghim vào góc dưới bên trái bằng lề; kéo lần đầu là đổi sang toạ
## độ tự do, và từ đó nó nằm yên ở chỗ người chơi đặt cho tới hết ván — gập vào
## mở ra vẫn đúng chỗ ấy.
func _on_grip_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if not button.pressed and button.button_index != MOUSE_BUTTON_LEFT:
			return
		# Lăn chuột ngay trên đầu máy là thu phóng, khỏi phải giữ Ctrl: chỗ này
		# không có gì để cuộn nên không cướp thao tác của ai.
		if button.button_index == MOUSE_BUTTON_WHEEL_UP:
			accept_event()
			zoom_by(ZOOM_STEP)
			return
		if button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			accept_event()
			zoom_by(-ZOOM_STEP)
			return
		if button.button_index != MOUSE_BUTTON_LEFT:
			return
		if button.pressed and button.double_click:
			accept_event()
			reset_placement()
			return
		_dragging = button.pressed
		if _dragging:
			# Đo từ góc nhìn thấy được, không phải từ khung: máy đang phóng to thì
			# hai chỗ ấy cách nhau cả trăm điểm ảnh, lấy nhầm là máy nhảy một cái
			# ngay khi vừa cầm vào.
			_grab_offset = _visual_top_left() - get_local_mouse_position()
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_place_visual(get_local_mouse_position() + _grab_offset)
		accept_event()


## Đặt góc trên bên trái nhìn thấy của máy vào một chỗ, sau khi đã ghì lại cho cả
## chiếc máy nằm trọn trong màn hình.
func _place_visual(corner: Vector2) -> void:
	var span := PHONE_SIZE * _zoom
	var placed := Vector2(
		clampf(corner.x, 0.0, maxf(size.x - span.x, 0.0)),
		clampf(corner.y, 0.0, maxf(size.y - span.y, 0.0)))
	_frame.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_frame.offset_left = placed.x
	# Khung nằm thấp hơn chỗ nhìn thấy đúng bằng phần máy nở lên trên.
	_frame.offset_top = placed.y + PHONE_SIZE.y * (_zoom - 1.0)
	_frame.offset_right = _frame.offset_left + PHONE_SIZE.x
	_frame.offset_bottom = _frame.offset_top + PHONE_SIZE.y
	_moved = true


# --- Vỏ máy ---------------------------------------------------------------

func _build_frame() -> void:
	_frame = PanelContainer.new()
	_frame.add_theme_stylebox_override("panel", _shell_style())
	_frame.visible = false
	add_child(_frame)
	_dock()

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
	_status.tooltip_text = GRIP_HINT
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
	# Hàng này cũng là chỗ cầm máy. Một mình thanh trạng thái chỉ cao 24 điểm ảnh,
	# thu nhỏ máy lại còn mỏng hơn nữa — nhắm trúng nó đã khó, kéo còn khó hơn.
	_header.mouse_filter = Control.MOUSE_FILTER_STOP
	_header.gui_input.connect(_on_grip_input)
	_header.tooltip_text = GRIP_HINT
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

	# Hai nấc thu phóng nằm ngay trên máy. Giữ Ctrl rồi lăn chuột cũng ra kết quả
	# ấy, nhưng thao tác giấu trong phím tắt thì chẳng ai biết mà dùng.
	_header.add_child(_zoom_button("−", "Thu nhỏ chiếc máy. Giữ Ctrl rồi lăn chuột cũng được.",
		-ZOOM_STEP))
	_header.add_child(_zoom_button("+", "Phóng to chiếc máy. Giữ Ctrl rồi lăn chuột cũng được.",
		ZOOM_STEP))


func _zoom_button(label: String, tip: String, delta: float) -> Button:
	var button := Button.new()
	button.text = label
	button.flat = true
	button.tooltip_text = tip
	button.custom_minimum_size = Vector2(HEADER_HEIGHT, HEADER_HEIGHT)
	button.add_theme_color_override("font_color", MUTED)
	button.add_theme_color_override("font_hover_color", ACCENT)
	button.add_theme_font_size_override("font_size", 16)
	button.pressed.connect(func() -> void: zoom_by(delta))
	return button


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
	# Máy lớn dần lên từ đúng góc dưới bên trái, tức là từ chỗ biểu tượng, và
	# dừng lại ở đúng cỡ người chơi đã chỉnh cho nó.
	_apply_zoom()
	_keep_on_screen()
	if _open_tween != null and _open_tween.is_valid():
		_open_tween.kill()
	_frame.scale = Vector2(OPEN_FROM, OPEN_FROM) * _zoom
	_frame.modulate.a = 0.0
	_open_tween = create_tween().set_parallel(true)
	_open_tween.tween_property(_frame, "scale", Vector2(_zoom, _zoom), OPEN_SECONDS) \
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
	_open_tween.tween_property(_frame, "scale", Vector2(OPEN_FROM, OPEN_FROM) * _zoom,
		OPEN_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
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
	if page is PhoneFood:
		(page as PhoneFood).pending_cost = pending_cost
		(page as PhoneFood).placed_lines = placed_lines
		(page as PhoneFood).pending_receipt_shares = pending_receipt_shares
	if page is PhoneSocial:
		(page as PhoneSocial).pending = pending_mail
		(page as PhoneSocial).cos_sabotage_post_pending = cos_sabotage_post_pending
	if page.has_method("refresh"):
		page.call("refresh")

	_back.visible = page_id != HOME
	if page_id == APP_BUBBLE and player != null and Game != null:
		player.mark_bubble_feed_seen(Game.feed)
	if page_id == HOME:
		_header_label.text = player.display_name if player != null else ""
		_header_label.add_theme_color_override("font_color", MUTED)
	else:
		for app: Dictionary in APPS:
			if app["id"] == page_id:
				_header_label.text = I18n.text(app["label"])
		_header_label.add_theme_color_override("font_color", TEXT)
	_refresh_badge()


func _page_node(page_id: String) -> Control:
	if _pages.has(page_id):
		return _pages[page_id]

	var page: Control
	match page_id:
		APP_SOCIAL, APP_BUBBLE:
			var social := PhoneSocial.new()
			social.tab = PhoneSocial.BUBBLE if page_id == APP_BUBBLE else PhoneSocial.INBOX
			social.feed_read.connect(func() -> void: _refresh_badge())
			social.mail_read.connect(func() -> void: _refresh_badge())
			social.mail_answered.connect(func(letter_id: String, act: String) -> void:
				mail_answered.emit(letter_id, act))
			social.mission_answered.connect(func(mission_id: String, act: String) -> void:
				mission_answered.emit(mission_id, act))
			social.disliked.connect(func(post_id: String) -> void: disliked.emit(post_id))
			social.liked.connect(func(post_id: String) -> void: liked.emit(post_id))
			social.show_place.connect(func(at: Vector2i) -> void:
				# Gập máy lại trước rồi mới soi ô: người chơi phải nhìn thấy bản đồ.
				close()
				show_place.emit(at)
			)
			social.cos_sabotage_publish_requested.connect(func(at: Vector2i) -> void:
				cos_sabotage_publish_requested.emit(at))
			page = social
		"food":
			var food := PhoneFood.new()
			food.ordered.connect(func(lines: Array) -> void: ordered.emit(lines))
			food.shared_wrong_order.connect(func(receipt_id: String) -> void:
				shared_wrong_order.emit(receipt_id))
			page = food
		"ride":
			var ride := PhoneRide.new()
			ride.call_ride.connect(func() -> void: ride_requested.emit())
			page = ride
		"settings":
			page = PhoneSettings.new()
		APP_REPORT:
			var report := PhoneReport.new()
			report.report_requested.connect(func(target_id: String) -> void:
				player_report_requested.emit(target_id))
			report.self_scan_requested.connect(func() -> void: self_scan_requested.emit())
			page = report
		"arcade":
			page = PhoneArcade.new()
		_:
			# Màn hình chính KHÔNG giữ lại như mấy trang kia: nút cấp cứu sáng hay
			# tắt là tuỳ người chơi đang mang bệnh hay không, mà chuyện ấy đổi
			# giữa chừng ván.
			var home := _build_home_page()
			var stale: Control = _pages.get(page_id, null)
			if stale != null and is_instance_valid(stale) and stale.get_parent() == null:
				stale.queue_free()
			_pages[page_id] = home
			return home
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
		icon.art_inset = float(app.get("art_inset", 0.14))
		icon.tint = app["color"]
		var id: String = app["id"]
		# Nút cấp cứu không mở trang nào: bấm là gọi xe. Và nó chỉ bấm được khi
		# trong người đang có thương tích hoặc bệnh — không ai gọi xe cấp cứu cho
		# một người đang khoẻ mạnh.
		if id == APP_SOS:
			var live := HospitalEvent.needs_care(player)
			icon.tint = app["color"] if live else MUTED
			icon.tooltip_text = tr("Gọi xe cấp cứu, tỉnh dậy ở bệnh viện.") if live \
				else HospitalEvent.say("sos_locked")
			icon.pressed.connect(func() -> void:
				if HospitalEvent.needs_care(player):
					emergency_called.emit()
			)
		else:
			icon.pressed.connect(func() -> void: _show_page(id))
		slot.add_child(icon)
		if id == APP_SOCIAL:
			_social_icon = icon
		elif id == APP_BUBBLE:
			_bubble_icon = icon

		var label := Label.new()
		label.text = I18n.text(app["label"])
		label.add_theme_color_override("font_color",
			TEXT if id != APP_SOS or HospitalEvent.needs_care(player) else MUTED)
		label.add_theme_font_size_override("font_size", 12)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot.add_child(label)

		grid.add_child(slot)

	_refresh_badge()
	return wrap
