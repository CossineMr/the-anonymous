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
##
## Nút KHÔNG nhận tiêu điểm. Nút thường của Godot bấm xong là giữ tiêu điểm lại,
## mà bản trước coi "đang có tiêu điểm" cũng là một dạng chạm tay — nên bấm túi đồ
## để đóng cửa sổ xong, tấm ảnh kẹt luôn ở trạng thái chạm tay dù chuột đã rời đi
## từ lâu. Cả thanh biểu tượng này chỉ dùng bằng chuột, và khung viền tiêu điểm
## cũng đã bị xoá đi rồi, nên bỏ hẳn tiêu điểm là gọn nhất.

## Đang mở thì tấm ảnh sáng lên chừng này.
const ACTIVE_TINT := Color(1.35, 1.35, 1.35)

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
	button.focus_mode = Control.FOCUS_NONE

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


## Chỉ hai điều làm tấm ảnh đổi sang bản chạm tay: con trỏ đang chỉ vào nó, hoặc
## cửa sổ của nó đang mở. Tiêu điểm KHÔNG tính — xem chú thích đầu tệp.
func _draw() -> void:
	var lit := active or is_hovered()
	Sticker.draw_scaled(self, art_touch if lit and not art_touch.is_empty() else art,
		Rect2(Vector2.ZERO, size), _scale, ACTIVE_TINT if active else Color.WHITE)
