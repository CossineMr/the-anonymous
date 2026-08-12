class_name EventWindow
extends Control

## Cửa sổ sự kiện phủ lên bàn đấu: một khung giữa màn hình gồm tiêu đề, lời kể
## và các lựa chọn.
##
## Cửa sổ này không biết gì về luật chơi. Nó chỉ nhận một trang nội dung, vẽ ra,
## rồi báo lại mã lựa chọn mà người chơi bấm. Việc trang nào nối tiếp trang nào
## là chuyện của nơi gọi.
##
## Toàn bộ khung được dựng bằng mã như những nút khác trong dự án, nên không cần
## thêm cảnh con nào.

## Người chơi vừa bấm một lựa chọn. `pick` là mã lựa chọn của trang đang mở.
signal chose(pick: String)

const PANEL_WIDTH := 640.0

## Vùng lời kể cao tối đa chừng này; dài hơn thì cuộn trong khung.
const BODY_MAX_HEIGHT := 320.0

## Tốc độ gõ chữ. Lời kể dài vẫn phải đọc được trong một lượt suy nghĩ nên gõ
## khá nhanh, và bấm một cái là hiện hết ngay.
const CHARS_PER_SECOND := 70.0

const DIM := Color(0.02, 0.02, 0.03, 0.62)
const PANEL_BG := Color("#14161b")
const PANEL_LINE := Color("#3a3d46")
const TITLE_COLOR := Color("#f0c674")

## Màu các bước của một quy trình: chưa tới, đã qua, và hỏng tại đây.
const STEP_WAITING := Color("#6b6f79")
const STEP_DONE := Color("#7fc97f")
const STEP_FAILED := Color("#e0574f")

## Màu chữ của dòng mô tả hiệu ứng bên dưới mỗi lựa chọn.
const CHOICE_DESC := Color("#9a9daa")

var _panel: PanelContainer
var _title: Label
var _scroll: ScrollContainer
var _body: RichTextLabel
var _steps_box: VBoxContainer
var _choices: VBoxContainer
var _typing: Tween
var _process: Tween


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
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

	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _panel_style())
	center.add_child(_panel)

	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_%s" % side, 22)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_%s" % side, 18)
	_panel.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)

	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 20)
	_title.add_theme_color_override("font_color", TITLE_COLOR)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	column.add_child(_title)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	column.add_child(_scroll)

	_body = RichTextLabel.new()
	_body.bbcode_enabled = true
	_body.fit_content = true
	_body.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	_body.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(_body)

	_steps_box = VBoxContainer.new()
	_steps_box.add_theme_constant_override("separation", 4)
	_steps_box.visible = false
	column.add_child(_steps_box)

	_choices = VBoxContainer.new()
	_choices.add_theme_constant_override("separation", 6)
	column.add_child(_choices)


func is_open() -> bool:
	return visible


## Mở một trang nội dung. `page` gồm: title, body, typing (bật hiệu ứng gõ chữ)
## và choices — mảng { id, label, desc }. `desc` không bắt buộc: dòng chú thích
## nhỏ hiện ngay dưới nút, thường để báo trước hiệu ứng/thay đổi thông số nếu
## chọn nút đó.
func show_page(page: Dictionary) -> void:
	_clear_process()
	_title.text = I18n.text(page.get("title", ""))
	_set_body(I18n.text(page.get("body", "")), page.get("typing", false))
	_build_choices(page.get("choices", []))
	visible = true


## Chạy hoạt ảnh một quy trình nhiều bước ngay trong cửa sổ đang mở.
##
## Từng bước sáng dần từ xám sang xanh lục theo nhịp `step_seconds`. Hỏng ở bước
## nào thì bước đó chuyển đỏ và lý do hiện ngay bên dưới; các bước sau không
## chạy nữa. Xong xuôi mới hiện lựa chọn đóng cửa sổ.
func show_process(title: String, steps: Array, reached: int, reason: String,
		step_seconds: float, closing: String, close_pick: String) -> void:
	_clear_process()
	_title.text = I18n.text(title)
	_set_body("", false)
	_build_choices([])
	_steps_box.visible = true
	visible = true

	var rows: Array[Label] = []
	for i in steps.size():
		var row := Label.new()
		row.text = "%d. %s" % [i + 1, I18n.text(steps[i])]
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
		row.add_theme_color_override("font_color", STEP_WAITING)
		_steps_box.add_child(row)
		rows.append(row)

	var note := Label.new()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	note.visible = false
	_steps_box.add_child(note)

	var failed_at := reached if reached < steps.size() else -1
	_process = create_tween()
	for i in steps.size():
		if failed_at >= 0 and i > failed_at:
			break
		var row: Label = rows[i]
		var color := STEP_FAILED if i == failed_at else STEP_DONE
		_process.tween_interval(step_seconds)
		_process.tween_callback(func() -> void:
			row.add_theme_color_override("font_color", color)
		)
	_process.tween_callback(func() -> void:
		note.text = I18n.text(reason if failed_at >= 0 else closing)
		note.add_theme_color_override("font_color",
			STEP_FAILED if failed_at >= 0 else STEP_DONE)
		note.visible = true
		_build_choices([{"id": close_pick, "label": "Đóng"}])
	)


func close() -> void:
	_stop_typing()
	_clear_process()
	visible = false


## Bấm vào phần lời kể thì bỏ qua hiệu ứng gõ chữ, hiện hết ngay.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_stop_typing()


func _set_body(text: String, typing: bool) -> void:
	_stop_typing()
	_body.text = text
	_body.visible_ratio = 1.0
	# Khung lời kể co theo nội dung, chỉ cuộn khi đoạn văn quá dài. Phải chờ
	# một khung hình thì RichTextLabel mới đo xong chiều cao thật.
	call_deferred("_fit_body")
	if not typing or text.is_empty():
		return
	_body.visible_ratio = 0.0
	_typing = create_tween()
	_typing.tween_property(_body, "visible_ratio", 1.0,
		float(text.length()) / CHARS_PER_SECOND)


func _fit_body() -> void:
	_scroll.custom_minimum_size = Vector2(
		PANEL_WIDTH, minf(_body.get_content_height(), BODY_MAX_HEIGHT))


func _stop_typing() -> void:
	if _typing != null and _typing.is_valid():
		_typing.kill()
	_typing = null
	_body.visible_ratio = 1.0


func _clear_process() -> void:
	if _process != null and _process.is_valid():
		_process.kill()
	_process = null
	for child in _steps_box.get_children():
		_steps_box.remove_child(child)
		child.queue_free()
	_steps_box.visible = false


## Dựng lại hàng lựa chọn. Gỡ hẳn khỏi cây chứ không chỉ queue_free(), nếu
## không hàng cũ còn nằm đó tới hết khung hình và chồng lên hàng mới.
func _build_choices(choices: Array) -> void:
	for child in _choices.get_children():
		_choices.remove_child(child)
		child.queue_free()
	for choice: Dictionary in choices:
		var button := Button.new()
		button.text = I18n.text(choice.get("label", ""))
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
		var pick: String = choice.get("id", "")
		button.pressed.connect(func() -> void: chose.emit(pick))
		_choices.add_child(button)

		var desc: String = choice.get("desc", "")
		if not desc.is_empty():
			var note := Label.new()
			note.text = I18n.text(desc)
			note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			note.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
			note.add_theme_font_size_override("font_size", 12)
			note.add_theme_color_override("font_color", CHOICE_DESC)
			_choices.add_child(note)


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_BG
	style.border_color = PANEL_LINE
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	return style
