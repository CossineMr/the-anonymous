class_name ConfirmWindow
extends Control

## Cửa sổ hỏi lại trước một việc không lấy lại được.
##
## Chỉ một câu hỏi và hai lối trả lời: làm, hoặc thôi. Cửa sổ không biết việc
## được hỏi là việc gì — nó nhận một câu hỏi, bắn lại tín hiệu, và nơi gọi tự lo
## phần còn lại.
##
## Khung này KHÔNG dùng chung với cửa sổ sự kiện, dù trông giống hệt. Cửa sổ sự
## kiện là một mảng của lượt chơi: sang vòng mới, vào ca làm hay gặp biến cố là
## nó bị thay trang ngay. Câu hỏi "có rời ván không" thì phải đứng yên chờ người
## chơi trả lời, kể cả khi cả bàn vừa sang vòng mới.

## Người chơi đã chọn "làm".
signal confirmed()

## Người chơi đã chọn "thôi", bằng nút hay bằng Esc.
signal cancelled()

const PANEL_WIDTH := 420.0

const DIM := Color(0.02, 0.02, 0.03, 0.62)
const PANEL_BG := Color("#14161b")
const PANEL_LINE := Color("#3a3d46")
const TITLE_COLOR := Color("#f0c674")
const BODY_COLOR := Color("#c8ccd4")

var _title: Label
var _body: Label
var _yes: Button
var _no: Button


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# Chặn chuột lại: đang có câu hỏi treo thì không bấm được gì phía sau nữa.
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	var dim := ColorRect.new()
	dim.color = DIM
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style())
	center.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_%s" % side, 22)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_%s" % side, 18)
	panel.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)

	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 20)
	_title.add_theme_color_override("font_color", TITLE_COLOR)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	column.add_child(_title)

	_body = Label.new()
	_body.add_theme_color_override("font_color", BODY_COLOR)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	column.add_child(_body)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)

	# "Thôi" đứng trước và giữ tiêu điểm: bấm nhầm rồi gõ Enter theo quán tính
	# thì cũng chỉ đóng cửa sổ lại chứ không mất ván.
	_no = Button.new()
	_no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_no.pressed.connect(_on_no)
	row.add_child(_no)

	_yes = Button.new()
	_yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_yes.pressed.connect(_on_yes)
	row.add_child(_yes)


func is_open() -> bool:
	return visible


## Đặt câu hỏi ra màn hình. Nhãn hai nút nói thẳng ra việc sắp làm chứ không
## phải "Có/Không" — đọc nút là biết bấm vào thì chuyện gì xảy ra.
func ask(title: String, body: String, yes_label: String, no_label: String) -> void:
	# Cửa sổ này dựng lúc bàn đấu còn chưa được cấp kích thước, mà Control đang
	# ẩn thì không được chia lại khổ, nên phải tự xin đúng khổ màn hình mỗi lần
	# mở ra — không thì nó cứ giữ khung neo sai từ lúc _ready().
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title.text = I18n.text(title)
	_body.text = I18n.text(body)
	_yes.text = I18n.text(yes_label)
	_no.text = I18n.text(no_label)
	visible = true
	_no.grab_focus()


func close() -> void:
	visible = false


## Bấm Esc là thôi, khỏi phải rê chuột lên nút.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and (event as InputEventKey).pressed \
			and (event as InputEventKey).keycode == KEY_ESCAPE:
		accept_event()
		_on_no()


func _on_yes() -> void:
	close()
	confirmed.emit()


func _on_no() -> void:
	close()
	cancelled.emit()


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_BG
	style.border_color = PANEL_LINE
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	return style
