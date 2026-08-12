class_name Sticker
extends RefCounted

## Ảnh vẽ tay trong art/UTILITIES.
##
## Mỗi tấm là một hình nhỏ nằm giữa một khoảng trong suốt rất rộng. Vẽ nguyên
## tấm thì hình teo lại còn một nhúm giữa ô, nên lớp này dò lấy đúng phần có mực
## rồi chỉ vẽ phần đó, và luôn giữ nguyên tỉ lệ của hình.
##
## Vùng có mực dò một lần cho mỗi tấm rồi nhớ luôn: đọc ảnh về để dò là việc
## nặng, mà tấm ảnh thì không đổi suốt ván.

## Mỗi vật dụng có hai tấm: tấm thường và tấm "chạm tay" dùng khi con trỏ đang
## chỉ vào nó.
const PHONE := "res://art/UTILITIES/SMART_PHONE.png"
const PHONE_TOUCH := "res://art/UTILITIES/SMART_PHONE_TOUCH.png"
const BAG := "res://art/UTILITIES/BAG.png"
const BAG_TOUCH := "res://art/UTILITIES/BAG_TOUCH.png"
const HISTORY := "res://art/UTILITIES/HISTORY.png"
const HISTORY_TOUCH := "res://art/UTILITIES/HISTORY_TOUCH.png"
## Bảng nhiệm vụ chỉ có một tấm, không có tấm chạm tay riêng.
const TASK := "res://art/UTILITIES/TASK.png"

## Tờ giấy mà bảng nhiệm vụ trải ra: có đinh ghim ở góc trên bên trái, kẹp giấy
## ở góc trên bên phải và cây bút chì nằm chéo ở góc dưới bên phải. Chữ phải
## tránh ba chỗ ấy ra, xem mấy hằng số INSET_* của MissionBoard.
const TASK_BOARD := "res://art/UTILITIES/TASK_BOARD.png"
const RIDE_CAR := "res://art/UTILITIES/GREEN_SM.png"
## Kính lúp thay cho biểu tượng ghim vị trí trong bài đăng BUBBLE, và cũng là
## con trỏ chuột lúc rê trên bàn ô — xem Cursors.
const SEARCH := "res://art/UTILITIES/SEARCH.png"
## Bàn tay chỉ trỏ: con trỏ chuột mặc định của cả trò chơi, xem Cursors.
const HAND := "res://art/UTILITIES/GANT.png"

static var _textures: Dictionary = {}
static var _inked: Dictionary = {}


static func texture(path: String) -> Texture2D:
	if not _textures.has(path):
		_textures[path] = ResourceLoader.load(path) as Texture2D
	return _textures[path]


## Phần có mực của tấm ảnh, tính bằng điểm ảnh trên chính tấm đó.
static func ink(path: String) -> Rect2:
	if _inked.has(path):
		return _inked[path]

	var rect := Rect2()
	var tex := texture(path)
	if tex != null:
		rect = Rect2(Vector2.ZERO, tex.get_size())
		var image := tex.get_image()
		if image != null:
			var used := image.get_used_rect()
			# Tấm nào đặc kín từ mép này sang mép kia thì giữ nguyên cả tấm.
			if used.size.x > 0 and used.size.y > 0:
				rect = Rect2(used)
	_inked[path] = rect
	return rect


## Bề ngang chia cho chiều cao của phần có mực.
static func aspect(path: String) -> float:
	var rect := ink(path)
	return rect.size.x / rect.size.y if rect.size.y > 0.0 else 1.0


## Khung lớn nhất nằm gọn trong `box` mà vẫn giữ đúng tỉ lệ của hình, canh giữa.
static func fit(path: String, box: Rect2) -> Rect2:
	var rect := ink(path)
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return box
	var scale := minf(box.size.x / rect.size.x, box.size.y / rect.size.y)
	var span := rect.size * scale
	return Rect2(box.position + (box.size - span) * 0.5, span)


## Vẽ hình ở đúng tỉ lệ `scale` (một điểm ảnh của tấm gốc thành chừng ấy điểm
## ảnh trên màn hình), canh giữa trong `box`.
##
## Khác `draw_on` ở chỗ không co hình cho vừa khung. Hai tấm của cùng một vật
## dụng — tấm thường và tấm chạm tay — vẽ ở cùng một tỉ lệ thì cái vật trong
## tranh giữ nguyên cỡ khi đổi qua đổi lại, dù tấm này có nhiều hoa văn quanh
## viền hơn tấm kia nên khung ảnh rộng hơn.
static func draw_scaled(canvas: CanvasItem, path: String, box: Rect2, scale: float,
		modulate: Color = Color.WHITE) -> void:
	var tex := texture(path)
	if tex == null:
		return
	var rect := ink(path)
	var span := rect.size * scale
	canvas.draw_texture_rect_region(tex,
		Rect2(box.position + (box.size - span) * 0.5, span), rect, modulate)


static func draw_on(canvas: CanvasItem, path: String, box: Rect2,
		modulate: Color = Color.WHITE) -> void:
	var tex := texture(path)
	if tex == null:
		return
	canvas.draw_texture_rect_region(tex, fit(path, box), ink(path), modulate)


## Vẽ hình đã xoay quanh tâm `center`, `span` là cỡ hình sau khi xoay tính theo
## chính nó. Dùng cho chiếc xe trên bàn ô: đầu xe phải quay theo hướng đang đi.
static func draw_turned(canvas: CanvasItem, path: String, center: Vector2, span: Vector2,
		angle: float, modulate: Color = Color.WHITE) -> void:
	var tex := texture(path)
	if tex == null:
		return
	canvas.draw_set_transform(center, angle, Vector2.ONE)
	canvas.draw_texture_rect_region(tex, Rect2(-span * 0.5, span), ink(path), modulate)
	canvas.draw_set_transform_matrix(Transform2D())
