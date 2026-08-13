class_name PhoneAppIcon
extends Button

## Một biểu tượng ứng dụng trên màn hình chính: ô vuông bo góc màu riêng, giữa ô
## là hình vẽ của ứng dụng. Sáng lên khi rê chuột để biết là bấm được.

const SIDE := 64.0

## Hình vẽ nằm trên nền màu nên phải là mực tối, không phải mực sáng như những
## nút khác trong game.
const INK := Color("#14161b")


@export var glyph: String = ""

## Ứng dụng có hình vẽ tay riêng thì dùng hình đó thay cho nét vẽ vector, và
## hình giữ nguyên màu của nó chứ không nhuộm lại thành mực tối.
@export var art: String = ""
@export var tint: Color = Color.WHITE

## Khoảng đệm quanh ảnh vẽ trong ô. Nền của ô vẫn do `tint` phủ kín, nên một ảnh
## có nền riêng như bubble.png có thể thu nhỏ mà không làm lộ nền trắng phía sau.
@export var art_inset: float = 0.14

## Số việc đang chờ trong ứng dụng này, vẽ thành chấm báo ở góc biểu tượng. 0 là
## không có gì mới, không vẽ gì cả.
var waiting: int = 0:
	set(value):
		if waiting == value:
			return
		waiting = value
		queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(SIDE, SIDE)
	flat = true


func _ready() -> void:
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func _draw() -> void:
	var lit := is_hovered() or has_focus()
	var style := StyleBoxFlat.new()
	style.bg_color = tint.lightened(0.18) if lit else tint
	style.set_corner_radius_all(16)
	if lit:
		style.border_color = Color(1.0, 1.0, 1.0, 0.55)
		style.set_border_width_all(2)
	draw_style_box(style, Rect2(Vector2.ZERO, size))
	if art.is_empty():
		Glyph.draw_glyph(self, glyph, Rect2(Vector2.ZERO, size).grow(-size.y * 0.26), INK)
	else:
		Sticker.draw_on(self, art, Rect2(Vector2.ZERO, size).grow(-size.y * art_inset))
	# Chấm báo vẽ sau cùng để nó nằm trên hình của ứng dụng.
	Badge.draw_on(self, Rect2(Vector2.ZERO, size), waiting, get_theme_default_font())
