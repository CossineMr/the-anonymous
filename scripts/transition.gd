extends CanvasLayer

## Lớp phủ đen dùng chung cho mọi lần chuyển cảnh.
##
## Phải là autoload: nếu để lớp phủ nằm trong cảnh thì nó chết cùng cảnh cũ,
## màn hình sẽ nháy trắng giữa hai cảnh thay vì tối liền mạch.

const DURATION := 0.35

var _veil: ColorRect


func _ready() -> void:
	# Nằm trên mọi thứ, và vẫn chạy khi cây cảnh bị tạm dừng.
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS

	_veil = ColorRect.new()
	_veil.color = Color(0.0, 0.0, 0.0, 0.0)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_veil)


## Tối màn → đổi cảnh → sáng lại. Gọi kèm await để biết lúc nào xong.
func change_scene(path: String) -> void:
	await _tween_alpha(1.0)
	get_tree().change_scene_to_file(path)
	# change_scene_to_file() dời việc đổi cảnh tới cuối khung hình, chờ một
	# khung nữa để cảnh mới kịp dựng xong rồi mới hé màn.
	await get_tree().process_frame
	await _tween_alpha(0.0)


## Cảnh khởi động gọi hàm này trong _ready(): nó không đi qua change_scene()
## nên phải tự hé màn.
func fade_from_black() -> void:
	_veil.color.a = 1.0
	await _tween_alpha(0.0)


func _tween_alpha(target: float) -> void:
	# Chặn chuột trong lúc màn đang tối để không kích hoạt đổi cảnh hai lần.
	_veil.mouse_filter = (Control.MOUSE_FILTER_STOP if target > 0.0
		else Control.MOUSE_FILTER_IGNORE)
	var tween := create_tween()
	tween.tween_property(_veil, "color:a", target, DURATION)
	await tween.finished
	if target <= 0.0:
		_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
