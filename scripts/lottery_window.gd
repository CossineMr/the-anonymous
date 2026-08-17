class_name LotteryWindow
extends Control

## Cửa sổ Quầy sổ số may mắn:
## - 50 mã số xếp thành 5 hàng x 10 cột.
## - Người chơi chọn / bỏ chọn từng mã số.
## - Tự động tính toán số vé miễn phí (3 vé đầu tiên) và vé mua thêm (150 $/vé).
## - Nút [Xác nhận] / [Xác nhận mua với n $] và [Rời đi].
## - Báo kết quả gửi vào FLOW sau 4 lượt.

signal submitted(selected_codes: Array[String], session: Dictionary)
signal closed()

const PANEL_WIDTH := 780.0
const PANEL_HEIGHT := 580.0

const DIM := Color(0.02, 0.02, 0.03, 0.75)
const PANEL_BG := Color("#16181f")
const PANEL_BORDER := Color("#4a3c28")
const TITLE_COLOR := Color("#f0c674")
const TEXT_COLOR := Color("#d6d8e0")
const MUTED_COLOR := Color("#8a8d98")
const HIGHLIGHT_COLOR := Color("#7fc97f")
const GOLD_COLOR := Color("#e0a34f")

var _dim: ColorRect
var _panel: PanelContainer
var _content_box: VBoxContainer
var _header_box: HBoxContainer

var _title_label: Label
var _header_close_btn: Button
var _desc_label: RichTextLabel
var _grid_container: GridContainer
var _status_label: RichTextLabel
var _button_row: HBoxContainer
var _confirm_button: Button
var _leave_button: Button

# Trạng thái phiên
var _actor: Player
var _round_number: int
var _match_seed: int
var _session: Dictionary = {}
var _selected_codes: Array[String] = []
var _code_buttons: Dictionary = {} # code -> Button

