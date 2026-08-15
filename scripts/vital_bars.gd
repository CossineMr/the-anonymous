class_name VitalBars
extends Control

## Ba thuộc tính của nhân vật mình đang cầm: điểm mạng, đói và khát.
##
## Hàng trên cùng là ba trái tim. Mỗi trái tim đáng 100 điểm mạng nên nó vơi đi
## theo từng phần chứ không tắt phụt: mất 25% là khuyết một góc, mất 50% là còn
## nửa hình. Trái tim nằm trên hai thanh kia vì nó là thứ hết trước tiên thì
## người chơi hết đường.
##
## Mỗi thanh đói khát chạy từ 0 tới 100 điểm, chia thành 10 ô vuông nên mỗi ô là
## 10 điểm; ô cuối cùng có thể đầy dở. Cả hai bắt đầu ván ở 0 và mỗi ô đi bộ trên
## bản đồ đẩy cả hai lên chừng 13-22 điểm.
##
## Trên thanh đói, phần nằm dưới mức khát hiện tại được vẽ mờ đi: đó là sàn mà
## ăn uống không hạ xuống dưới được chừng nào chưa uống nước. Đây là thông tin
## của riêng người chơi cục bộ, thanh của người khác không hiện ở đâu cả.
##
## Số liệu đổi thì thanh không nhảy cái rụp mà trôi dần tới mức mới, con số bên
## phải cũng đếm theo. Ăn một suất cơm là thấy thanh đói tụt xuống ngay trước
## mắt — không có nhịp ấy thì miếng ăn chỉ là một con số vừa đổi lúc nào không
## hay. Hàng trái tim cũng vơi theo đúng nhịp ấy.

const HUNGER_COLOR := Color("#e0a34f")
const THIRST_COLOR := Color("#5bc0eb")
const LIFE_COLOR := Color("#e0574f")

## Phần trái tim đã mất: vẫn thấy hình trái tim ở đó, chỉ là rỗng.
const LIFE_EMPTY_COLOR := Color("#3a2a2c")

## Ô chưa đầy và ô nằm dưới sàn của thanh đói.
const EMPTY_COLOR := Color("#282a31")
const FLOOR_COLOR := Color("#6b542c")

## Màu chữ nhãn, đổi sang màu cảnh báo khi thanh chạm đỉnh.
const LABEL_COLOR := Color("#9aa0aa")
const CRITICAL_COLOR := Color("#e0574f")

## Ngưỡng cảnh báo bắt đầu nháy đỏ nhạt cho thanh đói và thanh khát (> 75 điểm).
const VITAL_ALERT_THRESHOLD := 75

## Thời gian nháy đỏ nhạt viền khi mất tim (3 giây).
const HEART_BLINK_DURATION := 3.0

## Tốc độ nhịp nháy viền đỏ nhạt.
const BLINK_SPEED := 0.008

const ICON_SIZE := 15.0
const ICON_GAP := 6.0
## Đủ chỗ cho nhãn dài nhất của cả hai ngôn ngữ ("Hunger") và cho "100/100".
const LABEL_WIDTH := 52.0
const VALUE_WIDTH := 52.0
const FONT_SIZE := 12

const BAR_HEIGHT := 11.0
const SEGMENT_GAP := 3.0

## Số ô vuông chia đều thang điểm. Thang 100 điểm chia 10 ô nên mỗi ô 10 điểm.
const SEGMENTS := 10
const ROW_HEIGHT := 16.0
const ROW_GAP := 6.0

## Một trái tim vẽ to hơn ô vuông của thanh: nó là hình duy nhất trên bảng này
## mà người chơi phải liếc một cái là đếm được.
const HEART_SIZE := 15.0
const HEART_GAP := 4.0

## Thanh trôi từ mức cũ tới mức mới trong đúng chừng này giây, dù chênh nhau ít
## hay nhiều. Đủ chậm để mắt bắt được, đủ nhanh để không phải ngồi chờ.
const EASE_SECONDS := 0.45

## Độ cong của nhịp trôi: thanh lao đi ngay khi vừa ăn rồi ghìm lại lúc sắp tới
## mức mới, thay vì chạy đều đều như một cái đồng hồ.
const EASE_CURVE := 3.0

var player: Player

