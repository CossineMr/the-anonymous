extends Node


func _ready() -> void:
	I18n.set_locale("vi")
	# Giữ người chơi thứ hai chưa chốt để kiểm tra người chơi 1 bị khóa lượt ngay
	# sau khi bấm Sơ cứu nhanh mà chưa kích hoạt Giai đoạn Thực thi toàn bàn.
	Game.start_game([
		{"id": "1", "name": "Road Event Confirmation"},
		{"id": "2", "name": "Waiting Player"},
	], 86423, 7)
	Lobby.in_match = true
	Lobby.planning_left = Lobby.PLANNING_SECONDS
	var actor: Player = Game.players["1"]
	var accident_status := ""
	for entry: Dictionary in Statuses.all():
		if entry.get("category", "") == "tai_nan":
			accident_status = String(entry.get("id", ""))
			break
	assert(not accident_status.is_empty(), "Dữ liệu phải có trạng thái tai nạn")
	actor.add_status(accident_status)
	actor.pending_road_event = {
		"event_id": "traffic_accident",
		"case_id": "involved",
		"tile": actor.coord,
		"status": RoadEventEngine.STATUS_WAITING,
		"selected_actions": [],
		"applied_statuses": [accident_status],
	}

	var match_ui: Control = load("res://scenes/match.tscn").instantiate()
	add_child(match_ui)
	await get_tree().process_frame

	match_ui.call("_draft_road_event", "handle")
	assert(not Game.has_confirmed(actor.id),
		"Chọn Tự xử lí mới chỉ là bản nháp, chưa được kết thúc lượt")
	match_ui.call("_confirm_road_event_choice")
	assert(bool(match_ui.get("_road_event_choice_confirmed")),
		"Bảng quản lý thông tin phải ghi nhận lựa chọn đã xác nhận")
	assert(not Game.has_confirmed(actor.id),
		"Nhấn Xác nhận không được đồng nghĩa với Kết thúc lượt")

	var labels: Array[String] = []
	for button: ActionButton in match_ui.find_children("*", "ActionButton", true, false):
		labels.append(button.label)
	assert(labels.has("Kết thúc lượt") and not labels.has("Xác nhận"),
		"Sau khi xác nhận phải hiện nút Kết thúc lượt riêng")

	var sos_intent: TurnIntent = match_ui.call("_road_event_intent", "call_sos")
	assert(Game._called_sos(sos_intent),
		"Gọi cấp cứu trong thẻ phải tạo cùng ORDER_SOS với app điện thoại")

	# Riêng Sơ cứu nhanh không đi qua ba bước Chọn/Xác nhận/Kết thúc lượt.
	actor.add_passive(Player.FIRST_AID)
	match_ui.call("_reopen_road_event")
	match_ui.call("_on_event_choice", RoadEventEngine.QUICK_FIRST_AID_ACTION)
	assert(Game.has_confirmed(actor.id),
		"Bấm Sơ cứu nhanh phải chốt và kết thúc lượt của người chơi ngay")
	var committed: TurnIntent = Game.my_intent(actor.id)
	assert(committed != null and committed.action_id == Game.road_events.encode_action(
		RoadEventEngine.QUICK_FIRST_AID_ACTION),
		"quyết định đã chốt phải ghi Sơ cứu nhanh là lựa chọn của thẻ sự kiện")
	assert(actor.has_status(accident_status),
		"giai đoạn lập kế hoạch chỉ chốt quyết định; việc chữa diễn ra khi thực thi đồng bộ")

	match_ui.queue_free()
	await get_tree().process_frame
	print("ROAD_EVENT_CONFIRMATION_TESTS_OK")
	get_tree().quit()
