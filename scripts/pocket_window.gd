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
	"post": Color("#f0c674"),
}

## Phân loại nhật ký kiểu YouTube: một hàng nút lọc theo đúng loại dòng, để
## lướt lại một quãng dài mà chỉ muốn xem một chuyện.
const FILTER_ALL := ""
const FILTERS: Array[Dictionary] = [
	{"id": FILTER_ALL, "label": "Tất cả"},
	{"id": "move", "label": "Di chuyển"},
	{"id": "place", "label": "Địa điểm"},
	{"id": "shop", "label": "Mua sắm"},
	{"id": "bag", "label": "Túi đồ"},
	{"id": "meet", "label": "Gặp gỡ"},
	{"id": "event", "label": "Sự kiện"},
	{"id": "mission", "label": "Nhiệm vụ"},
	{"id": "post", "label": "Đã đăng"},
]

const PANEL_SIZE := Vector2(640.0, 680.0)

## Nhật ký chỉ giữ lại chừng này dòng gần nhất trên màn hình. Ván dài thì danh
## sách cuộn mãi không hết, mà phần đuôi thì chẳng ai đọc tới.
const MAX_ROWS := 120

var player: Player

## Đang mở cái gì: VIEW_BAG, VIEW_HISTORY, hoặc rỗng khi cửa sổ đóng.
var view: String = ""

## Cách lọc nhật ký đang chọn — chỉ có ý nghĩa khi view == VIEW_HISTORY.
var filter: String = FILTER_ALL

## Những dòng nhật ký đã đăng hoặc đã bấm đăng trong lượt này: mã dòng -> true.
## Bàn đấu gán trước khi gọi refresh(); dòng có mặt ở đây thì nút đăng của nó
## phải khoá lại ngay, không chờ sang lượt sau mới thấy.
var posted: Dictionary = {}

var _panel: PanelContainer
var _title: Label
var _tabs: HBoxContainer
var _column: VBoxContainer
var _scroll: ScrollContainer


func setup(player_: Player) -> void:
	player = player_


func is_open() -> bool:
	return visible


func close() -> void:
	if not visible:
		return
	visible = false
	view = ""
	closed.emit()


## Mở đúng một trong hai cửa sổ theo mã của nó. Đây luôn là một lần MỞ MỚI —
## cuộn về đầu danh sách, khác với dựng lại trong lúc cửa sổ đang mở sẵn.
func show_view(view_: String) -> void:
	if view_ == VIEW_BAG:
		show_bag(false)
	else:
		show_history(false)


## `keep_scroll` true khi đây là dựng lại trong lúc cửa sổ đang mở sẵn (bàn đấu
## gọi refresh, hoặc đổi bộ lọc) — lúc ấy chỗ đang đọc phải đứng yên. False khi
## đây là một lần mở mới, lúc đó mới cuộn về đầu.
func show_bag(keep_scroll: bool = true) -> void:
	view = VIEW_BAG
	_reset(tr("Túi đồ"), false)
	if player == null:
		return

	if player.inventory.is_empty():
		_column.add_child(_note(tr(
			"Túi đang rỗng. Đặt đồ ăn thức uống trong điện thoại, hàng mua xong sẽ nằm ở đây.")))
		_finish(keep_scroll)
		return

	_column.add_child(_note(tr(
		"Đồ trong túi dùng được bất cứ lúc nào trong lượt, và có tác dụng ngay khi dùng.")))
	for item: Dictionary in player.inventory:
		_column.add_child(_bag_row(item))
	_finish(keep_scroll)


