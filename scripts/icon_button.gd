class_name IconButton
extends Button

## Nút chỉ có biểu tượng. Ý nghĩa nằm trong chú thích hiện ra khi rê chuột và
## giữ yên một chút, nhờ vậy bảng điều khiển không bị chữ lấp kín.

const NORMAL := Color("#c8ccd4")
const HOVER := Color("#f0c674")
const DISABLED := Color("#5a5d66")

var glyph: String = ""

## Cỡ mặc định của nút biểu tượng.
static func make(glyph_name: String, tooltip: String, side: float = 40.0) -> IconButton:
	var button := IconButton.new()
	button.glyph = glyph_name
	button.tooltip_text = I18n.text(tooltip)
	button.custom_minimum_size = Vector2(side, side)
	return button


func _ready() -> void:
	# Vẽ lại khi đổi trạng thái để biểu tượng đổi màu theo nút.
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func _draw() -> void:
	var color := NORMAL
	if disabled:
		color = DISABLED
	elif is_hovered():
		color = HOVER
	# Chừa lề để biểu tượng không dính viền nút.
	Glyph.draw_glyph(self, glyph, Rect2(Vector2.ZERO, size).grow(-size.y * 0.2), color)
