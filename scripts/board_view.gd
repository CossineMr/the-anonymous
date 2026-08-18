class_name BoardView
extends Control

## Vẽ bản đồ theo góc nhìn của đúng một người chơi.
##
## Ô chưa từng đặt chân tới thì vẽ trống trơn — người chơi không được thấy
## công trình hay khung cảnh ở đó. Quân cờ cũng chỉ hiện người đang đứng cùng
## ô với người xem; vị trí những người khác là thông tin không được để lộ.

## Bấm chuột phải lên một ô đã đi qua: muốn kể về nơi đó trên mạng.
signal tile_reported(coord: Vector2i)

## Bấm một cái để ghim thông tin của ô đó lại.
signal tile_clicked(coord: Vector2i)

## Bấm đúp để thêm ô vào đường đi (hoặc cắt bớt nếu ô đã nằm trong đường).
signal tile_activated(coord: Vector2i)

## Kéo chuột vẽ được một đường đi mới. Đường này đã liền mạch và không đi lại
## ô cũ; nơi nhận chỉ việc dùng. `done` chỉ bật khi người chơi đã nhấc tay —
## trong lúc kéo thì đường còn đang đổi từng ô nên chưa đáng chốt lại.
signal path_drawn(path: Array, done: bool)

## Quân cờ người xem vừa đặt chân sang một ô mới trong lúc chạy hoạt ảnh, để
## phông nền đổi theo kịp bước đi chứ không nhảy thẳng tới ô đích.
signal walk_stepped(coord: Vector2i)

## Ô chưa khám phá phủ một lớp tối dày để không lộ ô đó có gì, nhưng vẫn chừa
## chút trong suốt — phông nền là khung cảnh của chính ô người xem đang đứng
## nên nhìn xuyên qua cũng không biết thêm gì về bản đồ.
const UNKNOWN_FILL := Color(0.039, 0.039, 0.051, 0.5)
const UNKNOWN_LINE := Color(0.075, 0.078, 0.098, 0.5)
const SUPERNATURAL_DARKNESS := Color(0.0, 0.0, 0.025, 0.88)
const GRID_LINE := Color("#15161a")
const HOVER_LINE := Color("#e8e8ec")

## Rê chuột qua một ô thì viền mảnh; bấm chọn hẳn ô đó thì viền dày lên hẳn để
## phân biệt hai mức: đang nhìn qua và đã chốt lại.
const HOVER_WIDTH := 1.5
const SELECTED_WIDTH := 3.0

const HERE_LINE := Color("#f0c674")

## Biến cố không chặn hành trình để lại dấu trên chính ô đã đi ngang qua. Dấu
## tồn tại trong `marked_road_events` tới khi người chơi quay lại dừng tại ô đó.
const EVENT_MARK_TEXTURE := "res://art/UTILITIES/exclamation.png"
const EVENT_MARK_HEIGHT_RATIO := 0.62
const EVENT_MARK_WIDTH_RATIO := 0.48
const EVENT_MARK_MARGIN_RATIO := 0.06

## Bong bóng cạnh quân cờ cho biết biến cố ngay dưới chân đang ở bước nào:
## dấu chấm than là chưa chọn, dấu ba chấm là đã chọn nháp và đang chờ xác nhận.
const EVENT_BUBBLE_EXCLAMATION := "res://art/UTILITIES/exclamation_bubble.png"
const EVENT_BUBBLE_ELLIPSIS := "res://art/UTILITIES/ellipsis_bubble.png"
const EVENT_BUBBLE_WIDTH_RADIUS := 1.85
const EVENT_BUBBLE_HEIGHT_RADIUS := 1.27
const EVENT_BUBBLE_OFFSET := Vector2(0.95, -1.0)

## Ô kề ngay người chơi — bước một bước chân là tới — dùng cùng màu vàng với ô
## người chơi đang đứng, để phân biệt với những ô còn lại trên bản đồ.
const NEAR_LINE := HERE_LINE
const LABEL_DIM := Color("#0e0f12")

## Ô đã đi qua nhưng không còn đứng ở đó chỉ là trí nhớ, nên vẽ nhạt bớt.
const MEMORY_DIM := 0.72

## Ô đã khám phá chỉ phủ một lớp màu mỏng, để ảnh khung cảnh phía sau vẫn nhìn
## thấy được. Màu ô vẫn còn đủ đậm để phân biệt loại ô với nhau.
const TILE_ALPHA := 0.48

## Biểu tượng khung cảnh chiếm phần giữa ô, chừa lại viền để lưới không bị lấp.
const ICON_INSET := 0.13
const ICON_ALPHA := 0.9

## Dưới cỡ này thì biểu tượng thu nhỏ tới mức thành một vệt nhoè, thà bỏ đi.
const ICON_MIN_CELL := 14.0

## Ô trống không có biểu tượng nào cả. Thay vào đó là mấy đốm sáng li ti nổi
## lên rồi vụt tắt, đủ để biết ô đã được mở ra mà vẫn nói rằng ở đó chẳng có gì.
const SPARKLE_COLOR := Color("#cdd6e8")
const SPARKLE_COUNT := 4

## Một đốm sáng đi hết một vòng sáng - tắt trong chừng này giây.
const SPARKLE_PERIOD := 2.8

## Số mũ của nhịp sáng: càng lớn thì đốm càng chỉ loé lên một cái rồi tắt hẳn,
## thay vì sáng âm ỉ suốt cả chu kỳ.
const SPARKLE_SHARPNESS := 7.0
const SPARKLE_RADIUS := 0.045
const SPARKLE_ALPHA := 0.85

## Dưới cỡ này thì đốm sáng bé hơn một điểm ảnh, thà bỏ đi.
const SPARKLE_MIN_CELL := 10.0

## Ô được chọn để đi tới trong lượt này. Chúng chỉ phát sáng nhẹ — nội dung ô
## vẫn giữ nguyên bí mật cho tới khi nhân vật thật sự đặt chân tới.
## Ô được soi từ một bài BUBBLE nháy trong chừng này giây.
const FLASH_SECONDS := 3.0
const FLASH_LINE := Color("#8fd0ff")

## Ba tấm cờ do giao diện cung cấp. Chúng được vẽ như một mẩu ghi chú nhỏ ở
## góc ô, để lớp tối của ô chưa khám phá vẫn còn nhìn thấy rõ ở phía dưới.
const TILE_FLAG_ART := {
	Player.TILE_FLAG_BUILDING: "res://art/UTILITIES/FLAG1.png",
	Player.TILE_FLAG_NEUTRAL_EVENT: "res://art/UTILITIES/FLAG2.png",
	Player.TILE_FLAG_HAZARD_EVENT: "res://art/UTILITIES/FLAG3.png",
}
## Cờ gần phủ trọn ô nhưng vẫn chừa lề đều bốn phía để không che đường lưới.
## SCALE + 2 * MARGIN = 1.0 nên khung cờ luôn vừa chính xác trong kích thước ô,
## bất kể bàn lớn hay nhỏ.
const TILE_FLAG_SCALE := 0.90
const TILE_FLAG_MARGIN := 0.05
const TILE_FLAG_ALPHA := 0.96

const PATH_GLOW := Color("#f0c674")
const PATH_GLOW_FILL := Color(0.94, 0.78, 0.45, 0.16)

