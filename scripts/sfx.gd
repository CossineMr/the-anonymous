extends Node

## Tiếng động của giao diện.
##
## Phải là autoload chứ không nằm trong cảnh: bấm "Tạo phòng" là cảnh đổi ngay
## sau đó, trình phát nằm trong cảnh cũ sẽ chết theo và tiếng bị cắt ngang.
##
## Đi qua bus Master nên thanh trượt âm lượng trong Cài đặt điều khiển luôn.

const CLICK := preload("res://audio/click.mp3")
const PRESS := preload("res://audio/press.mp3")
const NOTIFY := preload("res://audio/notify.mp3")
const CLOCK := preload("res://audio/CLOCK.mp3")

var _click: AudioStreamPlayer
var _press: AudioStreamPlayer
var _notify: AudioStreamPlayer
var _clock: AudioStreamPlayer


func _ready() -> void:
	# Vẫn kêu khi cây cảnh bị tạm dừng, cùng lối với lớp phủ chuyển cảnh.
	process_mode = Node.PROCESS_MODE_ALWAYS

	_click = AudioStreamPlayer.new()
	_click.stream = CLICK
	add_child(_click)

	_press = AudioStreamPlayer.new()
	_press.stream = PRESS
	add_child(_press)

	_notify = AudioStreamPlayer.new()
	_notify.stream = NOTIFY
	add_child(_notify)

	_clock = AudioStreamPlayer.new()
	_clock.stream = CLOCK
	add_child(_clock)


## Gắn tiếng bấm cho mọi nút nằm dưới `root`. Gọi một lần trong _ready() của
## cảnh là đủ; nút thêm sau đó phải tự gắn lấy.
func attach_clicks(root: Node) -> void:
	for button: BaseButton in root.find_children("*", "BaseButton", true, false):
		if not button.pressed.is_connected(play_click):
			button.pressed.connect(play_click)


## Gắn tiếng bấm cho mọi nút trong ván chơi — cả nút đã có lẫn nút dựng thêm
## sau này. Khác với attach_clicks(): hàng nút hành động của lượt (xác nhận,
## huỷ, đứng yên...) bị dựng lại mới hoàn toàn mỗi khi người chơi đổi lựa
## chọn, nên gắn một lần lúc _ready() là không đủ, phải theo dõi cả cây tiếp.
func attach_presses(root: Node) -> void:
	for button: BaseButton in root.find_children("*", "BaseButton", true, false):
		_hook_press(button)

	var on_node_added := func(node: Node) -> void:
		if node is BaseButton and root.is_ancestor_of(node):
			_hook_press(node)
	get_tree().node_added.connect(on_node_added)
	# root rời cây (đổi cảnh) thì thôi theo dõi, nếu không tiếng bấm ván chơi
	# sẽ dính luôn vào cảnh kế tiếp.
	root.tree_exiting.connect(func() -> void:
		get_tree().node_added.disconnect(on_node_added), CONNECT_ONE_SHOT)


func _hook_press(button: BaseButton) -> void:
	if not button.pressed.is_connected(play_press):
		button.pressed.connect(play_press)


## Bấm liên tiếp thì tiếng sau cắt tiếng trước — đúng như mong đợi với tiếng
## click ngắn, và tránh phải nuôi cả một dàn trình phát.
func play_click() -> void:
	_click.play()


func play_press() -> void:
	_press.play()


## Có thông báo hay nhiệm vụ mới chờ người chơi.
func play_notify() -> void:
	_notify.play()


## Bản CLOCK dài cho hai mươi giây cuối lượt. Nếu vào lại màn hình giữa đoạn
## đếm ngược thì phát từ đúng vị trí tương ứng thay vì luôn quay về đầu.
func play_clock(seconds_elapsed: float = 0.0) -> void:
	_clock.stream_paused = false
	_clock.play(clampf(seconds_elapsed, 0.0, maxf(CLOCK.get_length() - 0.05, 0.0)))


func pause_clock(paused: bool) -> void:
	if _clock.playing:
		_clock.stream_paused = paused


func stop_clock() -> void:
	_clock.stop()
	_clock.stream_paused = false


## Chờ nghe hết tiếng bấm. Dành cho hành động kết thúc ngay lập tức — không
## chờ thì tiếng chưa kịp ra loa. Có chặn trên phòng khi thay bằng tệp dài.
func let_click_finish() -> void:
	await get_tree().create_timer(minf(CLICK.get_length(), 0.4)).timeout
