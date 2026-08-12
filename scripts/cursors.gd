extends Node

## Con trỏ chuột vẽ tay của trò chơi.
##
## Phải là autoload: ảnh con trỏ gán một lần cho cả tiến trình chứ không thuộc
## về cảnh nào, đổi cảnh thì con trỏ vẫn phải giữ nguyên hình.
##
## Godot không cho gán ảnh cho một Control cụ thể, chỉ cho gán ảnh vào từng
## HÌNH DẠNG con trỏ có sẵn (mũi tên, chữ I, chữ thập...). Nên ở đây mỗi bức
## tranh được gán vào một hình dạng, rồi nơi nào muốn đổi con trỏ chỉ việc đặt
## `mouse_default_cursor_shape` sang hình dạng ấy — xem BoardView.

## Godot có HAI enum hình dạng con trỏ trùng khít nhau: `Input.CursorShape` cho
## lệnh gán ảnh, `Control.CursorShape` cho `mouse_default_cursor_shape`. Giá trị
## y hệt nhau nhưng trình biên dịch không cho gán chéo, nên mấy hằng số ở đây
## giữ kiểu số nguyên trần rồi nơi dùng ép sang đúng enum của mình.
##
## Bàn tay chỉ trỏ: con trỏ mặc định ở khắp nơi. Mượn hình dạng mũi tên, vốn là
## hình dạng mọi Control đều dùng khi không đặt gì khác.
const HAND_SHAPE: int = Input.CURSOR_ARROW

## Kính lúp: chỉ dùng khi con trỏ đang nằm trên một ô của bàn cờ. Mượn hình dạng
## chữ thập vì trong trò chơi không chỗ nào dùng tới hình dạng ấy.
const SEARCH_SHAPE: int = Input.CURSOR_CROSS

## Những hình dạng khác cũng phải mang ảnh bàn tay, không thì rê chuột qua mấy
## nút ấy là con trỏ nhảy về hình mặc định của hệ điều hành, lạc hẳn khỏi phần
## còn lại của trò chơi.
##
## Chỉ gán cho những hình dạng mang nghĩa "chỉ vào một thứ". Con trỏ chữ I của ô
## nhập chữ hay mấy con trỏ kéo giãn thì để nguyên: hình dạng của chúng đang nói
## một điều cụ thể mà bàn tay nói không được.
const HAND_SHAPES: Array[int] = [
	Input.CURSOR_ARROW,
	Input.CURSOR_POINTING_HAND,
]

## Chiều lớn nhất của con trỏ, tính bằng điểm ảnh thật trên màn hình. Hai tấm
## tranh gốc lớn hơn thế rất nhiều — Godot chỉ nhận ảnh con trỏ tới 256 điểm
## ảnh, mà cỡ này mới ngang một con trỏ bình thường của hệ điều hành.
const SIZE := 32.0

## Điểm nhắm của con trỏ, tính theo phần của phần có mực (0..1 tính từ góc trên
## bên trái). Bấm chuột là bấm vào đúng điểm này chứ không phải vào giữa tranh.
##
## Bàn tay nhắm bằng đầu ngón trỏ, ở mép trên và hơi lệch về bên trái. Kính lúp
## nhắm bằng tâm mặt kính, chỗ người ta đang soi.
const HAND_HOTSPOT := Vector2(0.09, 0.0)
const SEARCH_HOTSPOT := Vector2(0.34, 0.32)


func _ready() -> void:
	for shape: int in HAND_SHAPES:
		_apply(Sticker.HAND, shape, HAND_HOTSPOT)
	_apply(Sticker.SEARCH, SEARCH_SHAPE, SEARCH_HOTSPOT)


## Gán một tấm tranh làm ảnh cho một hình dạng con trỏ.
##
## Cắt sát viền trước khi thu nhỏ. Mỗi tấm là một hình nhỏ nằm giữa khoảng trong
## suốt rất rộng (xem Sticker), thu nguyên tấm xuống 32 điểm ảnh thì cái hình
## teo lại còn một nhúm ở giữa, mà điểm nhắm cũng rơi vào chỗ trống.
func _apply(path: String, shape: int, hotspot: Vector2) -> void:
	var art := Sticker.texture(path)
	if art == null:
		return
	var image := art.get_image()
	if image == null:
		return
	var ink := Sticker.ink(path)
	if ink.size.x <= 0.0 or ink.size.y <= 0.0:
		return
	image = image.get_region(Rect2i(ink))

	var scale := SIZE / maxf(ink.size.x, ink.size.y)
	image.resize(maxi(roundi(ink.size.x * scale), 1), maxi(roundi(ink.size.y * scale), 1),
		Image.INTERPOLATE_LANCZOS)
	Input.set_custom_mouse_cursor(ImageTexture.create_from_image(image),
		shape as Input.CursorShape, hotspot * Vector2(image.get_size()))
