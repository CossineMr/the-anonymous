class_name PocketWindow
extends Control

## Cửa sổ của hai vật dụng mang theo người: túi đồ và nhật ký hoạt động.
##
## Cả hai cùng một khuôn — nền mờ, một tấm bảng giữa màn hình, tiêu đề và một
## cột cuộn — nên dùng chung một lớp, chỉ khác phần ruột.
##
## Túi đồ liệt kê hàng đã mua kèm nút đem ra dùng. Nhật ký liệt kê những gì
## người chơi đã làm, mới nhất nằm trên, mỗi dòng có ngày, giờ và toạ độ ô.

## Người chơi bấm dùng một món trong túi.
signal use_item(item_id: String)

## Người chơi muốn đăng lại một chuyện trong nhật ký lên mạng.
signal post_entry(entry: Dictionary)

## Cửa sổ vừa đóng lại, dù đóng bằng nút, bằng Esc hay bằng cách bấm lại chính
## biểu tượng đã mở nó.
signal closed()

const VIEW_BAG := "bag"
const VIEW_HISTORY := "history"

const DIM := Color(0.02, 0.02, 0.03, 0.55)
const PANEL := Color("#14161d")
const PANEL_LINE := Color("#333744")
const CARD := Color("#1b1f28")
const TEXT := Color("#dfe3ea")
const MUTED := Color("#7f838d")
const ACCENT := Color("#f0c674")
const TIME := Color("#8fb8d9")

## Màu riêng cho từng loại dòng nhật ký, để lướt mắt là phân biệt được.
const KIND_COLOR := {
	"move": Color("#9aa7bd"),
	"place": Color("#e0b877"),
	"shop": Color("#7fc97f"),
	"bag": Color("#c48fd9"),
	"meet": Color("#5bc0eb"),
	"event": Color("#e0a85c"),
	"mission": Color("#9fd39f"),
}

const PANEL_SIZE := Vector2(520.0, 560.0)

## Nhật ký chỉ giữ lại chừng này dòng gần nhất trên màn hình. Ván dài thì danh
## sách cuộn mãi không hết, mà phần đuôi thì chẳng ai đọc tới.
const MAX_ROWS := 120

var player: Player

## Đang mở cái gì: VIEW_BAG, VIEW_HISTORY, hoặc rỗng khi cửa sổ đóng.
var view: String = ""

## Mã những dòng nhật ký đã được xếp đăng trong lượt hiện tại. PocketBar cập
## nhật danh sách này trước khi dựng lại cửa sổ, để không thể xếp cùng một
## chuyện lên BUBBLE hai lần.
var posted: Dictionary = {}

var _panel: PanelContainer
var _title: Label
var _column: VBoxContainer
var _scroll: ScrollContainer

var _preview_overlay: Control
var _preview_icon: TextureRect
var _preview_name: Label
var _preview_desc: Label


func setup(player_: Player) -> void:
	player = player_


func is_open() -> bool:
	return visible


func close() -> void:
	if not visible:
		return
	_hide_badge_preview()
	visible = false
	view = ""
	closed.emit()


## Mở đúng một trong hai cửa sổ theo mã của nó.
func show_view(view_: String) -> void:
	if view_ == VIEW_BAG:
		show_bag()
	else:
		show_history()


func show_bag() -> void:
	view = VIEW_BAG
	_reset(tr("Túi đồ"))
	if player == null:
		return

	if player.inventory.is_empty():
		_column.add_child(_note(tr(
			"Túi đang rỗng. Đặt đồ ăn thức uống trong điện thoại, hàng mua xong sẽ nằm ở đây.")))
		_finish()
		return

	_column.add_child(_note(tr(
		"Đồ trong túi dùng được bất cứ lúc nào trong lượt, và có tác dụng ngay khi dùng.")))
	for item: Dictionary in player.inventory:
		_column.add_child(_bag_row(item))
	_finish()


func show_history() -> void:
	view = VIEW_HISTORY
	_reset(tr("Nhật ký hoạt động"))
	if player == null:
		return

	if player.history.is_empty():
		_column.add_child(_note(tr("Chưa có gì để xem lại. Nhật ký ghi lại lộ trình mỗi lượt "
			+ "và những gì bạn gặp ở một ô, sau khi bạn đã rời khỏi ô đó.")))
		_finish()
		return

	var shown := mini(player.history.size(), MAX_ROWS)
	for i in shown:
		_column.add_child(_history_row(player.history[i]))
	if player.history.size() > shown:
		_column.add_child(_note(tr("...và %d dòng cũ hơn.") % (player.history.size() - shown)))
	_finish()


