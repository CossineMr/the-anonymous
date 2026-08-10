class_name MenuBackground
extends Control

## Nền của màn hình chính: chạy video nếu có, không thì để nguyên tấm ảnh cũ.
##
## Godot chỉ đọc được [b]Ogg Theora (.ogv)[/b]. Engine không có bộ giải mã H.264
## nên tệp .mp4 thả vào thư mục art/ cũng không được nhập vào dự án — không sinh
## nổi tệp .import. Vì vậy nút này đi tìm VIDEO_PATH dưới đây; chưa có thì tấm
## `main_menu.png` vẫn nằm nguyên chỗ cũ, màn hình chính không vỡ.
##
## Chạy tới rồi lùi thì VideoStreamPlayer không làm được, và đây không phải phỏng
## đoán — đã đo trên Godot 4.7: `speed_scale` chặn thẳng số âm, còn tua lùi bằng
## `stream_position` tốn ~67 ms một lần vì Theora phải giải mã lại từ khung khoá,
## trong khi 24 hình một giây chỉ cho mỗi khung 41,7 ms.
##
## Nên đoạn lùi được NUNG SẴN vào chính tệp video: đoạn xuôi nối với đoạn ngược
## thành một đoạn đối xứng, rồi cho lặp. Lặp một đoạn như thế thì không có mối nối
## nào lộ ra, người xem không biết đâu là đầu đâu là cuối, đúng như thiết kế muốn.
##
## Chỗ dễ sai nằm ở hai khung hình: đoạn ngược phải bỏ cả khung đầu lẫn khung cuối
## của nó, không thì hình khựng một nhịp ở chỗ quay đầu và một nhịp nữa ở chỗ nối
## vòng. Xem README_BACKGROUND.txt cạnh tệp video để biết câu lệnh dựng.
##
## Vì vậy ở đây không có mã nào lo chuyện chạy ngược cả: cứ `loop = true` là đủ,
## mọi thứ còn lại nằm trong tệp.

## Video nền. Đổi sang tên khác thì sửa đúng một dòng này.
const VIDEO_PATH := "res://art/BACKGROUND.ogv"

## Tấm ảnh nền cũ, ẩn đi khi video chạy được.
@export var fallback: NodePath

var _player: VideoStreamPlayer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not ResourceLoader.exists(VIDEO_PATH):
		return
	var stream: VideoStream = load(VIDEO_PATH) as VideoStream
	if stream == null:
		push_warning("Không đọc được video nền %s, giữ nguyên ảnh cũ." % VIDEO_PATH)
		return

	_player = VideoStreamPlayer.new()
	_player.stream = stream
	_player.expand = true
	_player.loop = true
	_player.autoplay = false
	# Nền thì câm: nhạc của màn hình chính do chỗ khác lo.
	_player.volume_db = -80.0
	_player.set_anchors_preset(Control.PRESET_FULL_RECT)
	_player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_player)
	_player.play()

	var old := get_node_or_null(fallback)
	if old is CanvasItem:
		(old as CanvasItem).visible = false


## Video có đang chạy không. Màn hình chính hỏi để biết mình đang dùng nền nào.
func playing() -> bool:
	return _player != null and _player.is_playing()