func show_history(keep_scroll: bool = true) -> void:
	view = VIEW_HISTORY
	_reset(tr("Nhật ký hoạt động"), true)
	if player == null:
		return

	if player.history.is_empty():
		_column.add_child(_note(tr("Chưa có gì để xem lại. Nhật ký ghi lại lộ trình mỗi lượt "
			+ "và những gì bạn gặp ở một ô, sau khi bạn đã rời khỏi ô đó.")))
		_finish(keep_scroll)
		return

	var rows: Array[Dictionary] = []
	for entry: Dictionary in player.history:
		if filter == FILTER_ALL or entry.get("kind", "") == filter:
			rows.append(entry)
	if rows.is_empty():
		_column.add_child(_note(tr("Không có dòng nào thuộc loại này.")))
		_finish(keep_scroll)
		return

	var shown := mini(rows.size(), MAX_ROWS)
	for i in shown:
		_column.add_child(_history_row(rows[i]))
	if rows.size() > shown:
		_column.add_child(_note(tr("...và %d dòng cũ hơn.") % (rows.size() - shown)))
	_finish(keep_scroll)


# --- Khuôn chung ----------------------------------------------------------

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	var dim := ColorRect.new()
	dim.color = DIM
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(_on_backdrop_input)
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
		margin.add_theme_constant_override("margin_%s" % side, 18)
	_panel.add_child(margin)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 11)
	margin.add_child(body)

	var head := HBoxContainer.new()
	_title = Label.new()
	_title.add_theme_color_override("font_color", ACCENT)
	_title.add_theme_font_size_override("font_size", 19)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	var shut := Button.new()
	shut.text = tr("Đóng")
	shut.pressed.connect(close)
	head.add_child(shut)
	body.add_child(head)

	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 5)
	body.add_child(_tabs)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_scroll)

	_column = VBoxContainer.new()
	_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_column.add_theme_constant_override("separation", 6)
	_scroll.add_child(_column)


## Bấm ra ngoài tấm bảng — vào lớp nền mờ — thì đóng lại, như bấm Esc. Tấm bảng
## nằm trên `dim` trong cây node nên nhận cú bấm trước; chỉ khi bấm trượt ra
## ngoài nó thì `dim` mới thấy được sự kiện này.
func _on_backdrop_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	close()


## Bấm Esc là đóng lại, khỏi phải rê chuột lên nút.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and (event as InputEventKey).pressed \
			and (event as InputEventKey).keycode == KEY_ESCAPE:
		accept_event()
		close()


func _reset(title: String, with_tabs: bool) -> void:
	# Cửa sổ này dựng lúc bàn đấu còn chưa được cấp kích thước, mà Control đang
	# ẩn thì không được chia lại khổ, nên phải tự xin đúng khổ màn hình ngay
	# trước khi hiện ra — nếu không cả tấm bảng dồn hết lên góc trái.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title.text = title
	_tabs.visible = with_tabs
	if with_tabs:
		_build_tabs()
	for child in _column.get_children():
		_column.remove_child(child)
		child.queue_free()
	visible = true


## Hàng nút lọc theo loại dòng nhật ký, kiểu phân loại video trên YouTube.
func _build_tabs() -> void:
	for child in _tabs.get_children():
		_tabs.remove_child(child)
		child.queue_free()
	for entry: Dictionary in FILTERS:
		var id: String = entry["id"]
		var chosen := filter == id
		var button := Button.new()
		button.text = tr(entry["label"])
		button.add_theme_font_size_override("font_size", 12)
		button.add_theme_color_override("font_color", ACCENT if chosen else MUTED)
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.94, 0.78, 0.45, 0.16) if chosen else Color(0.0, 0.0, 0.0, 0.0)
		style.border_color = PANEL_LINE
		style.set_border_width_all(1 if chosen else 0)
		style.set_corner_radius_all(6)
		style.content_margin_left = 8
		style.content_margin_right = 8
		style.content_margin_top = 3
		style.content_margin_bottom = 3
		button.add_theme_stylebox_override("normal", style)
		button.add_theme_stylebox_override("hover", style)
		button.add_theme_stylebox_override("focus", style)
		button.pressed.connect(func() -> void:
			filter = id
			# Đổi bộ lọc là dựng lại danh sách trong lúc cửa sổ vẫn đang mở, không
			# phải một lần mở mới, nên chỗ cuộn phải đứng yên.
			call_deferred("show_history", true)
		)
		_tabs.add_child(button)


