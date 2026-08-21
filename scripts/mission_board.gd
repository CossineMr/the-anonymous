class_name MissionBoard
extends Control

## Bảng Nhiệm Vụ: một tờ giấy trải giữa màn hình liệt kê mọi việc người chơi đang
## được giao, và một trang chi tiết cho từng việc.
##
## Tờ giấy là tấm ảnh vẽ tay art/UTILITIES/TASK_BOARD.png — giấy gấp tư, một cái
## đinh ghim, một cái kẹp giấy và cây bút chì nằm chéo. Ba món ấy chiếm sẵn mấy
## góc nên chữ phải lùi vào trong, xem PAPER_INSET.
##
## Chữ nghĩa vì thế cũng lật hẳn sang mực trên giấy: nền sáng, chữ nâu sẫm, thẻ
## chỉ là một mảng ố nhạt chứ không còn là khối tối như trong điện thoại.
##
## Lớp này KHÔNG đụng tới dữ liệu ván: nó chỉ đọc `Missions` và bắn tín hiệu.
## Nhận việc, bỏ qua hay lấy thưởng đều là chuyện của bàn đấu đem vào quyết định
## của lượt, rồi Giai đoạn Thực thi mới ghi.

## Người chơi vừa trả lời một việc trên bảng: nhận, bỏ qua, hay lấy thưởng.
signal answered(mission_id: String, act: String)

## Người chơi bấm chia sẻ một việc lên BUBBLE.
signal shared(mission_id: String)
signal cos_sabotage_publish_requested(at: Vector2i)

## Người chơi vừa mở xem chi tiết một nhiệm vụ (đã đọc).
signal seen_changed()

## Bảng vừa đóng lại, dù đóng bằng nút, bằng Esc hay bằng cách bấm lại biểu
## tượng đã mở nó.
signal closed()

const DIM := Color(0.02, 0.02, 0.03, 0.62)

## Mực trên giấy. Không có màu nào rực: tất cả đều là màu bút trên tờ giấy trắng
## ngà, đủ đậm để đọc dưới ánh nền tối phía sau.
const TEXT := Color("#33302b")
const MUTED := Color("#7d766c")
const ACCENT := Color("#8a4f22")

## Vệt ố nhạt làm nền cho mỗi thẻ, và màu nét kẻ khung.
const CARD := Color(0.60, 0.47, 0.26, 0.08)
const RULE := Color(0.35, 0.30, 0.24, 0.35)

## Màu của từng trạng thái, để lướt mắt là phân biệt được.
const WAITING := Color("#a8741a")   ## chưa nhận
const DOING := Color("#2f6083")     ## đang làm
const URGENT := Color("#b8501c")    ## sắp hết hạn
const READY := Color("#2e7343")     ## xong, chờ lấy thưởng
const LOST := Color("#a8332a")      ## thất bại
const DONE := Color("#8b847a")      ## đã xong hẳn

## Dấu nhiệm vụ mới dùng cùng sắc đỏ với các chấm báo ở hàng vật dụng, nhưng
## nằm trên giấy nên có viền nâu nhạt thay vì viền đen.
const NEW_FILL := Color("#c9453d")
const NEW_INK := Color("#fff8f2")

## Khổ tờ giấy, giữ đúng tỉ lệ của tấm ảnh (1400×968 phần có hình) để cái đinh
## ghim và cây bút chì không bị kéo méo.
const PANEL_SIZE := Vector2(1000.0, 692.0)

## Chữ lùi vào trong tờ giấy chừng này, tính theo phần của cả khổ giấy.
##
## Bên phải chừa nhiều nhất vì cái kẹp giấy và cây bút chì đều nằm ở mép ấy; trên
## chừa cho cái đinh ghim; dưới và trái chỉ chừa đủ để chữ không leo lên mép giấy.
const INSET_LEFT := 0.075
const INSET_TOP := 0.105
const INSET_RIGHT := 0.175
const INSET_BOTTOM := 0.075

## Các cách lọc danh sách.
const FILTER_ALL := "all"
const FILTER_ACTIVE := "active"
const FILTER_URGENT := "urgent"
const FILTER_DONE := "done"
const FILTER_FAILED := "failed"

