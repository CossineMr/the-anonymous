class_name FreeSkillCourseWindow
extends Control

## Cửa sổ giao diện Khóa học kỹ năng miễn phí:
## - Hiển thị giới thiệu chương trình và danh sách các kỹ năng có thể học.
## - Mỗi kỹ năng là 1 thẻ với tên, mô tả và nút [Chọn học].
## - Khi đã tham gia: hiển thị kỹ năng đã chọn, ẩn nút chọn.
## - Khi hết kỹ năng: thông báo chương trình đã kết thúc.

signal skill_chosen()
signal closed()

const PANEL_WIDTH := 660.0
const PANEL_HEIGHT := 540.0

const FreeSkillCourse = preload("res://scripts/modules/free_skill_course.gd")

const DIM := Color(0.02, 0.02, 0.03, 0.75)
const PANEL_BG := Color("#16181f")
const PANEL_BORDER := Color("#2e5c3d")
const TITLE_COLOR := Color("#7fc97f")
const TEXT_COLOR := Color("#d6d8e0")
const MUTED_COLOR := Color("#8a8d98")
const HIGHLIGHT_COLOR := Color("#f0c674")
const SKILL_NAME_COLOR := Color("#c9a3e0")
const BTN_CHOOSE_COLOR := Color("#3d8b5e")

var _dim: ColorRect
var _panel: PanelContainer
var _content_box: VBoxContainer
var _header_box: HBoxContainer

var _title_label: Label
var _header_close_btn: Button
var _desc_label: RichTextLabel
var _skill_list_box: VBoxContainer
var _status_label: RichTextLabel
var _button_row: HBoxContainer
var _leave_button: Button

# Trạng thái
var _actor: Player
var _round_number: int
var _players: Dictionary = {}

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
	_content_box.add_theme_constant_override("separation", 12)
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
	_title_label.add_theme_font_size_override("font_size", 17)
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

	# --- Lời dẫn giới thiệu ---
	_desc_label = RichTextLabel.new()
	_desc_label.bbcode_enabled = true
	_desc_label.fit_content = true
	_desc_label.scroll_active = false
	_desc_label.add_theme_font_size_override("normal_font_size", 12)
	_desc_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_content_box.add_child(_desc_label)

	# --- Khu vực danh sách kỹ năng (scroll nếu cần) ---
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 240)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_box.add_child(scroll)

	_skill_list_box = VBoxContainer.new()
	_skill_list_box.add_theme_constant_override("separation", 10)
	_skill_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_skill_list_box)

	# --- Nhãn trạng thái ---
	_status_label = RichTextLabel.new()
	_status_label.bbcode_enabled = true
	_status_label.fit_content = true
	_status_label.scroll_active = false
	_status_label.add_theme_font_size_override("normal_font_size", 12)
	_status_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_content_box.add_child(_status_label)

	# --- Hàng nút thao tác ---
	_button_row = HBoxContainer.new()
	_button_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_button_row.add_theme_constant_override("separation", 16)
	_content_box.add_child(_button_row)

	_leave_button = Button.new()
	_leave_button.text = tr("Rời đi")
	_leave_button.custom_minimum_size = Vector2(120, 38)
	_leave_button.focus_mode = Control.FOCUS_NONE
	_leave_button.add_theme_font_size_override("font_size", 13)
	_leave_button.pressed.connect(func() -> void: close())
	_button_row.add_child(_leave_button)


## Mở cửa sổ cho người chơi
func open(actor: Player, players: Dictionary, round_number: int) -> void:
	_actor = actor
	_players = players
	_round_number = round_number
	visible = true

	if not _moved:
		_center_panel()

	_refresh_view()


func close() -> void:
	visible = false
	closed.emit()


func _center_panel() -> void:
	var vp_size := get_viewport_rect().size
	if vp_size.x > 0 and vp_size.y > 0:
		_panel.position = (vp_size - _panel.size) * 0.5
		_panel.position.x = maxf(10.0, _panel.position.x)
		_panel.position.y = maxf(10.0, _panel.position.y)


func _refresh_view() -> void:
	if _actor == null:
		return

	_title_label.text = tr("🎓 KHÓA HỌC KỸ NĂNG MIỄN PHÍ")

	var participated: bool = FreeSkillCourse.has_participated(_actor)
	var avail: Array[Dictionary] = FreeSkillCourse.available_skills(_players)

	var desc := "[b]Chào mừng bạn đến với Khóa học kỹ năng miễn phí![/b]\n" \
		+ "[color=#e0a34f]Chương trình đặc biệt cung cấp các khóa học kỹ năng [b]hoàn toàn miễn phí[/b] cho cộng đồng.[/color]\n\n" \
		+ "• [b]Quy tắc:[/b] Mỗi người chơi [color=#f0c674]chỉ được chọn 1 kỹ năng duy nhất[/color].\n" \
		+ "• [b]Giới hạn:[/b] Mỗi kỹ năng chỉ còn [color=#f0c674]1 suất[/color]. Khi có người chọn, kỹ năng đó sẽ biến mất khỏi danh sách.\n" \
		+ "• [b]Kỹ năng:[/b] Sau khi chọn, kỹ năng sẽ được [color=#7fc97f]gắn vĩnh viễn[/color] cho nhân vật của bạn.\n"
	_desc_label.text = desc

	# Xoá danh sách kỹ năng cũ
	for child: Node in _skill_list_box.get_children():
		child.queue_free()

	if participated:
		var chosen_id: String = FreeSkillCourse.chosen_skill_id(_actor)
		var chosen_info: Dictionary = FreeSkillCourse.get_skill_info(chosen_id)
		_status_label.text = "[color=#7fc97f][b]✓ Bạn đã hoàn thành khóa học và nhận được kỹ năng \"%s\"![/b][/color]\n" % chosen_info.get("name", chosen_id) \
			+ "[color=#d6d8e0]%s[/color]" % chosen_info.get("desc", "")
		_leave_button.text = tr("Đóng")

		# Hiển thị kỹ năng đã chọn (chỉ xem)
		var card := _create_skill_card(chosen_info, false, true)
		_skill_list_box.add_child(card)
	else:
		if avail.is_empty():
			_status_label.text = "[color=#e08080][b]Chương trình đã hết kỹ năng (tất cả kỹ năng đã được chọn).[/b][/color]\n" \
				+ "[color=#8a8d98]Rất tiếc, bạn không thể tham gia chương trình này nữa.[/color]"
		else:
			_status_label.text = "[color=#7fc97f][b]Còn lại %d/%d kỹ năng có thể chọn.[/b][/color]\n" % [avail.size(), FreeSkillCourse.TOTAL_SKILLS] \
				+ "[color=#d6d8e0]Hãy chọn kỹ năng phù hợp nhất với bạn![/color]"
			for skill: Dictionary in avail:
				var card := _create_skill_card(skill, true, false)
				_skill_list_box.add_child(card)
		_leave_button.text = tr("Rời đi")