var _is_confirmed_view := false
var _dragging := false
var _drag_offset := Vector2.ZERO
var _moved := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	_dim = ColorRect.new()
	_dim.color = DIM
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			close()
	)
	add_child(_dim)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(PANEL_WIDTH, PANEL_HEIGHT)
	_panel.size = Vector2(PANEL_WIDTH, PANEL_HEIGHT)
	_panel.add_theme_stylebox_override("panel", _panel_style())
	add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	_panel.add_child(margin)

	_content_box = VBoxContainer.new()
	_content_box.add_theme_constant_override("separation", 10)
	margin.add_child(_content_box)

	# --- Thanh tiêu đề hỗ trợ kéo thả ---
	_header_box = HBoxContainer.new()
	_header_box.mouse_filter = Control.MOUSE_FILTER_STOP
	_header_box.mouse_default_cursor_shape = Control.CURSOR_MOVE
	_header_box.tooltip_text = tr("Kéo để di chuyển cửa sổ · Bấm đúp để đưa về giữa")
	_header_box.gui_input.connect(_on_header_input)
	_content_box.add_child(_header_box)

	var spacer_left := Control.new()
	spacer_left.custom_minimum_size = Vector2(30, 0)
	spacer_left.mouse_filter = Control.MOUSE_FILTER_PASS
	_header_box.add_child(spacer_left)

	_title_label = Label.new()
	_title_label.add_theme_color_override("font_color", TITLE_COLOR)
	_title_label.add_theme_font_size_override("font_size", 18)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_header_box.add_child(_title_label)

	_header_close_btn = Button.new()
	_header_close_btn.text = "✕"
	_header_close_btn.flat = true
	_header_close_btn.custom_minimum_size = Vector2(30, 30)
	_header_close_btn.focus_mode = Control.FOCUS_NONE
	_header_close_btn.tooltip_text = tr("Đóng cửa sổ")
	_header_close_btn.add_theme_color_override("font_color", Color("#8a8d98"))
	_header_close_btn.add_theme_color_override("font_hover_color", Color("#ffffff"))
	_header_close_btn.pressed.connect(func() -> void: close())
	_header_box.add_child(_header_close_btn)

	_desc_label = RichTextLabel.new()
	_desc_label.bbcode_enabled = true
	_desc_label.fit_content = true
	_desc_label.scroll_active = false
	_desc_label.add_theme_font_size_override("normal_font_size", 12)
	_desc_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_content_box.add_child(_desc_label)

	var grid_panel := PanelContainer.new()
	grid_panel.add_theme_stylebox_override("panel", _grid_panel_style())
	_content_box.add_child(grid_panel)

	var grid_margin := MarginContainer.new()
	grid_margin.add_theme_constant_override("margin_left", 8)
	grid_margin.add_theme_constant_override("margin_right", 8)
	grid_margin.add_theme_constant_override("margin_top", 8)
	grid_margin.add_theme_constant_override("margin_bottom", 8)
	grid_panel.add_child(grid_margin)

	_grid_container = GridContainer.new()
	_grid_container.columns = LotteryStall.COLS
	_grid_container.add_theme_constant_override("h_separation", 6)
	_grid_container.add_theme_constant_override("v_separation", 6)
	grid_margin.add_child(_grid_container)

	_status_label = RichTextLabel.new()
	_status_label.bbcode_enabled = true
	_status_label.fit_content = true
	_status_label.scroll_active = false
	_status_label.add_theme_font_size_override("normal_font_size", 13)
	_status_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_content_box.add_child(_status_label)

	_button_row = HBoxContainer.new()
	_button_row.add_theme_constant_override("separation", 16)
	_button_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_content_box.add_child(_button_row)

	_leave_button = Button.new()
	_leave_button.custom_minimum_size = Vector2(140, 42)
	_leave_button.text = tr("Rời đi")
	_leave_button.add_theme_color_override("font_color", Color("#d99a9a"))
	_leave_button.pressed.connect(func() -> void: close())
	_button_row.add_child(_leave_button)

	_confirm_button = Button.new()
	_confirm_button.custom_minimum_size = Vector2(240, 42)
	_confirm_button.text = tr("Xác nhận")
	_confirm_button.pressed.connect(_on_confirm_pressed)
	_button_row.add_child(_confirm_button)

	resized.connect(func() -> void:
		if _moved:
			_clamp_panel()
		else:
			_center_panel()
	)


func _on_header_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and mb.double_click:
				accept_event()
				_moved = false
				_center_panel()
				return
			_dragging = mb.pressed
			if _dragging:
				_moved = true
				_drag_offset = _panel.position - get_local_mouse_position()
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_panel.position = get_local_mouse_position() + _drag_offset
		_clamp_panel()
		accept_event()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		accept_event()
		close()
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and _dragging:
			_dragging = false


func _center_panel() -> void:
	var vp_size := size if size.x > 0.0 and size.y > 0.0 else Vector2(1600.0, 900.0)
	var panel_size := _panel.size if _panel.size.x > 0.0 else Vector2(PANEL_WIDTH, PANEL_HEIGHT)
	_panel.position = (vp_size - panel_size) * 0.5
	_clamp_panel()


func _clamp_panel() -> void:
	if not is_instance_valid(_panel):
		return
	var vp_size := size if size.x > 0.0 and size.y > 0.0 else Vector2(1600.0, 900.0)
	var panel_size := _panel.size if _panel.size.x > 0.0 else Vector2(PANEL_WIDTH, PANEL_HEIGHT)
	_panel.position.x = clampf(_panel.position.x, 0.0, maxf(vp_size.x - panel_size.x, 0.0))
	_panel.position.y = clampf(_panel.position.y, 0.0, maxf(vp_size.y - panel_size.y, 0.0))


## Mở cửa sổ Quầy sổ số cho người chơi
func open(actor: Player, round_number: int, match_seed: int) -> void:
	_actor = actor
	_round_number = round_number
	_match_seed = match_seed
	_selected_codes.clear()
	_is_confirmed_view = false
	_dragging = false

	_session = LotteryStall.generate_session(actor, round_number, match_seed)
	_build_ui()
	visible = true
	if not _moved:
		_center_panel()
	else:
		_clamp_panel()