const FILTERS: Array[Dictionary] = [
	{"id": FILTER_ALL, "label": "Tất cả"},
	{"id": FILTER_ACTIVE, "label": "Đang làm"},
	{"id": FILTER_URGENT, "label": "Sắp hết hạn"},
	{"id": FILTER_DONE, "label": "Hoàn thành"},
	{"id": FILTER_FAILED, "label": "Thất bại"},
]

var player: Player

## Những việc đã trả lời trong lượt nhưng chưa tới Giai đoạn Thực thi:
## mission_id -> cách trả lời. Bàn đấu cập nhật, bảng đọc để thôi mời bấm lần
## nữa.
var pending: Dictionary = {}

## Những việc đã xếp chia sẻ trong lượt nhưng bài chưa được đăng ở cuối lượt.
## Tách khỏi `pending` vì nhận/bỏ/nhận thưởng và chia sẻ là hai hành động độc lập.
var pending_shared: Dictionary = {}

## Lượt đang bị khoá: hết giờ suy nghĩ hoặc đã chốt quyết định. Lúc ấy bảng vẫn
## đọc được, chỉ không bấm được nữa.
var locked: bool = false

## Cách lọc đang chọn.
var filter: String = FILTER_ALL

## Việc đang mở trang chi tiết, rỗng khi đang xem danh sách.
var open_id: String = ""

var _paper: Control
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
	open_id = ""
	closed.emit()


## Mở bảng ra ở danh sách.
func show_board() -> void:
	open_id = ""
	visible = true
	refresh()


## Dựng lại nội dung theo trạng thái mới nhất của ván. Bàn đấu gọi sau mỗi lần
## có gì đó đổi, nên bảng không bao giờ tả một tấm bảng đã cũ.
func refresh() -> void:
	if not visible:
		return
	# Chỉ mở danh sách chưa có nghĩa là đã đọc hết. Một việc hết trạng thái mới
	# khi người chơi mở đúng trang chi tiết của nó; nhờ vậy số cạnh tab Tất cả và
	# dấu trên từng ô còn đủ lâu để họ biết mình cần đọc việc nào.
	if not open_id.is_empty():
		var was_seen := false
		var m := Missions.find(player, open_id)
		if m != null:
			was_seen = m.seen
		Missions.mark_seen(player, open_id)
		if not was_seen:
			seen_changed.emit()
	# Tấm bảng này dựng lúc bàn đấu còn chưa được cấp kích thước, mà Control đang
	# ẩn thì không được chia lại khổ, nên phải tự xin đúng khổ màn hình.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for child in _column.get_children():
		_column.remove_child(child)
		child.queue_free()

	if open_id.is_empty():
		_build_list()
	else:
		_build_detail()


# --- Danh sách --------------------------------------------------------------

func _build_list() -> void:
	_title.text = tr("BẢNG NHIỆM VỤ")
	_tabs.visible = true
	_build_tabs()

	var shown := _filtered()
	if shown.is_empty():
		_column.add_child(_note(_empty_line()))
		return
	for mission: Mission in shown:
		_column.add_child(_card(mission))


## Những việc lọt qua bộ lọc đang chọn. Việc đã khép lại luôn nằm cuối bảng:
## phần trên là chuyện đang phải lo, phần dưới là chuyện đã qua.
func _filtered() -> Array[Mission]:
	var round_number := Game.round_number
	var out: Array[Mission] = []
	for mission: Mission in Missions.all(player):
		var keep := false
		match filter:
			FILTER_ACTIVE:
				keep = mission.status == Mission.Status.ACTIVE
			FILTER_URGENT:
				keep = mission.is_urgent(round_number)
			FILTER_DONE:
				keep = mission.status == Mission.Status.COMPLETED \
					or mission.status == Mission.Status.CLAIMED
			FILTER_FAILED:
				keep = mission.status == Mission.Status.FAILED
			_:
				keep = true
		if keep:
			out.append(mission)

	var live: Array[Mission] = []
	var past: Array[Mission] = []
	for mission: Mission in out:
		if mission.is_open():
			live.append(mission)
		else:
			past.append(mission)
	live.append_array(past)
	return live


