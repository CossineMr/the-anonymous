class_name PhoneSocial
extends VBoxContainer

## Nội dung dùng chung cho hai ứng dụng độc lập trên điện thoại:
##
##   INBOX  — hộp thư riêng của người chơi: thông báo của hệ thống, thư thuê việc
##            và thư cốt truyện. Chỉ mình chủ máy đọc được.
##   BUBBLE — bài do chính người chơi trong ván đăng lên, mới nhất nằm trên.
##
## Nhiệm vụ trong trò chơi này không nằm trong một bảng "Nhiệm vụ" nào cả: nó tới
## dưới dạng thư của một người hay một tổ chức nào đó trong thành phố, và nhận
## việc là trả lời thư. Vì vậy mục INBOX vừa là hộp thư vừa là chỗ theo dõi tiến
## độ những việc đang làm dở.
##
## Bài đăng ở BUBBLE thì đã xác minh được đánh dấu rõ, chưa xác minh thì không.
## Đây đúng là thứ người chơi phải tự phân biệt, nên giao diện chỉ nêu sự thật về
## tài khoản chứ không phán bài nào thật bài nào giả.

## Người chơi trả lời một bức thư: nhận việc, từ chối hoặc lấy thưởng. Bàn đấu
## nhận lấy và ghi nó vào quyết định của lượt.
signal mail_answered(letter_id: String, act: String)

## Một hành động của nhiệm vụ được bấm ngay trong FLOW. Dùng cùng tín hiệu dữ
## liệu với Bảng nhiệm vụ để hai cửa sổ không thể xếp hành động hai lần.
signal mission_answered(mission_id: String, act: String)

## Người chơi phản đối một bài trên BUBBLE.
signal disliked(post_id: String)

## Người chơi tán thành một bài.
signal liked(post_id: String)

## Người chơi bấm vào toạ độ trong một bài: gập máy lại và soi ô ấy trên bản đồ.
signal show_place(at: Vector2i)

## Bài nhiệm vụ COS phải đi qua quyết định lượt để toàn bộ máy cùng thêm đúng
## một bài vào feed; PhoneSocial chỉ phát yêu cầu, không tự sửa Game cục bộ.
signal cos_sabotage_publish_requested(at: Vector2i)

## Bảng tin BUBBLE vừa được mở và đọc. PhoneUI nghe để xoá chấm báo.
signal feed_read()

## Hộp thư FLOW vừa được đọc hoặc có thư bị xóa. PhoneUI nghe để giảm/cập nhật chấm báo.
signal mail_read()

const INBOX := "inbox"
const BUBBLE := "bubble"
const BUBBLE_ALL := "all"
const BUBBLE_ANONYMOUS := "anonymous"

const CARD := Color("#181c24")
const TEXT := Color("#dfe3ea")
const MUTED := Color("#7f838d")
const VERIFIED := Color("#5b9dd9")
const ANON := Color("#c48fd9")
const PLACE := Color("#e0b877")
const LIKES := Color("#9aa0aa")

## Thư chưa đọc và việc đã xong chờ lấy thưởng thì phải đập vào mắt ngay; thư đã
## khép lại thì lùi hẳn về sau.
const UNREAD := Color("#f0c674")
const READY := Color("#9fd39f")
const DEADLINE := Color("#d99a9a")
const ACCENT := Color("#f0c674")

## Lời phán của kĩ năng Người thạo tin.
const REAL := Color("#9fd39f")
const FAKE := Color("#e0574f")

var player: Player

## Nội dung mà phiên bản ứng dụng này hiển thị. PhoneUI tạo một phiên bản cố
## định ở INBOX cho FLOW và một phiên bản cố định ở BUBBLE cho app BUBBLE.
var tab: String = INBOX

## Bức thư đang đọc, chuỗi rỗng khi đang xem cả hộp thư.
var open_id: String = ""

## Tag đang lọc trong BUBBLE. Bộ lọc chỉ thay đổi danh sách cục bộ, không đụng
## vào bảng tin chung hay trạng thái đã đọc của bài.
var bubble_filters: Array[String] = [BUBBLE_ALL]

## Những bức thư đã trả lời trong lượt này nhưng chưa tới Giai đoạn Thực thi:
## letter_id -> cách trả lời. Câu trả lời chỉ thành sự thật ở cuối lượt, nên
## trong lúc chờ thì thư không nhận thêm câu trả lời nào nữa.
var pending: Dictionary = {}

## Cùng trạng thái nháp với nút ở Bảng nhiệm vụ và Quản lý thông tin.
var cos_sabotage_post_pending: bool = false


func setup(player_: Player) -> void:
	player = player_
	_build()


func refresh() -> void:
	_build()


