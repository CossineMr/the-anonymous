class_name EventAvatar
extends Control

## Chân dung lớn dùng trên frame cuối của video biến cố. Game hiện nhận diện
## người chơi bằng màu quân và chữ cái đầu, nên portrait giữ đúng ngôn ngữ hình
## ảnh đó thay vì tự tạo một khuôn mặt không tồn tại trong hồ sơ người chơi.

const SHADOW := Color(0.0, 0.0, 0.0, 0.48)
const GAP := Color("#15171c")
const RING := Color("#f0c674")
const INITIAL := Color("#0e0f12")
const EXCLAMATION_BUBBLE := "res://art/UTILITIES/exclamation_bubble.png"
const BUBBLE_WIDTH_RADIUS := 1.85
const BUBBLE_HEIGHT_RADIUS := 1.27
const BUBBLE_OFFSET := Vector2(0.95, -1.0)

var player: Player
var incident_marker := false
var avatar_diameter := 0.0


func setup(value: Player) -> void:
	player = value
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func has_player() -> bool:
	return player != null


func set_incident_marker(value: bool) -> void:
	incident_marker = value
	queue_redraw()


func set_avatar_diameter(value: float) -> void:
	avatar_diameter = value
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	if player == null:
		return
	if incident_marker:
		_draw_incident_marker()
		return
	var diameter := avatar_diameter if avatar_diameter > 0.0 else minf(size.x, size.y)
	var center := _avatar_center()
	var radius := diameter * 0.43
	draw_circle(center + Vector2(diameter * 0.025, diameter * 0.035), radius * 1.06, SHADOW)
	draw_circle(center, radius * 1.06, GAP)
	draw_circle(center, radius, player.color)
	draw_arc(center, radius * 1.06, 0.0, TAU, 72, RING,
		maxf(3.0, diameter * 0.025), true)

	var font := get_theme_default_font()
	var font_size := maxi(28, int(radius * 0.9))
	var box := Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0)
	var baseline := center.y + font.get_ascent(font_size) * 0.36
	draw_string(font, Vector2(box.position.x, baseline), player.initial(),
		HORIZONTAL_ALIGNMENT_CENTER, box.size.x, font_size, INITIAL)


## Bản thu nhỏ giống hệt quân cờ trên map, kể cả bong bóng dấu chấm than dùng
## chung asset và cùng tỉ lệ/độ lệch với BoardView._draw_event_bubble().
func _draw_incident_marker() -> void:
	var diameter := avatar_diameter if avatar_diameter > 0.0 else minf(size.x, size.y)
	var radius := diameter * 0.43
	# Dùng đúng tâm của portrait sau video. Bong bóng dấu chấm than được phép vẽ
	# ra ngoài Control, nên việc bật/tắt nó không còn làm avatar dịch vị trí.
	var center := _avatar_center()
	draw_circle(center, radius, player.color)
	draw_arc(center, radius, 0.0, TAU, 32, INITIAL, maxf(1.5, radius * 0.055), true)

	var font := get_theme_default_font()
	var font_size := maxi(12, int(radius * 1.1))
	var box := Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0)
	var baseline := center.y + font.get_ascent(font_size) * 0.36
	draw_string(font, Vector2(box.position.x, baseline), player.initial(),
		HORIZONTAL_ALIGNMENT_CENTER, box.size.x, font_size, INITIAL)

	var span := Vector2(radius * BUBBLE_WIDTH_RADIUS, radius * BUBBLE_HEIGHT_RADIUS)
	var bubble_center := center + BUBBLE_OFFSET * radius
	Sticker.draw_on(self, EXCLAMATION_BUBBLE,
		Rect2(bubble_center - span * 0.5, span))


func _avatar_center() -> Vector2:
	return size * 0.5