# --- Khuôn chung ----------------------------------------------------------

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	var dim := ColorRect.new()
	dim.color = DIM
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(_on_dim_input)
	add_child(dim)

	# Canh giữa bằng CenterContainer chứ không tự tính lề: cửa sổ này lúc dựng
	# còn đang ẩn, mà Control ẩn thì chưa được cấp kích thước — tự tính lề vào
	# đúng lúc đó là ra một tấm bảng nằm lệch hẳn lên góc.
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _panel_style())
	_panel.custom_minimum_size = PANEL_SIZE
	center.add_child(_panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_%s" % side, 16)
	_panel.add_child(margin)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	margin.add_child(body)

	var head := HBoxContainer.new()
	_title = Label.new()
	_title.add_theme_color_override("font_color", ACCENT)
	_title.add_theme_font_size_override("font_size", 17)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	var shut := Button.new()
	shut.text = tr("Đóng")
	shut.pressed.connect(close)
	head.add_child(shut)
	body.add_child(head)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_scroll)

	_column = VBoxContainer.new()
	_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_column.add_theme_constant_override("separation", 6)
	_scroll.add_child(_column)

	# Lớp xem trước hình ảnh huy hiệu (không phông nền khung, chỉ có hình nổi)
	_preview_overlay = Control.new()
	_preview_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_preview_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_preview_overlay.visible = false
	add_child(_preview_overlay)

	var preview_dim := ColorRect.new()
	preview_dim.color = Color(0.01, 0.01, 0.02, 0.78)
	preview_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	preview_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	preview_dim.gui_input.connect(_on_preview_dim_input)
	_preview_overlay.add_child(preview_dim)

	var preview_center := CenterContainer.new()
	preview_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	preview_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_overlay.add_child(preview_center)

	var preview_box := VBoxContainer.new()
	preview_box.add_theme_constant_override("separation", 14)
	preview_box.alignment = BoxContainer.ALIGNMENT_CENTER
	preview_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_center.add_child(preview_box)

	_preview_icon = TextureRect.new()
	_preview_icon.custom_minimum_size = Vector2(220, 220)
	_preview_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_box.add_child(_preview_icon)

	_preview_name = Label.new()
	_preview_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preview_name.add_theme_color_override("font_color", ACCENT)
	_preview_name.add_theme_font_size_override("font_size", 18)
	_preview_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_box.add_child(_preview_name)

	_preview_desc = Label.new()
	_preview_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preview_desc.add_theme_color_override("font_color", MUTED)
	_preview_desc.add_theme_font_size_override("font_size", 12)
	_preview_desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_desc.custom_minimum_size = Vector2(400, 0)
	preview_box.add_child(_preview_desc)

	var preview_hint := Label.new()
	preview_hint.text = tr("(Bấm vào khoảng trống để đóng)")
	preview_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview_hint.add_theme_color_override("font_color", Color("#6c707d"))
	preview_hint.add_theme_font_size_override("font_size", 11)
	preview_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_box.add_child(preview_hint)


## Bấm Esc là đóng lại, khỏi phải rê chuột lên nút.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and (event as InputEventKey).pressed \
			and (event as InputEventKey).keycode == KEY_ESCAPE:
		accept_event()
		if is_instance_valid(_preview_overlay) and _preview_overlay.visible:
			_hide_badge_preview()
			return
		close()


## Lớp nền mờ chỉ lộ ra ngoài khung; bấm trái vào đó thì đóng túi/nhật ký.
func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		close()


func _on_preview_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_hide_badge_preview()


func _show_badge_preview(item: Dictionary) -> void:
	var icon_path := String(item.get("icon", ""))
	if icon_path.is_empty():
		icon_path = String(item.get("image", ""))
	if icon_path.is_empty():
		icon_path = LimitedReward.get_badge_icon(String(item.get("id", "")))
	if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
		_preview_icon.texture = load(icon_path)
	else:
		_preview_icon.texture = null
	_preview_name.text = item.get("name", "Huy hiệu")
	_preview_desc.text = tr(item.get("desc", ""))
	if is_instance_valid(_preview_overlay):
		_preview_overlay.visible = true


func _hide_badge_preview() -> void:
	if is_instance_valid(_preview_overlay):
		_preview_overlay.visible = false