func _build() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	add_theme_constant_override("separation", 8)

	if player != null and tab == INBOX:
		Inbox.sync(player)

	# Đang đọc dở một bức thư thì cả màn hình dành cho nó.
	if tab == INBOX and not open_id.is_empty():
		_build_letter()
		return
	# Cũng vậy với một bài trên BUBBLE đang mở ra xem chi tiết.
	if tab == BUBBLE and not open_id.is_empty():
		_build_bubble_detail()
		return

	# Đã mở BUBBLE xem danh sách: ghi nhận đã xem các bài hiện tại và báo cho PhoneUI.
	if tab == BUBBLE and player != null and Game != null:
		player.mark_bubble_feed_seen(Game.feed)
		feed_read.emit()

	var parts := PhoneData.scroll_column()
	add_child(parts[0])
	var column: VBoxContainer = parts[1]

	if tab == INBOX:
		_build_mail_list(column)
		return

	column.add_child(_bubble_filters())

	# Banner bài đăng nhiệm vụ phá hoại thông tin của COS nếu đang active
	if tab == BUBBLE and player != null:
		var sab_mission := CosRecruitment.active_sabotage_mission(player)
		if sab_mission != null and sab_mission.status == Mission.Status.ACTIVE:
			var sab_card := _build_cos_sabotage_card()
			if sab_card != null:
				column.add_child(sab_card)

	var feed: Array = _filtered_bubble_feed()
	if feed.is_empty():
		var empty_text := tr("Không có bài đăng nào phù hợp với bộ lọc đã chọn.")
		if bubble_filters.has(BUBBLE_ALL):
			empty_text = tr("Chưa ai đăng gì lên BUBBLE. "
				+ "Bấm chuột phải vào một ô trên bàn ô để kể về nơi đó, hoặc mở nhật ký "
				+ "hoạt động rồi đăng lại một chuyện mình đã trải qua.")
		elif bubble_filters == [BUBBLE_ANONYMOUS]:
			empty_text = tr("Không có bài đăng ẩn danh nào.")
		column.add_child(PhoneData.line(empty_text, MUTED, 11, true))
		return
	for post: Dictionary in feed:
		column.add_child(_bubble_card(post))


func _bubble_filters() -> Control:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0.0, 28.0)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.add_child(_bubble_filter_button(BUBBLE_ALL, tr("Tất cả")))
	row.add_child(_bubble_filter_button(BUBBLE_ANONYMOUS, tr("Ẩn danh")))

	if Game != null and not Game.player_order.is_empty():
		for pid: String in Game.player_order:
			var p: Player = Game.players.get(pid, null)
			if p != null:
				row.add_child(_bubble_player_filter_button(p))
	elif Game != null and not Game.players.is_empty():
		for pid: String in Game.players:
			var p: Player = Game.players[pid]
			if p != null:
				row.add_child(_bubble_player_filter_button(p))

	scroll.add_child(row)
	return scroll


func _toggle_bubble_filter(id: String) -> void:
	if id == BUBBLE_ALL:
		bubble_filters = [BUBBLE_ALL]
	else:
		if bubble_filters.has(BUBBLE_ALL):
			bubble_filters.erase(BUBBLE_ALL)
		if bubble_filters.has(id):
			bubble_filters.erase(id)
			if bubble_filters.is_empty():
				bubble_filters = [BUBBLE_ALL]
		else:
			bubble_filters.append(id)
	call_deferred("_build")


func _bubble_filter_button(id: String, label: String) -> Button:
	var button := Button.new()
	button.text = label
	button.focus_mode = Control.FOCUS_NONE
	var is_active: bool = bubble_filters.has(id)
	button.add_theme_font_size_override("font_size", 11)

	var style := StyleBoxFlat.new()
	style.corner_radius_top_left = 12
	style.corner_radius_top_right = 12
	style.corner_radius_bottom_left = 12
	style.corner_radius_bottom_right = 12
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0

	if is_active:
		style.bg_color = ACCENT
		button.add_theme_color_override("font_color", Color("#101216"))
		button.add_theme_color_override("font_hover_color", Color("#101216"))
		button.add_theme_color_override("font_pressed_color", Color("#101216"))
	else:
		style.bg_color = Color("#181c24")
		style.border_color = Color("#2d3340")
		style.border_width_left = 1
		style.border_width_right = 1
		style.border_width_top = 1
		style.border_width_bottom = 1
		button.add_theme_color_override("font_color", Color("#8a909d"))
		button.add_theme_color_override("font_hover_color", TEXT)

	var hover_style := style.duplicate() as StyleBoxFlat
	if not is_active:
		hover_style.bg_color = Color("#232834")
		hover_style.border_color = Color("#454d5e")

	button.add_theme_stylebox_override("normal", style)
	button.add_theme_stylebox_override("hover", hover_style)
	button.add_theme_stylebox_override("pressed", style)
	button.add_theme_stylebox_override("focus", style)

	button.pressed.connect(func() -> void:
		_toggle_bubble_filter(id)
	)
	return button


