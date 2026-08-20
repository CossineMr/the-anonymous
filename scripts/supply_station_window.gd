class_name SupplyStationWindow
extends Control

const SupplyStationModule = preload("res://scripts/modules/supply_station.gd")

signal claimed(result: Dictionary)
signal closed()

const PANEL_SIZE := Vector2(700, 610)
const DIM := Color(0.02, 0.04, 0.03, 0.62)
const PANEL_BG := Color("#13221c")
const PANEL_BORDER := Color("#5bb982")
const TITLE_COLOR := Color("#9fe0b7")
const TEXT_COLOR := Color("#d8e5dc")
const MUTED_COLOR := Color("#93a89b")
const SUCCESS_COLOR := Color("#7fc97f")
const ERROR_COLOR := Color("#e08080")

var _actor: Player
var _panel: PanelContainer
var _content_host: Control
var _title_label_control: Label
var _close_button: Button
var _resource_label: Label
var _choices_box: VBoxContainer
var _used_label: Label
var _status_label: RichTextLabel
var _heart_button: Button
var _supply_button: Button
var _goods_grid: GridContainer
var _goods_scroll: ScrollContainer
var _quantity_inputs: Dictionary = {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	var dim := ColorRect.new()
	dim.color = DIM
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = PANEL_SIZE
	_panel.size = PANEL_SIZE
	_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_panel.add_theme_stylebox_override("panel", _panel_style())
	add_child(_panel)

	# Control thường này là ranh giới kích thước: danh sách hàng trong ScrollContainer
	# có thể dài tùy ý nhưng không được đẩy PanelContainer cao hơn màn hình.
	_content_host = Control.new()
	_content_host.custom_minimum_size = PANEL_SIZE
	_content_host.clip_contents = true
	_panel.add_child(_content_host)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	_content_host.add_child(margin)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 7)
	margin.add_child(content)

	var header := HBoxContainer.new()
	content.add_child(header)
	header.custom_minimum_size = Vector2(0, 34)
	_title_label_control = Label.new()
	_title_label_control.name = "TitleLabel"
	_title_label_control.text = tr("TRẠM TIẾP TẾ")
	_title_label_control.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label_control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label_control.add_theme_color_override("font_color", TITLE_COLOR)
	_title_label_control.add_theme_font_size_override("font_size", 18)
	header.add_child(_title_label_control)
	_close_button = Button.new()
	_close_button.name = "CloseButton"
	_close_button.text = "✕"
	_close_button.tooltip_text = tr("Đóng cửa sổ")
	_close_button.flat = true
	_close_button.custom_minimum_size = Vector2(36, 32)
	_close_button.pressed.connect(close)
	header.add_child(_close_button)

	var intro := RichTextLabel.new()
	intro.bbcode_enabled = true
	intro.fit_content = false
	intro.scroll_active = false
	intro.custom_minimum_size = Vector2(0, 38)
	intro.text = "[color=#d8e5dc]Mỗi người chơi được nhận [b]đúng một quyền lợi[/b] " \
		+ "từ Trạm Tiếp Tế trong suốt ván. Hai phương án loại trừ lẫn nhau.[/color]"
	content.add_child(intro)

	_resource_label = Label.new()
	_resource_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_resource_label.add_theme_color_override("font_color", TITLE_COLOR)
	content.add_child(_resource_label)

	_used_label = Label.new()
	_used_label.text = tr("Bạn đã sử dụng Trạm Tiếp Tế. Hai quyền lợi không thể nhận lại.")
	_used_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_used_label.add_theme_color_override("font_color", MUTED_COLOR)
	content.add_child(_used_label)

	# Dành một hàng cố định cho thông báo hệ thống trước vùng lựa chọn. Như vậy
	# danh sách món dài không thể đẩy dòng thông báo ra ngoài đáy cửa sổ.
	_status_label = RichTextLabel.new()
	_status_label.bbcode_enabled = true
	_status_label.fit_content = false
	_status_label.scroll_active = false
	_status_label.custom_minimum_size = Vector2(0, 42)
	content.add_child(_status_label)

	_choices_box = VBoxContainer.new()
	_choices_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_choices_box.add_theme_constant_override("separation", 10)
	content.add_child(_choices_box)
	_build_heart_choice()
	_build_supply_choice()


func _build_heart_choice() -> void:
	var panel := _choice_panel()
	panel.custom_minimum_size = Vector2(0, 72)
	_choices_box.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var box: VBoxContainer = panel.get_child(0).get_child(0)
	box.add_child(row)
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(copy)
	copy.add_child(_title_label("Phương án A — Hồi phục trái tim"))
	copy.add_child(_body_label("Hồi 1 trái tim; không giảm Đói/Khát và không nhận thực phẩm."))
	_heart_button = Button.new()
	_heart_button.text = tr("Hồi 1 trái tim")
	_heart_button.custom_minimum_size = Vector2(170, 42)
	_heart_button.pressed.connect(_on_claim_heart)
	row.add_child(_heart_button)