func close() -> void:
	visible = false
	_dragging = false
	_selected_codes.clear()
	closed.emit()


func _build_ui() -> void:
	_title_label.text = tr("🎟️ QUẦY SỔ SỐ MAY MẮN")
	_desc_label.text = "[center]" + tr("Chọn các mã số may mắn của bạn trong bảng 50 số dưới đây.\n" \
		+ "[color=#e0a34f][b]Mỗi người chơi chỉ được phép tham gia Quầy sổ số DUY NHẤT 1 LẦN trong suốt ván chơi.[/b][/color]\n" \
		+ "[color=#9fd39f]3 lượt chọn đầu tiên miễn phí[/color], mỗi vé mua thêm giá [color=#e0a34f]150 $[/color]/vé.\n" \
		+ "[color=#8a8d98]Cơ cấu giải: 1 Giải Độc Đắc (999 $), 2 Giải Nhất (666 $), 3 Giải Nhì (333 $), 4 Giải Ba (1 $ + 1 ly Trà đá).[/color]") + "[/center]"

	# Dựng 50 nút trong Grid
	for child in _grid_container.get_children():
		_grid_container.remove_child(child)
		child.queue_free()
	_code_buttons.clear()

	var codes: Array = _session.get("codes", [])
	for code_variant in codes:
		var code := String(code_variant)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(64, 34)
		btn.text = code
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 12)
		btn.pressed.connect(func() -> void: _toggle_code(code))
		_code_buttons[code] = btn
		_grid_container.add_child(btn)

	_leave_button.visible = true
	_leave_button.text = tr("Rời đi")
	_confirm_button.visible = true
	_refresh_selection_ui()


func _toggle_code(code: String) -> void:
	if _selected_codes.has(code):
		_selected_codes.erase(code)
	else:
		_selected_codes.append(code)
	_refresh_selection_ui()


func _refresh_selection_ui() -> void:
	# Cập nhật style các nút mã số
	for code: String in _code_buttons:
		var btn: Button = _code_buttons[code]
		var is_selected := _selected_codes.has(code)
		if is_selected:
			btn.text = "✓ %s" % code
			btn.add_theme_color_override("font_color", Color("#ffffff"))
			btn.add_theme_stylebox_override("normal", _button_selected_style())
			btn.add_theme_stylebox_override("hover", _button_selected_style())
		else:
			btn.text = code
			btn.remove_theme_color_override("font_color")
			btn.add_theme_stylebox_override("normal", _button_normal_style())
			btn.add_theme_stylebox_override("hover", _button_hover_style())

	# Cập nhật dòng trạng thái và nút xác nhận
	var count := _selected_codes.size()
	var cost_info := LotteryStall.calculate_cost(_actor, count)
	var free_left: int = cost_info["free_left"]
	var free_taken: int = cost_info["free_taken"]
	var buy_taken: int = cost_info["buy_taken"]
	var cost: int = cost_info["cost"]

	var status_text := "[center]" + (tr("Đã chọn: [color=#9fd39f][b]%d[/b] mã số[/color]") % count)
	status_text += "  |  " + (tr("Lượt miễn phí còn lại: [color=#f0c674]%d[/color]") % free_left)
	if buy_taken > 0:
		status_text += "  |  " + (tr("Mua thêm: [color=#e0a34f][b]%d vé[/b] (%d $)[/color]") % [buy_taken, cost])
	status_text += "[/center]"
	_status_label.text = status_text

	if count == 0:
		_confirm_button.disabled = true
		_confirm_button.text = tr("Chưa chọn mã số")
		_confirm_button.add_theme_color_override("font_color", MUTED_COLOR)
		_confirm_button.add_theme_stylebox_override("normal", _confirm_style(false))
	elif cost == 0:
		_confirm_button.disabled = false
		_confirm_button.text = tr("Xác nhận (%d vé miễn phí)") % count
		_confirm_button.add_theme_color_override("font_color", Color("#ffffff"))
		_confirm_button.add_theme_stylebox_override("normal", _confirm_style(true, Color("#2d7d46")))
		_confirm_button.add_theme_stylebox_override("hover", _confirm_style(true, Color("#369654")))
	else:
		_confirm_button.disabled = (_actor != null and _actor.money < cost)
		if _actor != null and _actor.money < cost:
			_confirm_button.text = tr("Không đủ tiền (%d $)") % cost
			_confirm_button.add_theme_color_override("font_color", Color("#e0574f"))
			_confirm_button.add_theme_stylebox_override("normal", _confirm_style(false))
		else:
			_confirm_button.text = tr("Xác nhận mua với %d $") % cost
			_confirm_button.add_theme_color_override("font_color", Color("#ffffff"))
			_confirm_button.add_theme_stylebox_override("normal", _confirm_style(true, Color("#c78228")))
			_confirm_button.add_theme_stylebox_override("hover", _confirm_style(true, Color("#db9232")))


