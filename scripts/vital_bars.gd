class_name VitalBars
extends Control

## Hai thanh thuộc tính của nhân vật mình đang cầm: đói và khát.
##
## Mỗi thanh là 10 ô vuông, đầy dần từ trái sang phải — càng nhiều ô sáng thì
## càng đói hoặc càng khát. Cả hai bắt đầu ván ở 0 và mỗi ô đi qua trên bản đồ
## đẩy cả hai lên 1 điểm.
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
const LABEL_WIDTH := 40.0
const VALUE_WIDTH := 40.0
const FONT_SIZE := 12

const BAR_HEIGHT := 11.0
const SEGMENT_GAP := 3.0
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
	var step := (bar_width + SEGMENT_GAP) / float(Player.VITAL_MAX)
	for i in Player.VITAL_MAX:
		var cell := Rect2(bar_x + float(i) * step, bar_top, step - SEGMENT_GAP, BAR_HEIGHT)
		var fill := EMPTY_COLOR
		if i < floor_value:
			fill = FLOOR_COLOR
		elif i < value:
			fill = color
		draw_rect(cell, fill)

	draw_string(font, Vector2(size.x - VALUE_WIDTH, baseline),
		"%d/%d" % [value, Player.VITAL_MAX],
		HORIZONTAL_ALIGNMENT_RIGHT, VALUE_WIDTH, FONT_SIZE, label_color)