## Đoạn đường quân cờ đã đi qua trong hoạt ảnh: vẫn còn đó để thấy mình đã đi
## những đâu, nhưng nhạt hẳn so với đoạn còn phải đi.
const PATH_WALKED := Color(0.94, 0.78, 0.45, 0.3)
const PATH_WALKED_FILL := Color(0.94, 0.78, 0.45, 0.06)

## Mũi tên nối các ô trên đường đi, tính theo cạnh ô. Hai đầu thụt vào để mũi
## tên không dính vào nhau thành một vệt dài mất luôn hình mũi tên.
const ARROW_INSET := 0.24
const ARROW_HEAD := 0.2
const ARROW_WIDTH := 2.0

## Dưới cỡ này thì mũi tên bé hơn nét vẽ của chính nó, thà bỏ đi.
const ARROW_MIN_CELL := 16.0

## Nhãn nhỏ bám ở cuối lộ trình, dùng để báo tiền xe trong lúc người chơi còn
## đang vẽ. Giá phải nằm ngay cạnh nét vẽ chứ không phải ở bảng bên, có vậy mới
## vừa vẽ vừa liệu được tiền.
const NOTE_BG := Color(0.05, 0.06, 0.08, 0.9)
const NOTE_PAD := 6.0
const NOTE_GAP := 6.0

## Xe của dịch vụ tài xế online chở quân cờ đi. Xe chiếm gần trọn ô và đầu xe
## quay theo hướng đang đi.
const CAR_SCALE := 0.94

## Chỗ ngồi của quân cờ trên xe: đúng ô biển hiệu ở đuôi xe, tính theo bề ngang
## và chiều dài của thân xe.
const CAR_SEAT := Vector2(0.5, 0.79)

## Quân cờ thu nhỏ lại cho vừa ô biển hiệu, tính theo bề ngang thân xe.
const CAR_SEAT_RADIUS := 0.19

## Dưới cỡ này thì cả chiếc xe lẫn quân cờ trên xe đều thành một vệt nhoè, thà
## vẽ quân cờ như đi bộ.
const CAR_MIN_CELL := 22.0

## Dải số toạ độ viền quanh lưới, để người chơi biết ô đang nhìn nằm ở hàng
## cột nào. Dải này chiếm không gian cố định phía trên và bên trái lưới, tách
## khỏi phần lưới chính chứ không chồng lên ô nào.
const COORD_GUTTER := 22.0
const COORD_COLOR := Color("#7a7d8a")

## Dưới cỡ ô này thì số toạ độ chi chít không đọc nổi, thà bỏ đi.
const COORD_MIN_CELL := 18.0

## Vùng người xem đang nhìn ra được từ ô cửa sổ nhà trọ. Viền của nó vẽ mảnh và
## nhạt: đây là chỗ nhìn nhờ, không phải chỗ mình đang đứng.
const WATCH_LINE := Color(0.56, 0.78, 0.98, 0.4)
const WATCH_FILL := Color(0.56, 0.78, 0.98, 0.05)

var board: Board
var viewer: Player
var selected: Vector2i = Vector2i(-1, -1)
var path_preview: Array[Vector2i] = []

## Những ô nằm trong tầm nhìn từ chỗ trú, và những ai đang đi lại trong đó:
## `watch_area` là cả vùng, `watch` là coord -> mảng người (dạng observe()).
##
## Rỗng khi người xem không trú ở đâu cả — đứng ngoài đường thì bản đồ chỉ còn
## thấy đúng ô mình đứng như mọi khi.
var watch_area: Array[Vector2i] = []
var watch: Dictionary = {}

## Số ô nhiều nhất được nối vào đường đi, -1 là không giới hạn. Chuyến xe dùng
## nó làm chỗ dừng bút: hết tiền là không vẽ thêm được ô nào nữa.
var max_steps: int = -1

## Nhãn bám ở ô cuối lộ trình, ví dụ tiền xe. Rỗng thì không vẽ.
var route_note: String = ""

## Quân cờ đang được xe chở đi chứ không phải tự đi bộ.
var riding: bool = false

## MatchUI giữ bản nháp lựa chọn sự kiện, còn BoardView chỉ cần biết đã có lựa
## chọn hay chưa để đổi bong bóng từ ! sang ….
var road_event_action_selected: bool = false

var _hovered: Vector2i = Vector2i(-1, -1)

## Ô đang nháy sáng và còn nháy bao lâu nữa. Bấm vào toạ độ trong một bài BUBBLE
## thì máy gập lại và ô ấy nháy lên ở đây, để người đọc khỏi phải tự dò trên lưới.
var _flash_at: Vector2i = Vector2i(-1, -1)
var _flash_left: float = 0.0
var _cell: float = 0.0
var _origin: Vector2 = Vector2.ZERO

# Nhịp cho các đốm sáng của ô trống. Đồng hồ chỉ chạy khi trên màn hình đang có
# ô trống nào đó được mở ra, nếu không thì bản đồ không việc gì phải vẽ lại.
var _sparkle_time: float = 0.0
var _sparkling: bool = false


# Vẽ đường đi bằng cách giữ chuột trái rồi kéo qua từng ô.
var _dragging: bool = false
var _drag_path: Array[Vector2i] = []

## Đường đi trước khi đặt bút, để bấm phải giữa chừng thì trả lại nguyên trạng.
var _drag_undo: Array[Vector2i] = []

## Nét vẽ đã đổi được ô nào chưa. Bấm một cái rồi nhấc tay ngay thì không tính
## là vẽ, đường đi cũ phải được giữ nguyên.
var _drag_changed: bool = false

## Ô nhận lần nhấn chuột trái gần nhất. Xem ô/chọn ô chỉ được phát lúc nhấc
## chuột trên chính ô này; trong khoảng đang giữ không có signal click nào.
var _left_press_at: Vector2i = Vector2i(-1, -1)
var _left_double_click: bool = false

# Hoạt ảnh di chuyển của quân cờ người xem.
var _walk: Array[Vector2i] = []
var _walk_index: int = 0
var _walk_t: float = 0.0
var _walk_pos: Vector2 = Vector2.ZERO
var _walking: bool = false


func setup(board_: Board, viewer_: Player) -> void:
	board = board_
	viewer = viewer_
	queue_redraw()


func refresh() -> void:
	queue_redraw()


func select(coord: Vector2i) -> void:
	selected = coord
	queue_redraw()


func show_path(path: Array) -> void:
	path_preview.clear()
	for step: Vector2i in path:
		path_preview.append(step)
	queue_redraw()


## Cho quân cờ người xem đi từng ô một để thấy được nước đi của mình. Gọi xe thì
## quân cờ ngồi trên xe, còn lại thì tự đi bộ.
func play_walk(from: Vector2i, path: Array, by_car: bool = false) -> void:
	if path.is_empty():
		return
	riding = by_car
	_walk = [from]
	for step: Vector2i in path:
		_walk.append(step)
	_walk_index = 0
	_walk_t = 0.0
	_walk_pos = Vector2(from)
	_walking = true
	queue_redraw()


func _ready() -> void:
	resized.connect(queue_redraw)
	mouse_exited.connect(_on_mouse_exited)


func is_walking() -> bool:
	return _walking


