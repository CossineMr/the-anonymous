class_name HexButton
extends Button

## Nút hình mũi tên/lục giác cho menu chính: biểu tượng kèm chữ.
##
## Cùng lối với IconButton: vẽ tay trong _draw() và vẽ lại khi đổi trạng thái,
## nhưng bỏ hẳn StyleBox mặc định để nút hoà vào ảnh nền thay vì đè lên nó.
## Chữ cũng phải tự vẽ: phần chữ sẵn có của Button bị nền lục giác trong
## _draw() phủ mất, nên `label` được dùng thay cho `text`.

## Nền tối mờ chứ không sáng như bản phác: dải trời ngay sau hàng nút gần như
## trắng, nút sáng đặt lên đó thì biến mất.
const FILL_NORMAL := Color(0.05, 0.08, 0.14, 0.46)
const FILL_HOVER := Color(0.09, 0.15, 0.25, 0.66)
const FILL_PRESSED := Color(0.02, 0.04, 0.08, 0.76)
const FILL_DISABLED := Color(0.05, 0.08, 0.14, 0.24)
const SHADOW := Color(0.0, 0.0, 0.0, 0.22)
const BORDER := Color(1.0, 1.0, 1.0, 0.5)
const BORDER_DISABLED := Color(1.0, 1.0, 1.0, 0.18)
const LABEL := Color(0.94, 0.95, 0.97, 1.0)
const LABEL_DISABLED := Color(0.94, 0.95, 0.97, 0.35)
const LABEL_SIZE := 18
## Khoảng hở giữa biểu tượng và chữ.
const LABEL_GAP := 14.0

## Đặt được từ cảnh: tên biểu tượng trong Glyph.
@export var glyph: String = "":
	set(value):
		glyph = value
		if is_inside_tree():
			queue_redraw()

## Chữ cạnh biểu tượng. Để trống thì biểu tượng nằm giữa nút như trước.
@export var label: String = "":
	set(value):
		label = value
		if is_inside_tree():
			queue_redraw()


## Cỡ mặc định lấy theo bản phác menu.
static func make(glyph_name: String, label_text: String, tooltip: String,
		button_size: Vector2 = Vector2(250, 56)) -> HexButton:
	var button := HexButton.new()
	button.glyph = glyph_name
	button.label = label_text
	button.tooltip_text = tooltip
	button.custom_minimum_size = button_size
	button.focus_mode = Control.FOCUS_ALL
	return button


func _ready() -> void:
	# Xoá nền mặc định của Button: toàn bộ hình dạng do _draw() lo.
	var empty := StyleBoxEmpty.new()
	for slot in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(slot, empty)

	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)


## Chữ do _draw() vẽ tay nên Godot không tự dịch lại được như `text` thường:
## phải tự vẽ lại khi đổi ngôn ngữ.
func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		queue_redraw()


## Vùng bấm bám đúng hình lục giác, nếu không hai góc chéo rỗng vẫn ăn click.
func _has_point(point: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(point, _shape())


func _draw() -> void:
	var shape := _shape()

	# Bóng đổ tách nút khỏi nền ảnh, nếu không mép nút chìm vào toà nhà.
	var shadow := PackedVector2Array()
	for point in shape:
		shadow.append(point + Vector2(0.0, 2.0))
	draw_colored_polygon(shadow, SHADOW)

	var fill := FILL_NORMAL
	if disabled:
		fill = FILL_DISABLED
	elif is_pressed():
		fill = FILL_PRESSED
	elif is_hovered() or has_focus():
		fill = FILL_HOVER
	draw_colored_polygon(shape, fill)

	# draw_polyline không tự khép kín nên phải lặp lại điểm đầu.
	var outline := shape.duplicate()
	outline.append(shape[0])
	draw_polyline(outline, BORDER_DISABLED if disabled else BORDER, 1.5, true)

	var box := _icon_rect()
	var ink := Color(1.0, 1.0, 1.0, 0.35 if disabled else 1.0)
	Glyph.draw_glyph(self, glyph, box, ink)

	if label.is_empty():
		return

	var font := get_theme_font("font")
	# draw_string nhận toạ độ đường chân chữ, không phải mép trên.
	var baseline := (size.y + font.get_ascent(LABEL_SIZE) - font.get_descent(LABEL_SIZE)) * 0.5
	var left := box.end.x + LABEL_GAP
	draw_string(font, Vector2(left, baseline), atr(label), HORIZONTAL_ALIGNMENT_LEFT,
		size.x - left - size.y * 0.5, LABEL_SIZE, LABEL_DISABLED if disabled else LABEL)


## Khung biểu tượng: có chữ thì biểu tượng lùi hẳn về cột trái cố định, nhờ vậy
## chữ của cả hàng nút bắt đầu thẳng một mạch dù dài ngắn khác nhau.
func _icon_rect() -> Rect2:
	var side := size.y * (0.62 if label.is_empty() else 0.5)
	# Cột trái đặt đúng chỗ mép vát kết thúc, chữ mới không đè lên viền.
	var left := (size.x - side) * 0.5 if label.is_empty() else size.y * 0.5
	return Rect2(Vector2(left, (size.y - side) * 0.5), Vector2(side, side))


## Lục giác kéo dài: hai đầu vát nhọn, thân là hình chữ nhật.
func _shape() -> PackedVector2Array:
	var notch := size.y * 0.5
	var mid := size.y * 0.5
	return PackedVector2Array([
		Vector2(notch, 0.0),
		Vector2(size.x - notch, 0.0),
		Vector2(size.x, mid),
		Vector2(size.x - notch, size.y),
		Vector2(notch, size.y),
		Vector2(0.0, mid),
	])
