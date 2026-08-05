class_name VitalBars
extends Control

## Hai thanh thuộc tính của nhân vật mình đang cầm: đói và khát.
##
## Mỗi thanh chạy từ 0 tới 100 điểm, chia thành 10 ô vuông nên mỗi ô là 10
## điểm; ô cuối cùng có thể đầy dở. Cả hai bắt đầu ván ở 0 và mỗi ô đi bộ trên
## bản đồ đẩy cả hai lên chừng 13-22 điểm.
##
## Trên thanh đói, phần nằm dưới mức khát hiện tại được vẽ mờ đi: đó là sàn mà
## ăn uống không hạ xuống dưới được chừng nào chưa uống nước. Đây là thông tin
## của riêng người chơi cục bộ, thanh của người khác không hiện ở đâu cả.

const HUNGER_COLOR := Color("#e0a34f")
const THIRST_COLOR := Color("#5bc0eb")

## Ô chưa đầy và ô nằm dưới sàn của thanh đói.
const EMPTY_COLOR := Color("#282a31")
const FLOOR_COLOR := Color("#6b542c")

## Màu chữ nhãn, đổi sang màu cảnh báo khi thanh chạm đỉnh.
const LABEL_COLOR := Color("#9aa0aa")
const CRITICAL_COLOR := Color("#e0574f")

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

var player: Player


func setup(player_: Player) -> void:
	player = player_
	custom_minimum_size = Vector2(0.0, ROW_HEIGHT * 2.0 + ROW_GAP)
	mouse_filter = Control.MOUSE_FILTER_PASS
	refresh()


## Đọc lại số liệu từ nhân vật. Gọi sau mỗi lần thế giới đổi.
func refresh() -> void:
	_refresh_tooltip()
	queue_redraw()


func _refresh_tooltip() -> void:
	if player == null:
		return
	tooltip_text = "%s\n\n%s" % [
		tr("Đói %d/%d — không hạ xuống dưới mức khát hiện tại (%d) được.")
			% [player.hunger, Player.VITAL_MAX, player.hunger_floor()],
		tr("Khát %d/%d — hạ mức khát thì thanh đói mới hạ theo được.")
			% [player.thirst, Player.VITAL_MAX],
	]


func _draw() -> void:
	if player == null:
		return
	_draw_row(0.0, "meal", tr("Đói"), player.hunger, player.hunger_floor(), HUNGER_COLOR)
	_draw_row(ROW_HEIGHT + ROW_GAP, "drop", tr("Khát"), player.thirst, 0, THIRST_COLOR)


## Một hàng: biểu tượng, nhãn, thanh ô vuông, rồi số. `floor_value` là phần
## đầu thanh không hạ xuống được, vẽ mờ để phân biệt với phần hạ được.
func _draw_row(y: float, icon: String, label: String, value: int, floor_value: int,
		color: Color) -> void:
	var font := get_theme_default_font()
	var critical := value >= Player.VITAL_MAX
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
	var step := (bar_width + SEGMENT_GAP) / float(SEGMENTS)
	var per_cell := float(Player.VITAL_MAX) / float(SEGMENTS)
	for i in SEGMENTS:
		var cell := Rect2(bar_x + float(i) * step, bar_top, step - SEGMENT_GAP, BAR_HEIGHT)
		var low := float(i) * per_cell
		draw_rect(cell, EMPTY_COLOR)
		# Phần sàn trước, rồi phần hạ được vẽ tiếp ngay sau nó.
		_fill_span(cell, low, per_cell, 0.0, float(floor_value), FLOOR_COLOR)
		_fill_span(cell, low, per_cell, float(floor_value), float(value), color)

	draw_string(font, Vector2(size.x - VALUE_WIDTH, baseline),
		"%d/%d" % [value, Player.VITAL_MAX],
		HORIZONTAL_ALIGNMENT_RIGHT, VALUE_WIDTH, FONT_SIZE, label_color)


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