## Hướng dẫn dùng bản đồ chỉ bung ra khi con trỏ nằm trong bàn ô. Control này
## phủ cả khoảng trống quanh lưới, rê vào lề mà vẫn hiện chú thích thì phiền.
func _get_tooltip(at_position: Vector2) -> String:
	if board == null or not board.in_bounds(_coord_at(at_position)):
		return ""
	return tooltip_text


## Ô này đã được mở ra cho người xem chưa.
##
## Giai đoạn Thực thi ghi nhận cả lộ trình là đã khám phá ngay từ đầu lượt, vì
## đó là dữ liệu phải giống nhau trên mọi máy. Nhưng mắt người chơi thì chưa
## tới: chừng nào quân cờ còn đang đi, những ô phía trước vẫn phải kín như cũ và
## chỉ hé ra đúng lúc đặt chân lên.
func is_revealed(coord: Vector2i) -> bool:
	if viewer == null or not viewer.has_discovered(coord):
		return false
	if not _walking:
		return true
	var step := _walk.find(coord)
	return step < 0 or step <= _walk_index


func _process(delta: float) -> void:
	# Nhả chuột ở ngoài cửa sổ trò chơi thì bàn ô không nhận được tin ấy. Không có
	# chốt chặn này, nét vẽ sẽ còn bám theo con trỏ mãi sau khi người chơi đã buông.
	if _dragging and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_finish_drag()
		_clear_left_press()
	if _flash_left > 0.0:
		_flash_left = maxf(_flash_left - delta, 0.0)
		queue_redraw()
	if _sparkling:
		_sparkle_time += delta
	queue_redraw()
	if not _walking:
		return
	_walk_t += delta / Game.MOVE_STEP_SECONDS
	while _walk_t >= 1.0 and _walk_index < _walk.size() - 2:
		_walk_t -= 1.0
		_walk_index += 1
		walk_stepped.emit(_walk[_walk_index])
	if _walk_index >= _walk.size() - 2 and _walk_t >= 1.0:
		_walking = false
		_walk_pos = Vector2(_walk[-1])
		walk_stepped.emit(_walk[-1])
	else:
		_walk_pos = _step_position(_walk[_walk_index], _walk[_walk_index + 1], _walk_t)
	queue_redraw()


## Chỗ đứng của quân cờ khi đã đi được `t` phần của một bước.
##
## Bước thường thì trượt thẳng từ ô này sang ô kia. Bước xuyên biên thì không có
## đường nào nối hai ô ấy trên màn hình — quân cờ đi nốt nửa ô ra tới mép bản đồ,
## rồi hiện lại ở mép bên kia và đi tiếp nửa ô còn lại vào ô đích.
func _step_position(from: Vector2i, to: Vector2i, t: float) -> Vector2:
	var leap := board.delta(from, to)
	if from + leap == to:
		return Vector2(from).lerp(Vector2(to), t)
	var edge := Vector2(leap) * 0.5
	if t < 0.5:
		return Vector2(from) + edge * (t * 2.0)
	return Vector2(to) - edge * (2.0 - t * 2.0)


## Rê chuột chỉ đánh dấu con trỏ đang ở ô nào, bấm mới xem được ô đó, bấm đúp
## hoặc kéo chuột mới đổi đường đi. Tách bạch như vậy thì đưa chuột ngang qua bản
## đồ không còn vô tình đổi nơi đang xem hay chọn nhầm ô để đi.
func _gui_input(event: InputEvent) -> void:
	if board == null:
		return
	if event is InputEventMouseMotion:
		# Đang vẽ mà tay đưa ra khỏi mép bàn ô thì nét vẽ sang ngay mép bên kia:
		# bản đồ đã nối vòng thì cây bút cũng phải nối vòng theo. Chỉ cần lệch khỏi
		# lưới một điểm ảnh là đủ, và giữ chuột rồi thì kéo ra ngoài hẳn khung bản
		# đồ vẫn còn vẽ được — con trỏ ở đâu không quan trọng bằng ô nó chỉ tới.
		#
		# Lúc không vẽ thì thôi: rê chuột vào khoảng trống quanh lưới mà vẫn tô
		# sáng một ô nào đó ở tận bên kia bản đồ thì chỉ tổ rối mắt.
		var at := _coord_at(event.position)
		if _dragging:
			at = board.wrapped(at)
		if at == _hovered:
			return
		_hovered = at
		_update_cursor()
		queue_redraw()
		if not _dragging:
			return
		# Dời con trỏ chỉ khi nét vẽ đã thật sự theo kịp tay. Có lúc nó không theo
		# được — kéo ngược lại để huỷ mà đoạn bù phải giẫm lên ô đã vẽ chẳng hạn —
		# và khi ấy mà vẫn dời thì tay một nơi bút một nẻo, cả nét vẽ hỏng theo.
		if _drag_to(at):
			_warp_across(event.position)
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT and not button.pressed:
			var released_at := _coord_at(button.position)
			var pressed_at := _left_press_at
			var was_double := _left_double_click
			var changed := _drag_changed
			_finish_drag()
			_clear_left_press()
			if pressed_at == released_at and board.in_bounds(released_at):
				if was_double:
					tile_activated.emit(released_at)
				elif not changed:
					tile_clicked.emit(released_at)
			return
		if not button.pressed:
			return
		var at := _coord_at(button.position)
		if not board.in_bounds(at):
			return
		if button.button_index == MOUSE_BUTTON_LEFT:
			_left_press_at = at
			_left_double_click = button.double_click
			_drag_changed = false
			if not button.double_click:
				_begin_drag(at)
		elif button.button_index == MOUSE_BUTTON_RIGHT:
			# Đang vẽ dở thì bấm phải để trả đường đi về như trước khi đặt bút.
			if _dragging:
				_dragging = false
				_clear_left_press()
				_update_cursor()
				if _drag_changed:
					path_drawn.emit(_drag_undo.duplicate(), true)
			else:
				# Không vẽ gì thì bấm phải là muốn kể về ô đó lên mạng. Ô chưa
				# mở ra thì chẳng có gì mà kể.
				tile_clicked.emit(at)
				if is_revealed(at):
					tile_reported.emit(at)


## Tay vừa chạm mép lưới là dời luôn con trỏ sang mép đối diện, vào đúng ô mà nét
## vẽ vừa nối tiếp ở bên kia bản đồ.
##
## Nhờ vậy tay và nét vẽ không bao giờ rời nhau: kéo mãi về một hướng là đi vòng
## quanh thành phố, không phải nhấc tay đem về đầu bên kia màn hình. Chỗ dời tới
## vẫn thuộc đúng ô mà nét vẽ vừa đi tới, nên cú dịch chuyển này không tự sinh
## thêm nước vẽ nào.
func _warp_across(local_position: Vector2) -> void:
	var mirrored := _mirrored_position(local_position)
	if mirrored == local_position:
		return
	Input.warp_mouse(_to_window(mirrored))