func _empty_line() -> String:
	match filter:
		FILTER_ACTIVE:
			return tr("Lúc này bạn không mắc việc nào.")
		FILTER_URGENT:
			return tr("Không có việc nào sắp hết hạn.")
		FILTER_DONE:
			return tr("Chưa có việc nào hoàn thành.")
		FILTER_FAILED:
			return tr("Chưa có việc nào thất bại.")
	return tr("Bảng còn trống. Việc sẽ tới từ hộp thư, từ nghề nghiệp "
		+ "và từ những gì xảy ra trong thành phố.")


func _build_tabs() -> void:
	for child in _tabs.get_children():
		_tabs.remove_child(child)
		child.queue_free()
	for entry: Dictionary in FILTERS:
		var id: String = entry["id"]
		var chosen := filter == id
		var button := _paper_button(tr(entry["label"]))
		button.add_theme_font_size_override("font_size", 14)
		# Cách lọc đang chọn là cái duy nhất được khoanh lại; mấy cái còn lại chỉ
		# là chữ trần — nhưng vẫn giữ nguyên lề trong, không thì mấy chữ dính vào
		# nhau thành một dòng liền.
		if not chosen:
			var bare := _button_style(Color(0.0, 0.0, 0.0, 0.0))
			bare.border_color = Color(0.0, 0.0, 0.0, 0.0)
			button.add_theme_stylebox_override("normal", bare)
			button.add_theme_stylebox_override("focus", bare)
			button.add_theme_color_override("font_color", MUTED)
		else:
			button.add_theme_color_override("font_color", ACCENT)
		button.pressed.connect(func() -> void:
			filter = id
			call_deferred("refresh")
		)
		if id == FILTER_ALL:
			# Gom nút và con số vào cùng một cụm để badge luôn nằm sát chữ Tất cả,
			# bất kể những tab phía sau dài ngắn ra sao.
			var all_tab := HBoxContainer.new()
			all_tab.add_theme_constant_override("separation", 3)
			all_tab.add_child(button)
			var unread := Missions.unread_count(player)
			if unread > 0:
				all_tab.add_child(_new_count(unread))
			_tabs.add_child(all_tab)
		else:
			_tabs.add_child(button)


## Một việc trên bảng: tên, nguồn, tiến độ, hạn, thưởng phạt và nút mở chi tiết.
func _card(mission: Mission) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _card_style())

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	card.add_child(column)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	var name_line := PhoneData.line(mission.title, _color_of(mission), 15, true)
	name_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_line)
	if not mission.seen:
		head.add_child(_new_marker())
	if mission.mandatory:
		head.add_child(PhoneData.line(tr("BẮT BUỘC"), LOST, 11))
	column.add_child(head)

	var marks := HBoxContainer.new()
	marks.add_theme_constant_override("separation", 8)
	marks.add_child(PhoneData.line(Missions.source_text(mission), MUTED, 11))
	marks.add_child(PhoneData.line("· %s" % Missions.status_text(mission),
		_color_of(mission), 11))
	var progress := Missions.progress_text(mission)
	if not progress.is_empty():
		marks.add_child(PhoneData.line("· %s" % progress, MUTED, 11))
	column.add_child(marks)

	var goal := Missions.goal_text(mission)
	if not goal.is_empty():
		column.add_child(PhoneData.line(goal, TEXT, 13, true))

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 2)
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if mission.has_deadline():
		lines.add_child(PhoneData.line(Missions.deadline_text(mission, Game.round_number),
			URGENT if mission.is_urgent(Game.round_number) else MUTED, 11))
	var reward := Missions.reward_text(mission)
	if not reward.is_empty():
		lines.add_child(PhoneData.line("%s %s" % [tr("Thưởng:"), reward], READY, 11))
	foot.add_child(lines)

	var id := mission.id
	foot.add_child(_paper_button(tr("Chi tiết"), func() -> void:
		open_id = id
		call_deferred("refresh")
	))
	column.add_child(foot)
	return card


func _color_of(mission: Mission) -> Color:
	match mission.status:
		Mission.Status.AVAILABLE:
			return WAITING
		Mission.Status.ACTIVE:
			return URGENT if mission.is_urgent(Game.round_number) else DOING
		Mission.Status.COMPLETED:
			return READY
		Mission.Status.FAILED:
			return LOST
	return DONE


