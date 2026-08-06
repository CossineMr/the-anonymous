class_name SkillRow
extends Control

## Hàng kĩ năng bị động mà người chơi cục bộ đã mở.
##
## Chưa mở được kĩ năng nào thì cả hàng biến mất, không chiếm một dòng trống
## trong bảng điều khiển. Mỗi kĩ năng chỉ hiện đúng cái tên; nó làm được gì và
## mở ra từ đâu thì nằm trong chú thích khi rê chuột vào.

const SKILL_COLOR := Color("#c9a3e0")
const ICON_SIZE := 15.0
const ICON_GAP := 6.0
const ROW_HEIGHT := 18.0
const FONT_SIZE := 13

var player: Player


func setup(player_: Player) -> void:
	player = player_
	mouse_filter = Control.MOUSE_FILTER_PASS
	refresh()


func refresh() -> void:
	var count := _skills().size()
	visible = count > 0
	custom_minimum_size = Vector2(0.0, ROW_HEIGHT * float(maxi(count, 1)))
	queue_redraw()


func _skills() -> Array:
	return player.passives if player != null else []


## Rê vào hàng nào thì giải thích đúng kĩ năng của hàng ấy.
func _get_tooltip(at_position: Vector2) -> String:
	var list := _skills()
	if list.is_empty():
		return ""
	var index := clampi(int(at_position.y / ROW_HEIGHT), 0, list.size() - 1)
	var id: String = list[index]
	var catalog := Catalog.shared()
	var text := tr(catalog.skill_name(id))
	var note := catalog.skill_note(id)
	if not note.is_empty():
		text += "\n" + tr(note)
	var from := catalog.skill_source(id)
	if not from.is_empty():
		text += "\n\n" + tr(from)
	return text


func _draw() -> void:
	var list := _skills()
	if list.is_empty():
		return
	var font := get_theme_default_font()
	var catalog := Catalog.shared()
	for i in list.size():
		var top := ROW_HEIGHT * float(i)
		Glyph.draw_glyph(self, "star",
			Rect2(0.0, top + (ROW_HEIGHT - ICON_SIZE) * 0.5, ICON_SIZE, ICON_SIZE), SKILL_COLOR)
		var left := ICON_SIZE + ICON_GAP
		draw_string(font, Vector2(left, top + ROW_HEIGHT * 0.5 + float(FONT_SIZE) * 0.36),
			tr(catalog.skill_name(list[i])), HORIZONTAL_ALIGNMENT_LEFT,
			maxf(size.x - left, 40.0), FONT_SIZE, SKILL_COLOR)