## Đổi một chỗ trên bàn ô sang toạ độ mà `Input.warp_mouse` hiểu: điểm ảnh thật
## của cửa sổ, tính từ góc trên bên trái.
##
## Hai phép đổi chứ không phải một. Cái thứ nhất đưa chỗ ấy từ hệ toạ độ của bàn
## ô ra hệ của khung nhìn. Cái thứ hai mới là chỗ dễ quên: dự án chạy cửa sổ
## phóng to với khung nhìn gốc 1600x900 co giãn ra cho vừa màn hình, nên một điểm
## trong khung nhìn KHÔNG nằm ở đúng điểm ảnh ấy trên cửa sổ. Sự kiện chuột đi
## vào thì Godot đã tự quy về hệ khung nhìn, còn lệnh dời con trỏ đi ra thì không
## ai quy hộ — thiếu phép đổi này là con trỏ rơi lệch đúng bằng tỉ lệ co giãn,
## màn hình càng lớn hơn 1600x900 thì rơi càng xa về phía góc trên bên trái.
func _to_window(local_position: Vector2) -> Vector2:
	return get_viewport().get_final_transform() \
		* (get_global_transform_with_canvas() * local_position)


## Chỗ tương ứng của một điểm trên bản đồ nối vòng. Điểm còn trong lưới thì giữ
## nguyên; trục nào đã vượt ra ngoài thì con trỏ được đặt vào ĐÚNG GIỮA ô bên kia
## của trục ấy, còn trục kia giữ nguyên chỗ tay đang đặt.
##
## Đặt vào giữa ô chứ không giữ nguyên chỗ lẻ trong ô, vì giữ nguyên thì con trỏ
## rơi sát rạt cái mép vừa đi qua: nhích tay một li là vọt ngược trở lại, mà nhìn
## cũng không ra là mình đang đứng ở ô nào. Vào giữa ô thì thấy rõ mình vừa hiện
## ra ở đâu, và còn nguyên nửa ô đường trước khi chạm mép lần nữa.
func _mirrored_position(local_position: Vector2) -> Vector2:
	var span := _cell * float(board.size)
	if span <= 0.0:
		return local_position
	var inside := local_position - _origin
	var mirrored := local_position
	if inside.x < 0.0 or inside.x >= span:
		mirrored.x = _center_of_column(inside.x, _origin.x)
	if inside.y < 0.0 or inside.y >= span:
		mirrored.y = _center_of_column(inside.y, _origin.y)
	return mirrored


## Tâm của ô mà toạ độ `offset` rơi vào sau khi đã cuộn về trong bản đồ, tính
## theo một trục.
func _center_of_column(offset: float, origin: float) -> float:
	var index := posmod(floori(offset / _cell), board.size)
	return origin + (float(index) + 0.5) * _cell


## Nét vẽ chỉ bắt đầu được từ ô đang đứng hoặc từ một ô đã nằm trong đường đi —
## đường đi luôn phải nối liền từ chỗ nhân vật đứng. Bấm chỗ khác thì coi như
## chỉ xem, không vẽ gì.
func _begin_drag(at: Vector2i) -> void:
	if viewer == null:
		return
	if at == viewer.coord:
		_drag_path.clear()
	else:
		var index := path_preview.find(at)
		if index < 0:
			return
		_drag_path = path_preview.slice(0, index + 1)
	_drag_undo = path_preview.duplicate()
	_drag_changed = false
	_dragging = true
	_update_cursor()


## Nhấc tay khỏi bản đồ: chốt lại nét vừa vẽ.
func _finish_drag() -> void:
	if not _dragging:
		return
	_dragging = false
	_update_cursor()
	if _drag_changed:
		path_drawn.emit(_drag_path.duplicate(), true)


func _clear_left_press() -> void:
	_left_press_at = Vector2i(-1, -1)
	_left_double_click = false


## Kéo tới một ô mới: nối thêm nếu ô đó đi tiếp được, cắt bớt nếu kéo ngược lại
## ô đã vẽ qua. Mỗi lần đường đổi thì báo ngay để bản xem trước chạy theo tay.
##
## Trả về nét vẽ có theo được tay tới ô đó không. Sai chỗ này thì "không có gì
## để đổi" bị lẫn với "không đi tới đó được", mà hai chuyện ấy khác hẳn nhau:
## chuyện đầu là đường đã đúng rồi, chuyện sau là bút phải đứng lại.
func _drag_to(at: Vector2i) -> bool:
	if not board.in_bounds(at):
		return false
	# Thử trên một bản sao rồi mới chốt: nét vẽ đi được hết quãng thì mới đổi,
	# chứ không đổi dở dang rồi bỏ đó.
	var wanted := _drag_path.duplicate()
	if not _follow_to(wanted, at):
		return false
	if wanted == _drag_path:
		return true
	_drag_path = wanted
	_drag_changed = true
	path_drawn.emit(_drag_path.duplicate(), false)
	return true


## Đưa nét vẽ đi theo tay tới ô `target`, mỗi lần một ô theo đường ngắn nhất —
## kể cả đường vòng qua mép bản đồ.
##
## Kéo nhanh thì một khung hình nhảy qua mấy ô, nên phải bù lại từng ô cho nét
## liền mạch. Mỗi ô bù vào được xử theo đúng nghĩa của nó:
##
##   ô mình đang đứng — bỏ hết, vẽ lại từ đầu;
##   ô đã nằm trong nét — tay đang lùi lại trên chính nét cũ, cắt về tới đó;
##   ô mới — nối thêm.
##
## Nhờ vế thứ hai mà kéo ngược lại để huỷ mới chạy đúng: trước đây cả cú kéo bị
## từ chối chỉ vì đoạn bù giẫm lên ô đã vẽ, mà kéo lùi thì ô nào chẳng đã vẽ.
##
## Trả về false khi không đi hết được — chỉ còn đúng một lý do: chuyến xe đã hết
## tiền cho ô tiếp theo.
func _follow_to(path: Array[Vector2i], target: Vector2i) -> bool:
	var step: Vector2i = path[-1] if not path.is_empty() else viewer.coord
	# Đi mãi cũng phải tới: mỗi bước rút ngắn quãng còn lại đúng một ô. Chốt chặn
	# này chỉ để một trạng thái hỏng nào đó không treo cả trò chơi.
	for guard in board.size * 2 + 2:
		if step == target:
			return true
		var to_go := board.delta(step, target)
		if to_go.x != 0:
			step = board.wrapped(step + Vector2i(signi(to_go.x), 0))
		else:
			step = board.wrapped(step + Vector2i(0, signi(to_go.y)))

		if step == viewer.coord:
			path.clear()
			continue
		var index := path.find(step)
		if index >= 0:
			path.resize(index + 1)
			continue
		# Kéo quá tay khỏi mức cho phép thì thôi cả nét, chứ không nối tới đâu
		# hay tới đó: đường đi phải là đúng thứ người chơi vẽ ra.
		if max_steps >= 0 and path.size() >= max_steps:
			return false
		path.append(step)
	return false


## Con trỏ rời khỏi khung bản đồ. Còn giữ chuột thì nét vẽ vẫn đang chạy — kéo
## quá mép để vòng sang bên kia là một nước vẽ thật, không phải lỡ tay — nên chỉ
## bỏ dấu con trỏ chứ không chốt nét. Nhả chuột mới là hết nét.
func _on_mouse_exited() -> void:
	_hovered = Vector2i(-1, -1)
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_finish_drag()
		_clear_left_press()
	_update_cursor()
	queue_redraw()


