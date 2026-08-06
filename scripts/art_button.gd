class_name ArtButton
extends Button

## Nút là một tấm ảnh vẽ tay, không nền không viền.
##
## Rê chuột vào thì đổi hẳn sang tấm "chạm tay" của chính nó — tấm ảnh tự nói
## rằng nó đang được chỉ tới, khỏi cần tô sáng hay đổi màu.
##
## Bề ngang của nút bốc theo tỉ lệ tấm ảnh thường, và tấm "chạm tay" cũng được
## vẽ vừa đúng trong khung đó: hai tấm không cùng tỉ lệ nên nếu để nút co giãn
## theo tấm đang vẽ thì cả hàng biểu tượng sẽ giật mỗi lần chuột lướt qua.
var art: String = ""
var art_touch: String = ""


## Dựng một nút cao `height`, bề ngang tự tính cho khớp tỉ lệ tấm ảnh.
static func make(art_: String, touch: String, height: float, tooltip: String) -> ArtButton:
	var button := ArtButton.new()
	button.art = art_
	button.art_touch = touch
	button.tooltip_text = tooltip
	button.flat = true
	button.custom_minimum_size = Vector2(height * Sticker.aspect(art_), height)
	return button


func _ready() -> void:
	# Chính tấm ảnh đã nói rằng nút đang được chỉ tới, nên bỏ luôn cái khung
	# viền mà chủ đề vẽ quanh nút đang có tiêu điểm.
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func _draw() -> void:
	var lit := is_hovered() or has_focus()
	Sticker.draw_on(self, art_touch if lit and not art_touch.is_empty() else art,
		Rect2(Vector2.ZERO, size))
