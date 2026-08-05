class_name WalletRow
extends Control

## Hàng nằm ngay dưới hai thanh đói khát: tiền mặt bên trái, uy tín công dân
## bên phải.
##
## Cả hai đều là con số của riêng người chơi cục bộ — không ai thấy được ví hay
## uy tín của người khác.

const MONEY_COLOR := Color("#e8c96a")
const REPUTATION_COLOR := Color("#7fb6e8")

const ICON_SIZE := 15.0
const ICON_GAP := 6.0
const ROW_HEIGHT := 18.0
const FONT_SIZE := 13

var player: Player


func setup(player_: Player) -> void:
	player = player_
	custom_minimum_size = Vector2(0.0, ROW_HEIGHT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	refresh()


func refresh() -> void:
	queue_redraw()


## Rê chuột vào nửa nào thì chỉ giải thích nửa đó — hai con số này không liên
## quan gì nhau nên gộp chung một chú thích chỉ tổ rối.
func _get_tooltip(at_position: Vector2) -> String:
	if player == null:
		return ""
	if at_position.x < size.x * 0.5:
		return tr("Tiền mặt: %d $ — nhà nước trợ cấp %d $ mỗi %d lượt.") \
			% [player.money, Player.SUBSIDY, Player.SUBSIDY_EVERY]
	return tr("Uy tín công dân: %d/%d — mức ảnh hưởng của bạn với xã hội.") \
		% [player.reputation, Player.REPUTATION_MAX]


func _draw() -> void:
	if player == null:
		return
	# Chia đôi bề ngang: ví bám mép trái, uy tín bắt đầu ở đúng giữa hàng. Uy
	# tín chỉ có con số, ngôi sao đã nói thay tên rồi.
	_draw_cell(0.0, "coin", "%d $" % player.money, MONEY_COLOR)
	_draw_cell(size.x * 0.5, "star", "%d" % player.reputation, REPUTATION_COLOR)


func _draw_cell(x: float, icon: String, text: String, color: Color) -> void:
	var icon_top := (ROW_HEIGHT - ICON_SIZE) * 0.5
	Glyph.draw_glyph(self, icon, Rect2(x, icon_top, ICON_SIZE, ICON_SIZE), color)

	var font := get_theme_default_font()
	var baseline := ROW_HEIGHT * 0.5 + float(FONT_SIZE) * 0.36
	var text_x := x + ICON_SIZE + ICON_GAP
	draw_string(font, Vector2(text_x, baseline), text,
		HORIZONTAL_ALIGNMENT_LEFT, maxf(size.x * 0.5 - ICON_SIZE - ICON_GAP, 20.0),
		FONT_SIZE, color)
