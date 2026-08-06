class_name PhoneArcade
extends VBoxContainer

## Ứng dụng trò chơi trong điện thoại: một ván "Ăn Chấm" kiểu Pac-Man.
##
## Trò này hoàn toàn tách khỏi ván đấu — nó không đọc, không đổi bất cứ thứ gì
## của thế giới trong game, chỉ có điểm cao nhất được ghi lại vào tệp cài đặt.
## Nhờ vậy nó chạy được bất cứ lúc nào mà không ảnh hưởng tới lượt chơi.
##
## Quân cờ đi từng ô một: mỗi nhịp là một bước sang ô kế bên, giữa hai nhịp thì
## vẽ nội suy cho mượt. Cách này vừa dễ kiểm soát va chạm vừa không bao giờ để
## ai kẹt giữa hai ô.

const SETTINGS_PATH := "user://settings.cfg"

## Mê cung. Mọi hàng lẻ đều là hành lang thông suốt, nên mọi ô trống đều nối
## được với nhau — sửa hàng chẵn thoải mái mà không sợ nhốt mất một góc.
const MAZE: Array[String] = [
	"###############",
	"#.............#",
	"#.###.###.###.#",
	"#.............#",
	"#...#.#.#.#...#",
	"#.............#",
	"#.#.#.###.#.#.#",
	"#.............#",
	"#.#.#.###.#.#.#",
	"#.............#",
	"#...#.#.#.#...#",
	"#.............#",
	"#.###.###.###.#",
	"#.............#",
	"###############",
]

## Bốn góc là hạt lớn: ăn vào thì ma sợ trong một lúc.
const POWER_CELLS: Array[Vector2i] = [
	Vector2i(1, 1), Vector2i(13, 1), Vector2i(1, 13), Vector2i(13, 13),
]

const PLAYER_START := Vector2i(7, 13)
const GHOST_STARTS: Array[Vector2i] = [
	Vector2i(6, 7), Vector2i(7, 7), Vector2i(8, 7),
]

const CELL := 18.0

## Thời gian đi hết một ô.
const STEP_TIME := 0.13
const GHOST_STEP := 0.18
const FRIGHT_STEP := 0.30

## Ma sợ trong chừng này giây sau khi người chơi ăn hạt lớn.
const FRIGHT_SECONDS := 6.0

const LIVES := 3
const SCORE_PELLET := 10
const SCORE_POWER := 50
const SCORE_GHOST := 200

const WALL := Color("#2a3b78")
const WALL_EDGE := Color("#4560c0")
const PELLET := Color("#e8d9a8")
const POWER := Color("#f0c674")
const PLAYER_COLOR := Color("#f2d24b")
const GHOST_COLORS: Array[Color] = [
	Color("#e0574f"), Color("#e89ab8"), Color("#5bc0eb"),
]
const FRIGHT_COLOR := Color("#5b6bd9")
const TEXT := Color("#dfe3ea")
const MUTED := Color("#7f838d")
const ACCENT := Color("#f0c674")

enum State { READY, PLAYING, DEAD, OVER, WON }

var _board: Control
var _score_label: Label
var _status_label: Label
var _button: Button

var _state: State = State.READY
var _score: int = 0
var _best: int = 0
var _lives: int = LIVES
var _fright_left: float = 0.0

## Ô còn hạt và ô còn hạt lớn.
var _pellets: Dictionary = {}
var _powers: Dictionary = {}

## Quân cờ: { cell, from, dir, want, t }. `from` là ô vừa rời khỏi, dùng để vẽ
## nội suy và để bắt trường hợp đi xuyên qua nhau.
var _player: Dictionary = {}
var _ghosts: Array[Dictionary] = []

## Nghỉ một nhịp sau khi bị bắt hoặc trước khi vào ván, để người chơi kịp nhìn.
var _pause_left: float = 0.0


func setup(_player_: Player) -> void:
	if _board == null:
		_build()


func refresh() -> void:
	_update_labels()


