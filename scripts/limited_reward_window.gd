class_name LimitedRewardWindow
extends Control

## Cửa sổ giao diện Chương trình phần thưởng giới hạn:
## - Hiển thị thể lệ chương trình, số suất còn lại (tối đa 2 người).
## - Giới thiệu 3 biểu tượng huy hiệu không tên cần thu thập.
## - Nút [Tham gia ngay] (nếu còn suất và chưa tham gia) và nút [Rời đi].

signal joined()
signal closed()

const PANEL_WIDTH := 660.0
const PANEL_HEIGHT := 520.0

const DIM := Color(0.02, 0.02, 0.03, 0.75)
const PANEL_BG := Color("#16181f")
const PANEL_BORDER := Color("#5c3d2e")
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
var _badge_cards_row: HBoxContainer
var _status_label: RichTextLabel
var _button_row: HBoxContainer
var _join_button: Button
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

	# --- Lời dẫn thể lệ ---
	_desc_label = RichTextLabel.new()
	_desc_label.bbcode_enabled = true
	_desc_label.fit_content = true
	_desc_label.scroll_active = false
	_desc_label.add_theme_font_size_override("normal_font_size", 12)
	_desc_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_content_box.add_child(_desc_label)

	# --- Khu vực 3 thẻ huy hiệu ---
	var cards_panel := PanelContainer.new()
	cards_panel.add_theme_stylebox_override("panel", _cards_panel_style())
	_content_box.add_child(cards_panel)

	var cards_margin := MarginContainer.new()
	cards_margin.add_theme_constant_override("margin_left", 12)
	cards_margin.add_theme_constant_override("margin_right", 12)
	cards_margin.add_theme_constant_override("margin_top", 10)
	cards_margin.add_theme_constant_override("margin_bottom", 10)
	cards_panel.add_child(cards_margin)

	_badge_cards_row = HBoxContainer.new()
	_badge_cards_row.add_theme_constant_override("separation", 12)
	_badge_cards_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_margin.add_child(_badge_cards_row)

	for badge: Dictionary in LimitedReward.BADGES:
		var card := _create_badge_card(badge)
		_badge_cards_row.add_child(card)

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

	_join_button = Button.new()
	_join_button.custom_minimum_size = Vector2(180, 38)
	_join_button.focus_mode = Control.FOCUS_NONE
	_join_button.add_theme_font_size_override("font_size", 14)
	_join_button.pressed.connect(_on_join_pressed)
	_button_row.add_child(_join_button)

	_leave_button = Button.new()
	_leave_button.text = tr("Rời đi")
	_leave_button.custom_minimum_size = Vector2(120, 38)
	_leave_button.focus_mode = Control.FOCUS_NONE
	_leave_button.add_theme_font_size_override("font_size", 13)
	_leave_button.pressed.connect(func() -> void: close())
	_button_row.add_child(_leave_button)