func _bubble_player_filter_button(target_player: Player) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(28.0, 28.0)
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	var is_self := player != null and target_player.id == player.id
	button.tooltip_text = I18n.text("%s (bạn)" % target_player.display_name) if is_self else target_player.display_name
	var is_active: bool = bubble_filters.has(target_player.id)

	button.draw.connect(func() -> void:
		var center := button.size * 0.5
		var radius := minf(button.size.x, button.size.y) * 0.5 - 3.0

		if is_active:
			button.draw_arc(center, radius + 2.5, 0.0, TAU, 32, ACCENT, 2.5, true)
			button.draw_circle(center, radius, target_player.color)
			var font := button.get_theme_default_font()
			var initial_size := int(radius * 1.25)
			var box := Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0)
			var baseline := box.position.y + (box.size.y + font.get_height(initial_size)) * 0.5 - font.get_descent(initial_size)
			button.draw_string(font, Vector2(box.position.x, baseline), target_player.initial(),
				HORIZONTAL_ALIGNMENT_CENTER, box.size.x, initial_size, Color("#0e0f12"))
		else:
			var dim_color := Color(target_player.color.r, target_player.color.g, target_player.color.b, 0.4)
			if button.is_hovered():
				dim_color.a = 0.8
				button.draw_arc(center, radius + 1.5, 0.0, TAU, 32, Color(1.0, 1.0, 1.0, 0.5), 1.5, true)
			button.draw_circle(center, radius, dim_color)

			var font := button.get_theme_default_font()
			var initial_size := int(radius * 1.2)
			var box := Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0)
			var baseline := box.position.y + (box.size.y + font.get_height(initial_size)) * 0.5 - font.get_descent(initial_size)
			var text_color := Color(0.9, 0.9, 0.9, 0.6 if not button.is_hovered() else 0.9)
			button.draw_string(font, Vector2(box.position.x, baseline), target_player.initial(),
				HORIZONTAL_ALIGNMENT_CENTER, box.size.x, initial_size, text_color)
	)
	button.mouse_entered.connect(button.queue_redraw)
	button.mouse_exited.connect(button.queue_redraw)
	button.pressed.connect(func() -> void:
		_toggle_bubble_filter(target_player.id)
	)
	return button


func _filtered_bubble_feed() -> Array:
	if bubble_filters.has(BUBBLE_ALL):
		return Game.feed
	var filtered: Array = []
	for post: Dictionary in Game.feed:
		var is_anon: bool = post.get("anonymous", false)
		if is_anon and bubble_filters.has(BUBBLE_ANONYMOUS):
			filtered.append(post)
		elif not is_anon and bubble_filters.has(post.get("author_id", "")):
			filtered.append(post)
	return filtered


# --- Hộp thư ---------------------------------------------------------------

func _build_mail_list(column: VBoxContainer) -> void:
	if player == null or player.mail.is_empty():
		column.add_child(PhoneData.line(tr("Hộp thư trống. Thư gửi riêng cho bạn — "
			+ "thông báo của ứng dụng, lời nhờ việc của người lạ — sẽ tới đây."),
			MUTED, 11, true))
		return
	for letter: Dictionary in player.mail:
		column.add_child(_mail_card(letter))


## Một bức thư trong danh sách: ai gửi, tiêu đề, và một dòng cho biết nó đang
## chờ mình làm gì.
func _mail_card(letter: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", PhoneData.card_style(CARD))

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	card.add_child(column)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	# Thư chưa đọc thì tên người gửi sáng lên — mở hộp thư ra là thấy ngay hôm
	# nay ai vừa viết cho mình.
	var unread: bool = not letter.get("read", false)
	var sender := PhoneData.line(letter.get("from", ""), UNREAD if unread else TEXT, 12)
	sender.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sender)
	head.add_child(PhoneData.line(letter.get("time", ""), MUTED, 10))
	column.add_child(head)

	column.add_child(PhoneData.line(letter.get("subject", ""),
		MUTED if Inbox.is_closed(letter) else TEXT, 12, true))

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	var marks := HBoxContainer.new()
	marks.add_theme_constant_override("separation", 6)
	marks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	marks.add_child(PhoneData.line(_kind_text(letter), MUTED, 10))
	var state := Inbox.state_text(letter)
	if not state.is_empty():
		marks.add_child(PhoneData.line("· %s" % state, _state_color(letter), 10))
	var progress := Inbox.progress_text(player, letter)
	if not progress.is_empty() and letter.get("state", "") == Inbox.STATE_ACCEPTED:
		marks.add_child(PhoneData.line(progress, MUTED, 10))
	foot.add_child(marks)

	var id: String = letter.get("id", "")
	var open := Button.new()
	open.text = tr("Đọc")
	open.add_theme_font_size_override("font_size", 11)
	open.pressed.connect(func() -> void:
		open_id = id
		call_deferred("_build")
	)
	foot.add_child(open)

	var del := Button.new()
	del.text = tr("Xóa")
	del.add_theme_font_size_override("font_size", 11)
	del.add_theme_color_override("font_color", FAKE)
	del.pressed.connect(func() -> void:
		Inbox.delete_letter(player, id)
		mail_read.emit()
		call_deferred("_build")
	)
	foot.add_child(del)
	column.add_child(foot)
	return card


func _kind_text(letter: Dictionary) -> String:
	match letter.get("kind", ""):
		Inbox.KIND_QUEST:
			return tr("Thư nhờ việc")
		Inbox.KIND_STORY:
			return tr("Thư riêng")
	return tr("Thông báo")


func _state_color(letter: Dictionary) -> Color:
	match letter.get("state", ""):
		Inbox.STATE_DONE:
			return READY
		Inbox.STATE_EXPIRED:
			return DEADLINE
		Inbox.STATE_NEW:
			return UNREAD
	return MUTED


# --- Đọc một bức thư -------------------------------------------------------