func _build() -> void:
	add_theme_constant_override("separation", 8)

	var head := HBoxContainer.new()
	_score_label = PhoneData.line("", TEXT, 12)
	_score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_score_label)
	add_child(head)

	_board = Control.new()
	_board.custom_minimum_size = Vector2(float(MAZE[0].length()) * CELL, float(MAZE.size()) * CELL)
	_board.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_board.draw.connect(_draw_board)
	add_child(_board)

	_status_label = PhoneData.line("", MUTED, 11, true)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_status_label)

	_button = Button.new()
	_button.add_theme_font_size_override("font_size", 12)
	_button.pressed.connect(_start_round)
	add_child(_button)

	_best = _load_best()
	_reset_game()


# --- Vòng đời một ván -----------------------------------------------------

func _reset_game() -> void:
	_score = 0
	_lives = LIVES
	_fill_pellets()
	_place_all()
	_state = State.READY
	_update_labels()


func _fill_pellets() -> void:
	_pellets.clear()
	_powers.clear()
	for y in MAZE.size():
		for x in MAZE[y].length():
			var cell := Vector2i(x, y)
			if _is_wall(cell):
				continue
			if POWER_CELLS.has(cell):
				_powers[cell] = true
			else:
				_pellets[cell] = true


## Đưa mọi quân về chỗ xuất phát, giữ nguyên điểm và số hạt đã ăn.
func _place_all() -> void:
	_player = _spawn(PLAYER_START, Vector2i.LEFT)
	_ghosts.clear()
	for start: Vector2i in GHOST_STARTS:
		_ghosts.append(_spawn(start, Vector2i.UP))
	_fright_left = 0.0
	_pause_left = 0.6


func _spawn(cell: Vector2i, dir: Vector2i) -> Dictionary:
	return {"cell": cell, "from": cell, "dir": Vector2i.ZERO, "want": dir, "t": 0.0}


func _start_round() -> void:
	if _state == State.OVER or _state == State.WON:
		_reset_game()
	_state = State.PLAYING
	_pause_left = 0.4
	_update_labels()


# --- Điều khiển -----------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return

	var wanted := Vector2i.ZERO
	match key.keycode:
		KEY_LEFT, KEY_A:
			wanted = Vector2i.LEFT
		KEY_RIGHT, KEY_D:
			wanted = Vector2i.RIGHT
		KEY_UP, KEY_W:
			wanted = Vector2i.UP
		KEY_DOWN, KEY_S:
			wanted = Vector2i.DOWN
		KEY_SPACE, KEY_ENTER:
			if _state != State.PLAYING:
				accept_event()
				_start_round()
			return
		_:
			return

	_player["want"] = wanted
	if _state == State.READY:
		_start_round()
	accept_event()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or _state != State.PLAYING:
		return
	if _pause_left > 0.0:
		_pause_left -= delta
		return

	if _fright_left > 0.0:
		_fright_left = maxf(_fright_left - delta, 0.0)

	_advance(_player, STEP_TIME, delta, true)
	var ghost_step := FRIGHT_STEP if _fright_left > 0.0 else GHOST_STEP
	for ghost: Dictionary in _ghosts:
		_advance(ghost, ghost_step, delta, false)

	_check_catch()
	_board.queue_redraw()


## Đẩy một quân đi tiếp. Tới đúng tâm ô thì mới được đổi hướng và mới tính là
## đã ăn hạt ở ô đó.
func _advance(unit: Dictionary, step: float, delta: float, is_player: bool) -> void:
	unit["t"] = float(unit["t"]) + delta / step
	while float(unit["t"]) >= 1.0:
		unit["t"] = float(unit["t"]) - 1.0
		unit["from"] = unit["cell"]
		if is_player:
			_eat(unit["cell"])
			_choose_player_dir(unit)
		else:
			_choose_ghost_dir(unit)
		var next: Vector2i = unit["cell"] + (unit["dir"] as Vector2i)
		if _is_wall(next):
			unit["dir"] = Vector2i.ZERO
			unit["t"] = 0.0
			return
		unit["cell"] = next


