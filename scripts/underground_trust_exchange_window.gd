class_name UndergroundTrustExchangeWindow
extends Control

const UndergroundTrustExchangeModule = preload(
	"res://scripts/modules/underground_trust_exchange.gd"
)

signal traded(result: Dictionary)
signal closed()

const PANEL_SIZE := Vector2(560, 390)
const DIM := Color(0.02, 0.02, 0.04, 0.58)
const PANEL_BG := Color("#151421")
const PANEL_BORDER := Color("#7657c8")
const TITLE_COLOR := Color("#c7b6ff")
const TEXT_COLOR := Color("#d8d5e4")
const MUTED_COLOR := Color("#9691a8")
const SUCCESS_COLOR := Color("#7fc97f")
const ERROR_COLOR := Color("#e08080")

var _actor: Player
var _panel: PanelContainer
var _drag_handle: HBoxContainer
var _close_button: Button
var _resource_label: Label
var _status_label: RichTextLabel
var _money_units: SpinBox
var _reputation_units: SpinBox
var _money_trade_label: Label
var _reputation_trade_label: Label
var _money_trade_button: Button
var _reputation_trade_button: Button
var _refreshing := false
var _dragging := false
var _drag_offset := Vector2.ZERO


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	resized.connect(_keep_panel_in_bounds)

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

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	_panel.add_child(margin)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	margin.add_child(content)

	_drag_handle = HBoxContainer.new()
	_drag_handle.custom_minimum_size = Vector2(0, 34)
	_drag_handle.mouse_filter = Control.MOUSE_FILTER_STOP
	_drag_handle.mouse_default_cursor_shape = Control.CURSOR_MOVE
	_drag_handle.gui_input.connect(_on_drag_handle_gui_input)
	content.add_child(_drag_handle)
	var title := Label.new()
	title.text = tr("SÀN TÍN NHIỆM NGẦM")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_color_override("font_color", TITLE_COLOR)
	title.add_theme_font_size_override("font_size", 17)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drag_handle.add_child(title)
	_close_button = Button.new()
	_close_button.name = "CloseButton"
	_close_button.text = "✕"
	_close_button.tooltip_text = tr("Đóng cửa sổ")
	_close_button.flat = true
	_close_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_close_button.custom_minimum_size = Vector2(36, 32)
	_close_button.pressed.connect(close)
	_drag_handle.add_child(_close_button)

	var intro := RichTextLabel.new()
	intro.bbcode_enabled = true
	intro.fit_content = false
	intro.scroll_active = false
	intro.custom_minimum_size = Vector2(0, 45)
	intro.text = "[color=#d8d5e4]Quy đổi hai chiều giữa [b]Tiền[/b] và " \
		+ "[b]Uy tín công dân[/b]. Hãy kiểm tra số lượng trước khi xác nhận.[/color]"
	content.add_child(intro)

	_resource_label = Label.new()
	_resource_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_resource_label.add_theme_color_override("font_color", TITLE_COLOR)
	_resource_label.add_theme_font_size_override("font_size", 14)
	content.add_child(_resource_label)

	var directions := HBoxContainer.new()
	directions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	directions.add_theme_constant_override("separation", 10)
	content.add_child(directions)
	_build_money_to_reputation_panel(directions)
	_build_reputation_to_money_panel(directions)

	_status_label = RichTextLabel.new()
	_status_label.bbcode_enabled = true
	_status_label.fit_content = false
	_status_label.scroll_active = false
	_status_label.custom_minimum_size = Vector2(0, 42)
	_status_label.text = "[color=#9691a8]Bạn có thể giao dịch nhiều lần khi còn đủ tài nguyên.[/color]"
	content.add_child(_status_label)

func _build_money_to_reputation_panel(parent: HBoxContainer) -> void:
	var box := _trade_panel("Tiền → Uy tín công dân",
		"Dùng tiền hiện có để tăng Uy tín công dân.")
	parent.add_child(box["panel"])
	_money_units = box["units"]
	_money_trade_label = box["conversion"]
	_money_trade_button = box["button"]
	_money_units.value_changed.connect(func(_value: float) -> void: _refresh_trade_labels())
	_money_trade_button.pressed.connect(_on_money_to_reputation)


func _build_reputation_to_money_panel(parent: HBoxContainer) -> void:
	var box := _trade_panel("Uy tín công dân → Tiền",
		"Dùng một phần Uy tín công dân hiện có để nhận tiền.")
	parent.add_child(box["panel"])
	_reputation_units = box["units"]
	_reputation_trade_label = box["conversion"]
	_reputation_trade_button = box["button"]
	_reputation_units.value_changed.connect(func(_value: float) -> void: _refresh_trade_labels())
	_reputation_trade_button.pressed.connect(_on_reputation_to_money)


func _trade_panel(title_text: String, description: String) -> Dictionary:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(250, 176)
	panel.add_theme_stylebox_override("panel", _trade_panel_style())
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(margin)
	var content := VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 6)
	margin.add_child(content)
	var title := Label.new()
	title.text = tr(title_text)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", TITLE_COLOR)
	title.add_theme_font_size_override("font_size", 13)
	content.add_child(title)
	var desc := Label.new()
	desc.text = tr(description)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Có chiều rộng tối thiểu để Label tự xuống dòng không báo chiều cao khổng lồ
	# trong lần Container tính kích thước đầu tiên.
	desc.custom_minimum_size = Vector2(210, 38)
	desc.add_theme_color_override("font_color", MUTED_COLOR)
	desc.add_theme_font_size_override("font_size", 12)
	content.add_child(desc)
	var unit_row := HBoxContainer.new()
	unit_row.alignment = BoxContainer.ALIGNMENT_CENTER
	unit_row.add_child(_label("Số đơn vị:"))
	var units := SpinBox.new()
	units.min_value = 1
	units.max_value = 1
	units.step = 1
	units.value = 1
	units.allow_greater = false
	units.allow_lesser = false
	units.custom_minimum_size = Vector2(82, 30)
	unit_row.add_child(units)
	content.add_child(unit_row)
	var conversion := Label.new()
	conversion.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	conversion.add_theme_color_override("font_color", TEXT_COLOR)
	content.add_child(conversion)
	var button := Button.new()
	button.text = tr("Xác nhận quy đổi")
	button.custom_minimum_size = Vector2(170, 34)
	content.add_child(button)
	return {"panel": panel, "units": units, "conversion": conversion, "button": button}