func _build_letter() -> void:
	var letter := Inbox.find(player, open_id) if player != null else {}
	if letter.is_empty():
		open_id = ""
		_build()
		return
	# Mở ra là coi như đã đọc. Đây là chuyện của riêng máy này nên không phải chờ
	# tới Giai đoạn Thực thi: nó không đổi luật gì của ván.
	var was_unread: bool = not letter.get("read", false)
	letter["read"] = true
	if was_unread:
		mail_read.emit()

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 6)
	add_child(top_bar)

	var back := Button.new()
	back.text = tr("‹ Hộp thư")
	back.alignment = HORIZONTAL_ALIGNMENT_LEFT
	back.flat = true
	back.add_theme_font_size_override("font_size", 12)
	back.add_theme_color_override("font_color", MUTED)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.pressed.connect(func() -> void:
		open_id = ""
		call_deferred("_build")
	)
	top_bar.add_child(back)

	var del := Button.new()
	del.text = tr("Xóa thư")
	del.flat = true
	del.add_theme_font_size_override("font_size", 12)
	del.add_theme_color_override("font_color", FAKE)
	del.pressed.connect(func() -> void:
		Inbox.delete_letter(player, open_id)
		mail_read.emit()
		open_id = ""
		call_deferred("_build")
	)
	top_bar.add_child(del)

	var parts := PhoneData.scroll_column(6)
	add_child(parts[0])
	var column: VBoxContainer = parts[1]

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	var sender := PhoneData.line(letter.get("from", ""), TEXT, 13)
	sender.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sender)
	head.add_child(PhoneData.line("%s · %s" % [
		letter.get("time", ""), letter.get("date", "")], MUTED, 10))
	column.add_child(head)

	column.add_child(PhoneData.line(letter.get("subject", ""), UNREAD, 13, true))
	column.add_child(PhoneData.line(I18n.text_block(letter.get("body", "")), TEXT, 12, true))

	if letter.get("kind", "") == Inbox.KIND_QUEST:
		column.add_child(_quest_panel(letter))

	var reply: String = letter.get("reply", "")
	var is_closed: bool = Inbox.is_closed(letter)
	if not reply.is_empty() and is_closed:
		var answer := PanelContainer.new()
		answer.add_theme_stylebox_override("panel", PhoneData.card_style(CARD))
		var replied := VBoxContainer.new()
		replied.add_theme_constant_override("separation", 3)
		replied.add_child(PhoneData.line(tr("Trả lời của %s") % I18n.text(letter.get("from", "")),
			MUTED, 10))
		replied.add_child(PhoneData.line(I18n.text_block(reply), TEXT, 12, true))
		answer.add_child(replied)
		column.add_child(answer)

	for button: Button in _letter_buttons(letter):
		column.add_child(button)


## Khung điều kiện, phần thưởng và thời hạn của một lá thư nhờ việc.
func _quest_panel(letter: Dictionary) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", PhoneData.card_style(CARD))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	panel.add_child(column)

	column.add_child(PhoneData.line(tr("Điều kiện hoàn thành"), MUTED, 10))
	var goal := HBoxContainer.new()
	goal.add_theme_constant_override("separation", 6)
	var goal_line := PhoneData.line(Inbox.goal_text(player, letter), TEXT, 12, true)
	goal_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	goal.add_child(goal_line)
	var progress := Inbox.progress_text(player, letter)
	if not progress.is_empty():
		goal.add_child(PhoneData.line(progress,
			READY if letter.get("state", "") == Inbox.STATE_DONE else MUTED, 12))
	column.add_child(goal)

	var reward := Inbox.reward_text(player, letter)
	if not reward.is_empty():
		column.add_child(PhoneData.line(tr("Phần thưởng"), MUTED, 10))
		column.add_child(PhoneData.line(reward, PLACE, 12))

	var penalty := Inbox.penalty_text(player, letter)
	if not penalty.is_empty():
		column.add_child(PhoneData.line(tr("Nếu thất bại"), MUTED, 10))
		column.add_child(PhoneData.line(penalty, DEADLINE, 12))

	column.add_child(PhoneData.line(Inbox.deadline_text(player, letter, Game.round_number),
		DEADLINE if letter.get("state", "") == Inbox.STATE_EXPIRED else MUTED, 10))
	return panel