## Con số nhiệm vụ mới đặt cạnh tab Tất cả. Dùng Label thay vì vẽ tay để con số
## vẫn được căn giữa và co giãn đúng khi đổi font hoặc ngôn ngữ.
func _new_count(count: int) -> Label:
	var badge := Label.new()
	badge.name = "UnreadMissionCount"
	badge.text = str(count) if count <= Badge.MAX_COUNT else "%d+" % Badge.MAX_COUNT
	badge.tooltip_text = tr("Số nhiệm vụ mới chưa đọc")
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.custom_minimum_size = Vector2(24.0, 24.0)
	badge.add_theme_font_size_override("font_size", 11)
	badge.add_theme_color_override("font_color", NEW_INK)
	badge.add_theme_stylebox_override("normal", _new_style(12))
	return badge


## Dấu trên chính ô nhiệm vụ, giúp nhìn một lượt là biết ô nào tạo ra con số ở
## tab Tất cả. Chữ MỚI rõ nghĩa hơn một chấm trơn khi đặt giữa nhiều trạng thái.
func _new_marker() -> Label:
	var marker := Label.new()
	marker.name = "UnreadMissionMarker"
	marker.text = tr("MỚI")
	marker.tooltip_text = tr("Nhiệm vụ mới chưa đọc")
	marker.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	marker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	marker.add_theme_font_size_override("font_size", 10)
	marker.add_theme_color_override("font_color", NEW_INK)
	marker.add_theme_stylebox_override("normal", _new_style(8))
	return marker


func _new_style(radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = NEW_FILL
	style.border_color = Color(0.35, 0.20, 0.16, 0.55)
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 7
	style.content_margin_right = 7
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	return style


# --- Chi tiết một việc ------------------------------------------------------

func _build_detail() -> void:
	var mission := Missions.find(player, open_id)
	if mission == null:
		# Việc vừa bị gỡ khỏi bảng trong lúc trang chi tiết còn mở.
		open_id = ""
		_build_list()
		return

	_title.text = tr("NHIỆM VỤ")
	_tabs.visible = false

	var back := _paper_button(tr("← Về bảng"), func() -> void:
		open_id = ""
		call_deferred("refresh")
	)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_column.add_child(back)

	_column.add_child(PhoneData.line(mission.title, _color_of(mission), 18, true))
	var marks := HBoxContainer.new()
	marks.add_theme_constant_override("separation", 8)
	marks.add_child(PhoneData.line(Missions.status_text(mission), _color_of(mission), 12))
	marks.add_child(PhoneData.line("· %s" % Missions.source_text(mission), MUTED, 12))
	if mission.mandatory:
		marks.add_child(PhoneData.line(tr("· bắt buộc"), LOST, 12))
	_column.add_child(marks)

	if not mission.description.is_empty():
		_column.add_child(PhoneData.line(mission.description, TEXT, 13, true))

	_column.add_child(_detail_panel(mission))

	for button: Button in _buttons(mission):
		_column.add_child(button)


## Khung điều kiện, tiến độ, thời hạn, thưởng và phạt.
func _detail_panel(mission: Mission) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _card_style())
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	panel.add_child(column)

	column.add_child(PhoneData.line(tr("Điều kiện hoàn thành"), MUTED, 11))
	var goal := HBoxContainer.new()
	goal.add_theme_constant_override("separation", 6)
	var goal_line := PhoneData.line(Missions.goal_text(mission), TEXT, 13, true)
	goal_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	goal.add_child(goal_line)
	var progress := Missions.progress_text(mission)
	if not progress.is_empty():
		goal.add_child(PhoneData.line(progress,
			READY if mission.is_fulfilled() else MUTED, 13))
	column.add_child(goal)

	if mission.has_deadline():
		column.add_child(PhoneData.line(tr("Thời hạn"), MUTED, 11))
		column.add_child(PhoneData.line(
			Missions.deadline_text(mission, Game.round_number),
			URGENT if mission.is_urgent(Game.round_number) else TEXT, 13))

	var reward := Missions.reward_text(mission)
	if not reward.is_empty():
		column.add_child(PhoneData.line(tr("Phần thưởng"), MUTED, 11))
		column.add_child(PhoneData.line(reward, READY, 13))

	var penalty := Missions.penalty_text(mission)
	if not penalty.is_empty():
		column.add_child(PhoneData.line(tr("Nếu thất bại"), MUTED, 11))
		column.add_child(PhoneData.line(penalty, LOST, 13))

	return panel