## Con trỏ trên bàn ô là cái kính lúp: rê tới đâu là đang soi ô đó.
##
## Kính lúp chỉ hiện khi con trỏ nằm đúng trên một ô. Control này phủ cả khoảng
## trống quanh lưới, và ở khoảng trống ấy thì chẳng có gì để soi — cùng lý do
## với `_get_tooltip`.
##
## Lúc đang kéo vẽ thì cũng trả lại bàn tay: khi ấy con trỏ không còn để soi nữa
## mà là để cầm lấy cây bút. Godot giữ hình con trỏ theo Control đang giữ chuột,
## nên kéo ra khỏi hẳn bàn ô thì bàn tay vẫn còn đó suốt cả nét vẽ.
func _update_cursor() -> void:
	var searching := not _dragging and board != null and board.in_bounds(_hovered)
	var shape: int = Cursors.SEARCH_SHAPE if searching else Cursors.HAND_SHAPE
	mouse_default_cursor_shape = shape as Control.CursorShape


## Đường đi đã chạm mức tối đa cho phép chưa.
func is_full() -> bool:
	return max_steps >= 0 and path_preview.size() >= max_steps


## Viền của một ô đang được rê chuột hoặc đã chọn: vàng cho những ô kề ngay
## người chơi, trắng cho mọi ô còn lại.
func _highlight_color(coord: Vector2i) -> Color:
	if viewer != null and board.is_adjacent(viewer.coord, coord):
		return NEAR_LINE
	return HOVER_LINE


## Bản đồ luôn vuông và nằm giữa vùng được cấp, chừa thêm một dải mỏng phía
## trên và bên trái cho số toạ độ.
func _recompute_layout() -> void:
	var gutter := _coord_gutter()
	var available := Vector2(maxf(size.x - gutter, 0.0), maxf(size.y - gutter, 0.0))
	_cell = floorf(minf(available.x, available.y) / float(board.size))
	var span := _cell * float(board.size)
	_origin = Vector2(gutter, gutter) + ((available - Vector2(span, span)) * 0.5).floor()


## Bề dày dải số toạ độ. Vùng quá nhỏ thì bỏ hẳn dải này, nhường chỗ cho lưới.
func _coord_gutter() -> float:
	if minf(size.x, size.y) < COORD_GUTTER * (float(board.size) + 1.0):
		return 0.0
	return COORD_GUTTER


func _coord_at(local_position: Vector2) -> Vector2i:
	if _cell <= 0.0:
		return Vector2i(-1, -1)
	var relative := local_position - _origin
	return Vector2i(floori(relative.x / _cell), floori(relative.y / _cell))


## Nháy sáng một ô trong mấy giây để người chơi nhìn ra nó nằm đâu trên lưới.
func flash(at: Vector2i) -> void:
	if board == null or not board.in_bounds(at):
		return
	_flash_at = at
	_flash_left = FLASH_SECONDS
	queue_redraw()


func _rect_of(coord: Vector2i) -> Rect2:
	return Rect2(_origin + Vector2(coord) * _cell, Vector2(_cell, _cell))


func _draw() -> void:
	if board == null:
		return
	_recompute_layout()
	if _cell < 4.0:
		return

	var catalog := Catalog.shared()
	var font := get_theme_default_font()
	var abbr_size := int(clampf(_cell * 0.24, 8.0, 15.0))
	var here := viewer.coord if viewer != null else Vector2i(-1, -1)

	# Có ô trống nào hiện ra trong lần vẽ này không. Không có thì thôi chạy đồng
	# hồ lấp lánh, khỏi vẽ lại cả bản đồ mỗi khung hình cho một màn hình đứng im.
	var sparkling := false

	for y in board.size:
		for x in board.size:
			var coord := Vector2i(x, y)
			var rect := _rect_of(coord)
			if not is_revealed(coord):
				draw_rect(rect, UNKNOWN_FILL)
				draw_rect(rect, UNKNOWN_LINE, false, 1.0)
				continue

			var tile := board.tile_at(coord)
			var dim := 1.0 if coord == here else MEMORY_DIM
			if tile.is_building():
				var color := catalog.building_color(tile.building_id())
				draw_rect(rect, color * Color(dim, dim, dim, TILE_ALPHA))
				# Công trình đã có biểu tượng riêng thì để tranh nói thay; chữ
				# viết tắt chỉ dùng khi chưa có tranh hoặc ô quá nhỏ để vẽ.
				var emblem := catalog.building_icon(tile.building_id())
				if emblem != null and _cell >= ICON_MIN_CELL:
					_draw_tile_icon(emblem, rect, dim)
				elif abbr_size >= 8:
					_draw_centered(font, rect, catalog.building_abbr(tile.building_id()),
						abbr_size, LABEL_DIM)
			else:
				var scenery := catalog.scenery_color(tile.scenery_id)
				draw_rect(rect, scenery * Color(dim, dim, dim, TILE_ALPHA))
				if tile.is_empty_place() or LimitedReward.is_limited_reward_tile(tile):
					# Ô trống hoặc ô sự kiện giới hạn không có biểu tượng riêng, chỉ có
					# mấy đốm sáng lấp lánh như một ô trống bình thường.
					_draw_sparkles(rect, coord, dim)
					sparkling = true
				else:
					_draw_tile_icon(catalog.scenery_icon(tile.scenery_id), rect, dim)
			draw_rect(rect, GRID_LINE, false, 1.0)

	_sparkling = sparkling

	_draw_coord_labels(font)

	_draw_route()

	# Cờ nằm trên lớp túi đen và đường đi, nhưng chỉ chiếm một góc để không ai
	# nhầm dấu ghi nhớ với việc ô đã được mở.
	_draw_tile_flags()

	# Vùng nhìn từ cửa sổ nằm DƯỚI quân cờ: nó là một khoảng sáng trên nền bản đồ,
	# không phải một thứ đè lên người.
	_draw_watch_area()

	_draw_event_marks()

	# Huy hiệu của Chương trình phần thưởng giới hạn vẽ nổi trên ô đối với người tham gia
	_draw_limited_reward_badges()

	# Hiệu ứng viền phát sáng của ô Chương trình phần thưởng giới hạn
	_draw_limited_reward_glow()

	_draw_tokens(font, here)

	_draw_watched_people(font)

	if board.in_bounds(here):
		draw_rect(_rect_of(here), HERE_LINE, false, 2.0)
	if board.in_bounds(selected) and selected != here:
		draw_rect(_rect_of(selected), _highlight_color(selected), false, SELECTED_WIDTH)
	if board.in_bounds(_hovered) and _hovered != here and _hovered != selected:
		draw_rect(_rect_of(_hovered), _highlight_color(_hovered), false, HOVER_WIDTH)

	# Ô vừa được soi từ một bài BUBBLE: viền dày nhấp nháy rồi tắt dần.
	if _flash_left > 0.0 and board.in_bounds(_flash_at):
		var beat := 0.5 + 0.5 * sin(_flash_left * 12.0)
		var tint := FLASH_LINE
		tint.a = (0.35 + 0.65 * beat) * minf(_flash_left / FLASH_SECONDS * 2.0, 1.0)
		draw_rect(_rect_of(_flash_at).grow(2.0), tint, false, 4.0)

	# Cơn choáng do gặp ma che tối riêng bàn cờ của người gặp; các bảng điều
	# khiển vẫn đọc được để họ hiểu mình đang chịu hiệu ứng gì.
	if viewer != null and Game.road_events.has_effect(viewer, "board_darkness",
			Game.round_number):
		draw_rect(Rect2(Vector2.ZERO, size), SUPERNATURAL_DARKNESS)