## Tạo thẻ hiển thị 1 kỹ năng
func _create_skill_card(skill: Dictionary, can_choose: bool, is_chosen: bool) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#1a1c24") if not is_chosen else Color("#1c2a1e")
	sb.border_color = Color("#323542") if not is_chosen else Color("#3d8b5e")
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.corner_radius_top_left = 8
	sb.corner_radius_top_right = 8
	sb.corner_radius_bottom_left = 8
	sb.corner_radius_bottom_right = 8
	card.add_theme_stylebox_override("panel", sb)

	var card_margin := MarginContainer.new()
	card_margin.add_theme_constant_override("margin_left", 14)
	card_margin.add_theme_constant_override("margin_right", 14)
	card_margin.add_theme_constant_override("margin_top", 10)
	card_margin.add_theme_constant_override("margin_bottom", 10)
	card.add_child(card_margin)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	card_margin.add_child(hbox)

	# Cột thông tin kỹ năng
	var info_box := VBoxContainer.new()
	info_box.add_theme_constant_override("separation", 4)
	info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(info_box)

	var name_lbl := Label.new()
	var skill_name: String = skill.get("name", "Kỹ năng")
	name_lbl.text = ("✓ " + tr(skill_name)) if is_chosen else tr(skill_name)
	name_lbl.add_theme_color_override("font_color", SKILL_NAME_COLOR if not is_chosen else TITLE_COLOR)
	name_lbl.add_theme_font_size_override("font_size", 14)
	info_box.add_child(name_lbl)

	var desc_lbl := RichTextLabel.new()
	desc_lbl.bbcode_enabled = true
	desc_lbl.fit_content = true
	desc_lbl.scroll_active = false
	desc_lbl.add_theme_font_size_override("normal_font_size", 11)
	desc_lbl.text = "[color=#b0b3be]%s[/color]" % skill.get("desc", "")
	desc_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	info_box.add_child(desc_lbl)

	# Nút chọn (nếu được phép)
	if can_choose:
		var choose_btn := Button.new()
		choose_btn.text = tr("Chọn học")
		choose_btn.custom_minimum_size = Vector2(100, 36)
		choose_btn.focus_mode = Control.FOCUS_NONE
		choose_btn.add_theme_font_size_override("font_size", 13)
		choose_btn.tooltip_text = tr("Chọn học kỹ năng \"%s\"" % skill_name)

		var skill_id: String = skill.get("id", "")
		choose_btn.pressed.connect(func() -> void:
			_on_choose_pressed(skill_id)
		)
		hbox.add_child(choose_btn)

	return card


func _on_choose_pressed(skill_id: String) -> void:
	if _actor == null:
		return

	var world_date := ""
	var time_text := ""
	var board: Board = null
	if Game != null:
		board = Game.board
		if Game.world != null:
			world_date = Game.world.date_text()
			time_text = Game.personal_stamp(_actor.id, "free_skill_course:choose")

	var res: Dictionary = FreeSkillCourse.choose_skill(_actor, _players, skill_id, _round_number, world_date, time_text, board)
	if res.get("ok", false):
		_refresh_view()
		skill_chosen.emit()
	else:
		_status_label.text = "[color=#e08080]%s[/color]" % res.get("reason", "Không thể chọn kỹ năng.")


func _on_header_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if mb.double_click:
					_center_panel()
					_moved = false
					_dragging = false
					return
				_dragging = true
				_drag_offset = get_global_mouse_position() - _panel.position
			else:
				_dragging = false
	elif event is InputEventMouseMotion and _dragging:
		var new_pos := get_global_mouse_position() - _drag_offset
		var vp_size := get_viewport_rect().size
		new_pos.x = clampf(new_pos.x, 0.0, maxf(0.0, vp_size.x - _panel.size.x))
		new_pos.y = clampf(new_pos.y, 0.0, maxf(0.0, vp_size.y - _panel.size.y))
		_panel.position = new_pos
		_moved = true


func _panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL_BG
	sb.border_color = PANEL_BORDER
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_width_top = 2
	sb.border_width_bottom = 2
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_left = 10
	sb.corner_radius_bottom_right = 10
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = 14
	return sb