## Những nút trả lời, theo đúng chỗ việc đang đứng trong đời nó.
func _buttons(mission: Mission) -> Array[Button]:
	var buttons: Array[Button] = []

	# Đã bấm trong lượt này rồi thì thôi, chờ cuối lượt. Bỏ luôn cả lượt thì câu
	var linked_letter_id := ""
	if player != null:
		for mail_item: Dictionary in player.mail:
			if mail_item.get("mission", "") == mission.id:
				linked_letter_id = mail_item.get("id", "")
				break

	if pending.has(mission.id) or (!linked_letter_id.is_empty() and pending.has(linked_letter_id)):
		var act: String = pending[mission.id] if pending.has(mission.id) else pending[linked_letter_id]
		var waiting := _paper_button(_pending_text(act), Callable(), true)
		waiting.disabled = true
		buttons.append(waiting)
		if not _cannot_share_on_bubble(mission):
			buttons.append(_share_button(mission))
		return buttons

	if mission.source == "cos_propaganda" and player != null \
			and player.has_flag(CosRecruitment.FLAG_PROPAGANDA_REWARD_PENDING):
		var transfer := _paper_button(tr("Có thể tự nhận 100$ từ lượt sau"), Callable(), false)
		transfer.disabled = true
		buttons.append(transfer)
		return buttons

	if mission.source == "cos_sabotage" and player != null \
			and player.has_flag(CosRecruitment.FLAG_SABOTAGE_REWARD_PENDING):
		var transfer := _paper_button(tr("Có thể tự nhận 150$ từ lượt sau"), Callable(), false)
		transfer.disabled = true
		buttons.append(transfer)
		return buttons

	if mission.source == "cos_trap" and player != null \
			and player.has_flag(CosRecruitment.FLAG_TRAP_REWARD_PENDING):
		var transfer := _paper_button(tr("Có thể tự nhận 170$ từ lượt sau"), Callable(), false)
		transfer.disabled = true
		buttons.append(transfer)
		return buttons

	match mission.status:
		Mission.Status.AVAILABLE:
			buttons.append(_answer_button(tr("Nhận nhiệm vụ"), mission.id,
				Game.MISSION_ACCEPT))
			if not mission.mandatory:
				buttons.append(_answer_button(tr("Bỏ qua"), mission.id,
					Game.MISSION_ABANDON))
		Mission.Status.COMPLETED:
			var reward := Missions.reward_text(mission)
			buttons.append(_answer_button(
				tr("Nhận thưởng") if reward.is_empty() else tr("Nhận thưởng · %s") % reward,
				mission.id, Game.MISSION_CLAIM))
		Mission.Status.CLAIMED:
			var reward := Missions.reward_text(mission)
			var claimed_label := tr("Đã nhận thưởng") if reward.is_empty() else tr("Đã nhận thưởng · %s") % reward
			var btn := _paper_button(claimed_label, Callable(), false)
			btn.disabled = true
			buttons.append(btn)

	if mission.status == Mission.Status.ACTIVE and mission.source == "cos_sabotage":
		var sel_coord: Variant = CosRecruitment.selected_sabotage_coord(player)
		if sel_coord != null:
			var queued := pending_shared.has(mission.id)
			var pub_btn := _paper_button(
				tr("Đã xếp đăng lên BUBBLE") if queued else tr("Đăng lên BUBBLE (Ẩn danh)"),
				func() -> void:
					cos_sabotage_publish_requested.emit(sel_coord as Vector2i),
				true)
			pub_btn.disabled = locked or queued
			buttons.append(pub_btn)

	if mission.status == Mission.Status.ACTIVE and mission.source == "cos_loyalty":
		var due := CosRecruitment.loyalty_reputation_due(player)
		var loyalty_btn := _paper_button(
			tr("Trao %d Uy tín · Nhận 200$") % due,
			func() -> void:
				answered.emit.call_deferred(mission.id, Game.MISSION_LOYALTY),
			true)
		loyalty_btn.disabled = locked
		buttons.append(loyalty_btn)

	if not _cannot_share_on_bubble(mission):
		buttons.append(_share_button(mission))
	return buttons


