class_name Badge
extends RefCounted

## Chấm báo tin mới, vẽ đè lên góc trên bên phải của một biểu tượng.
##
## Cùng một hình cho cả biểu tượng chiếc điện thoại ở hàng vật dụng lẫn biểu
## tượng ứng dụng bên trong máy: nhìn cái chấm ở góc màn hình là biết trong máy
## có gì đang chờ, mở máy ra thì thấy đúng cái chấm ấy nằm trên ứng dụng nào.
##
## Con số là số việc đang chờ. Nhiều quá thì thôi đếm — người chơi chỉ cần biết
## là "còn nhiều", đếm tới từng cái không giúp họ quyết định gì.

const FILL := Color("#e0574f")
const INK := Color("#fdf3f2")

## Viền tối tách cái chấm khỏi hình bên dưới, để nó nổi lên trên mọi nền màu.
const RING := Color("#0e0f12")
const RING_WIDTH := 2.0

## Bán kính chấm, tính theo cạnh của biểu tượng.
const RADIUS := 0.17
const MIN_RADIUS := 6.0
const MAX_RADIUS := 13.0

## Tâm chấm nằm ở góc trên bên phải, thụt vào chừng này cạnh biểu tượng để nó
## chờm ra ngoài một nửa chứ không nằm hẳn bên trong.
const INSET := 0.1

## Số lớn hơn mức này thì ghi "9+".
const MAX_COUNT := 9

## Dưới cỡ này thì con số bé hơn nét vẽ của chính nó, chỉ để lại cái chấm trơn.
const MIN_TEXT_RADIUS := 8.0


## Vẽ chấm báo lên `box` của một biểu tượng. `count` bằng 0 thì không vẽ gì.
static func draw_on(control: CanvasItem, box: Rect2, count: int, font: Font = null) -> void:
	if count <= 0:
		return
	var radius := clampf(minf(box.size.x, box.size.y) * RADIUS, MIN_RADIUS, MAX_RADIUS)
	var center := Vector2(
		box.position.x + box.size.x - box.size.x * INSET,
		box.position.y + box.size.y * INSET)

	control.draw_circle(center, radius + RING_WIDTH, RING)
	control.draw_circle(center, radius, FILL)

	if font == null or radius < MIN_TEXT_RADIUS:
		return
	var label := str(count) if count <= MAX_COUNT else "%d+" % MAX_COUNT
	var text_size := int(radius * 1.25)
	var box_text := Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0)
	var baseline := box_text.position.y \
		+ (box_text.size.y + font.get_height(text_size)) * 0.5 - font.get_descent(text_size)
	control.draw_string(font, Vector2(box_text.position.x, baseline), label,
		HORIZONTAL_ALIGNMENT_CENTER, box_text.size.x, text_size, INK)
