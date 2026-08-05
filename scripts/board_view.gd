class_name BoardView
extends Control

## Vẽ bản đồ theo góc nhìn của đúng một người chơi.
##
## Ô chưa từng đặt chân tới thì vẽ trống trơn — người chơi không được thấy
## công trình hay khung cảnh ở đó. Quân cờ cũng chỉ hiện người đang đứng cùng
## ô với người xem; vị trí những người khác là thông tin không được để lộ.

## Con trỏ rê sang một ô khác: xem trước thông tin của ô đó, không đụng tới
## đường đi đang chọn.
signal tile_hovered(coord: Vector2i)

## Con trỏ rời khỏi bản đồ nên thôi xem trước.
signal hover_ended()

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
const GRID_LINE := Color("#15161a")
const HOVER_LINE := Color("#e8e8ec")

## Ô đang rê chuột nhưng không nối được vào đường đi: chỉ đánh dấu mờ để biết
## con trỏ đang ở đâu, không gợi ý sai rằng đi tới đó được.
const HOVER_WEAK := Color("#3d3f47")
const HERE_LINE := Color("#f0c674")
const SELECTED_LINE := Color("#9aa0aa")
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
const SPARKLE_COUNT := 3

## Một đốm sáng đi hết một vòng sáng - tắt trong chừng này giây.
const SPARKLE_PERIOD := 2.8

## Số mũ của nhịp sáng: càng lớn thì đốm càng chỉ loé lên một cái rồi tắt hẳn,
## thay vì sáng âm ỉ suốt cả chu kỳ.
const SPARKLE_SHARPNESS := 7.0
const SPARKLE_RADIUS := 0.045
const SPARKLE_ALPHA := 0.85

## Đốm sáng nằm trong khoảng này của ô, chừa lề để không dính vào lưới.
const SPARKLE_INSET := 0.2

## Dưới cỡ này thì đốm sáng bé hơn một điểm ảnh, thà bỏ đi.
const SPARKLE_MIN_CELL := 10.0

## Ô được chọn để đi tới trong lượt này. Chúng chỉ phát sáng nhẹ — nội dung ô
## vẫn giữ nguyên bí mật cho tới khi nhân vật thật sự đặt chân tới.
const PATH_GLOW := Color("#f0c674")
const PATH_GLOW_FILL := Color(0.94, 0.78, 0.45, 0.16)

## Mũi tên nối các ô trên đường đi, tính theo cạnh ô. Hai đầu thụt vào để mũi
## tên không dính vào nhau thành một vệt dài mất luôn hình mũi tên.
const ARROW_INSET := 0.24
const ARROW_HEAD := 0.2
const ARROW_WIDTH := 2.0

## Dưới cỡ này thì mũi tên bé hơn nét vẽ của chính nó, thà bỏ đi.
const ARROW_MIN_CELL := 16.0

var board: Board
var viewer: Player
var selected: Vector2i = Vector2i(-1, -1)
var path_preview: Array[Vector2i] = []

var _hovered: Vector2i = Vector2i(-1, -1)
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


## Cho quân cờ người xem đi từng ô một để thấy được nước đi của mình.
func play_walk(from: Vector2i, path: Array) -> void:
	if path.is_empty():
		return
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
		_walk_pos = Vector2(_walk[_walk_index]).lerp(Vector2(_walk[_walk_index + 1]), _walk_t)
	queue_redraw()


## Rê chuột chỉ để xem, bấm đúp hoặc kéo chuột mới đổi đường đi. Tách bạch như
## vậy thì xem lại bản đồ không còn vô tình chọn nhầm ô để đi.
func _gui_input(event: InputEvent) -> void:
	if board == null:
		return
	if event is InputEventMouseMotion:
		var at := _coord_at(event.position)
		if at == _hovered:
			return
		_hovered = at
		queue_redraw()
		if board.in_bounds(at):
			tile_hovered.emit(at)
		else:
			hover_ended.emit()
		if _dragging:
			_drag_to(at)
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT and not button.pressed:
			_finish_drag()
			return
		if not button.pressed:
			return
		var at := _coord_at(button.position)
		if not board.in_bounds(at):
			return
		if button.button_index == MOUSE_BUTTON_LEFT:
			if button.double_click:
				tile_activated.emit(at)
			else:
				_begin_drag(at)
				tile_clicked.emit(at)
		elif button.button_index == MOUSE_BUTTON_RIGHT:
			# Đang vẽ dở thì bấm phải để trả đường đi về như trước khi đặt bút.
			if _dragging:
				_dragging = false
				if _drag_changed:
					path_drawn.emit(_drag_undo.duplicate(), true)
			else:
				tile_clicked.emit(at)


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