## Lộ trình của lượt. Lúc đang chọn thì đó là đường người chơi vẽ ra; lúc chạy
## hoạt ảnh thì là chính nước đi đang được thực thi, vẽ trọn cả đường từ nơi xuất
## phát tới nơi sẽ tới để biết quân cờ còn đi những đâu nữa.
func _draw_route() -> void:
	if _walking:
		_draw_walk_route()
		return
	# Ô đã chọn để đi tới: chỉ phát sáng, không hé lộ có gì bên trong.
	for step: Vector2i in path_preview:
		_draw_step(step, PATH_GLOW, PATH_GLOW_FILL)
	_draw_path_arrows()
	_draw_route_note()


## Lộ trình trong lúc quân cờ đang bước: đoạn đã đi qua nhạt dần lại phía sau,
## đoạn còn lại vẫn sáng như lúc mới chọn. Ô mới đi tới đổi màu ngay khi quân cờ
## rời khỏi nó, nên nhìn bản đồ là biết đang ở khúc nào của đường.
func _draw_walk_route() -> void:
	for i in range(1, _walk.size()):
		var walked := i <= _walk_index
		_draw_step(_walk[i], PATH_WALKED if walked else PATH_GLOW,
			PATH_WALKED_FILL if walked else PATH_GLOW_FILL)
	if _cell < ARROW_MIN_CELL:
		return
	for i in range(1, _walk.size()):
		_draw_link(_walk[i - 1], _walk[i], PATH_WALKED if i <= _walk_index else PATH_GLOW)


## Nhãn tiền xe, dán ngay trên ô cuối lộ trình. Nhãn bị ghì lại trong lòng bản
## đồ để vẽ tới sát mép cũng không có chữ nào rơi ra ngoài.
func _draw_route_note() -> void:
	if route_note.is_empty() or path_preview.is_empty() or _cell < ARROW_MIN_CELL:
		return
	var font := get_theme_default_font()
	var text_size := int(clampf(_cell * 0.3, 9.0, 14.0))
	var text_width := font.get_string_size(route_note, HORIZONTAL_ALIGNMENT_LEFT,
		-1, text_size).x
	var anchor := _rect_of(path_preview[-1])
	var span := Vector2(text_width + NOTE_PAD * 2.0, float(text_size) + NOTE_PAD)
	var map := _cell * float(board.size)
	var pill := Rect2(Vector2(
		clampf(anchor.get_center().x - span.x * 0.5, _origin.x, _origin.x + map - span.x),
		clampf(anchor.position.y - span.y - NOTE_GAP, _origin.y, _origin.y + map - span.y)),
		span)
	draw_rect(pill, NOTE_BG)
	draw_rect(pill, PATH_GLOW, false, 1.0)
	draw_string(font, Vector2(pill.position.x + NOTE_PAD,
		pill.position.y + span.y - NOTE_PAD * 0.75), route_note,
		HORIZONTAL_ALIGNMENT_LEFT, text_width, text_size, PATH_GLOW)


func _draw_step(coord: Vector2i, line: Color, fill: Color) -> void:
	var rect := _rect_of(coord).grow(-1.0)
	draw_rect(rect, fill)
	draw_rect(rect, line, false, 2.0)


## Đường đi vẽ thành chuỗi mũi tên nối tâm ô này sang tâm ô kia, tính từ ô người
## xem đang đứng. Nhìn hướng mũi tên là biết đi theo thứ tự nào, không phải dò
## số. Quân cờ vẽ sau nên nó che mất phần đuôi của mũi tên đầu tiên, trông như
## mũi tên đi ra từ chỗ nhân vật đứng.
func _draw_path_arrows() -> void:
	if viewer == null or _cell < ARROW_MIN_CELL:
		return
	var from := viewer.coord
	for step: Vector2i in path_preview:
		_draw_link(from, step)
		from = step


## Nét nối hai ô liền kề trên đường đi.
##
## Hai ô nằm hai bên một cạnh bản đồ thì trên màn hình chúng ở tận hai đầu, kẻ
## thẳng một nét từ đầu này sang đầu kia là được một vệt cắt ngang cả thành phố.
## Bước như vậy vẽ thành hai nửa: một nét chạy ra khỏi mép, và một mũi tên đi vào
## từ mép đối diện.
func _draw_link(from: Vector2i, to: Vector2i, color: Color = PATH_GLOW) -> void:
	var leap := board.delta(from, to)
	var start := _rect_of(from).get_center()
	var finish := _rect_of(to).get_center()
	if from + leap == to:
		_draw_arrow(start, finish, color)
		return
	var out := Vector2(leap) * (_cell * 0.5)
	draw_line(start + out.normalized() * (_cell * ARROW_INSET), start + out,
		color, ARROW_WIDTH, true)
	_draw_arrow(finish - out, finish, color, 0.0)


## Mũi tên nối hai điểm. `inset` là phần thụt vào ở mỗi đầu, tính theo cạnh ô —
## nét nối hai ô cạnh nhau thì thụt vào cho khỏi dính nhau, còn nửa mũi tên của
## bước xuyên biên vốn đã ngắn nên không thụt gì cả.
func _draw_arrow(from: Vector2, to: Vector2, color: Color = PATH_GLOW,
		inset: float = ARROW_INSET) -> void:
	var direction := (to - from).normalized()
	if direction == Vector2.ZERO:
		return
	var head := _cell * ARROW_HEAD
	var start := from + direction * (_cell * inset)
	var tip := to - direction * (_cell * inset)
	var base := tip - direction * head
	var side := Vector2(-direction.y, direction.x) * head * 0.55
	draw_line(start, base, color, ARROW_WIDTH, true)
	draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), color)


## Biểu tượng đại diện cho ô — khung cảnh hoặc công trình — vẽ vuông và nằm
## giữa ô. Ô chưa có tranh thì bỏ qua, vẫn còn màu nền để nhận ra.
func _draw_tile_icon(icon: Texture2D, rect: Rect2, dim: float) -> void:
	if icon == null or _cell < ICON_MIN_CELL:
		return
	draw_texture_rect(icon, rect.grow(-_cell * ICON_INSET), false,
		Color(dim, dim, dim, ICON_ALPHA))


## Vẽ cờ của đúng người đang xem. Ô đã hé lộ không mang cờ nữa; điều này cũng
## ngăn một cờ vô tình che biểu tượng nội dung thật sau khi người chơi tới nơi.
func _draw_tile_flags() -> void:
	if viewer == null or _cell < ICON_MIN_CELL:
		return
	var side := _cell * TILE_FLAG_SCALE
	var margin := _cell * TILE_FLAG_MARGIN
	for key: Variant in viewer.tile_flags:
		if not key is Vector2i:
			continue
		var coord := key as Vector2i
		if not board.in_bounds(coord) or is_revealed(coord):
			continue
		var kind := viewer.tile_flag(coord)
		var art: String = TILE_FLAG_ART.get(kind, "")
		if art.is_empty():
			continue
		var cell_rect := _rect_of(coord)
		var box := Rect2(cell_rect.end - Vector2(side + margin, side + margin),
			Vector2(side, side))
		Sticker.draw_on(self, art, box, Color(1.0, 1.0, 1.0, TILE_FLAG_ALPHA))


