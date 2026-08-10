class_name Glyph
extends RefCounted

## Bộ biểu tượng vẽ thẳng bằng hình khối, không dùng tệp ảnh nào.
##
## Mọi biểu tượng được mô tả trong ô vuông đơn vị (0..1) rồi co giãn vào khung
## thật, nên nét luôn sắc ở mọi cỡ nút.

const FALLBACK := "dot"


## Vẽ một biểu tượng vào giữa `rect` của `canvas`.
static func draw_glyph(canvas: CanvasItem, name: String, rect: Rect2, color: Color) -> void:
	# Giữ khung vuông để biểu tượng không bị méo.
	var side := minf(rect.size.x, rect.size.y)
	var box := Rect2(rect.position + (rect.size - Vector2(side, side)) * 0.5, Vector2(side, side))
	var t := maxf(side * 0.09, 1.5)

	match name:
		"check":
			_poly(canvas, box, [Vector2(0.2, 0.52), Vector2(0.42, 0.74), Vector2(0.8, 0.28)], color, t)
		"cancel":
			_line(canvas, box, Vector2(0.28, 0.28), Vector2(0.72, 0.72), color, t)
			_line(canvas, box, Vector2(0.72, 0.28), Vector2(0.28, 0.72), color, t)
		"flag":
			_line(canvas, box, Vector2(0.32, 0.18), Vector2(0.32, 0.84), color, t)
			_fill(canvas, box, [Vector2(0.36, 0.22), Vector2(0.76, 0.35), Vector2(0.36, 0.48)], color)
		"hourglass":
			_fill(canvas, box, [Vector2(0.3, 0.24), Vector2(0.7, 0.24), Vector2(0.5, 0.5)], color)
			_fill(canvas, box, [Vector2(0.5, 0.5), Vector2(0.7, 0.76), Vector2(0.3, 0.76)], color)
			_line(canvas, box, Vector2(0.26, 0.2), Vector2(0.74, 0.2), color, t)
			_line(canvas, box, Vector2(0.26, 0.8), Vector2(0.74, 0.8), color, t)
		"pause":
			_fill(canvas, box, [Vector2(0.32, 0.24), Vector2(0.44, 0.24),
				Vector2(0.44, 0.76), Vector2(0.32, 0.76)], color)
			_fill(canvas, box, [Vector2(0.56, 0.24), Vector2(0.68, 0.24),
				Vector2(0.68, 0.76), Vector2(0.56, 0.76)], color)
		"exit":
			_poly(canvas, box, [Vector2(0.6, 0.2), Vector2(0.24, 0.2), Vector2(0.24, 0.8),
				Vector2(0.6, 0.8)], color, t)
			_line(canvas, box, Vector2(0.48, 0.5), Vector2(0.82, 0.5), color, t)
			_poly(canvas, box, [Vector2(0.68, 0.36), Vector2(0.82, 0.5), Vector2(0.68, 0.64)], color, t)
		"search":
			_ring(canvas, box, Vector2(0.44, 0.44), 0.22, color, t)
			_line(canvas, box, Vector2(0.6, 0.6), Vector2(0.8, 0.8), color, t)
		"mail":
			_box(canvas, box, Vector2(0.18, 0.28), Vector2(0.82, 0.72), color, t)
			_poly(canvas, box, [Vector2(0.18, 0.3), Vector2(0.5, 0.54), Vector2(0.82, 0.3)], color, t)
		"news":
			_box(canvas, box, Vector2(0.18, 0.24), Vector2(0.82, 0.76), color, t)
			_fillbox(canvas, box, Vector2(0.26, 0.32), Vector2(0.5, 0.44), color)
			_line(canvas, box, Vector2(0.56, 0.34), Vector2(0.74, 0.34), color, t * 0.7)
			_line(canvas, box, Vector2(0.56, 0.43), Vector2(0.74, 0.43), color, t * 0.7)
			_line(canvas, box, Vector2(0.26, 0.56), Vector2(0.74, 0.56), color, t * 0.7)
			_line(canvas, box, Vector2(0.26, 0.66), Vector2(0.74, 0.66), color, t * 0.7)
		"broadcast":
			_dot(canvas, box, Vector2(0.5, 0.5), 0.09, color)
			_arc(canvas, box, Vector2(0.5, 0.5), 0.24, -0.9, 0.9, color, t)
			_arc(canvas, box, Vector2(0.5, 0.5), 0.24, PI - 0.9, PI + 0.9, color, t)
			_arc(canvas, box, Vector2(0.5, 0.5), 0.4, -0.8, 0.8, color, t)
			_arc(canvas, box, Vector2(0.5, 0.5), 0.4, PI - 0.8, PI + 0.8, color, t)
		"shield":
			_poly(canvas, box, [Vector2(0.5, 0.16), Vector2(0.8, 0.3), Vector2(0.8, 0.54),
				Vector2(0.5, 0.84), Vector2(0.2, 0.54), Vector2(0.2, 0.3), Vector2(0.5, 0.16)],
				color, t)
		"link":
			_ring(canvas, box, Vector2(0.36, 0.64), 0.18, color, t)
			_ring(canvas, box, Vector2(0.64, 0.36), 0.18, color, t)
		"alert":
			_poly(canvas, box, [Vector2(0.5, 0.16), Vector2(0.86, 0.8), Vector2(0.14, 0.8),
				Vector2(0.5, 0.16)], color, t)
			_line(canvas, box, Vector2(0.5, 0.4), Vector2(0.5, 0.58), color, t)
			_dot(canvas, box, Vector2(0.5, 0.68), 0.05, color)
		"bug":
			_line(canvas, box, Vector2(0.44, 0.22), Vector2(0.34, 0.1), color, t * 0.7)
			_line(canvas, box, Vector2(0.56, 0.22), Vector2(0.66, 0.1), color, t * 0.7)
			_dot(canvas, box, Vector2(0.5, 0.28), 0.1, color)
			_dot(canvas, box, Vector2(0.5, 0.58), 0.19, color)
			_line(canvas, box, Vector2(0.35, 0.46), Vector2(0.14, 0.36), color, t * 0.7)
			_line(canvas, box, Vector2(0.33, 0.58), Vector2(0.11, 0.58), color, t * 0.7)
			_line(canvas, box, Vector2(0.35, 0.7), Vector2(0.14, 0.8), color, t * 0.7)
			_line(canvas, box, Vector2(0.65, 0.46), Vector2(0.86, 0.36), color, t * 0.7)
			_line(canvas, box, Vector2(0.67, 0.58), Vector2(0.89, 0.58), color, t * 0.7)
			_line(canvas, box, Vector2(0.65, 0.7), Vector2(0.86, 0.8), color, t * 0.7)
		"report":
			_box(canvas, box, Vector2(0.26, 0.16), Vector2(0.74, 0.84), color, t)
			_line(canvas, box, Vector2(0.36, 0.34), Vector2(0.64, 0.34), color, t * 0.7)
			_line(canvas, box, Vector2(0.36, 0.48), Vector2(0.64, 0.48), color, t * 0.7)
			_line(canvas, box, Vector2(0.36, 0.62), Vector2(0.56, 0.62), color, t * 0.7)
		"medical":
			_fillbox(canvas, box, Vector2(0.42, 0.2), Vector2(0.58, 0.8), color)
			_fillbox(canvas, box, Vector2(0.2, 0.42), Vector2(0.8, 0.58), color)
		"plus_circle":
			_ring(canvas, box, Vector2(0.5, 0.5), 0.3, color, t)
			_line(canvas, box, Vector2(0.5, 0.34), Vector2(0.5, 0.66), color, t)
			_line(canvas, box, Vector2(0.34, 0.5), Vector2(0.66, 0.5), color, t)
		"bolt":
			_fill(canvas, box, [Vector2(0.6, 0.14), Vector2(0.3, 0.54), Vector2(0.47, 0.54),
				Vector2(0.4, 0.86), Vector2(0.7, 0.46), Vector2(0.53, 0.46)], color)
		"wrench":
			_line(canvas, box, Vector2(0.26, 0.76), Vector2(0.6, 0.42), color, t * 1.6)
			_arc(canvas, box, Vector2(0.66, 0.34), 0.17, 0.5, 5.3, color, t * 1.3)
		"meal":
			_arc(canvas, box, Vector2(0.5, 0.52), 0.3, 0.0, PI, color, t)
			_line(canvas, box, Vector2(0.16, 0.52), Vector2(0.84, 0.52), color, t)
			_line(canvas, box, Vector2(0.4, 0.36), Vector2(0.4, 0.2), color, t * 0.7)
			_line(canvas, box, Vector2(0.6, 0.36), Vector2(0.6, 0.2), color, t * 0.7)
		"drop":
			_fill(canvas, box, [Vector2(0.5, 0.14), Vector2(0.31, 0.52), Vector2(0.69, 0.52)], color)
			_dot(canvas, box, Vector2(0.5, 0.58), 0.2, color)
		"book":
			_box(canvas, box, Vector2(0.2, 0.26), Vector2(0.8, 0.76), color, t)
			_line(canvas, box, Vector2(0.5, 0.26), Vector2(0.5, 0.76), color, t)
			_line(canvas, box, Vector2(0.28, 0.4), Vector2(0.42, 0.4), color, t * 0.7)
			_line(canvas, box, Vector2(0.58, 0.4), Vector2(0.72, 0.4), color, t * 0.7)
		"pencil":
			_line(canvas, box, Vector2(0.4, 0.66), Vector2(0.74, 0.3), color, t * 1.7)
			_fill(canvas, box, [Vector2(0.2, 0.84), Vector2(0.29, 0.6), Vector2(0.45, 0.74)], color)
		"cart":
			_poly(canvas, box, [Vector2(0.16, 0.24), Vector2(0.28, 0.3), Vector2(0.78, 0.3),
				Vector2(0.68, 0.6), Vector2(0.38, 0.6), Vector2(0.28, 0.3)], color, t)
			_dot(canvas, box, Vector2(0.42, 0.74), 0.07, color)
			_dot(canvas, box, Vector2(0.66, 0.74), 0.07, color)
		"coin":
			_ring(canvas, box, Vector2(0.5, 0.5), 0.3, color, t)
			_ring(canvas, box, Vector2(0.5, 0.5), 0.13, color, t * 0.8)
		"star":
			# Mười đỉnh so le: nhọn ra ngoài rồi hõm vào trong.
			var star: Array = []
			for i in 10:
				var reach := 0.36 if i % 2 == 0 else 0.16
				var turn := -PI * 0.5 + TAU * float(i) / 10.0
				star.append(Vector2(0.5, 0.5) + Vector2(cos(turn), sin(turn)) * reach)
			_fill(canvas, box, star, color)
		"chevrons":
			_poly(canvas, box, [Vector2(0.24, 0.28), Vector2(0.46, 0.5), Vector2(0.24, 0.72)], color, t)
			_poly(canvas, box, [Vector2(0.5, 0.28), Vector2(0.72, 0.5), Vector2(0.5, 0.72)], color, t)
		"question":
			_arc(canvas, box, Vector2(0.5, 0.36), 0.16, PI, TAU + 0.5, color, t)
			_line(canvas, box, Vector2(0.5, 0.52), Vector2(0.5, 0.62), color, t)
			_dot(canvas, box, Vector2(0.5, 0.74), 0.055, color)
		"pin":
			_ring(canvas, box, Vector2(0.5, 0.36), 0.2, color, t)
			_line(canvas, box, Vector2(0.4, 0.53), Vector2(0.5, 0.86), color, t)
			_line(canvas, box, Vector2(0.6, 0.53), Vector2(0.5, 0.86), color, t)
			_dot(canvas, box, Vector2(0.5, 0.36), 0.07, color)
		"home_plus":
			_poly(canvas, box, [Vector2(0.16, 0.5), Vector2(0.5, 0.2), Vector2(0.84, 0.5)],
				color, t)
			_box(canvas, box, Vector2(0.26, 0.48), Vector2(0.74, 0.82), color, t)
			_line(canvas, box, Vector2(0.5, 0.56), Vector2(0.5, 0.74), color, t * 0.8)
			_line(canvas, box, Vector2(0.41, 0.65), Vector2(0.59, 0.65), color, t * 0.8)
		"gear":
			_ring(canvas, box, Vector2(0.5, 0.5), 0.19, color, t)
			for i in 8:
				var dir := Vector2(cos(TAU * float(i) / 8.0), sin(TAU * float(i) / 8.0))
				_line(canvas, box, Vector2(0.5, 0.5) + dir * 0.22,
					Vector2(0.5, 0.5) + dir * 0.33, color, t)
		"power":
			# Vòng cung hở ở đỉnh, chừa chỗ cho nét dọc ở giữa.
			_arc(canvas, box, Vector2(0.5, 0.56), 0.28, -PI * 0.30, PI * 1.30, color, t)
			_line(canvas, box, Vector2(0.5, 0.16), Vector2(0.5, 0.48), color, t)
		"phone":
			_box(canvas, box, Vector2(0.31, 0.1), Vector2(0.69, 0.9), color, t)
			_line(canvas, box, Vector2(0.44, 0.19), Vector2(0.56, 0.19), color, t * 0.7)
			_dot(canvas, box, Vector2(0.5, 0.81), 0.042, color)
		"chat":
			_box(canvas, box, Vector2(0.14, 0.18), Vector2(0.86, 0.66), color, t)
			_fill(canvas, box, [Vector2(0.28, 0.64), Vector2(0.46, 0.64), Vector2(0.28, 0.86)], color)
			_dot(canvas, box, Vector2(0.34, 0.42), 0.045, color)
			_dot(canvas, box, Vector2(0.5, 0.42), 0.045, color)
			_dot(canvas, box, Vector2(0.66, 0.42), 0.045, color)
		"pacman":
			# Quạt tròn chừa một góc làm miệng, mở về bên phải.
			var jaw: Array = [Vector2(0.5, 0.5)]
			for i in 17:
				var turn := lerpf(0.42, TAU - 0.42, float(i) / 16.0)
				jaw.append(Vector2(0.5, 0.5) + Vector2(cos(turn), sin(turn)) * 0.38)
			_fill(canvas, box, jaw, color)
		"back":
			_poly(canvas, box, [Vector2(0.62, 0.24), Vector2(0.38, 0.5), Vector2(0.62, 0.76)],
				color, t)
		"medal":
			# Hai dải ruy băng buông xuống một mặt huy chương tròn.
			_line(canvas, box, Vector2(0.34, 0.12), Vector2(0.45, 0.44), color, t)
			_line(canvas, box, Vector2(0.66, 0.12), Vector2(0.55, 0.44), color, t)
			_ring(canvas, box, Vector2(0.5, 0.63), 0.24, color, t)
			_dot(canvas, box, Vector2(0.5, 0.63), 0.07, color)
		"heart":
			_fill(canvas, box, heart_points(), color)
		"people":
			_dot(canvas, box, Vector2(0.33, 0.32), 0.11, color)
			_arc(canvas, box, Vector2(0.33, 0.66), 0.18, PI, TAU, color, t)
			_dot(canvas, box, Vector2(0.67, 0.32), 0.11, color)
			_arc(canvas, box, Vector2(0.67, 0.66), 0.18, PI, TAU, color, t)
		_:
			_dot(canvas, box, Vector2(0.5, 0.5), 0.16, color)