func _choose_player_dir(unit: Dictionary) -> void:
	var want: Vector2i = unit["want"]
	if want != Vector2i.ZERO and not _is_wall(unit["cell"] + want):
		unit["dir"] = want
		return
	if _is_wall(unit["cell"] + (unit["dir"] as Vector2i)):
		unit["dir"] = Vector2i.ZERO


## Ma chọn ngã rẽ đưa nó lại gần người chơi nhất, và không quay đầu trừ khi cụt
## đường. Lúc đang sợ thì làm ngược lại: chạy ra xa.
func _choose_ghost_dir(unit: Dictionary) -> void:
	var here: Vector2i = unit["cell"]
	var back: Vector2i = -(unit["dir"] as Vector2i)
	var target: Vector2i = _player["cell"]

	var best := Vector2i.ZERO
	var best_score := -1.0
	for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if _is_wall(here + way):
			continue
		if way == back and unit["dir"] != Vector2i.ZERO:
			continue
		var gap := Vector2(here + way).distance_to(Vector2(target))
		# Sợ thì càng xa càng tốt, bình thường thì càng gần càng tốt.
		var score := gap if _fright_left > 0.0 else -gap
		if score > best_score:
			best_score = score
			best = way
	if best == Vector2i.ZERO:
		best = back
	unit["dir"] = best


func _eat(cell: Vector2i) -> void:
	if _pellets.erase(cell):
		_score += SCORE_PELLET
		_update_labels()
	elif _powers.erase(cell):
		_score += SCORE_POWER
		_fright_left = FRIGHT_SECONDS
		_update_labels()
	if _pellets.is_empty() and _powers.is_empty():
		_finish(State.WON)


## Người chơi và ma coi như chạm nhau khi đứng cùng ô, hoặc khi vừa đổi chỗ cho
## nhau trong cùng một nhịp — nếu không thì hai bên đi xuyên qua nhau.
func _check_catch() -> void:
	for ghost: Dictionary in _ghosts:
		var same: bool = ghost["cell"] == _player["cell"]
		var swapped: bool = ghost["cell"] == _player["from"] and ghost["from"] == _player["cell"]
		if not (same or swapped):
			continue
		if _fright_left > 0.0:
			_score += SCORE_GHOST
			ghost["cell"] = GHOST_STARTS[_ghosts.find(ghost)]
			ghost["from"] = ghost["cell"]
			ghost["t"] = 0.0
			ghost["dir"] = Vector2i.ZERO
			_update_labels()
			continue
		_lives -= 1
		if _lives <= 0:
			_finish(State.OVER)
		else:
			_place_all()
			_state = State.PLAYING
			_update_labels()
		return


func _finish(state: State) -> void:
	_state = state
	if _score > _best:
		_best = _score
		_save_best(_best)
	_update_labels()
	_board.queue_redraw()


func _update_labels() -> void:
	_score_label.text = tr("Điểm %d · Kỷ lục %d · Mạng %d") % [_score, _best, maxi(_lives, 0)]
	match _state:
		State.READY:
			_status_label.text = tr("Dùng phím mũi tên hoặc W A S D để đi.")
			_button.text = tr("Bắt đầu")
			_button.visible = true
		State.PLAYING:
			_status_label.text = tr("Ăn hạt lớn ở bốn góc để đuổi ngược lại lũ ma.") \
				if _fright_left <= 0.0 else tr("Lũ ma đang sợ — đuổi đi!")
			_button.visible = false
		State.WON:
			_status_label.text = tr("Sạch bàn! Bạn thắng ván này.")
			_button.text = tr("Chơi lại")
			_button.visible = true
		_:
			_status_label.text = tr("Hết mạng rồi.")
			_button.text = tr("Chơi lại")
			_button.visible = true


func _is_wall(cell: Vector2i) -> bool:
	if cell.y < 0 or cell.y >= MAZE.size():
		return true
	if cell.x < 0 or cell.x >= MAZE[cell.y].length():
		return true
	return MAZE[cell.y][cell.x] == "#"