## Những nút trả lời của một bức thư, theo đúng chỗ nó đang đứng trong đời nó.
func _letter_buttons(letter: Dictionary) -> Array[Button]:
	var buttons: Array[Button] = []
	var id: String = letter.get("id", "")
	var mission_id: String = letter.get("mission", "")

	# Đã bấm trong lượt này rồi thì thôi, chờ cuối lượt. Bỏ luôn cả lượt thì câu
	# trả lời cũng bỏ theo.
	if pending.has(id) or (!mission_id.is_empty() and pending.has(mission_id)):
		var act: String = pending[id] if pending.has(id) else pending[mission_id]
		var waiting := Button.new()
		waiting.text = I18n.text(_pending_text(act))
		waiting.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		waiting.disabled = true
		waiting.add_theme_color_override("font_disabled_color", MUTED)
		buttons.append(waiting)
		return buttons

	# Đường dẫn kèm trong thư. Cái nút này không nói gì về chuyện nó dẫn tới đâu,
	# và bấm xong cũng vậy — đó là chỗ COS chờ sẵn. Đã mang tới Trung tâm An toàn
	# Mạng soi thì mới có một dòng chữ nói rõ nó sạch hay độc.
	if not String(letter.get("link", "")).is_empty() and not letter.get("link_opened", false):
		var link := _link_button(letter)
		if link != null:
			buttons.append(link)

	match letter.get("state", ""):
		Inbox.STATE_NEW:
			if letter.get("kind", "") == Inbox.KIND_QUEST:
				buttons.append(_answer_button(tr("Nhận nhiệm vụ"), id, Inbox.ACT_ACCEPT))
				buttons.append(_answer_button(tr("Từ chối"), id, Inbox.ACT_DECLINE))
			elif letter.get("kind", "") == Inbox.KIND_STORY:
				buttons.append(_answer_button(
					letter.get("accept_label", tr("Đồng ý")), id, Inbox.ACT_ACCEPT))
				buttons.append(_answer_button(
					letter.get("decline_label", tr("Bỏ qua")), id, Inbox.ACT_DECLINE))
			elif not (letter.get("reward", {}) as Dictionary).is_empty():
				buttons.append(_answer_button(
					tr("Nhận quà · %s") % Inbox.reward_text(player, letter), id, Inbox.ACT_CLAIM))

		Inbox.STATE_DONE:
			var mission := Inbox.mission_of(player, letter)
			if mission != null and mission.source == "cos_propaganda" \
					and player.has_flag(CosRecruitment.FLAG_PROPAGANDA_REWARD_PENDING):
				var propaganda_waiting_btn := Button.new()
				propaganda_waiting_btn.text = tr("Có thể tự nhận 100$ từ lượt sau")
				propaganda_waiting_btn.disabled = true
				propaganda_waiting_btn.add_theme_color_override("font_disabled_color", MUTED)
				buttons.append(propaganda_waiting_btn)
			elif mission != null and mission.source == "cos_sabotage" \
					and player.has_flag(CosRecruitment.FLAG_SABOTAGE_REWARD_PENDING):
				var sabotage_waiting_btn := Button.new()
				sabotage_waiting_btn.text = tr("Có thể tự nhận 150$ từ lượt sau")
				sabotage_waiting_btn.disabled = true
				sabotage_waiting_btn.add_theme_color_override("font_disabled_color", MUTED)
				buttons.append(sabotage_waiting_btn)
			elif mission != null and mission.source == "cos_trap" \
					and player.has_flag(CosRecruitment.FLAG_TRAP_REWARD_PENDING):
				var trap_waiting_btn := Button.new()
				trap_waiting_btn.text = tr("Có thể tự nhận 170$ từ lượt sau")
				trap_waiting_btn.disabled = true
				trap_waiting_btn.add_theme_color_override("font_disabled_color", MUTED)
				buttons.append(trap_waiting_btn)
			elif mission != null and mission.status == Mission.Status.CLAIMED:
				var reward_str := Inbox.reward_text(player, letter)
				var claimed_btn := Button.new()
				claimed_btn.text = tr("Đã nhận thưởng") if reward_str.is_empty() else tr("Đã nhận thưởng · %s") % reward_str
				claimed_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				claimed_btn.disabled = true
				claimed_btn.add_theme_color_override("font_disabled_color", MUTED)
				buttons.append(claimed_btn)
			else:
				buttons.append(_answer_button(
					tr("Nhận thưởng · %s") % Inbox.reward_text(player, letter), id, Inbox.ACT_CLAIM))

		Inbox.STATE_CLAIMED:
			var reward_str := Inbox.reward_text(player, letter)
			var claimed_btn := Button.new()
			claimed_btn.text = tr("Đã nhận thưởng") if reward_str.is_empty() else tr("Đã nhận thưởng · %s") % reward_str
			claimed_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			claimed_btn.disabled = true
			claimed_btn.add_theme_color_override("font_disabled_color", MUTED)
			buttons.append(claimed_btn)

	# Nhiệm vụ trung thành đang hoạt động có hành động riêng, không phải nút nhận
	# thưởng: Uy tín bị trao và 200$ được trả cùng lúc khi lệnh chạy cuối lượt.
	var active_mission := Inbox.mission_of(player, letter)
	if letter.get("state", "") == Inbox.STATE_ACCEPTED and active_mission != null \
			and active_mission.source == "cos_loyalty" \
			and active_mission.status == Mission.Status.ACTIVE:
		var due := CosRecruitment.loyalty_reputation_due(player)
		var loyalty_btn := Button.new()
		loyalty_btn.text = tr("Trao %d Uy tín · Nhận 200$") % due
		loyalty_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		loyalty_btn.pressed.connect(func() -> void:
			mission_answered.emit.call_deferred(active_mission.id, Game.MISSION_LOYALTY)
			mail_read.emit.call_deferred()
		)
		buttons.append(loyalty_btn)

	if String(letter.get("id", "")).begins_with("cos_sabotage_"):
		var sab_coord: Variant = CosRecruitment.selected_sabotage_coord(player)
		if sab_coord != null:
			var btn := Button.new()
			btn.text = tr("Mở BUBBLE để đăng bài ẩn danh (mở thưởng 150$ ở lượt sau)")
			btn.add_theme_font_size_override("font_size", 12)
			btn.add_theme_color_override("font_color", ACCENT)
			btn.pressed.connect(func() -> void:
				tab = BUBBLE
				open_id = ""
				call_deferred("_build")
			)
			buttons.append(btn)

	return buttons