func _on_confirm_pressed() -> void:
	if _is_confirmed_view:
		close()
		return

	if _selected_codes.is_empty():
		return

	var world_date := ""
	if Game != null and Game.world != null:
		world_date = Game.world.date_text()

	var result := LotteryStall.confirm_selection(_actor, _selected_codes, _session,
		_round_number, _match_seed, world_date)

	if not result.get("ok", false):
		_status_label.text = "[center][color=#e0574f]%s[/color][/center]" % I18n.text(result.get("reason", "Lỗi"))
		return

	submitted.emit(_selected_codes.duplicate(), _session.duplicate(true))
	_show_confirmation_view(result)


func _show_confirmation_view(result: Dictionary) -> void:
	_is_confirmed_view = true
	_desc_label.text = ""

	# Ẩn grid
	for child in _grid_container.get_children():
		child.visible = false

	var success_msg := "[center][color=#9fd39f][b]" + tr("🎉 ĐÃ ĐĂNG KÝ VÉ THÀNH CÔNG!") + "[/b][/color]\n\n"
	success_msg += (tr("Bạn đã chọn [b]%d[/b] mã số:\n[color=#f0c674]%s[/color]") % [_selected_codes.size(), ", ".join(_selected_codes)]) + "\n\n"
	var cost: int = result.get("cost", 0)
	if cost > 0:
		success_msg += (tr("Số tiền đã thanh toán: [color=#e0a34f][b]%d $[/b][/color]") % cost) + "\n\n"
	success_msg += "[color=#d6d8e0][b]" + (tr("Kết quả sẽ được gửi vào FLOW sau %d lượt nữa.") % LotteryStall.DELAY_ROUNDS) + "[/b][/color]\n"
	success_msg += "[color=#8a8d98]" + tr("(Hãy kiểm tra hộp thư FLOW khi đến lượt để xem kết quả và nhận thưởng)") + "[/color][/center]"
	_status_label.text = success_msg

	_leave_button.visible = false
	_confirm_button.disabled = false
	_confirm_button.text = tr("Đóng")
	_confirm_button.add_theme_color_override("font_color", Color("#ffffff"))
	_confirm_button.add_theme_stylebox_override("normal", _confirm_style(true, Color("#2d7d46")))


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_BG
	style.border_color = PANEL_BORDER
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.shadow_color = Color(0, 0, 0, 0.6)
	style.shadow_size = 14
	return style


func _grid_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#0f1015")
	style.border_color = Color("#2a2d38")
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	return style


func _button_normal_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#1e212b")
	style.border_color = Color("#383c4a")
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	return style


func _button_hover_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#2c3140")
	style.border_color = Color("#505669")
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	return style


func _button_selected_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#2a4d33")
	style.border_color = Color("#55b86e")
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	return style


func _confirm_style(enabled: bool, color: Color = Color("#2d7d46")) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color if enabled else Color("#22242c")
	style.border_color = color.lightened(0.2) if enabled else Color("#383c48")
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	return style