## Nhấc tay khỏi bản đồ: chốt lại nét vừa vẽ.
func _finish_drag() -> void:
	if not _dragging:
		return
	_dragging = false
	if _drag_changed:
		path_drawn.emit(_drag_path.duplicate(), true)


## Kéo tới một ô mới: nối thêm nếu ô đó đi tiếp được, cắt bớt nếu kéo ngược lại
## ô đã vẽ qua. Mỗi lần đường đổi thì báo ngay để bản xem trước chạy theo tay.
func _drag_to(at: Vector2i) -> void:
	if not board.in_bounds(at):
		return
	if at == viewer.coord:
		if _drag_path.is_empty():
			return
		_drag_path.clear()
	else:
		var index := _drag_path.find(at)
		if index >= 0:
			if index == _drag_path.size() - 1:
				return
			_drag_path = _drag_path.slice(0, index + 1)
		elif not _extend_drag_to(at):
			return
	_drag_changed = true
	path_drawn.emit(_drag_path.duplicate(), false)


## Kéo nhanh thì có khung hình nhảy qua vài ô một lúc. Bù lại bằng một đường
## gấp khúc (đi ngang trước rồi đi dọc) để nét vẽ vẫn liền mạch. Nếu đường bù
## phải giẫm lên ô đã đi thì thôi, chờ tay người chơi kéo lại cho rõ ý.
func _extend_drag_to(target: Vector2i) -> bool:
	var from: Vector2i = _drag_path[-1] if not _drag_path.is_empty() else viewer.coord
	var filled: Array[Vector2i] = []
	var step := from
	while step != target:
		if step.x != target.x:
			step.x += signi(target.x - step.x)
		else:
			step.y += signi(target.y - step.y)
		if step == viewer.coord or _drag_path.has(step) or filled.has(step):
			return false
		filled.append(step)
	if filled.is_empty():
		return false
	_drag_path.append_array(filled)
	return true


func _on_mouse_exited() -> void:
	_hovered = Vector2i(-1, -1)
	_finish_drag()
	queue_redraw()
	hover_ended.emit()


## Ô này có nối thêm được vào đường đi đang chọn không. Số ô đi mỗi lượt không
## giới hạn nên chỉ còn phải xét ô có liền kề và chưa đi qua hay chưa.
func _can_step_onto(coord: Vector2i) -> bool:
	if viewer == null:
		return false
	if path_preview.has(coord):
		return false
	var last: Vector2i = path_preview[-1] if not path_preview.is_empty() else viewer.coord
	return board.is_adjacent(last, coord)


## Bản đồ luôn vuông và nằm giữa vùng được cấp.
func _recompute_layout() -> void:
	_cell = floorf(minf(size.x, size.y) / float(board.size))
	var span := _cell * float(board.size)
	_origin = ((size - Vector2(span, span)) * 0.5).floor()


func _coord_at(local_position: Vector2) -> Vector2i:
	if _cell <= 0.0:
		return Vector2i(-1, -1)
	var relative := local_position - _origin
	return Vector2i(floori(relative.x / _cell), floori(relative.y / _cell))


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
				if tile.is_empty_place():
					# Ô trống không có biểu tượng nào để vẽ, chỉ có mấy đốm sáng
					# lấp lánh — nếu để trơn thì ô đã đi qua mà chẳng có gì trông
					# y hệt ô còn chưa khám phá.
					_draw_sparkles(rect, coord, dim)
					sparkling = true
				else:
					_draw_tile_icon(catalog.scenery_icon(tile.scenery_id), rect, dim)
			draw_rect(rect, GRID_LINE, false, 1.0)

	_sparkling = sparkling

	# Ô đã chọn để đi tới: chỉ phát sáng, không hé lộ có gì bên trong.
	for step: Vector2i in path_preview:
		var rect := _rect_of(step).grow(-1.0)
		draw_rect(rect, PATH_GLOW_FILL)
		draw_rect(rect, PATH_GLOW, false, 2.0)
	_draw_path_arrows()

	_draw_tokens(font, here)

	if board.in_bounds(selected) and selected != here:
		draw_rect(_rect_of(selected), SELECTED_LINE, false, 1.0)
	if board.in_bounds(here):
		draw_rect(_rect_of(here), HERE_LINE, false, 2.0)
	if board.in_bounds(_hovered) and _hovered != here:
		draw_rect(_rect_of(_hovered),
			HOVER_LINE if _can_step_onto(_hovered) else HOVER_WEAK, false, 1.0)


