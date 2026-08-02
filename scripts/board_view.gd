class_name BoardView
extends Control

## Vẽ bản đồ theo góc nhìn của đúng một người chơi.
##
## Ô chưa từng đặt chân tới thì vẽ trống trơn — người chơi không được thấy
## công trình hay khung cảnh ở đó. Quân cờ cũng chỉ hiện người đang đứng cùng
## ô với người xem; vị trí những người khác là thông tin không được để lộ.

## Bấm trái để chọn ô đi tới.
signal tile_clicked(coord: Vector2i)

## Bấm phải để xem lại trí nhớ về một ô đã khám phá.
signal tile_inspected(coord: Vector2i)

const UNKNOWN_FILL := Color("#0a0a0d")
const UNKNOWN_LINE := Color("#131419")
const GRID_LINE := Color("#15161a")
const HOVER_LINE := Color("#e8e8ec")

## Ô đang rê chuột nhưng không nối được vào đường đi: chỉ đánh dấu mờ để biết
## con trỏ đang ở đâu, không gợi ý sai rằng bấm được.
const HOVER_WEAK := Color("#3d3f47")
const HERE_LINE := Color("#f0c674")
const SELECTED_LINE := Color("#9aa0aa")
const LABEL_DIM := Color("#0e0f12")

## Ô đã đi qua nhưng không còn đứng ở đó chỉ là trí nhớ, nên vẽ nhạt bớt.
const MEMORY_DIM := 0.72

## Ô được chọn để đi tới trong lượt này. Chúng chỉ phát sáng nhẹ — nội dung ô
## vẫn giữ nguyên bí mật cho tới khi nhân vật thật sự đặt chân tới.
const PATH_GLOW := Color("#f0c674")
const PATH_GLOW_FILL := Color(0.94, 0.78, 0.45, 0.16)

var board: Board
var viewer: Player
var selected: Vector2i = Vector2i(-1, -1)
var path_preview: Array[Vector2i] = []

var _hovered: Vector2i = Vector2i(-1, -1)
var _cell: float = 0.0
var _origin: Vector2 = Vector2.ZERO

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


func _process(delta: float) -> void:
	if not _walking:
		return
	_walk_t += delta / Game.MOVE_STEP_SECONDS
	while _walk_t >= 1.0 and _walk_index < _walk.size() - 2:
		_walk_t -= 1.0
		_walk_index += 1
	if _walk_index >= _walk.size() - 2 and _walk_t >= 1.0:
		_walking = false
		_walk_pos = Vector2(_walk[-1])
	else:
		_walk_pos = Vector2(_walk[_walk_index]).lerp(Vector2(_walk[_walk_index + 1]), _walk_t)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if board == null:
		return
	if event is InputEventMouseMotion:
		var at := _coord_at(event.position)
		if at != _hovered:
			_hovered = at
			queue_redraw()
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if not button.pressed:
			return
		var at := _coord_at(button.position)
		if not board.in_bounds(at):
			return
		if button.button_index == MOUSE_BUTTON_LEFT:
			tile_clicked.emit(at)
		elif button.button_index == MOUSE_BUTTON_RIGHT and _is_known(at):
			tile_inspected.emit(at)


func _on_mouse_exited() -> void:
	_hovered = Vector2i(-1, -1)
	queue_redraw()


func _is_known(coord: Vector2i) -> bool:
	return viewer != null and viewer.has_discovered(coord)


## Ô này có nối thêm được vào đường đi đang chọn không.
func _can_step_onto(coord: Vector2i) -> bool:
	if viewer == null or path_preview.size() >= Game.MAX_MOVE_TILES:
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

	for y in board.size:
		for x in board.size:
			var coord := Vector2i(x, y)
			var rect := _rect_of(coord)
			if not _is_known(coord):
				draw_rect(rect, UNKNOWN_FILL)
				draw_rect(rect, UNKNOWN_LINE, false, 1.0)
				continue

			var tile := board.tile_at(coord)
			var dim := 1.0 if coord == here else MEMORY_DIM
			if tile.is_building():
				var color := catalog.building_color(tile.building_id())
				draw_rect(rect, color * Color(dim, dim, dim, 1.0))
				if abbr_size >= 8:
					_draw_centered(font, rect, catalog.building_abbr(tile.building_id()),
						abbr_size, LABEL_DIM)
			else:
				var scenery := catalog.scenery_color(tile.scenery_id)
				draw_rect(rect, scenery * Color(dim, dim, dim, 1.0))
			draw_rect(rect, GRID_LINE, false, 1.0)

	# Ô đã chọn để đi tới: chỉ phát sáng, không hé lộ có gì bên trong.
	for i in path_preview.size():
		var rect := _rect_of(path_preview[i]).grow(-1.0)
		draw_rect(rect, PATH_GLOW_FILL)
		draw_rect(rect, PATH_GLOW, false, 2.0)
		if _cell >= 18.0:
			_draw_centered(font, rect, str(i + 1), int(clampf(_cell * 0.3, 9.0, 16.0)), PATH_GLOW)

	_draw_tokens(font, here)

	if board.in_bounds(selected) and selected != here:
		draw_rect(_rect_of(selected), SELECTED_LINE, false, 1.0)
	if board.in_bounds(here):
		draw_rect(_rect_of(here), HERE_LINE, false, 2.0)
	if board.in_bounds(_hovered) and _hovered != here:
		draw_rect(_rect_of(_hovered),
			HOVER_LINE if _can_step_onto(_hovered) else HOVER_WEAK, false, 1.0)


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