func _reset(title: String) -> void:
	_hide_badge_preview()
	# Cửa sổ này dựng lúc bàn đấu còn chưa được cấp kích thước, mà Control đang
	# ẩn thì không được chia lại khổ, nên phải tự xin đúng khổ màn hình ngay
	# trước khi hiện ra — nếu không cả tấm bảng dồn hết lên góc trái.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title.text = I18n.text(title)
	for child in _column.get_children():
		_column.remove_child(child)
		child.queue_free()
	visible = true


## Cuộn về đầu danh sách sau khi dựng lại: mở túi hay mở nhật ký là muốn đọc từ
## trên xuống, không phải đọc tiếp chỗ lần trước bỏ dở.
func _finish() -> void:
	await get_tree().process_frame
	if is_instance_valid(_scroll):
		_scroll.scroll_vertical = 0


# --- Ruột của từng cửa sổ -------------------------------------------------

## Một món trong túi: tên, số lượng, tác dụng và nút đem ra dùng.
func _bag_row(item: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", PhoneData.card_style(CARD))

	var is_badge := not bool(item.get("consumable", true)) or LimitedReward.is_badge_item(item)
	if is_badge:
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				_show_badge_preview(item)
		)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	card.add_child(row)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.mouse_filter = Control.MOUSE_FILTER_PASS
	var count := int(item.get("count", 1))
	column.add_child(PhoneData.line(
		item.get("name", "") if count <= 1 else "%s ×%d" % [item.get("name", ""), count],
		TEXT, 14))

	var effects: PackedStringArray = []
	if int(item.get("hunger", 0)) != 0:
		effects.append(PhoneData.vital_note(tr("Đói"), int(item["hunger"])))
	if int(item.get("thirst", 0)) != 0:
		effects.append(PhoneData.vital_note(tr("Khát"), int(item["thirst"])))
	if not effects.is_empty():
		column.add_child(PhoneData.line(" · ".join(effects), MUTED, 11))
	elif not String(item.get("desc", "")).is_empty():
		column.add_child(PhoneData.line(tr(item.get("desc", "")), MUTED, 11))
	row.add_child(column)

	if bool(item.get("consumable", true)):
		var use := Button.new()
		use.text = tr("Dùng")
		var id: String = item.get("id", "")
		# Bấm xong là cả cửa sổ được dựng lại nên tín hiệu phải bắn ở khung hình sau,
		# không thì cái nút tự xoá mình ngay giữa lúc đang xử lý cú bấm.
		use.pressed.connect(func() -> void: use_item.emit.call_deferred(id))
		row.add_child(use)
	else:
		var badge_btn := Button.new()
		badge_btn.text = tr("Sưu tập · Xem")
		badge_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		badge_btn.pressed.connect(func() -> void: _show_badge_preview(item))
		row.add_child(badge_btn)
	return card


## Một dòng nhật ký: giờ và ngày ở trên, việc đã làm ở dưới, kèm toạ độ ô.
func _history_row(entry: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", PhoneData.card_style(CARD))

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	card.add_child(column)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.add_child(PhoneData.line("%s · %s" % [
		entry.get("time", ""), entry.get("date", "")], TIME, 11))
	var coord: Variant = entry.get("coord", null)
	if coord is Vector2i:
		var at: Vector2i = coord
		head.add_child(PhoneData.line(Board.coord_label(at), MUTED, 11))
	# Việc có người khác trong cuộc thì đánh dấu, vì giờ giấc của nó là giờ giấc
	# chung của cả hai bên chứ không phải giờ riêng của mình.
	if entry.get("shared", false):
		head.add_child(PhoneData.line(tr("· cùng người khác"), MUTED, 11))
	column.add_child(head)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	var text := PhoneData.line(entry.get("text", ""),
		KIND_COLOR.get(entry.get("kind", ""), TEXT), 13, true)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(text)

	# Chuyện mình đã trải qua thì kể lại lên mạng được. Riêng bài đã đăng rồi
	# thì thôi, đăng lại chính bài của mình là chuyện vô nghĩa.
	var entry_id: String = entry.get("id", "")
	if entry.get("kind", "") != Game.LOG_POST \
			and entry.get("bubble_shareable", true) and not posted.has(entry_id):
		var share := Button.new()
		share.text = tr("Đăng")
		var copy := entry.duplicate()
		# Bấm xong là cả cửa sổ đóng lại nên tín hiệu phải bắn ở khung hình sau.
		share.pressed.connect(func() -> void: post_entry.emit.call_deferred(copy))
		body.add_child(share)
	column.add_child(body)
	return card


func _note(text: String) -> Label:
	return PhoneData.line(text, MUTED, 12, true)


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.border_color = PANEL_LINE
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.5)
	style.shadow_size = 14
	return style