func _build_supply_choice() -> void:
	var panel := _choice_panel()
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_choices_box.add_child(panel)
	var box: VBoxContainer = panel.get_child(0).get_child(0)
	box.add_child(_title_label("Phương án B — Thực phẩm và nhu cầu cơ bản"))
	box.add_child(_body_label("Không hồi trái tim; đưa cả Đói và Khát về 0, đồng thời chọn miễn phí tối đa 10 món."))

	# Host Control chặn kích thước tối thiểu của danh sách dài truyền ngược lên
	# VBox/Panel. ScrollContainer chỉ sử dụng đúng vùng 160 px này.
	var scroll_host := Control.new()
	scroll_host.custom_minimum_size = Vector2(0, 160)
	scroll_host.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	scroll_host.clip_contents = true
	box.add_child(scroll_host)
	_goods_scroll = ScrollContainer.new()
	_goods_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_goods_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_goods_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll_host.add_child(_goods_scroll)
	_goods_grid = GridContainer.new()
	_goods_grid.columns = 2
	_goods_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_goods_grid.custom_minimum_size = Vector2(620, 0)
	_goods_grid.add_theme_constant_override("h_separation", 14)
	_goods_grid.add_theme_constant_override("v_separation", 5)
	_goods_scroll.add_child(_goods_grid)

	_supply_button = Button.new()
	_supply_button.text = tr("Nhận tiếp tế (0/10 món)")
	_supply_button.custom_minimum_size = Vector2(240, 42)
	_supply_button.pressed.connect(_on_claim_supplies)
	box.add_child(_supply_button)


func _choice_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _choice_style())
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 7)
	margin.add_child(box)
	return panel


func _title_label(value: String) -> Label:
	var label := Label.new()
	label.text = tr(value)
	label.add_theme_color_override("font_color", TITLE_COLOR)
	label.add_theme_font_size_override("font_size", 15)
	return label


func _body_label(value: String) -> Label:
	var label := Label.new()
	label.text = tr(value)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(400, 32)
	label.add_theme_color_override("font_color", TEXT_COLOR)
	return label


func open(actor: Player) -> void:
	_actor = actor
	_rebuild_goods()
	visible = true
	_panel.size = PANEL_SIZE
	_center_panel()
	_set_status("Bạn chỉ có thể xác nhận một trong hai phương án.", false)
	_refresh_view()


func close() -> void:
	visible = false
	closed.emit()


func _rebuild_goods() -> void:
	for child: Node in _goods_grid.get_children():
		_goods_grid.remove_child(child)
		child.queue_free()
	_quantity_inputs.clear()
	for goods: Dictionary in SupplyStationModule.available_goods():
		var item_id: String = goods.get("id", "")
		var name_label := Label.new()
		name_label.text = "%s  (Đói −%d, Khát −%d)" % [
			goods.get("name", item_id), int(goods.get("hunger", 0)),
			int(goods.get("thirst", 0))]
		name_label.custom_minimum_size = Vector2(500, 30)
		name_label.clip_text = true
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_label.tooltip_text = name_label.text
		name_label.add_theme_color_override("font_color", TEXT_COLOR)
		_goods_grid.add_child(name_label)
		var quantity := SpinBox.new()
		quantity.min_value = 0
		quantity.max_value = SupplyStationModule.MAX_FREE_ITEMS
		quantity.step = 1
		quantity.value = 0
		quantity.allow_greater = false
		quantity.allow_lesser = false
		quantity.custom_minimum_size = Vector2(90, 32)
		quantity.value_changed.connect(func(_value: float) -> void:
			_refresh_selection_count())
		_goods_grid.add_child(quantity)
		_quantity_inputs[item_id] = quantity


func _refresh_view() -> void:
	if _actor == null:
		return
	_resource_label.text = "Hiện có: %d/%d điểm mạng  •  Đói %d  •  Khát %d" % [
		_actor.life, Player.LIFE_MAX, _actor.hunger, _actor.thirst]
	var used := SupplyStationModule.has_used(_actor)
	_choices_box.visible = not used
	_used_label.visible = used
	_heart_button.disabled = used or _actor.life >= Player.LIFE_MAX
	_refresh_selection_count()


func _refresh_selection_count() -> void:
	if _supply_button == null:
		return
	var total := _selected_total()
	_supply_button.text = "Nhận tiếp tế (%d/%d món)" % [
		total, SupplyStationModule.MAX_FREE_ITEMS]
	_supply_button.disabled = SupplyStationModule.has_used(_actor) \
		or total > SupplyStationModule.MAX_FREE_ITEMS
	if total > SupplyStationModule.MAX_FREE_ITEMS:
		_set_status("Bạn đang chọn quá 10 món. Hãy giảm số lượng trước khi xác nhận.", true)


func _selected_total() -> int:
	var total := 0
	for input: SpinBox in _quantity_inputs.values():
		total += int(input.value)
	return total


func _selected_goods() -> Dictionary:
	var result := {}
	for item_id: String in _quantity_inputs:
		var count := int((_quantity_inputs[item_id] as SpinBox).value)
		if count > 0:
			result[item_id] = count
	return result


func _on_claim_heart() -> void:
	_handle_result(SupplyStationModule.claim_heart(_actor))


func _on_claim_supplies() -> void:
	_handle_result(SupplyStationModule.claim_supplies(_actor, _selected_goods()))


func _handle_result(result: Dictionary) -> void:
	_refresh_view()
	_set_status(result.get("text", result.get("reason", "Không thể nhận quyền lợi.")),
		not result.get("ok", false))
	if result.get("ok", false):
		claimed.emit(result)


func _set_status(value: String, is_error: bool) -> void:
	var color := ERROR_COLOR if is_error else SUCCESS_COLOR
	_status_label.text = "[color=#%s]%s[/color]" % [color.to_html(false), value]


func _center_panel() -> void:
	var viewport_size := size if size.x > 0 and size.y > 0 else get_viewport_rect().size
	if viewport_size.x > 0 and viewport_size.y > 0:
		_panel.position = ((viewport_size - _panel.size) * 0.5).floor()


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_BG
	style.border_color = PANEL_BORDER
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.shadow_color = Color(0, 0, 0, 0.65)
	style.shadow_size = 14
	return style


func _choice_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#1a2d24")
	style.border_color = Color("#315e45")
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	return style
