class_name ArtButton
extends Button

## Nút là một tấm ảnh vẽ tay, không nền không viền.
##
## Ba trạng thái, và không trạng thái nào làm vật trong tranh đổi cỡ:
##   - thường: tấm ảnh thường
##   - con trỏ chỉ vào: đổi sang tấm "chạm tay" của chính nó
##   - đang mở: vẫn tấm chạm tay nhưng sáng lên, để biết cửa sổ của nó đang bật
##
## Hai tấm ảnh không cùng khổ (tấm chạm tay có thêm hoa văn quanh viền nên rộng
## hơn), nên nút đo sẵn một tỉ lệ vẽ chung từ tấm thường rồi vẽ cả hai bằng
## đúng tỉ lệ ấy. Nếu để mỗi tấm tự co cho vừa khung thì đưa chuột vào là cái
## vật trong tranh co bé lại, trông như nút bị thụt xuống.

## Đang mở thì tấm ảnh sáng lên chừng này.
const ACTIVE_TINT := Color(1.35, 1.35, 1.35)

## Nút nào không có tấm chạm tay riêng thì lúc con trỏ chỉ vào chỉ sáng lên chừng
## này — nhạt hơn lúc đang mở, nhưng đủ để biết là bấm được.
const HOVER_TINT := Color(1.18, 1.18, 1.18)

var art: String = ""
var art_touch: String = ""

## Cửa sổ của nút này có đang mở không.
var active: bool = false:
	set(value):
		if active == value:
			return
		active = value
		queue_redraw()

## Tỉ lệ vẽ chung của cả hai tấm.
var _scale: float = 1.0


## Dựng một nút mà tấm ảnh thường cao đúng `height`. Khung nút lấy theo tấm to
## hơn trong hai tấm, để tấm chạm tay có rộng hơn cũng không bị cắt mất viền và
## vùng bấm vẫn phủ trọn hình.
static func make(art_: String, touch: String, height: float, tooltip: String) -> ArtButton:
	var button := ArtButton.new()
	button.art = art_
	button.art_touch = touch
	button.tooltip_text = tooltip
	button.flat = true

	var normal := Sticker.ink(art_)
	var lit := Sticker.ink(touch) if not touch.is_empty() else normal
	button._scale = height / maxf(normal.size.y, 1.0)
	button.custom_minimum_size = Vector2(
		maxf(normal.size.x, lit.size.x), maxf(normal.size.y, lit.size.y)) * button._scale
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
	var lit := active or is_hovered() or has_focus()
	var has_touch := not art_touch.is_empty()
	var tint := Color.WHITE
	if active:
		tint = ACTIVE_TINT
	elif lit and not has_touch:
		# Không có tấm thứ hai để đổi sang, nên tự sáng lên thay cho nó.
		tint = HOVER_TINT
	Sticker.draw_scaled(self, art_touch if lit and has_touch else art,
		Rect2(Vector2.ZERO, size), _scale, tint)