## Cuộn về đầu danh sách khi vừa mở cửa sổ. `keep_scroll` true thì bỏ qua —
## dựng lại trong lúc cửa sổ đang mở sẵn (bàn đấu refresh, đổi bộ lọc, vừa
## đăng xong một dòng) phải giữ nguyên chỗ đang đọc, không bật về đầu.
func _finish(keep_scroll: bool = false) -> void:
	if keep_scroll:
		return
	await get_tree().process_frame
	if is_instance_valid(_scroll):
		_scroll.scroll_vertical = 0


# --- Ruột của từng cửa sổ -------------------------------------------------

## Một món trong túi: tên, số lượng, tác dụng và nút đem ra dùng.
func _bag_row(item: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", PhoneData.card_style(CARD))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var count := int(item.get("count", 1))
	column.add_child(PhoneData.line(
		item.get("name", "") if count <= 1 else "%s ×%d" % [item.get("name", ""), count],
		TEXT, 15))

	var effects: PackedStringArray = []
	if int(item.get("hunger", 0)) != 0:
		effects.append(PhoneData.vital_note(tr("Đói"), int(item["hunger"])))
	if int(item.get("thirst", 0)) != 0:
		effects.append(PhoneData.vital_note(tr("Khát"), int(item["thirst"])))
	if not effects.is_empty():
		column.add_child(PhoneData.line(" · ".join(effects), MUTED, 12))
	row.add_child(column)

	var use := Button.new()
	use.text = tr("Dùng")
	var id: String = item.get("id", "")
	# Bấm xong là cả cửa sổ được dựng lại nên tín hiệu phải bắn ở khung hình sau,
	# không thì cái nút tự xoá mình ngay giữa lúc đang xử lý cú bấm.
	use.pressed.connect(func() -> void: use_item.emit.call_deferred(id))
	row.add_child(use)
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
		entry.get("time", ""), entry.get("date", "")], TIME, 12))
	var coord: Variant = entry.get("coord", null)
	if coord is Vector2i:
		var at: Vector2i = coord
		head.add_child(PhoneData.line("(%d, %d)" % [at.x, at.y], MUTED, 12))
	# Việc có người khác trong cuộc thì đánh dấu, vì giờ giấc của nó là giờ giấc
	# chung của cả hai bên chứ không phải giờ riêng của mình.
	if entry.get("shared", false):
		head.add_child(PhoneData.line(tr("· cùng người khác"), MUTED, 12))
	column.add_child(head)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	var text := PhoneData.line(entry.get("text", ""),
		KIND_COLOR.get(entry.get("kind", ""), TEXT), 14, true)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(text)

	# Chuyện mình đã trải qua thì kể lại lên mạng được. Riêng bài đã đăng rồi
	# thì thôi, đăng lại chính bài của mình là chuyện vô nghĩa.
	var row_id: String = entry.get("id", "")
	var already_posted: bool = entry.get("posted", false) or posted.has(row_id)
	if entry.get("kind", "") != Game.LOG_POST:
		var share := Button.new()
		if already_posted:
			share.text = tr("Đã đăng")
			share.disabled = true
		else:
			share.text = tr("Đăng")
			var copy := entry.duplicate()
			# Bấm xong là cả cửa sổ được dựng lại nên tín hiệu phải bắn ở khung
			# hình sau, không thì cái nút tự xoá mình ngay giữa lúc đang xử lý.
			share.pressed.connect(func() -> void: post_entry.emit.call_deferred(copy))
		body.add_child(share)
	column.add_child(body)
	return card


func _note(text: String) -> Label:
	return PhoneData.line(text, MUTED, 13, true)


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.border_color = PANEL_LINE
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.5)
	style.shadow_size = 14
	return style