## Kiểm tra nhiệm vụ thuộc quy trình bí mật của COS: không được chia sẻ lên BUBBLE.
func _is_secret_cos_mission(mission: Mission) -> bool:
	return mission != null and (mission.source == "cos_propaganda" or mission.source.begins_with("cos_") or mission.id.begins_with("cos_"))


## Kiểm tra nhiệm vụ không được chia sẻ lên BUBBLE từ Bảng nhiệm vụ:
## - Nhiệm vụ bí mật của COS.
## - Nhiệm vụ Thu thập huy hiệu của Chương trình phần thưởng giới hạn (chia sẻ trực tiếp tại ô sự kiện hoặc qua nhật ký).
func _cannot_share_on_bubble(mission: Mission) -> bool:
	if mission == null:
		return true
	if _is_secret_cos_mission(mission):
		return true
	if mission.source_id == LimitedReward.MISSION_SOURCE_ID or mission.id.begins_with(LimitedReward.MISSION_ID_PREFIX):
		return true
	return false



## Nút chia sẻ luôn có mặt, nhưng mờ đi và không nhận thêm cú bấm sau khi việc đã
## được xếp đăng trong lượt hoặc đã thật sự xuất hiện trên BUBBLE.
func _share_button(mission: Mission) -> Button:
	var is_shared := mission.bubble_shared or pending_shared.has(mission.id)
	var button := _paper_button(tr("Đã chia sẻ lên BUBBLE") if is_shared else tr("Chia sẻ lên BUBBLE"), func() -> void:
		shared.emit.call_deferred(mission.id))
	button.disabled = locked or is_shared
	return button


func _pending_text(act: String) -> String:
	match act:
		Game.MISSION_ACCEPT:
			return tr("Đã nhận, chờ hết lượt")
		Game.MISSION_ABANDON:
			return tr("Đã bỏ qua, chờ hết lượt")
		Game.MISSION_LOYALTY:
			return tr("Đã xác nhận trao Uy tín, chờ cuối lượt")
	return tr("Đang chờ nhận thưởng cuối lượt")


func _answer_button(label: String, mission_id: String, act: String) -> Button:
	var button := _paper_button(label, Callable(), true)
	# Hết giờ suy nghĩ hoặc đã chốt lượt thì bảng chỉ còn để đọc.
	button.disabled = locked
	# Bấm xong là cả bảng được dựng lại nên tín hiệu phải bắn ở khung hình sau,
	# không thì cái nút tự xoá mình ngay giữa lúc đang xử lý cú bấm.
	button.pressed.connect(func() -> void: answered.emit.call_deferred(mission_id, act))
	return button


# --- Khuôn chung ------------------------------------------------------------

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

	# Canh giữa bằng CenterContainer chứ không tự tính lề: tấm bảng lúc dựng còn
	# đang ẩn, mà Control ẩn thì chưa được cấp kích thước.
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	# Tờ giấy là một tấm ảnh chứ không phải khung vẽ sẵn, nên vẽ thẳng bằng tay
	# vào một Control trống. Khổ giấy đã đúng tỉ lệ tấm ảnh nên Sticker phủ kín
	# nó mà không phải kéo méo hình.
	_paper = Control.new()
	_paper.custom_minimum_size = PANEL_SIZE
	_paper.mouse_filter = Control.MOUSE_FILTER_STOP
	_paper.draw.connect(func() -> void:
		Sticker.draw_on(_paper, Sticker.TASK_BOARD, Rect2(Vector2.ZERO, _paper.size))
	)
	center.add_child(_paper)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", int(PANEL_SIZE.x * INSET_LEFT))
	margin.add_theme_constant_override("margin_right", int(PANEL_SIZE.x * INSET_RIGHT))
	margin.add_theme_constant_override("margin_top", int(PANEL_SIZE.y * INSET_TOP))
	margin.add_theme_constant_override("margin_bottom", int(PANEL_SIZE.y * INSET_BOTTOM))
	_paper.add_child(margin)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	margin.add_child(body)

	var head := HBoxContainer.new()
	_title = Label.new()
	_title.add_theme_color_override("font_color", ACCENT)
	_title.add_theme_font_size_override("font_size", 20)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	head.add_child(_paper_button(tr("Đóng"), close))
	body.add_child(head)

	# Nét gạch dưới tiêu đề, kẻ như kẻ bằng thước trên giấy.
	body.add_child(_rule())

	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 6)
	body.add_child(_tabs)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_style_scrollbar(_scroll)
	body.add_child(_scroll)

	_column = VBoxContainer.new()
	_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_column.add_theme_constant_override("separation", 8)
	_scroll.add_child(_column)


