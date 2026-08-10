class_name ActionButton
extends Button

## Nút hành động của lượt: hình chữ nhật, có biểu tượng và tiêu đề hẳn hoi.
##
## Ba đường ra của một lượt — chốt đường đi, bỏ đường đi, đứng yên — trước đây
## chỉ là ba biểu tượng nhỏ xếp ngang, phải rê chuột vào mới biết cái nào là
## cái nào. Ở đây mỗi nút mang màu riêng của việc nó làm (xanh là đồng ý, đỏ là
## bỏ, vàng là dừng lại) và rê chuột vào thì chính màu ấy sáng lên, nên nhận ra
## được nút cần bấm trước cả khi kịp đọc chữ.
##
## Cùng lối vẽ tay với HexButton: bỏ hẳn StyleBox mặc định của Button và tự lo
## cả nền lẫn chữ, nhờ vậy màu của từng nút không phải chạy qua theme chung.

## Ba màu chủ đạo, đặt tên theo việc chứ không theo màu: chỗ gọi nút không cần
## biết "đồng ý" đang là màu gì.
const CONFIRM := Color("#6cd08a")
const CANCEL := Color("#e06c6c")
const WAIT := Color("#f0c674")

const DISABLED_INK := Color("#5a5d66")
const LABEL_SIZE := 15
## Lề trái của biểu tượng và khoảng hở giữa biểu tượng với chữ.
const PAD := 12.0
const LABEL_GAP := 10.0
## Độ dày và số lớp của quầng sáng khi rê chuột.
const GLOW_LAYERS := 3
const GLOW_STEP := 3.0

## Màu riêng của nút. Nền, viền, chữ và quầng sáng đều lấy từ đây.
@export var accent: Color = CONFIRM:
	set(value):
		accent = value
		if is_inside_tree():
			queue_redraw()

## Tên biểu tượng trong Glyph.
@export var glyph: String = "":
	set(value):
		glyph = value
		if is_inside_tree():
			queue_redraw()

## Chữ trên nút. Dùng thay cho `text` vì phần chữ sẵn có của Button bị nền
## trong _draw() phủ mất.
@export var label: String = "":
	set(value):
		label = value
		if is_inside_tree():
			queue_redraw()


## Cỡ mặc định: cao cố định, còn bề ngang thì giãn hết bảng điều khiển để cả
## cột nút thẳng một mạch.
static func make(glyph_name: String, label_text: String, tooltip: String,
		color: Color, height: float = 40.0) -> ActionButton:
	var button := ActionButton.new()
	button.glyph = glyph_name
	button.label = label_text
	button.tooltip_text = tooltip
	button.accent = color
	button.custom_minimum_size = Vector2(0, height)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_ALL
	return button


func _ready() -> void:
	var empty := StyleBoxEmpty.new()
	for slot in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(slot, empty)

	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)


## Chữ do _draw() vẽ tay nên Godot không tự dịch lại được như `text` thường.
func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		queue_redraw()


func _draw() -> void:
	var body := Rect2(Vector2.ZERO, size)
	var lit := (is_hovered() or has_focus()) and not disabled

	if lit:
		# Quầng sáng là mấy lớp viền loe dần ra ngoài, mờ dần: nút như đang toả
		# sáng chứ không chỉ đổi màu.
		for i in GLOW_LAYERS:
			var spread := (i + 1) * GLOW_STEP
			_panel(body.grow(spread), Color(accent.r, accent.g, accent.b, 0.10 - i * 0.03),
				Color(accent.r, accent.g, accent.b, 0.0), 6 + int(spread))

	var fill_alpha := 0.14
	var border_alpha := 0.55
	if disabled:
		fill_alpha = 0.05
		border_alpha = 0.18
	elif is_pressed():
		fill_alpha = 0.40
		border_alpha = 1.0
	elif lit:
		fill_alpha = 0.28
		border_alpha = 1.0
	_panel(body, Color(accent.r, accent.g, accent.b, fill_alpha),
		Color(accent.r, accent.g, accent.b, border_alpha), 6)

	# Biểu tượng và chữ cùng sáng lên với viền, nếu không chữ xám nằm trong
	# khung đang phát sáng trông như nút đã tắt.
	var ink := accent
	if disabled:
		ink = DISABLED_INK
	elif not lit and not is_pressed():
		ink = accent.lerp(Color("#e6e8ec"), 0.35)

	var box := _icon_rect()
	Glyph.draw_glyph(self, glyph, box, ink)

	if label.is_empty():
		return
	var font := get_theme_font("font")
	# draw_string nhận toạ độ đường chân chữ, không phải mép trên.
	var baseline := (size.y + font.get_ascent(LABEL_SIZE) - font.get_descent(LABEL_SIZE)) * 0.5
	var left := box.end.x + LABEL_GAP
	draw_string(font, Vector2(left, baseline), atr(label), HORIZONTAL_ALIGNMENT_LEFT,
		maxf(size.x - left - PAD, 0.0), LABEL_SIZE, ink)


## Biểu tượng nằm hẳn ở cột trái để chữ của cả cột nút bắt đầu thẳng một mạch.
func _icon_rect() -> Rect2:
	# Rộng hơn vẻ ngoài của biểu tượng: draw_glyph còn chừa thêm lề bên trong,
	# nên khung phải nới ra thì nét vẽ mới ngang tầm chữ bên cạnh.
	var side := size.y * 0.62
	return Rect2(Vector2(PAD, (size.y - side) * 0.5), Vector2(side, side))


## Một khung bo góc: Godot không có draw_rect bo góc nên mượn StyleBoxFlat.
func _panel(rect: Rect2, fill: Color, border: Color, radius: int) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.draw(get_canvas_item(), rect)