## Đường đi vẽ thành chuỗi mũi tên nối tâm ô này sang tâm ô kia, tính từ ô người
## xem đang đứng. Nhìn hướng mũi tên là biết đi theo thứ tự nào, không phải dò
## số. Quân cờ vẽ sau nên nó che mất phần đuôi của mũi tên đầu tiên, trông như
## mũi tên đi ra từ chỗ nhân vật đứng.
func _draw_path_arrows() -> void:
	if viewer == null or _cell < ARROW_MIN_CELL:
		return
	var from := _rect_of(viewer.coord).get_center()
	for step: Vector2i in path_preview:
		var to := _rect_of(step).get_center()
		_draw_arrow(from, to)
		from = to


func _draw_arrow(from: Vector2, to: Vector2) -> void:
	var direction := (to - from).normalized()
	if direction == Vector2.ZERO:
		return
	var head := _cell * ARROW_HEAD
	var start := from + direction * (_cell * ARROW_INSET)
	var tip := to - direction * (_cell * ARROW_INSET)
	var base := tip - direction * head
	var side := Vector2(-direction.y, direction.x) * head * 0.55
	draw_line(start, base, PATH_GLOW, ARROW_WIDTH, true)
	draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), PATH_GLOW)


## Biểu tượng đại diện cho ô — khung cảnh hoặc công trình — vẽ vuông và nằm
## giữa ô. Ô chưa có tranh thì bỏ qua, vẫn còn màu nền để nhận ra.
func _draw_tile_icon(icon: Texture2D, rect: Rect2, dim: float) -> void:
	if icon == null or _cell < ICON_MIN_CELL:
		return
	draw_texture_rect(icon, rect.grow(-_cell * ICON_INSET), false,
		Color(dim, dim, dim, ICON_ALPHA))


## Những đốm sáng li ti của một ô trống.
##
## Vị trí và nhịp sáng của mỗi đốm bốc từ chính toạ độ ô nên không ô nào lấp
## lánh giống ô nào, mà ô nào cũng giữ nguyên nhịp của nó suốt ván — không cần
## lưu trạng thái gì, vẽ lại lúc nào cũng ra đúng như vậy.
func _draw_sparkles(rect: Rect2, coord: Vector2i, dim: float) -> void:
	if _cell < SPARKLE_MIN_CELL:
		return
	var span := 1.0 - SPARKLE_INSET * 2.0
	for i in SPARKLE_COUNT:
		# Nhịp sáng: gần như tắt suốt chu kỳ, chỉ loé lên một cái ở giữa.
		var beat := fposmod(_sparkle_time / SPARKLE_PERIOD + _scatter(coord, i * 3 + 2), 1.0)
		var glow := pow(sin(beat * PI), SPARKLE_SHARPNESS)
		if glow < 0.02:
			continue
		var center := rect.position + Vector2(
			SPARKLE_INSET + _scatter(coord, i * 3) * span,
			SPARKLE_INSET + _scatter(coord, i * 3 + 1) * span) * _cell
		draw_circle(center, _cell * SPARKLE_RADIUS * (0.55 + 0.45 * glow),
			Color(SPARKLE_COLOR, glow * SPARKLE_ALPHA * dim))


## Một con số 0..1 cố định cho từng ô và từng đốm, dùng thay bộ sinh ngẫu nhiên:
## rẻ, không cần giữ trạng thái, mà mỗi ô vẫn ra một bộ số riêng.
func _scatter(coord: Vector2i, index: int) -> float:
	var mixed := sin(float(coord.x) * 12.9898 + float(coord.y) * 78.233
		+ float(index) * 37.719) * 43758.5453
	return mixed - floorf(mixed)


## Chỉ vẽ người xem và những ai đang đứng cùng ô với người xem.
func _draw_tokens(font: Font, here: Vector2i) -> void:
	if viewer == null or not board.in_bounds(here):
		return

	# Trong lúc chạy hoạt ảnh chỉ vẽ quân của người xem đang di chuyển.
	var stack: Array[Player] = [viewer]
	if not _walking:
		for other_id: String in board.tile_at(here).occupants:
			if other_id != viewer.id and Game.players.has(other_id):
				stack.append(Game.players[other_id])

	var columns := 1 if stack.size() == 1 else 2
	var slot := _cell / float(columns)
	var radius := slot * 0.34
	# Đang chạy hoạt ảnh thì quân cờ nằm giữa đường chứ chưa ở ô đích.
	var cell_rect := Rect2(_origin + _walk_pos * _cell, Vector2(_cell, _cell)) if _walking \
		else _rect_of(here)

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


func _draw_centered(font: Font, rect: Rect2, text: String, font_size: int, color: Color) -> void:
	var baseline := rect.position.y + (rect.size.y + font.get_height(font_size)) * 0.5 \
		- font.get_descent(font_size)
	draw_string(font, Vector2(rect.position.x, baseline), text,
		HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size, color)