## Bấm Esc là đóng lại, khỏi phải rê chuột lên nút.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and (event as InputEventKey).pressed \
			and (event as InputEventKey).keycode == KEY_ESCAPE:
		accept_event()
		close()


## Lớp nền mờ chỉ nhận chuột ở ngoài tờ giấy; bấm trái vào đó thì đóng bảng.
func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		close()


func _note(text: String) -> Label:
	return PhoneData.line(text, MUTED, 13, true)


## Một nét kẻ ngang mảnh, thay cho đường viền của khung cũ.
func _rule() -> Control:
	var line := Control.new()
	line.custom_minimum_size = Vector2(0.0, 1.0)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.draw.connect(func() -> void:
		line.draw_rect(Rect2(Vector2.ZERO, Vector2(line.size.x, 1.0)), RULE)
	)
	return line


## Nút trên giấy: một ô kẻ viền chì, bên trong để trống cho thấy thớ giấy. Nút
## mặc định của Godot là khối xám tối, đặt lên tờ giấy trắng thì như miếng vá.
##
## `wrap` chỉ bật cho mấy nút trả lời nằm trọn một dòng trong cột: nút biết xuống
## dòng thì bề ngang tối thiểu của nó tụt về gần bằng không, đứng cạnh một nhãn
## đang giãn ra là nó bị ép mất dạng.
func _paper_button(label: String, on_press: Callable = Callable(),
		wrap: bool = false) -> Button:
	var button := Button.new()
	button.text = label
	if wrap:
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_font_size_override("font_size", 15)
	button.custom_minimum_size.y = 34.0
	button.add_theme_stylebox_override("normal", _button_style(Color(1.0, 1.0, 1.0, 0.42)))
	button.add_theme_stylebox_override("hover", _button_style(Color(0.85, 0.72, 0.48, 0.35)))
	button.add_theme_stylebox_override("pressed", _button_style(Color(0.72, 0.58, 0.36, 0.45)))
	button.add_theme_stylebox_override("focus", _button_style(Color(1.0, 1.0, 1.0, 0.42)))
	button.add_theme_stylebox_override("disabled", _button_style(Color(1.0, 1.0, 1.0, 0.18)))
	button.add_theme_color_override("font_color", TEXT)
	button.add_theme_color_override("font_hover_color", ACCENT)
	button.add_theme_color_override("font_pressed_color", ACCENT)
	button.add_theme_color_override("font_focus_color", TEXT)
	button.add_theme_color_override("font_disabled_color", MUTED)
	if on_press.is_valid():
		button.pressed.connect(on_press)
	return button


## Mỗi việc là một ô kẻ khung mảnh trên giấy, trong lòng ố nhẹ đi một chút —
## nhìn ra được ranh giới giữa hai việc mà không thành khối màu đè lên tờ giấy.
func _card_style() -> StyleBoxFlat:
	var style := PhoneData.card_style(CARD)
	style.border_color = RULE
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 9
	style.content_margin_bottom = 9
	return style


func _button_style(fill: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = RULE
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


## Thanh cuộn cũng phải là nét chì trên giấy, không thì nó là vệt xám tối duy
## nhất còn sót lại của khung cũ.
func _style_scrollbar(scroll: ScrollContainer) -> void:
	var bar := scroll.get_v_scroll_bar()
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.35, 0.30, 0.24, 0.10)
	track.set_corner_radius_all(3)
	track.content_margin_left = 3
	track.content_margin_right = 3
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color(0.35, 0.30, 0.24, 0.45)
	grab.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("scroll", track)
	bar.add_theme_stylebox_override("grabber", grab)
	bar.add_theme_stylebox_override("grabber_highlight", grab)
	bar.add_theme_stylebox_override("grabber_pressed", grab)
