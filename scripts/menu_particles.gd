class_name MenuParticles
extends Control

## Hạt bụi trôi lên trong nền menu.
##
## Vẽ tay thay vì GPUParticles2D: chỉ vài chục chấm tròn nên không đáng dựng
## material, mà lại khỏi cần thêm tệp ảnh hạt vào dự án.

const COUNT := 130

var _dots: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_reseed)
	_reseed()


func _process(delta: float) -> void:
	if size.x < 1.0 or size.y < 1.0:
		return
	if _dots.is_empty():
		_reseed()
		return

	for dot in _dots:
		dot["phase"] += delta * dot["wobble"]
		var pos: Vector2 = dot["pos"]
		pos.y -= dot["speed"] * delta
		pos.x += sin(dot["phase"]) * dot["drift"] * delta
		if pos.y < -4.0:
			pos = _spawn_position(true)
		dot["pos"] = pos
	queue_redraw()


func _draw() -> void:
	for dot in _dots:
		# Nhấp nháy nhẹ để đám hạt không phẳng lì.
		var alpha: float = 0.14 + 0.20 * (sin(dot["phase"]) * 0.5 + 0.5)
		draw_circle(dot["pos"], dot["radius"], Color(1.0, 1.0, 1.0, alpha))


func _reseed() -> void:
	_dots.clear()
	if size.x < 1.0 or size.y < 1.0:
		return
	for i in COUNT:
		_dots.append({
			"pos": _spawn_position(false),
			"speed": randf_range(8.0, 26.0),
			"radius": randf_range(1.6, 4.6),
			"phase": randf_range(0.0, TAU),
			"wobble": randf_range(0.4, 1.1),
			"drift": randf_range(3.0, 12.0),
		})


## `from_bottom` = hạt vừa trôi hết màn, thả lại từ dưới đáy.
func _spawn_position(from_bottom: bool) -> Vector2:
	var y := size.y + randf_range(0.0, 40.0) if from_bottom else randf_range(0.0, size.y)
	return Vector2(randf_range(0.0, size.x), y)