## Nút mở đường dẫn của một bức thư.
##
## Thư đã mang đi soi rồi thì nhãn nói thẳng kết quả — đó chính là thứ người chơi
## đã bỏ một lượt và một khoản tiền ra mua. Chưa soi thì cái nút không hé lộ gì.
func _link_button(letter: Dictionary) -> Button:
	var id: String = letter.get("id", "")
	var button := Button.new()
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if letter.get("link_checked", false):
		var hostile: bool = letter.get("link_hostile", false)
		button.text = tr("Mở đường dẫn · %s") % (
			tr("Hệ thống kiểm tra: ĐỘC") if hostile else tr("Hệ thống kiểm tra: sạch"))
		button.add_theme_color_override("font_color", FAKE if hostile else REAL)
	else:
		button.text = tr("Mở đường dẫn · %s") % letter.get("link", "")
	button.pressed.connect(func() -> void:
		mail_answered.emit.call_deferred(id, Inbox.ACT_LINK))
	return button


func _pending_text(act: String) -> String:
	match act:
		Inbox.ACT_ACCEPT:
			return tr("Đã nhận, gửi đi cuối lượt")
		Inbox.ACT_DECLINE:
			return tr("Đã từ chối, gửi đi cuối lượt")
		Game.MISSION_LOYALTY:
			return tr("Đã xác nhận trao Uy tín, chờ cuối lượt")
	return tr("Đang chờ nhận thưởng cuối lượt")


func _answer_button(label: String, letter_id: String, act: String) -> Button:
	var button := Button.new()
	button.text = I18n.text(label)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Trả lời xong là cả trang dựng lại, nên tín hiệu bắn ở khung hình sau, không
	# thì cái nút tự xoá mình giữa lúc đang bấm.
	button.pressed.connect(func() -> void:
		mail_answered.emit.call_deferred(letter_id, act)
		mail_read.emit.call_deferred()
	)
	return button


# --- BUBBLE ----------------------------------------------------------------

