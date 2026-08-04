extends Node

## Tiếng động của giao diện.
##
## Phải là autoload chứ không nằm trong cảnh: bấm "Tạo phòng" là cảnh đổi ngay
## sau đó, trình phát nằm trong cảnh cũ sẽ chết theo và tiếng bị cắt ngang.
##
## Đi qua bus Master nên thanh trượt âm lượng trong Cài đặt điều khiển luôn.

const CLICK := preload("res://audio/click.mp3")

var _click: AudioStreamPlayer


func _ready() -> void:
	# Vẫn kêu khi cây cảnh bị tạm dừng, cùng lối với lớp phủ chuyển cảnh.
	process_mode = Node.PROCESS_MODE_ALWAYS

	_click = AudioStreamPlayer.new()
	_click.stream = CLICK
	add_child(_click)


## Gắn tiếng bấm cho mọi nút nằm dưới `root`. Gọi một lần trong _ready() của
## cảnh là đủ; nút thêm sau đó phải tự gắn lấy.
func attach_clicks(root: Node) -> void:
	for button: BaseButton in root.find_children("*", "BaseButton", true, false):
		if not button.pressed.is_connected(play_click):
			button.pressed.connect(play_click)


## Bấm liên tiếp thì tiếng sau cắt tiếng trước — đúng như mong đợi với tiếng
## click ngắn, và tránh phải nuôi cả một dàn trình phát.
func play_click() -> void:
	_click.play()


## Chờ nghe hết tiếng bấm. Dành cho hành động kết thúc ngay lập tức — không
## chờ thì tiếng chưa kịp ra loa. Có chặn trên phòng khi thay bằng tệp dài.
func let_click_finish() -> void:
	await get_tree().create_timer(minf(CLICK.get_length(), 0.4)).timeout