# --- Vẽ -------------------------------------------------------------------

func _draw_board() -> void:
	for y in MAZE.size():
		for x in MAZE[y].length():
			var cell := Vector2i(x, y)
			var rect := Rect2(Vector2(cell) * CELL, Vector2(CELL, CELL))
			if _is_wall(cell):
				_board.draw_rect(rect.grow(-1.0), WALL)
				_board.draw_rect(rect.grow(-1.0), WALL_EDGE, false, 1.0)
			elif _pellets.has(cell):
				_board.draw_circle(rect.get_center(), CELL * 0.09, PELLET)
			elif _powers.has(cell):
				# Hạt lớn nhấp nháy để không lẫn với hạt thường.
				var beat := 0.65 + 0.35 * sin(float(Time.get_ticks_msec()) * 0.006)
				_board.draw_circle(rect.get_center(), CELL * 0.24 * beat, POWER)

	for i in _ghosts.size():
		_draw_ghost(_ghosts[i], GHOST_COLORS[i % GHOST_COLORS.size()])
	_draw_player()


func _spot(unit: Dictionary) -> Vector2:
	var from := Vector2(unit["from"] as Vector2i)
	var to := Vector2(unit["cell"] as Vector2i)
	return (from.lerp(to, float(unit["t"])) + Vector2(0.5, 0.5)) * CELL


func _draw_player() -> void:
	var centre := _spot(_player)
	var radius := CELL * 0.42
	if _state == State.OVER:
		_board.draw_circle(centre, radius, PLAYER_COLOR.darkened(0.5))
		return

	# Miệng há theo hướng đang đi, nhịp nhai lấy theo phần đã đi được của ô.
	var dir: Vector2i = _player["dir"]
	var facing := Vector2(dir) if dir != Vector2i.ZERO else Vector2.LEFT
	var mouth := 0.18 + 0.45 * absf(sin(float(_player["t"]) * PI))
	var base := facing.angle()
	var fan := PackedVector2Array([centre])
	for i in 17:
		var turn := lerpf(base + mouth, base + TAU - mouth, float(i) / 16.0)
		fan.append(centre + Vector2(cos(turn), sin(turn)) * radius)
	_board.draw_colored_polygon(fan, PLAYER_COLOR)


func _draw_ghost(ghost: Dictionary, color: Color) -> void:
	var centre := _spot(ghost)
	var radius := CELL * 0.4
	var ink := FRIGHT_COLOR if _fright_left > 0.0 else color
	# Lúc sắp hết sợ thì nhấp nháy báo trước.
	if _fright_left > 0.0 and _fright_left < 2.0 and int(_fright_left * 6.0) % 2 == 0:
		ink = Color.WHITE

	# Thân: nửa trên tròn, nửa dưới là thân vuông có gấu răng cưa.
	_board.draw_circle(centre - Vector2(0.0, radius * 0.15), radius, ink)
	_board.draw_rect(Rect2(centre.x - radius, centre.y - radius * 0.15,
		radius * 2.0, radius * 0.95), ink)
	for i in 3:
		var tip := centre + Vector2(-radius + radius * (0.66 * float(i) + 0.33), radius * 0.8)
		_board.draw_colored_polygon(PackedVector2Array([
			tip + Vector2(-radius * 0.33, 0.0),
			tip + Vector2(radius * 0.33, 0.0),
			tip + Vector2(0.0, radius * 0.42),
		]), ink)

	var eye := radius * 0.26
	for side in [-1.0, 1.0]:
		var at := centre + Vector2(side * radius * 0.36, -radius * 0.25)
		_board.draw_circle(at, eye, Color.WHITE)
		_board.draw_circle(at + Vector2(ghost["dir"] as Vector2i) * eye * 0.45,
			eye * 0.5, Color("#1b1f2a"))


# --- Kỷ lục ---------------------------------------------------------------

func _load_best() -> int:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	return int(config.get_value("phone", "arcade_best", 0))


func _save_best(value: int) -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value("phone", "arcade_best", value)
	config.save(SETTINGS_PATH)