## Bài của người chơi trong danh sách: chỉ tên người đăng (hoặc dấu ẩn danh),
## độ tin cậy lúc đăng và một dòng tiêu đề rút gọn — bấm "Xem chi tiết" mới
## đọc được toàn văn, chỗ được nhắc tới và các nút tương tác.
func _bubble_card(post: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", PhoneData.card_style(CARD))

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	card.add_child(column)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	var anonymous: bool = post.get("anonymous", false)
	var author := PhoneData.line(post.get("author", ""), ANON if anonymous else TEXT, 12)
	author.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(author)
	head.add_child(PhoneData.line("%s · %s" % [
		post.get("time", ""), post.get("date", "")], MUTED, 10))
	column.add_child(head)

	# Độ tin cậy ghì lại lúc bài được đăng, không đổi theo uy tín hiện giờ của
	# người viết.
	if post.has("credibility"):
		var score := int(post["credibility"])
		column.add_child(PhoneData.line(
			tr("Độ tin cậy lúc đăng: %d") % score, _trust_color(score), 10))

	column.add_child(PhoneData.line(_bubble_title(post), TEXT, 12, true))

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(spacer)
	var id: String = post.get("id", "")
	var open := Button.new()
	open.text = tr("Xem chi tiết")
	open.add_theme_font_size_override("font_size", 11)
	open.pressed.connect(func() -> void:
		open_id = id
		call_deferred("_build")
	)
	foot.add_child(open)
	column.add_child(foot)
	return card


## Tiêu đề rút gọn cho danh sách: bài chưa có tiêu đề riêng. Bài kèm chỗ chốn
## — báo cáo một ô hoặc kể lại chuyện có gắn nơi xảy ra — thì lấy thẳng tên
## chỗ đó làm tiêu đề; còn lại thì tạm lấy câu đầu tiên của nội dung, cắt bớt
## nếu vẫn còn dài.
func _bubble_title(post: Dictionary) -> String:
	var place: String = post.get("place", "")
	if not place.is_empty():
		var coord: Variant = post.get("coord", null)
		if coord is Vector2i:
			# Toạ độ hiển thị theo đúng cách máy này đọc được — máy nhiễm COS thấy
			# một ô khác với ô thật, y hệt chỗ toạ độ được vẽ ở phần chi tiết.
			var at := Cos.coord_seen(player, Cos.post_key(post.get("id", "")), coord)
			return tr("Đã đi qua %s %s") % [place, Board.coord_label(at)]
		return tr("Đã đi qua %s") % place
	var text := String(post.get("text", "")).strip_edges()
	if text.is_empty():
		return tr("(Không có nội dung)")
	var end := text.length()
	for mark: String in [".", "!", "?", "\n"]:
		var at := text.find(mark)
		if at != -1 and at < end:
			end = at
	var title := text.substr(0, end).strip_edges()
	if title.is_empty():
		title = text
	const MAX_LEN := 60
	if title.length() > MAX_LEN:
		title = "%s…" % title.substr(0, MAX_LEN).strip_edges()
	elif end < text.length():
		title = "%s…" % title
	return title


## Đọc toàn văn một bài trên BUBBLE: mở ra từ thẻ tóm tắt, có nút quay lại
## danh sách, chỗ được nhắc tới nếu có, và các nút tương tác (tán thành /
## phản đối).
func _build_bubble_detail() -> void:
	var post := Game.find_post(open_id) if player != null else {}
	if post.is_empty():
		open_id = ""
		_build()
		return

	var back := Button.new()
	back.text = tr("‹ BUBBLE")
	back.alignment = HORIZONTAL_ALIGNMENT_LEFT
	back.flat = true
	back.add_theme_font_size_override("font_size", 12)
	back.add_theme_color_override("font_color", MUTED)
	back.pressed.connect(func() -> void:
		open_id = ""
		call_deferred("_build")
	)
	add_child(back)

	var parts := PhoneData.scroll_column(6)
	add_child(parts[0])
	var column: VBoxContainer = parts[1]

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	var anonymous: bool = post.get("anonymous", false)
	var author := PhoneData.line(post.get("author", ""), ANON if anonymous else TEXT, 13)
	author.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(author)
	head.add_child(PhoneData.line("%s · %s" % [
		post.get("time", ""), post.get("date", "")], MUTED, 10))
	column.add_child(head)

	if post.has("credibility"):
		var score := int(post["credibility"])
		column.add_child(PhoneData.line(
			tr("Độ tin cậy lúc đăng: %d") % score, _trust_color(score), 11))

	var coord: Variant = post.get("coord", null)
	if coord is Vector2i:
		# Toạ độ NHƯ MÁY NÀY ĐỌC ĐƯỢC. Bài đăng vẫn giữ nguyên toạ độ thật của nó,
		# và người viết không hề sai; chỉ máy đang nhiễm COS mới đọc ra một ô khác.
		# Tên nơi chốn và nội dung bài thì không bị đụng tới — chính chỗ tên khớp mà
		# toạ độ lệch mới đẻ ra cãi vã giữa hai người chơi.
		var at := Cos.coord_seen(player, Cos.post_key(post.get("id", "")), coord)
		var place: String = post.get("place", "")
		# Bấm vào toạ độ là gập máy lại và ô ấy nháy sáng trên bản đồ: đọc xong
		# muốn biết chỗ đó nằm đâu thì khỏi tự dò.
		var jump := Button.new()
		jump.text = Board.coord_label(at)
		jump.icon = Sticker.texture(Sticker.SEARCH)
		jump.expand_icon = true
		jump.add_theme_constant_override("icon_max_width", 16)
		jump.add_theme_constant_override("h_separation", 6)
		jump.custom_minimum_size = Vector2(0.0, 34.0)
		jump.alignment = HORIZONTAL_ALIGNMENT_LEFT
		jump.focus_mode = Control.FOCUS_NONE
		jump.tooltip_text = tr("Gập máy lại và soi ô này trên bản đồ.")
		jump.add_theme_font_size_override("font_size", 12)
		jump.add_theme_color_override("font_color", PLACE)
		jump.add_theme_color_override("font_hover_color", TEXT)
		# Vùng bấm rộng hơn hẳn chữ để ngón tay chạm không cần trúng ngay chữ,
		# nền hơi sáng lên khi rê tới để người chơi biết đang khoanh đúng chỗ.
		var flat := StyleBoxFlat.new()
		flat.bg_color = Color(0.0, 0.0, 0.0, 0.0)
		flat.content_margin_left = 8.0
		flat.content_margin_right = 8.0
		flat.content_margin_top = 6.0
		flat.content_margin_bottom = 6.0
		flat.corner_radius_top_left = 6
		flat.corner_radius_top_right = 6
		flat.corner_radius_bottom_left = 6
		flat.corner_radius_bottom_right = 6
		var lit := flat.duplicate() as StyleBoxFlat
		lit.bg_color = Color(PLACE.r, PLACE.g, PLACE.b, 0.12)
		jump.add_theme_stylebox_override("normal", flat)
		jump.add_theme_stylebox_override("focus", flat)
		jump.add_theme_stylebox_override("hover", lit)
		jump.add_theme_stylebox_override("pressed", lit)
		jump.pressed.connect(func() -> void: show_place.emit.call_deferred(at))
		column.add_child(jump)

	column.add_child(PhoneData.line(post.get("text", ""), TEXT, 12, true))

	# Người thạo tin nhìn ra bài nào thật bài nào giả; người thường mở BUBBLE ra
	# chỉ đọc được đúng nội dung bài, không biết chắc điều gì.
	var fake: bool = post.get("fake", false)
	if player != null and player.has_passive(Player.INFORMED):
		column.add_child(PhoneData.line(
			tr("Người thạo tin: %s") % (tr("TIN GIẢ") if fake else tr("TIN THẬT")),
			FAKE if fake else REAL, 11))

	column.add_child(_bubble_foot(post))


## Hàng cuối của một bài: số lượt phản đối và nút phản đối của chính mình.
##
## Nút này ai cũng có. Khác nhau ở sức nặng: phản đối của nhà truyền thông lấy đi
## nhiều uy tín hơn và người bị phản đối biết rõ nghề của người bấm.
##
## Trả về một cột: hàng ngang là mấy con số và hai cái nút, còn lời giải thích khi
## nút bị khoá thì nằm hẳn xuống dòng dưới. Nhét câu ấy vào hàng ngang thì nó bị
## bóp lại còn một chữ mỗi dòng trên màn hình hẹp của điện thoại.
func _bubble_foot(post: Dictionary) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	box.add_child(foot)

	var marks := HBoxContainer.new()
	marks.add_theme_constant_override("separation", 6)
	marks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var against: Array = post.get("dislikes", [])
	var behind: Array = post.get("likes", [])
	if not behind.is_empty():
		marks.add_child(PhoneData.line(tr("%d tán thành") % behind.size(), REAL, 10))
	if not against.is_empty():
		marks.add_child(PhoneData.line(tr("%d phản đối") % against.size(), FAKE, 10))
	if post.get("flagged_by_communicator", false):
		marks.add_child(PhoneData.line(tr("· có nhà truyền thông phản đối"), MUTED, 10))
	foot.add_child(marks)

	var id: String = post.get("id", "")
	if player == null or id.is_empty():
		return box
	if pending.has(id):
		foot.add_child(PhoneData.line(tr("Đã bấm, gửi đi cuối lượt"), MUTED, 10))
		return box

	# Bài có kèm toạ độ thì hai nút chỉ mở khi người bấm đã tự tới được ô ấy —
	# chưa đặt chân tới thì lấy gì mà biết bài viết đúng hay sai. Bài không kèm
	# toạ độ — chuyện chép từ nhật ký, tin của người trong thành phố — thì cứ bấm.
	# Bấm rồi thì thôi, và mỗi bài chỉ được bấm đúng một trong hai nút.
	var gate := Game.may_vote(player, post)
	if not gate["ok"]:
		# Bài của chính mình thì chẳng cần nói gì thêm, im lặng là đủ — kể cả bài
		# ẩn danh, thứ mà chỉ chính người viết mới nhận ra là của mình.
		var mine: bool = post.get("author_id", "") == player.id \
			or player.authored.has(id)
		if not mine:
			var why := PhoneData.line(gate["reason"], MUTED, 10, true)
			why.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			box.add_child(why)
		return box

	foot.add_child(_vote_button(tr("👍 Tán thành"), REAL,
		func() -> void: liked.emit.call_deferred(id)))
	foot.add_child(_vote_button(tr("👎 Phản đối"), FAKE,
		func() -> void: disliked.emit.call_deferred(id)))
	return box


func _vote_button(label: String, tint: Color, hit: Callable) -> Button:
	var button := Button.new()
	button.text = label
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 11)
	button.add_theme_color_override("font_color", tint)
	button.pressed.connect(hit)
	return button