## Mức đang vẽ trên màn hình. Nó đuổi theo số liệu thật của nhân vật chứ không
## phải lúc nào cũng bằng, và chính khoảng đuổi ấy là hoạt ảnh.
var _shown_hunger: float = 0.0
var _shown_thirst: float = 0.0
var _shown_life: float = 0.0

## Mức lúc nhịp trôi này bắt đầu, và nó đã chạy được bao lâu.
var _from_hunger: float = 0.0
var _from_thirst: float = 0.0
var _from_life: float = 0.0
var _elapsed: float = 0.0

## Điểm mạng ở lần làm mới trước để phát hiện mỗi khi bị mất tim / trừ mạng.
var _last_life: int = Player.LIFE_MAX

## Thời gian còn lại của hiệu ứng nháy đỏ nhạt viền sau khi mất tim (tính bằng giây).
var _heart_blink_timer: float = 0.0


func setup(player_: Player) -> void:
	player = player_
	custom_minimum_size = Vector2(0.0, ROW_HEIGHT * 3.0 + ROW_GAP * 2.0)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_shown_hunger = float(player_.hunger) if player_ != null else 0.0
	_shown_thirst = float(player_.thirst) if player_ != null else 0.0
	_shown_life = float(player_.life) if player_ != null else float(Player.LIFE_MAX)
	_from_hunger = _shown_hunger
	_from_thirst = _shown_thirst
	_from_life = _shown_life
	_last_life = player_.life if player_ != null else Player.LIFE_MAX
	_heart_blink_timer = 0.0
	_elapsed = EASE_SECONDS
	set_process(_should_process())
	refresh()


func _should_process() -> bool:
	if player == null:
		return false
	var easing := _elapsed < EASE_SECONDS
	var hunger_alert := player.hunger > VITAL_ALERT_THRESHOLD or _shown_hunger > float(VITAL_ALERT_THRESHOLD)
	var thirst_alert := player.thirst > VITAL_ALERT_THRESHOLD or _shown_thirst > float(VITAL_ALERT_THRESHOLD)
	var heart_alert := _heart_blink_timer > 0.0
	return easing or hunger_alert or thirst_alert or heart_alert


## Đọc lại số liệu từ nhân vật. Gọi sau mỗi lần thế giới đổi.
##
## Số liệu có đổi thì mở một nhịp trôi mới, đi từ đúng chỗ thanh đang nằm — đổi
## mức giữa chừng một nhịp cũ cũng không làm thanh giật về đâu cả.
func refresh() -> void:
	_refresh_tooltip()
	if player != null:
		if player.life < _last_life:
			_heart_blink_timer = HEART_BLINK_DURATION
		_last_life = player.life
		if (not is_equal_approx(_shown_hunger, float(player.hunger))
				or not is_equal_approx(_shown_thirst, float(player.thirst))
				or not is_equal_approx(_shown_life, float(player.life))):
			_from_hunger = _shown_hunger
			_from_thirst = _shown_thirst
			_from_life = _shown_life
			_elapsed = 0.0
	if _should_process():
		set_process(true)
	queue_redraw()


## Kéo mức đang vẽ về phía mức thật và cập nhật nhịp nháy cảnh báo.
func _process(delta: float) -> void:
	if player == null:
		set_process(false)
		return
	if _elapsed < EASE_SECONDS:
		_elapsed += delta
		var t := clampf(_elapsed / EASE_SECONDS, 0.0, 1.0)
		var eased := 1.0 - pow(1.0 - t, EASE_CURVE)
		_shown_hunger = lerpf(_from_hunger, float(player.hunger), eased)
		_shown_thirst = lerpf(_from_thirst, float(player.thirst), eased)
		_shown_life = lerpf(_from_life, float(player.life), eased)
		if t >= 1.0:
			_shown_hunger = float(player.hunger)
			_shown_thirst = float(player.thirst)
			_shown_life = float(player.life)
	if _heart_blink_timer > 0.0:
		_heart_blink_timer = maxf(_heart_blink_timer - delta, 0.0)
	if not _should_process():
		set_process(false)
	queue_redraw()