## Đường viền một trái tim trong ô vuông đơn vị, chạy theo chiều kim đồng hồ.
##
## Trả về hẳn danh sách điểm chứ không vẽ luôn, vì hàng điểm mạng còn phải cắt
## hình này theo chiều ngang để vẽ một trái tim mất 1/4 hay mất 1/2.
const HEART_STEPS := 48

## Khoảng giá trị của đường cong trái tim, để đưa nó về ô vuông 0..1. Đặt sẵn ở
## đây chứ không dò lại mỗi lần vẽ.
const HEART_SPAN := 32.0
const HEART_TOP := 11.95
const HEART_HEIGHT := 28.95


static func heart_points() -> Array:
	var points: Array = []
	for i in HEART_STEPS:
		var a := TAU * float(i) / float(HEART_STEPS)
		var s := sin(a)
		var x := 16.0 * s * s * s
		var y := 13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)
		points.append(Vector2(x / HEART_SPAN + 0.5, (HEART_TOP - y) / HEART_HEIGHT))
	return points


# --- Hình khối cơ bản, toạ độ trong ô vuông đơn vị -------------------------

static func _at(box: Rect2, v: Vector2) -> Vector2:
	return box.position + v * box.size.x


static func _line(canvas: CanvasItem, box: Rect2, a: Vector2, b: Vector2,
		color: Color, width: float) -> void:
	canvas.draw_line(_at(box, a), _at(box, b), color, width, true)


