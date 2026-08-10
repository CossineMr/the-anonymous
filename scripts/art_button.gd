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

## Số việc đang chờ, vẽ thành chấm báo ở góc biểu tượng. 0 là không có gì mới,
## không vẽ gì cả. Còn chờ (>0) thì tấm ảnh tự lắc liên tục để kéo mắt tới; hết
## chờ (đọc hết tin) mới thôi.
var badge_count: int = 0:
	set(value):
		if badge_count == value:
			return
		badge_count = value
		queue_redraw()
		if badge_count > 0:
			_start_shaking()
		else:
			_stop_shaking()

## Tỉ lệ vẽ chung của cả hai tấm.
var _scale: float = 1.0

var _shake_tween: Tween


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


## Khoảng nghỉ giữa hai nhịp lắc, để lắc "liên tục" mà không rung không ngừng
## đến mức khó chịu — vẫn cứ vài giây lại nhắc một lần cho tới khi đọc hết.
const SHAKE_PAUSE := 1.4

## Bắt đầu lắc qua lại từng đợt, lặp mãi cho tới khi _stop_shaking() được gọi
## (tức là badge_count về 0 — chờ gì đó, đọc hết tin thì mới ngừng).
func _start_shaking() -> void:
	pivot_offset = size * 0.5
	if _shake_tween != null and _shake_tween.is_valid():
		return
	_shake_tween = create_tween().set_loops()
	for angle in [-12.0, 12.0, -8.0, 8.0, -4.0, 4.0, 0.0]:
		_shake_tween.tween_property(self, "rotation_degrees", angle, 0.06)
	_shake_tween.tween_interval(SHAKE_PAUSE)


## Ngừng lắc và trả tấm ảnh về đúng góc ban đầu.
func _stop_shaking() -> void:
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	_shake_tween = null
	rotation_degrees = 0.0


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
	var has_touch := not art_touch.is_empty()
	var tint := Color.WHITE
	if active:
		tint = ACTIVE_TINT
	elif lit and not has_touch:
		# Không có tấm thứ hai để đổi sang, nên tự sáng lên thay cho nó.
		tint = HOVER_TINT
	Sticker.draw_scaled(self, art_touch if lit and has_touch else art,
		Rect2(Vector2.ZERO, size), _scale, tint)
	# Chấm báo vẽ sau cùng để nó nằm trên tấm ảnh, không bị hình vẽ đè lên.
	Badge.draw_on(self, Rect2(Vector2.ZERO, size), badge_count, get_theme_default_font())