func _refresh_tooltip() -> void:
	if player == null:
		return
	tooltip_text = "%s\n\n%s\n\n%s" % [
		tr("Mạng %d/%d — mỗi trái tim đáng %d điểm, mất hết là hết.")
			% [player.life, Player.LIFE_MAX, Player.HEART],
		tr("Đói %d/%d — không hạ xuống dưới mức khát hiện tại (%d) được.")
			% [player.hunger, player.vital_limit, player.hunger_floor()],
		tr("Khát %d/%d — hạ mức khát thì thanh đói mới hạ theo được.")
			% [player.thirst, player.vital_limit],
	]


func _draw() -> void:
	if player == null:
		return
	_draw_hearts(0.0)
	# Sàn của thanh đói chính là mức khát, nên nó trôi theo cùng một nhịp: uống
	# nước thì thấy phần mờ lùi xuống trước, phần ăn được mới nới ra theo sau.
	_draw_row(ROW_HEIGHT + ROW_GAP, "meal", tr("Đói"), _shown_hunger, _shown_thirst,
		HUNGER_COLOR)
	_draw_row((ROW_HEIGHT + ROW_GAP) * 2.0, "drop", tr("Khát"), _shown_thirst, 0.0,
		THIRST_COLOR)


## Hàng điểm mạng: một trái tim rỗng cho mỗi trái tim của thang, rồi tô đè phần
## còn lại lên trên. Trái tim đang vơi dở hiện đúng phần còn sống của nó, nên
## mất 25% là thấy khuyết một góc chứ không phải chờ tới lúc mất trọn mới đổi.
func _draw_hearts(y: float) -> void:
	var font := get_theme_default_font()
	var left := maxf(_shown_life, 0.0)
	# Chỉ còn chưa tới nửa trái tim cuối thì nhãn đổi màu, y như hai thanh kia
	# chạm đỉnh: đây là lúc một cú nữa là hết ván.
	var label_color := CRITICAL_COLOR if left <= float(Player.HEART) * 0.5 else LABEL_COLOR

	var icon_top := y + (ROW_HEIGHT - ICON_SIZE) * 0.5
	Glyph.draw_glyph(self, "medical", Rect2(0.0, icon_top, ICON_SIZE, ICON_SIZE), label_color)

	var label_x := ICON_SIZE + ICON_GAP
	var baseline := y + ROW_HEIGHT * 0.5 + float(FONT_SIZE) * 0.36
	draw_string(font, Vector2(label_x, baseline), tr("Mạng"),
		HORIZONTAL_ALIGNMENT_LEFT, LABEL_WIDTH, FONT_SIZE, label_color)

	var heart_x := label_x + LABEL_WIDTH
	var heart_top := y + (ROW_HEIGHT - HEART_SIZE) * 0.5
	var heart_total_width := float(Player.HEARTS) * (HEART_SIZE + HEART_GAP) - HEART_GAP
	if _heart_blink_timer > 0.0:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * BLINK_SPEED)
		var blink_rect := Rect2(heart_x - 3.0, heart_top - 2.0, heart_total_width + 6.0, HEART_SIZE + 4.0)
		_draw_blink_box(blink_rect, pulse, 3)

	for i in Player.HEARTS:
		var box := Rect2(heart_x + float(i) * (HEART_SIZE + HEART_GAP), heart_top,
			HEART_SIZE, HEART_SIZE)
		var fill := clampf((left - float(i * Player.HEART)) / float(Player.HEART), 0.0, 1.0)
		_draw_heart(box, fill)

	draw_string(font, Vector2(size.x - VALUE_WIDTH, baseline),
		"%d/%d" % [roundi(left), Player.LIFE_MAX],
		HORIZONTAL_ALIGNMENT_RIGHT, VALUE_WIDTH, FONT_SIZE, label_color)


## Một trái tim đầy `fill` phần, từ 0.0 tới 1.0. Hình rỗng vẽ trước để chỗ đã mất
## vẫn còn dấu vết, rồi phần còn sống được cắt từ chính hình ấy và tô đè lên —
## nhờ vậy mép của phần còn lại luôn ôm đúng đường viền trái tim.
func _draw_heart(box: Rect2, fill: float) -> void:
	var shape: PackedVector2Array = []
	for point: Vector2 in Glyph.heart_points():
		shape.append(box.position + point * box.size)
	draw_colored_polygon(shape, LIFE_EMPTY_COLOR)
	if fill <= 0.0:
		return
	if fill >= 1.0:
		draw_colored_polygon(shape, LIFE_COLOR)
		return

	var cut := PackedVector2Array([
		box.position,
		box.position + Vector2(box.size.x * fill, 0.0),
		box.position + Vector2(box.size.x * fill, box.size.y),
		box.position + Vector2(0.0, box.size.y),
	])
	for piece: PackedVector2Array in Geometry2D.intersect_polygons(shape, cut):
		draw_colored_polygon(piece, LIFE_COLOR)