func _label(text_value: String) -> Label:
	var label := Label.new()
	label.text = tr(text_value)
	label.add_theme_color_override("font_color", TEXT_COLOR)
	return label


func open(actor: Player) -> void:
	_actor = actor
	_dragging = false
	visible = true
	_panel.size = PANEL_SIZE
	_center_panel()
	_refresh_view()


func close() -> void:
	_dragging = false
	visible = false
	closed.emit()


func _center_panel() -> void:
	var bounds := _window_bounds()
	if bounds.x > 0 and bounds.y > 0:
		_panel.position = ((bounds - _panel.size) * 0.5).floor()
		_keep_panel_in_bounds()


func _on_drag_handle_gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton:
		return
	var mouse_button := event as InputEventMouseButton
	if mouse_button.button_index != MOUSE_BUTTON_LEFT:
		return
	if mouse_button.pressed:
		_dragging = true
		_drag_offset = _event_position_in_window(mouse_button) - _panel.position
	else:
		_dragging = false
	accept_event()


func _input(event: InputEvent) -> void:
	if not visible or not _dragging:
		return
	if event is InputEventMouseMotion:
		_panel.position = _clamped_panel_position(
			_event_position_in_window(event as InputEventMouseMotion) - _drag_offset)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mouse_button := event as InputEventMouseButton
		if mouse_button.button_index == MOUSE_BUTTON_LEFT and not mouse_button.pressed:
			_dragging = false
			get_viewport().set_input_as_handled()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _event_position_in_window(event: InputEventMouse) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * event.global_position


func _window_bounds() -> Vector2:
	if size.x > 0 and size.y > 0:
		return size
	return get_viewport_rect().size


func _clamped_panel_position(candidate: Vector2) -> Vector2:
	var bounds := _window_bounds()
	return Vector2(
		clampf(candidate.x, 0.0, maxf(bounds.x - _panel.size.x, 0.0)),
		clampf(candidate.y, 0.0, maxf(bounds.y - _panel.size.y, 0.0))
	)


func _keep_panel_in_bounds() -> void:
	if _panel != null:
		_panel.position = _clamped_panel_position(_panel.position)


func _refresh_view() -> void:
	if _actor == null:
		return
	_refreshing = true
	_resource_label.text = "Hiện có: %d $  •  %d/%d Uy tín công dân" % [
		_actor.money, _actor.reputation, Player.REPUTATION_MAX]
	var money_max := UndergroundTrustExchangeModule.max_money_to_reputation_units(_actor)
	var reputation_max := UndergroundTrustExchangeModule.max_reputation_to_money_units(_actor)
	_money_units.max_value = maxi(money_max, 1)
	_reputation_units.max_value = maxi(reputation_max, 1)
	_money_units.value = clampi(int(_money_units.value), 1, maxi(money_max, 1))
	_reputation_units.value = clampi(int(_reputation_units.value), 1, maxi(reputation_max, 1))
	_money_units.editable = money_max > 0
	_reputation_units.editable = reputation_max > 0
	_money_trade_button.disabled = money_max <= 0
	_reputation_trade_button.disabled = reputation_max <= 0
	_refreshing = false
	_refresh_trade_labels()


func _refresh_trade_labels() -> void:
	if _refreshing or _money_units == null or _reputation_units == null:
		return
	var money_units := int(_money_units.value)
	var reputation_units := int(_reputation_units.value)
	_money_trade_label.text = "%d $  →  %d Uy tín" % [
		UndergroundTrustExchangeModule.MONEY_TO_REPUTATION_COST * money_units,
		UndergroundTrustExchangeModule.MONEY_TO_REPUTATION_GAIN * money_units]
	_reputation_trade_label.text = "%d Uy tín  →  %d $" % [
		UndergroundTrustExchangeModule.REPUTATION_TO_MONEY_COST * reputation_units,
		UndergroundTrustExchangeModule.REPUTATION_TO_MONEY_GAIN * reputation_units]


func _on_money_to_reputation() -> void:
	_handle_result(UndergroundTrustExchangeModule.exchange_money_for_reputation(
		_actor, int(_money_units.value)))


func _on_reputation_to_money() -> void:
	_handle_result(UndergroundTrustExchangeModule.exchange_reputation_for_money(
		_actor, int(_reputation_units.value)))


func _handle_result(result: Dictionary) -> void:
	var color := SUCCESS_COLOR.to_html(false) if result.get("ok", false) \
		else ERROR_COLOR.to_html(false)
	_status_label.text = "[color=#%s]%s[/color]" % [color,
		result.get("text", result.get("reason", "Không thể thực hiện giao dịch."))]
	if result.get("ok", false):
		traded.emit(result)
	_refresh_view()


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_BG
	style.border_color = PANEL_BORDER
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.shadow_color = Color(0, 0, 0, 0.65)
	style.shadow_size = 14
	return style


func _trade_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#1d1b2b")
	style.border_color = Color("#41365f")
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	return style
