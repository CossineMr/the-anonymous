class_name ToggleSwitch
extends CheckButton

## Công tắc bật/tắt tự vẽ cho bảng Cài đặt.
##
## Công tắc mặc định của Godot chỉ là một icon nhỏ, khó thấy trên nền tối và
## không đổi hình khi rê chuột. Icon "on"/"off" bị thay bằng ảnh trong suốt,
## rồi _draw() vẽ tay một công tắc dạng viên thuốc cùng tông màu với các nút
## trong menu (hex_button.gd), kèm hiệu ứng sáng lên khi hover để dễ nhận biết
## là có thể bấm được.

const TRACK_SIZE := Vector2(52.0, 28.0)
const MIN_HEIGHT := 36.0

const TRACK_OFF := Color(1, 1, 1, 0.08)
const TRACK_OFF_HOVER := Color(1, 1, 1, 0.18)
const TRACK_ON := Color(0.937, 0.776, 0.447, 1)
const TRACK_ON_HOVER := Color(1, 0.855, 0.565, 1)
const BORDER_OFF := Color(1, 1, 1, 0.32)
const BORDER_OFF_HOVER := Color(1, 1, 1, 0.6)
const BORDER_ON := Color(0.784, 0.639, 0.353, 1)
const KNOB := Color(0.97, 0.98, 0.99, 1)
const KNOB_SHADOW := Color(0, 0, 0, 0.25)


func _ready() -> void:
	if custom_minimum_size.y < MIN_HEIGHT:
		custom_minimum_size.y = MIN_HEIGHT

	# Icon mặc định quá nhỏ để thấy rõ trạng thái, thay bằng ảnh trong suốt
	# rồi tự vẽ công tắc trong _draw().
	var blank := ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_RGBA8))
	for slot in ["on", "off", "on_disabled", "off_disabled"]:
		add_theme_icon_override(slot, blank)

	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	toggled.connect(func(_pressed: bool) -> void: queue_redraw())


func _draw() -> void:
	var track_rect := _track_rect()
	var on := button_pressed
	var hovered := is_hovered() or has_focus()

	var track_color := TRACK_ON if on else TRACK_OFF
	if hovered:
		track_color = TRACK_ON_HOVER if on else TRACK_OFF_HOVER
	var border_color := BORDER_ON if on else (BORDER_OFF_HOVER if hovered else BORDER_OFF)
	if disabled:
		track_color.a *= 0.45
		border_color.a *= 0.45

	var track_style := StyleBoxFlat.new()
	track_style.bg_color = track_color
	track_style.border_color = border_color
	track_style.set_border_width_all(1)
	track_style.set_corner_radius_all(int(TRACK_SIZE.y * 0.5))
	draw_style_box(track_style, track_rect)

	var padding := 3.0
	var knob_radius := TRACK_SIZE.y * 0.5 - padding
	var knob_y := track_rect.position.y + TRACK_SIZE.y * 0.5
	var knob_x := track_rect.position.x + padding + knob_radius
	if on:
		knob_x = track_rect.end.x - padding - knob_radius

	draw_circle(Vector2(knob_x, knob_y + 1.5), knob_radius, KNOB_SHADOW)
	var knob_color := KNOB
	if disabled:
		knob_color.a *= 0.6
	draw_circle(Vector2(knob_x, knob_y), knob_radius, knob_color)


## Công tắc luôn bám mép phải, giữa hàng theo chiều dọc — chữ có sẵn của
## CheckButton chiếm phần còn lại bên trái.
func _track_rect() -> Rect2:
	var y := (size.y - TRACK_SIZE.y) * 0.5
	var x := size.x - TRACK_SIZE.x
	return Rect2(Vector2(x, y), TRACK_SIZE)