## Màu của con số độ tin cậy: cao thì xanh, thấp thì đỏ.
func _trust_color(score: int) -> Color:
	if score >= 70:
		return REAL
	if score >= 40:
		return Color("#e0a34f")
	return FAKE


## Thẻ soạn thảo & đăng bài phá hoại thông tin của COS trên BUBBLE.
func _build_cos_sabotage_card() -> Control:
	var sel_coord: Variant = CosRecruitment.selected_sabotage_coord(player)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", PhoneData.card_style(Color("#241c2c")))

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)

	var badge := PhoneData.line("NHIỆM VỤ COS: PHÁ HOẠI THÔNG TIN", ANON, 11, false)
	col.add_child(badge)

	if sel_coord == null:
		col.add_child(PhoneData.line(tr("Hãy gập điện thoại lại, chọn một ô đã khám phá (không có sự kiện hay công trình) trên bàn ô và bấm 'Gán tọa độ cho bài đăng COS'."), TEXT, 11, true))
	else:
		var coord: Vector2i = sel_coord
		var coord_str := Board.coord_label(coord)
		var tile := Game.board.tile_at(coord) if Game != null and Game.board != null else null
		if tile != null and not tile.is_empty_place():
			coord_str += " (%s)" % tile.display_name
		col.add_child(PhoneData.line(tr("Đã gán tọa độ %s vào bài đăng.") % coord_str, READY, 11, true))

		var post_text := CosRecruitment.get_sabotage_post_text(player, Game.board if Game != null else null)
		var preview := PanelContainer.new()
		preview.add_theme_stylebox_override("panel", PhoneData.card_style(Color("#15171d")))
		var preview_col := VBoxContainer.new()
		preview_col.add_theme_constant_override("separation", 3)
		preview_col.add_child(PhoneData.line(tr("Bản nháp bài đăng ẩn danh:"), MUTED, 10, false))
		preview_col.add_child(PhoneData.line(post_text, TEXT, 11, true))
		preview.add_child(preview_col)
		col.add_child(preview)

		var pub_btn := Button.new()
		pub_btn.text = tr("Đã xếp đăng bài trong lượt") if cos_sabotage_post_pending \
			else tr("Đăng bài ẩn danh lên BUBBLE (+150 $)")
		pub_btn.disabled = cos_sabotage_post_pending
		pub_btn.add_theme_font_size_override("font_size", 12)
		var btn_style := StyleBoxFlat.new()
		btn_style.bg_color = Color("#8a4f22")
		btn_style.set_corner_radius_all(4)
		btn_style.content_margin_top = 6.0
		btn_style.content_margin_bottom = 6.0
		btn_style.content_margin_left = 8.0
		btn_style.content_margin_right = 8.0
		pub_btn.add_theme_stylebox_override("normal", btn_style)
		pub_btn.add_theme_color_override("font_color", Color("#ffffff"))
		if not cos_sabotage_post_pending:
			pub_btn.pressed.connect(func() -> void:
				cos_sabotage_publish_requested.emit(coord)
			)
		col.add_child(pub_btn)

	card.add_child(col)
	return card
