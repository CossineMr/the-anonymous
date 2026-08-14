class_name EventEllipseLayer
extends Control

## Lớp nền "bong bóng suy nghĩ" xuất hiện trên khung hình cuối của video sự kiện.
## Các tiến trình tách riêng để EventWindow có thể cho từng elip hiện lần lượt.

const LARGE_COLOR := Color(0.075, 0.082, 0.095, 0.86)
const MEDIUM_COLOR := Color(0.16, 0.17, 0.19, 0.82)
const SMALL_COLOR := Color(0.20, 0.21, 0.23, 0.78)

var small_progress := 0.0:
	set(value):
		small_progress = clampf(value, 0.0, 1.0)
		queue_redraw()

var medium_progress := 0.0:
	set(value):
		medium_progress = clampf(value, 0.0, 1.0)
		queue_redraw()

var large_progress := 0.0:
	set(value):
		large_progress = clampf(value, 0.0, 1.0)
		queue_redraw()

var _large_rect := Rect2()
var _medium_rect := Rect2()
var _small_rect := Rect2()
var _content_rect := Rect2()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Đặt ba elip theo khung video và tâm avatar. Elip nhỏ nằm sát avatar, elip vừa
## nối sang elip lớn; vùng trả về nằm gọn trong elip lớn để chứa lời kể và nút.
func layout_for(frame: Rect2, avatar_center: Vector2, avatar_radius: float) -> void:
	var large_size := Vector2(frame.size.x * 0.82, frame.size.y * 0.82)
	_large_rect = Rect2(
		frame.position + Vector2(frame.size.x * 0.035, frame.size.y * 0.035),
		large_size)

	var medium_radii := Vector2(avatar_radius * 0.64, avatar_radius * 0.38)
	var medium_center := avatar_center + Vector2(-avatar_radius * 1.48,
		-avatar_radius * 0.22)
	_medium_rect = Rect2(medium_center - medium_radii, medium_radii * 2.0)

	var small_radii := Vector2(avatar_radius * 0.30, avatar_radius * 0.17)
	var small_center := avatar_center + Vector2(-avatar_radius * 0.76,
		avatar_radius * 0.27)
	_small_rect = Rect2(small_center - small_radii, small_radii * 2.0)

	_content_rect = Rect2(
		_large_rect.position + _large_rect.size * Vector2(0.095, 0.10),
		_large_rect.size * Vector2(0.70, 0.74))
	queue_redraw()


func content_rect() -> Rect2:
	return _content_rect


func reset_reveal() -> void:
	small_progress = 0.0
	medium_progress = 0.0
	large_progress = 0.0


func finish_reveal() -> void:
	small_progress = 1.0
	medium_progress = 1.0
	large_progress = 1.0


func _draw() -> void:
	# Vẽ elip lớn trước để hai elip nối vẫn còn nhìn thấy ở phía trên nó.
	_draw_ellipse(_large_rect, LARGE_COLOR, large_progress)
	_draw_ellipse(_medium_rect, MEDIUM_COLOR, medium_progress)
	_draw_ellipse(_small_rect, SMALL_COLOR, small_progress)


func _draw_ellipse(rect: Rect2, color: Color, progress: float) -> void:
	if progress <= 0.0 or rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var shown_color := color
	shown_color.a *= progress
	draw_set_transform(rect.get_center(), 0.0, rect.size * 0.5 * progress)
	draw_circle(Vector2.ZERO, 1.0, shown_color, true, -1.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