## Những đốm sáng li ti của một ô trống.
##
## Mỗi đốm loé lên một cái rồi tắt hẳn, và lần loé sau nó đã dời sang chỗ khác:
## chỗ nào trong ô cũng có thể sáng, chỉ chừa đúng bán kính của đốm để nó không
## tràn ra ngoài lưới. Vị trí và nhịp bốc từ toạ độ ô cùng số thứ tự lần loé nên
## không ô nào lấp lánh giống ô nào, mà cũng chẳng phải lưu trạng thái gì —
## khung hình nào vẽ lại cũng ra đúng như vậy.
func _draw_sparkles(rect: Rect2, coord: Vector2i, dim: float) -> void:
	if _cell < SPARKLE_MIN_CELL:
		return
	var margin := _cell * SPARKLE_RADIUS
	var span := _cell - margin * 2.0
	for i in SPARKLE_COUNT:
		# Nhịp sáng: gần như tắt suốt chu kỳ, chỉ loé lên một cái ở giữa. Phần
		# nguyên của nhịp là số lần đã loé, dùng luôn để bốc chỗ cho lần này.
		var phase := _sparkle_time / SPARKLE_PERIOD + _scatter(coord, i, 0)
		var glow := pow(sin((phase - floorf(phase)) * PI), SPARKLE_SHARPNESS)
		if glow < 0.02:
			continue
		var flash := floori(phase) * 2
		var center := rect.position + Vector2(margin, margin) + Vector2(
			_scatter(coord, i, flash + 1), _scatter(coord, i, flash + 2)) * span
		draw_circle(center, _cell * SPARKLE_RADIUS * (0.55 + 0.45 * glow),
			Color(SPARKLE_COLOR, glow * SPARKLE_ALPHA * dim))


## Một con số 0..1 cố định cho từng ô, từng đốm và từng lần loé, dùng thay bộ
## sinh ngẫu nhiên: rẻ, không cần giữ trạng thái, mà vẫn ra một bộ số riêng.
func _scatter(coord: Vector2i, index: int, flash: int) -> float:
	var mixed := sin(float(coord.x) * 12.9898 + float(coord.y) * 78.233
		+ float(index) * 37.719 + float(flash) * 19.271) * 43758.5453
	return mixed - floorf(mixed)


## Khoảng sáng của vùng nhìn được từ ô cửa sổ nhà trọ.
##
## Vùng này cuộn qua mép bản đồ như mọi thứ khác nên nó không phải lúc nào cũng
## là một hình vuông liền: nhà trọ nằm sát biên thì một phần vùng hiện ra ở mép
## bên kia. Vẽ từng ô một chính là để chuyện đó tự đúng.
func _draw_watch_area() -> void:
	if watch_area.is_empty():
		return
	for coord: Vector2i in watch_area:
		if not board.in_bounds(coord):
			continue
		var rect := _rect_of(coord).grow(-1.0)
		draw_rect(rect, WATCH_FILL)
		draw_rect(rect, WATCH_LINE, false, 1.0)



## Quân cờ của những người đang đi lại trong tầm nhìn từ cửa sổ.
##
## Vẽ nhỏ hơn quân cờ thường một chút: đây là người nhìn thấy từ xa qua một ô
## cửa, không phải người đang đứng ngay cạnh mình.
func _draw_watched_people(font: Font) -> void:
	if watch.is_empty() or _cell < ICON_MIN_CELL:
		return
	for coord: Vector2i in watch:
		if not board.in_bounds(coord):
			continue
		var stack: Array = watch[coord]
		var columns := 1 if stack.size() == 1 else 2
		var slot := _cell / float(columns)
		var radius := slot * 0.26
		var cell_rect := _rect_of(coord)
		for i in stack.size():
			var person: Dictionary = stack[i]
			var center := cell_rect.get_center()
			if columns > 1:
				center = cell_rect.position + Vector2(
					(float(i % columns) + 0.5) * slot,
					(floorf(float(i) / float(columns)) + 0.5) * slot)
			draw_circle(center, radius, person.get("color", Color.WHITE))
			draw_arc(center, radius, 0.0, TAU, 20, WATCH_LINE, 1.5)
			var initial_size := int(clampf(radius * 1.1, 8.0, 14.0))
			if initial_size >= 8:
				var name_: String = person.get("name", "?")
				var box := Rect2(center - Vector2(radius, radius),
					Vector2(radius, radius) * 2.0)
				_draw_centered(font, box, name_.substr(0, 1).to_upper(),
					initial_size, LABEL_DIM)


## Chỉ vẽ người xem và những ai đang đứng cùng ô với người xem.
func _draw_tokens(font: Font, here: Vector2i) -> void:
	if viewer == null or not board.in_bounds(here):
		return

	# Trong lúc chạy hoạt ảnh chỉ vẽ quân của người xem đang di chuyển. Người đã bị
	# loại thì quân cờ đã được nhấc khỏi bàn, kể cả quân của chính người xem.
	var stack: Array[Player] = []
	if viewer.is_playing():
		stack.append(viewer)
	if not _walking:
		for other_id: String in board.tile_at(here).occupants:
			if other_id != viewer.id and Game.players.has(other_id):
				stack.append(Game.players[other_id])
	if stack.is_empty():
		return

	var columns := 1 if stack.size() == 1 else 2
	var slot := _cell / float(columns)
	var radius := slot * 0.34
	# Đang chạy hoạt ảnh thì quân cờ nằm giữa đường chứ chưa ở ô đích.
	var cell_rect := Rect2(_origin + _walk_pos * _cell, Vector2(_cell, _cell)) if _walking \
		else _rect_of(here)

	# Gọi xe thì quân cờ không tự bước mà ngồi trên xe, nên cả cái xe lẫn người
	# ngồi trong đó được vẽ thay cho quân cờ thường.
	if _walking and riding and _cell >= CAR_MIN_CELL:
		_draw_car(font, cell_rect.get_center())
		return

	for i in stack.size():
		var player: Player = stack[i]
		var center := cell_rect.get_center()
		if columns > 1:
			center = cell_rect.position + Vector2(
				(float(i % columns) + 0.5) * slot,
				(floorf(float(i) / float(columns)) + 0.5) * slot
			)
		draw_circle(center, radius, player.color)
		draw_arc(center, radius, 0.0, TAU, 24, LABEL_DIM, 1.5)
		var initial_size := int(clampf(radius * 1.1, 8.0, 16.0))
		if initial_size >= 8:
			var box := Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0)
			_draw_centered(font, box, player.initial(), initial_size, LABEL_DIM)
		if not _walking and player == viewer:
			var bubble := _event_bubble_path(player)
			if not bubble.is_empty():
				_draw_event_bubble(bubble, center, radius)


func _event_bubble_path(player: Player) -> String:
	if player == null or player.pending_road_event.is_empty():
		return ""
	var event_tile: Variant = player.pending_road_event.get("tile", null)
	if not event_tile is Vector2i or event_tile != player.coord:
		return ""
	return EVENT_BUBBLE_ELLIPSIS if road_event_action_selected \
		else EVENT_BUBBLE_EXCLAMATION