static func _poly(canvas: CanvasItem, box: Rect2, points: Array,
		color: Color, width: float) -> void:
	var real: PackedVector2Array = []
	for point: Vector2 in points:
		real.append(_at(box, point))
	canvas.draw_polyline(real, color, width, true)


static func _fill(canvas: CanvasItem, box: Rect2, points: Array, color: Color) -> void:
	var real: PackedVector2Array = []
	for point: Vector2 in points:
		real.append(_at(box, point))
	canvas.draw_colored_polygon(real, color)


static func _box(canvas: CanvasItem, box: Rect2, top_left: Vector2, bottom_right: Vector2,
		color: Color, width: float) -> void:
	var a := _at(box, top_left)
	var b := _at(box, bottom_right)
	canvas.draw_rect(Rect2(a, b - a), color, false, width)


static func _fillbox(canvas: CanvasItem, box: Rect2, top_left: Vector2, bottom_right: Vector2,
		color: Color) -> void:
	var a := _at(box, top_left)
	var b := _at(box, bottom_right)
	canvas.draw_rect(Rect2(a, b - a), color)


static func _ring(canvas: CanvasItem, box: Rect2, center: Vector2, radius: float,
		color: Color, width: float) -> void:
	canvas.draw_arc(_at(box, center), radius * box.size.x, 0.0, TAU, 28, color, width, true)


static func _arc(canvas: CanvasItem, box: Rect2, center: Vector2, radius: float,
		from_angle: float, to_angle: float, color: Color, width: float) -> void:
	canvas.draw_arc(_at(box, center), radius * box.size.x, from_angle, to_angle, 22,
		color, width, true)


static func _dot(canvas: CanvasItem, box: Rect2, center: Vector2, radius: float,
		color: Color) -> void:
	canvas.draw_circle(_at(box, center), radius * box.size.x, color)