## Một hàng: biểu tượng, nhãn, thanh ô vuông, rồi số. `floor_value` là phần
## đầu thanh không hạ xuống được, vẽ mờ để phân biệt với phần hạ được.
func _draw_row(y: float, icon: String, label: String, value: float, floor_value: float,
		color: Color) -> void:
	var font := get_theme_default_font()
	var shown := roundi(value)
	var critical := shown >= player.vital_limit
	var label_color := CRITICAL_COLOR if critical else LABEL_COLOR

	var icon_top := y + (ROW_HEIGHT - ICON_SIZE) * 0.5
	Glyph.draw_glyph(self, icon, Rect2(0.0, icon_top, ICON_SIZE, ICON_SIZE), label_color)

	var label_x := ICON_SIZE + ICON_GAP
	var baseline := y + ROW_HEIGHT * 0.5 + float(FONT_SIZE) * 0.36
	draw_string(font, Vector2(label_x, baseline), label,
		HORIZONTAL_ALIGNMENT_LEFT, LABEL_WIDTH, FONT_SIZE, label_color)

	var bar_x := label_x + LABEL_WIDTH
	var bar_width := maxf(size.x - VALUE_WIDTH - bar_x, 20.0)
	var bar_top := y + (ROW_HEIGHT - BAR_HEIGHT) * 0.5

	if shown > VITAL_ALERT_THRESHOLD:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * BLINK_SPEED)
		var blink_rect := Rect2(bar_x - 3.0, bar_top - 2.0, bar_width + 5.0, BAR_HEIGHT + 4.0)
		_draw_blink_box(blink_rect, pulse, 3)

	var step := (bar_width + SEGMENT_GAP) / float(SEGMENTS)
	var per_cell := float(player.vital_limit) / float(SEGMENTS)
	for i in SEGMENTS:
		var cell := Rect2(bar_x + float(i) * step, bar_top, step - SEGMENT_GAP, BAR_HEIGHT)
		var low := float(i) * per_cell
		draw_rect(cell, EMPTY_COLOR)
		# Phần sàn trước, rồi phần hạ được vẽ tiếp ngay sau nó.
		_fill_span(cell, low, per_cell, 0.0, floor_value, FLOOR_COLOR)
		_fill_span(cell, low, per_cell, floor_value, value, color)

	draw_string(font, Vector2(size.x - VALUE_WIDTH, baseline),
		"%d/%d" % [shown, player.vital_limit],
		HORIZONTAL_ALIGNMENT_RIGHT, VALUE_WIDTH, FONT_SIZE, label_color)


## Vẽ viền nháy đỏ nhạt bo góc và ánh nền nhẹ cảnh báo
func _draw_blink_box(rect: Rect2, pulse: float, radius: int = 3) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.95, 0.25, 0.25, 0.04 + 0.08 * pulse)
	box.border_color = Color(0.95, 0.35, 0.35, 0.30 + 0.60 * pulse)
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.draw(get_canvas_item(), rect)


## Tô khoảng điểm `from`..`to` vào một ô vuông đại diện cho khoảng
## `low`..`low + per_cell`. Đoạn nào không rơi vào ô này thì bị cắt bỏ, nên ô
## cuối cùng của một thanh dở dang chỉ đầy một phần.
func _fill_span(cell: Rect2, low: float, per_cell: float, from: float, to: float,
		color: Color) -> void:
	var start := clampf((from - low) / per_cell, 0.0, 1.0)
	var finish := clampf((to - low) / per_cell, 0.0, 1.0)
	if finish <= start:
		return
	draw_rect(Rect2(
		cell.position.x + cell.size.x * start, cell.position.y,
		cell.size.x * (finish - start), cell.size.y), color)