func _draw_event_bubble(path: String, token_center: Vector2, token_radius: float) -> void:
	var span := Vector2(token_radius * EVENT_BUBBLE_WIDTH_RADIUS,
		token_radius * EVENT_BUBBLE_HEIGHT_RADIUS)
	var center := token_center + EVENT_BUBBLE_OFFSET * token_radius
	Sticker.draw_on(self, path, Rect2(center - span * 0.5, span))


## Đánh dấu các ô có biến cố thường mà người chơi đã đi ngang qua. Khi họ quay
## lại và dừng đúng ô, engine lấy marker ra để mở tình huống đã bốc trước đó.
func _draw_event_marks() -> void:
	if viewer == null:
		return
	for at: Variant in viewer.marked_road_events:
		if not at is Vector2i or not board.in_bounds(at) or not is_revealed(at):
			continue
		var tile_rect := _rect_of(at)
		var span := Vector2(_cell * EVENT_MARK_WIDTH_RATIO, _cell * EVENT_MARK_HEIGHT_RATIO)
		var margin := _cell * EVENT_MARK_MARGIN_RATIO
		var box := Rect2(tile_rect.end - span - Vector2(margin, margin), span)
		Sticker.draw_on(self, EVENT_MARK_TEXTURE, box)


## Vẽ biểu tượng huy hiệu của Chương trình phần thưởng giới hạn đối với người chơi đã tham gia.
## Huy hiệu được vẽ nổi trên ô bất kể ô đó đã được khám phá hay chưa.
func _draw_limited_reward_badges() -> void:
	if viewer == null or board == null or not ("limited_reward_badge_coords" in board):
		return
	if not LimitedReward.has_participated(viewer):
		return
	var coords: Array = board.limited_reward_badge_coords
	for i in coords.size():
		var at: Variant = coords[i]
		if not at is Vector2i or not board.in_bounds(at):
			continue
		var coord: Vector2i = at
		# Nếu đã thu thập huy hiệu tại toạ độ này rồi thì không vẽ nữa
		if LimitedReward.has_collected_badge_index(viewer, i):
			continue
		var badge := LimitedReward.get_badge(i)
		var icon_path: String = badge.get("icon", "")
		if icon_path.is_empty() or not ResourceLoader.exists(icon_path):
			continue
		var tile_rect := _rect_of(coord)
		if _cell < ICON_MIN_CELL:
			continue
		var badge_rect := tile_rect.grow(-_cell * ICON_INSET)
		Sticker.draw_on(self, icon_path, badge_rect, Color(1.0, 1.0, 1.0, 0.95))


## Vẽ hiệu ứng viền phát sáng nhấp nháy cho ô Chương trình phần thưởng giới hạn
func _draw_limited_reward_glow() -> void:
	if board == null:
		return
	var time := float(Time.get_ticks_msec()) / 1000.0
	var pulse := 0.5 + 0.5 * sin(time * 3.6)
	for y in board.size:
		for x in board.size:
			var coord := Vector2i(x, y)
			var tile := board.tile_at(coord)
			if tile != null and LimitedReward.is_limited_reward_tile(tile):
				var rect := _rect_of(coord)
				# Nền phát sáng vàng kim
				var fill_col := Color("#f0c674")
				fill_col.a = 0.10 + 0.18 * pulse
				draw_rect(rect, fill_col)
				# Viền vàng kim nhấp nháy
				var glow_col := Color("#f0c674")
				glow_col.a = 0.60 + 0.40 * pulse
				draw_rect(rect.grow(1.5), glow_col, false, 2.5 + pulse * 1.5)
				# Viền hào quang mở rộng
				var halo_col := Color("#ffd580")
				halo_col.a = 0.40 * pulse
				draw_rect(rect.grow(3.5 + pulse * 2.5), halo_col, false, 1.5)


## Chiếc xe của dịch vụ tài xế online, đầu xe quay theo hướng đang chạy, chở
## quân cờ người xem ở đúng ô biển hiệu trên nóc xe.
##
## Thân xe thì xoay, còn quân cờ ngồi trên xe thì không: chữ cái trên quân cờ mà
## xoay theo xe thì có lúc lộn ngược, đọc không ra.
func _draw_car(font: Font, center: Vector2) -> void:
	var height := _cell * CAR_SCALE
	var width := height * Sticker.aspect(Sticker.RIDE_CAR)
	var angle := _car_angle()
	Sticker.draw_turned(self, Sticker.RIDE_CAR, center, Vector2(width, height), angle)

	var seat := center + Vector2(
		(CAR_SEAT.x - 0.5) * width, (CAR_SEAT.y - 0.5) * height).rotated(angle)
	var radius := width * CAR_SEAT_RADIUS
	draw_circle(seat, radius, viewer.color)
	draw_arc(seat, radius, 0.0, TAU, 20, LABEL_DIM, 1.5)
	var initial_size := int(clampf(radius * 1.1, 8.0, 16.0))
	if initial_size >= 8:
		_draw_centered(font, Rect2(seat - Vector2(radius, radius), Vector2(radius, radius) * 2.0),
			viewer.initial(), initial_size, LABEL_DIM)


## Hướng đầu xe: theo đúng đoạn đường đang chạy. Ảnh chiếc xe vẽ sẵn đầu quay
## lên trên nên phải cộng thêm một phần tư vòng.
func _car_angle() -> float:
	var next := mini(_walk_index + 1, _walk.size() - 1)
	# Đoạn xuyên biên phải lấy hướng đi vòng, không thì đầu xe quay ngược lại và
	# chạy giật lùi suốt cả bước.
	var step := Vector2(board.delta(_walk[_walk_index], _walk[next]))
	if step == Vector2.ZERO:
		return 0.0
	return step.angle() + PI * 0.5


## Cột chạy dọc mép trên đánh bằng chữ cái, hàng chạy dọc mép trái đánh bằng
## số, mỗi nhãn nằm giữa dải dành riêng cho nó chứ không đè lên lưới. Đánh từ
## A / 0 để khớp với toạ độ ô thật sự dùng trong code (`Vector2i`), tránh lệch
## một nhãn so với dữ liệu.
func _draw_coord_labels(font: Font) -> void:
	var gutter := _coord_gutter()
	if gutter <= 0.0 or _cell < COORD_MIN_CELL:
		return
	var font_size := int(clampf(gutter * 0.55, 8.0, 14.0))
	var label_top := _origin.y - gutter
	var label_left := _origin.x - gutter
	for x in board.size:
		var rect := Rect2(_origin.x + float(x) * _cell, label_top, _cell, gutter)
		_draw_centered(font, rect, Board.column_label(x), font_size, COORD_COLOR)
	for y in board.size:
		var rect := Rect2(label_left, _origin.y + float(y) * _cell, gutter, _cell)
		_draw_centered(font, rect, str(y), font_size, COORD_COLOR)


func _draw_centered(font: Font, rect: Rect2, text: String, font_size: int, color: Color) -> void:
	var baseline := rect.position.y + (rect.size.y + font.get_height(font_size)) * 0.5 \
		- font.get_descent(font_size)
	draw_string(font, Vector2(rect.position.x, baseline), text,
		HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size, color)
