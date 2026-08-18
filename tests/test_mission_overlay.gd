extends Node

var _failed := false


func _ready() -> void:
	I18n.set_locale("vi")
	Game.start_game([{"id": "1", "name": "Mission Overlay"}], 86422, 7)
	Lobby.in_match = true
	Lobby.planning_left = Lobby.PLANNING_SECONDS
	var actor: Player = Game.players["1"]
	var mission := Missions.create(actor, {
		"title": "Nhiệm vụ kiểm tra lớp hiển thị",
		"description": "Đây là phần mô tả mà người chơi khác cần đọc được.",
		"kind": Mission.KIND_ACTION,
		"event": Missions.EV_WALK,
		"target": 3,
		"duration": 4,
		"reward": {"money": 50, "reputation": 2},
		"penalty": {"reputation": 1},
		"accepted": true,
	}, Game.round_number)
	_assert(mission != null, "phải tạo được nhiệm vụ thử")

	var match_ui: Control = load("res://scenes/match.tscn").instantiate()
	add_child(match_ui)
	await get_tree().process_frame

	var board: MissionBoard = match_ui.get("_missions")
	var event: EventWindow = match_ui.get_node("%EventWindow")
	board.show_board()
	board.open_id = mission.id
	board.refresh()
	match_ui.call("_on_mission_shared", mission.id)
	await get_tree().process_frame
	var shared_text := String(match_ui.get("_share_mission_text"))

	_assert(board.is_open() and event.is_open(),
		"bảng nhiệm vụ và cửa sổ xác nhận phải cùng đang mở")
	_assert(event.get_parent() == board.get_parent() and event.get_index() > board.get_index(),
		"cửa sổ xác nhận chia sẻ phải nằm trên Bảng nhiệm vụ")
	_assert(board.open_id == mission.id,
		"đưa cửa sổ lên không được làm mất trang nhiệm vụ đang đọc")
	_assert(shared_text.contains("Mô tả:") and shared_text.contains("Mục tiêu:")
		and shared_text.contains("Tiến độ:") and shared_text.contains("Thời hạn:")
		and shared_text.contains("Phần thưởng:") and shared_text.contains("Nếu thất bại:"),
		"khung chia sẻ phải cho xem đủ thông tin nhiệm vụ sẽ công khai trên BUBBLE")

	match_ui.call("_on_event_choice", SchoolEvent.PICK_CLOSE)
	_assert(not event.is_open() and board.is_open() and board.open_id == mission.id,
		"bấm Thôi phải trở lại đúng trang nhiệm vụ phía sau")

	# Kiểm tra nút trước khi chia sẻ: text "Chia sẻ lên BUBBLE" và không bị disabled
	var share_btn_before: Button = null
	for child in board._column.get_children():
		if child is Button and child.text == tr("Chia sẻ lên BUBBLE"):
			share_btn_before = child
	_assert(share_btn_before != null and not share_btn_before.disabled,
		"nhiệm vụ chưa chia sẻ phải có nút 'Chia sẻ lên BUBBLE' sáng và bấm được")

	# Bấm chia sẻ công khai
	match_ui.call("_on_mission_shared", mission.id)
	match_ui.call("_on_event_choice", match_ui.get("PICK_SHARE_OPEN"))
	await get_tree().process_frame

	# Kiểm tra nút sau khi đã xếp chia sẻ: text "Đã chia sẻ lên BUBBLE" và bị disabled
	var share_btn_after: Button = null
	for child in board._column.get_children():
		if child is Button and child.text == tr("Đã chia sẻ lên BUBBLE"):
			share_btn_after = child
	_assert(share_btn_after != null and share_btn_after.disabled,
		"nhiệm vụ đã xếp chia sẻ phải đổi nhãn thành 'Đã chia sẻ lên BUBBLE' và bị disabled")

	# Chốt lượt và thực thi lượt
	var intent_with_orders: TurnIntent = match_ui.call("_with_orders", TurnIntent.wait_turn())
	_assert(intent_with_orders.orders.size() == 1 and intent_with_orders.orders[0].get("kind") == Game.ORDER_POST,
		"TurnIntent phải mang theo lệnh đăng bài chia sẻ nhiệm vụ")
	Game.execute_round({"1": intent_with_orders.to_dict()})

	# Kiểm tra bài đăng trên BUBBLE
	_assert(mission.bubble_shared, "nhiệm vụ phải được đánh dấu bubble_shared = true sau khi thực thi")
	_assert(Game.feed.size() == 1, "Game.feed phải có 1 bài đăng")
	var post: Dictionary = Game.feed[0]
	_assert(post.get("text", "").contains(mission.title),
		"bài đăng trên BUBBLE phải chứa tiêu đề nhiệm vụ")

	# Sang lượt mới và kiểm tra BUBBLE trong điện thoại
	Game.begin_next_round()
	var phone_social := PhoneSocial.new()
	phone_social.tab = PhoneSocial.BUBBLE
	phone_social.setup(actor)
	phone_social.refresh()
	var filtered_feed := phone_social._filtered_bubble_feed()
	_assert(filtered_feed.size() == 1 and filtered_feed[0].get("id") == post.get("id"),
		"BUBBLE feed trong điện thoại ở lượt sau phải hiển thị bài đăng nhiệm vụ")
	phone_social.free()

	if _failed:
		get_tree().quit(1)
	else:
		print("MISSION_OVERLAY_TESTS_OK")
		get_tree().quit(0)


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error("MISSION OVERLAY TEST FAILED: %s" % message)
