class_name BoardDrawHelper
extends RefCounted

## Tiện ích phụ trợ vẽ hình học, hiệu ứng phát sáng và biểu tượng trên BoardView.

const ICON_INSET := 0.13
const ICON_MIN_CELL := 14.0
const EVENT_MARK_TEXTURE := "res://art/UTILITIES/exclamation.png"
const EVENT_MARK_HEIGHT_RATIO := 0.62
const EVENT_MARK_WIDTH_RATIO := 0.48
const EVENT_MARK_MARGIN_RATIO := 0.06


## Vẽ chữ căn giữa trong một hình chữ nhật
static func draw_centered(canvas: CanvasItem, font: Font, rect: Rect2, text: String, font_size: int, color: Color) -> void:
	if canvas == null or font == null:
		return
	var baseline := rect.position.y + (rect.size.y + font.get_height(font_size)) * 0.5 \
		- font.get_descent(font_size)
	canvas.draw_string(font, Vector2(rect.position.x, baseline), text,
		HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size, color)


## Vẽ biểu tượng huy hiệu của Chương trình phần thưởng giới hạn đối với người chơi đã tham gia
static func draw_limited_reward_badges(canvas: CanvasItem, viewer: Player, board: Board, cell_size: float, rect_of: Callable) -> void:
	if canvas == null or viewer == null or board == null or not ("limited_reward_badge_coords" in board):
		return
	if not LimitedReward.has_participated(viewer):
		return
	var coords: Array = board.limited_reward_badge_coords
	for i in coords.size():
		var at: Variant = coords[i]
		if not at is Vector2i or not board.in_bounds(at):
			continue
		var coord: Vector2i = at
		if LimitedReward.has_collected_badge_index(viewer, i):
			continue
		var badge := LimitedReward.get_badge(i)
		var icon_path: String = badge.get("icon", "")
		if icon_path.is_empty() or not ResourceLoader.exists(icon_path):
			continue
		var tile_rect: Rect2 = rect_of.call(coord)
		if cell_size < ICON_MIN_CELL:
			continue
		var badge_rect := tile_rect.grow(-cell_size * ICON_INSET)
		Sticker.draw_on(canvas, icon_path, badge_rect, Color(1.0, 1.0, 1.0, 0.95))


const FreeSkillCourse = preload("res://scripts/modules/free_skill_course.gd")


## Vẽ hiệu ứng viền phát sáng nhấp nháy cho ô Khóa học kỹ năng miễn phí
static func draw_free_skill_course_glow(canvas: CanvasItem, board: Board, rect_of: Callable) -> void:
	if canvas == null or board == null:
		return
	var time := float(Time.get_ticks_msec()) / 1000.0
	var pulse := 0.5 + 0.5 * sin(time * 3.6)
	for y in board.size:
		for x in board.size:
			var coord := Vector2i(x, y)
			var tile := board.tile_at(coord)
			if tile != null and FreeSkillCourse.is_course_tile(tile):
				var rect: Rect2 = rect_of.call(coord)
				# Nền phát sáng vàng kim
				var fill_col := Color("#f0c674")
				fill_col.a = 0.10 + 0.18 * pulse
				canvas.draw_rect(rect, fill_col)
				# Viền vàng kim nhấp nháy
				var glow_col := Color("#f0c674")
				glow_col.a = 0.60 + 0.40 * pulse
				canvas.draw_rect(rect.grow(1.5), glow_col, false, 2.5 + pulse * 1.5)
				# Viền hào quang mở rộng
				var halo_col := Color("#ffd580")
				halo_col.a = 0.40 * pulse
				canvas.draw_rect(rect.grow(3.5 + pulse * 2.5), halo_col, false, 1.5)


## Giữ lại hàm tương thích ngược nếu có chỗ gọi
static func draw_limited_reward_glow(canvas: CanvasItem, board: Board, rect_of: Callable) -> void:
	# Đã bỏ hiệu ứng phát sáng của ô Chương trình phần thưởng giới hạn theo yêu cầu
	pass


## Đánh dấu các ô có biến cố thường mà người chơi đã đi ngang qua
static func draw_event_marks(canvas: CanvasItem, viewer: Player, board: Board, cell_size: float, is_revealed: Callable, rect_of: Callable) -> void:
	if canvas == null or viewer == null or board == null:
		return
	for at: Variant in viewer.marked_road_events:
		if not at is Vector2i or not board.in_bounds(at) or not bool(is_revealed.call(at)):
			continue
		var tile_rect: Rect2 = rect_of.call(at)
		var span := Vector2(cell_size * EVENT_MARK_WIDTH_RATIO, cell_size * EVENT_MARK_HEIGHT_RATIO)
		var margin := cell_size * EVENT_MARK_MARGIN_RATIO
		var box := Rect2(tile_rect.end - span - Vector2(margin, margin), span)
		Sticker.draw_on(canvas, EVENT_MARK_TEXTURE, box)