## Tạo thẻ hiển thị 1 huy hiệu
func _create_badge_card(badge: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(160, 110)

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#1a1c24")
	sb.border_color = Color("#323542")
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.corner_radius_top_left = 6
	sb.corner_radius_top_right = 6
	sb.corner_radius_bottom_left = 6
	sb.corner_radius_bottom_right = 6
	card.add_theme_stylebox_override("panel", sb)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 4)
	card.add_child(vbox)

	var icon_rect := TextureRect.new()
	icon_rect.custom_minimum_size = Vector2(42, 42)
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var tex_path: String = badge.get("icon", "")
	if ResourceLoader.exists(tex_path):
		icon_rect.texture = load(tex_path)
	vbox.add_child(icon_rect)

	var name_lbl := Label.new()
	name_lbl.text = tr(badge.get("name", "Huy hiệu"))
	name_lbl.add_theme_color_override("font_color", TITLE_COLOR)
	name_lbl.add_theme_font_size_override("font_size", 12)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(name_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = tr("Ẩn giấu tại ô trống")
	desc_lbl.add_theme_color_override("font_color", MUTED_COLOR)
	desc_lbl.add_theme_font_size_override("font_size", 10)
	desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(desc_lbl)

	return card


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

	_title_label.text = tr("🏆 CHƯƠNG TRÌNH PHẦN THƯỞNG GIỚI HẠN")

	var slots := LimitedReward.slots_left(_players)
	var participated := LimitedReward.has_participated(_actor)
	var count := LimitedReward.collected_count(_actor)

	var desc := "[b]Chào mừng bạn đến với Chương trình phần thưởng giới hạn![/b]\n" \
		+ "[color=#e0a34f]Chương trình đặc biệt chỉ dành cho [b]2 người chơi may mắn và nhanh chân nhất[/b] tham gia.[/color]\n\n" \
		+ "• [b]Nhiệm vụ:[/b] Đi tìm và thu thập đủ [color=#f0c674]3 huy hiệu không tên[/color] rải rác tại các ô trống trên bản đồ.\n" \
		+ "• [b]Dấu hiệu nhận biết:[/b] Vị trí của 3 huy hiệu sẽ được hiển thị trực tiếp trên bản đồ của người tham gia.\n" \
		+ "• [b]Thời gian:[/b] [color=#7fc97f]Không giới hạn thời gian[/color] — thu thập bất cứ lúc nào trong ván chơi.\n" \
		+ "• [b]Phần thưởng:[/b] Thư chúc mừng kèm [color=#f0c674][b]500 $[/b][/color] chuyển thẳng vào hộp thư FLOW sau khi đủ 3 huy hiệu.\n"
	_desc_label.text = desc

	if participated:
		if count >= LimitedReward.TOTAL_BADGES:
			_status_label.text = "[color=#7fc97f][b]✓ Bạn đã thu thập đủ 3/3 huy hiệu và hoàn thành chương trình![/b][/color]\n" \
				+ "[color=#d6d8e0]Phần thưởng 500 $ đã được gửi vào hộp thư FLOW của bạn.[/color]"
		else:
			_status_label.text = "[color=#f0c674][b]Tiến độ hiện tại: Đã thu thập %d/%d huy hiệu.[/b][/color]\n" % [count, LimitedReward.TOTAL_BADGES] \
				+ "[color=#8a8d98]Hãy quan sát các biểu tượng huy hiệu trên bản đồ, di chuyển tới ô đó và bấm 'Thu thập'.[/color]"
		_join_button.visible = false
		_leave_button.text = tr("Đóng")
	else:
		if slots > 0:
			_status_label.text = "[color=#7fc97f][b]Còn lại %d/%d suất tham gia chương trình.[/b][/color]\n" % [slots, LimitedReward.MAX_PARTICIPANTS] \
				+ "[color=#d6d8e0]Hãy nhanh tay đăng ký ngay để không bỏ lỡ cơ hội nhận 500 $![/color]"
			_join_button.visible = true
			_join_button.text = tr("Tham gia ngay")
			_join_button.disabled = false
		else:
			_status_label.text = "[color=#e08080][b]Chương trình đã đủ 2 người chơi tham gia (Đã hết suất).[/b][/color]\n" \
				+ "[color=#8a8d98]Rất tiếc, bạn không thể tham gia chương trình này trong ván đấu hiện tại.[/color]"
			_join_button.visible = false
		_leave_button.text = tr("Rời đi")


func _on_join_pressed() -> void:
	if _actor == null:
		return

	var world_date := ""
	var time_text := ""
	var board: Board = null
	if Game != null:
		board = Game.board
		if Game.world != null:
			world_date = Game.world.date_text()
			time_text = Game.personal_stamp(_actor.id, "limited_reward:join")

	var res := LimitedReward.join_program(_actor, _players, _round_number, world_date, time_text, board)
	if res.get("ok", false):
		_refresh_view()
		joined.emit()
	else:
		_status_label.text = "[color=#e08080]%s[/color]" % res.get("reason", "Không thể tham gia.")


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


func _cards_panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#111217")
	sb.border_color = Color("#2a2c36")
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.corner_radius_top_left = 6
	sb.corner_radius_top_right = 6
	sb.corner_radius_bottom_left = 6
	sb.corner_radius_bottom_right = 6
	return sb
