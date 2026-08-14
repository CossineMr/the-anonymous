extends Node


func _ready() -> void:
	_test_flood_stops()
	_test_accident_case_stops()
	_test_non_stopping_event_passes()
	_test_event_bubble_and_completed_click()
	print("ROAD_EXECUTION_TESTS_OK")
	get_tree().quit()


func _test_flood_stops() -> void:
	Game.start_game([{"id": "route-test", "name": "Route Test"}], 97531)
	var actor: Player = Game.players["route-test"]
	assert(not Game.road_events.has_pending(actor),
		"Người chơi mới không được có biến cố đường đang chờ")
	var start := actor.coord
	var first := Game.board.step_from(start, "dong")
	var second := Game.board.step_from(first, "dong")

	# Cô lập lộ trình khỏi các cấu hình ngẫu nhiên khác của bàn kiểm thử.
	for at: Vector2i in [start, first, second]:
		var tile := Game.board.tile_at(at)
		tile.states = []
		tile.road_event_configs = []
		tile.blocked_outgoing_neighbors = []
	Game.board.tile_at(first).states = ["FLOODED"]
	Game.board.tile_at(first).road_event_configs = [{
		"event_id": "flood", "probability": 1.0,
	}]

	var intent := TurnIntent.move_along([first, second])
	assert(Game.check_legality(actor.id, intent).get("ok", false),
		"Giai đoạn chọn phải chấp nhận lộ trình đi xuyên ô ngập ẩn")
	var results := Game.execute_round({actor.id: intent.to_dict()})
	var moved: Dictionary = {}
	var triggered: Dictionary = {}
	for result: Dictionary in results:
		if result.get("player", "") != actor.id:
			continue
		if result.get("kind", "") == "move" and result.get("ok", false):
			moved = result
		elif result.get("kind", "") == "road_event":
			triggered = result

	assert(not moved.is_empty() and moved.get("interrupted", false),
		"Thực thi phải đánh dấu chuyến đi bị cắt ngang")
	assert((moved.get("path", []) as Array) == [first] and actor.coord == first,
		"Quân phải dừng đúng ô ngập, không đi tiếp tới ô đã chọn phía sau")
	assert(not actor.has_discovered(second),
		"Ô nằm sau hiểm họa không được tính là đã đi qua hoặc khám phá")
	assert(triggered.get("event_id", "") == "flood"
		and triggered.get("defer_notice_until_stopped", false),
		"Biến cố ngập phải kích hoạt nhưng không được báo trước lúc hoạt ảnh dừng")
	assert(Game.road_events.has_pending(actor),
		"Biến cố phải chờ người chơi xử lý sau khi quân đặt chân tới")


func _test_accident_case_stops() -> void:
	Game.start_game([{"id": "accident-test", "name": "Accident Test"}], 97532)
	var actor: Player = Game.players["accident-test"]
	var first := Game.board.step_from(actor.coord, "dong")
	var second := Game.board.step_from(first, "dong")
	_isolate_route(actor.coord, first, second)
	Game.board.tile_at(first).road_event_configs = [{
		"event_id": "traffic_accident", "probability": 1.0,
	}]

	# Ép bài kiểm thử chọn đúng tình huống "Gặp tai nạn"; luật thực tế vẫn bốc
	# theo weight trong JSON.
	var accident: Dictionary = Game.road_events.event_definition("traffic_accident")
	for event_case: Dictionary in accident.get("cases", []):
		event_case["weight"] = 1 if event_case.get("id", "") == "involved" else 0

	var results := Game.execute_round({
		actor.id: TurnIntent.move_along([first, second]).to_dict(),
	})
	var moved := _result_of(results, actor.id, "move")
	var triggered := _result_of(results, actor.id, "road_event")
	assert((moved.get("path", []) as Array) == [first] and actor.coord == first,
		"Tình huống Gặp tai nạn phải buộc quân dừng tại ô phát sinh")
	assert(triggered.get("case_id", "") == "involved"
		and triggered.get("stop_travel", false),
		"Kết quả Gặp tai nạn phải công bố stop_travel=true")
	var plain_call := TurnIntent.interact(Game.road_events.encode_action("call_sos"))
	assert(not Game.check_legality(actor.id, plain_call).get("ok", false),
		"Lựa chọn Gọi cấp cứu không được bỏ sót lệnh SOS của app điện thoại")
	var emergency_call := TurnIntent.interact(Game.road_events.encode_action("call_sos"))
	emergency_call.orders.append({"kind": Game.ORDER_SOS, "id": ""})
	assert(Game.check_legality(actor.id, emergency_call).get("ok", false),
		"Gọi cấp cứu kèm ORDER_SOS phải là quyết định hợp lệ")
	var treatment_turns := HospitalEvent.treat_turns(actor)
	var treatment_fee := HospitalEvent.treat_fee(actor)
	var money_before := actor.money
	var emergency_results := Game.execute_round({actor.id: emergency_call.to_dict()})
	var road_action := _result_of(emergency_results, actor.id, "road_event_action")
	var sos := _result_of(emergency_results, actor.id, "sos")
	assert(road_action.get("ok", false) and actor.pending_road_event.is_empty(),
		"Kiểm tra lại lúc thực thi phải giữ ORDER_SOS để giải quyết xong thẻ tai nạn")
	assert(actor.coord == Game.board.coord_of_building(HospitalEvent.BUILDING_ID)
		and sos.get("admitted", false),
		"Gọi cấp cứu từ thẻ tai nạn phải dùng đúng luồng app và đưa người chơi tới Bệnh viện")
	assert(actor.busy_kind == Player.BUSY_TREATMENT and actor.busy_left == treatment_turns,
		"Xe cấp cứu phải làm thủ tục nhập viện và bắt đầu đủ số lượt điều trị")
	var last_hospital_result: Dictionary = {}
	for _turn in treatment_turns:
		var treatment_results := Game.execute_round({
			actor.id: TurnIntent.wait_turn().to_dict(),
		})
		last_hospital_result = _result_of(treatment_results, actor.id, "hospital")
	assert(last_hospital_result.get("done", false) and actor.statuses.is_empty()
		and not actor.is_busy(),
		"Nằm viện đủ lượt phải chữa sạch trạng thái và cho người chơi xuất viện")
	assert(actor.money == maxi(money_before - treatment_fee, 0),
		"Phí điều trị cấp cứu phải được thu khi xuất viện theo luật Bệnh viện")


func _test_non_stopping_event_passes() -> void:
	Game.start_game([{"id": "marker-test", "name": "Marker Test"}], 97533)
	var actor: Player = Game.players["marker-test"]
	var first := Game.board.step_from(actor.coord, "dong")
	var second := Game.board.step_from(first, "dong")
	_isolate_route(actor.coord, first, second)
	Game.board.tile_at(first).states = ["FIRE"]
	Game.board.tile_at(first).road_event_configs = [{
		"event_id": "building_fire", "probability": 1.0,
	}]

	var results := Game.execute_round({
		actor.id: TurnIntent.move_along([first, second]).to_dict(),
	})
	var moved := _result_of(results, actor.id, "move")
	var triggered := _result_of(results, actor.id, "road_event")
	assert((moved.get("path", []) as Array) == [first, second] and actor.coord == second,
		"Biến cố không có stop_travel phải cho quân đi hết lộ trình")
	assert(triggered.is_empty() and actor.pending_road_event.is_empty()
		and actor.marked_road_events.has(first),
		"Đi xuyên qua chưa được hiển thị sự kiện và phải lưu ô cho exclamation.png")

	var stopped_results := Game.execute_round({
		actor.id: TurnIntent.move_along([first]).to_dict(),
	})
	var stopped_trigger := _result_of(stopped_results, actor.id, "road_event")
	assert(stopped_trigger.get("event_id", "") == "building_fire"
		and not actor.pending_road_event.is_empty()
		and not actor.marked_road_events.has(first),
		"Dừng tại ô đã đánh dấu phải mở sự kiện và xóa dấu chấm than")


func _test_event_bubble_and_completed_click() -> void:
	var actor: Player = Game.players["marker-test"]
	var view := BoardView.new()
	add_child(view)
	view.setup(Game.board, actor)
	view.size = Vector2(600.0, 600.0)
	view._recompute_layout()

	assert(ResourceLoader.exists(BoardView.EVENT_BUBBLE_EXCLAMATION)
		and ResourceLoader.exists(BoardView.EVENT_BUBBLE_ELLIPSIS),
		"Hai ảnh trạng thái cạnh quân cờ phải nạp được")
	view.road_event_action_selected = false
	assert(view._event_bubble_path(actor) == BoardView.EVENT_BUBBLE_EXCLAMATION,
		"Chưa chọn hành động phải hiện bong bóng dấu chấm than")
	view.road_event_action_selected = true
	assert(view._event_bubble_path(actor) == BoardView.EVENT_BUBBLE_ELLIPSIS,
		"Đã chọn hành động nháp phải đổi sang bong bóng dấu ba chấm")

	var clicked: Array[Vector2i] = []
	view.tile_clicked.connect(func(at: Vector2i) -> void: clicked.append(at))
	var point := view._rect_of(actor.coord).get_center()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = point
	view._gui_input(press)
	assert(clicked.is_empty(),
		"Giữ chuột xuống chưa được phát click hay mở khung sự kiện")
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = point
	view._gui_input(release)
	assert(clicked == [actor.coord],
		"Chỉ khi nhấc chuột trên cùng ô mới hoàn tất click")

	# Kéo thật sự vẫn chốt đường đi, nhưng không được đồng thời bị hiểu là click.
	clicked.clear()
	var drawn: Array = []
	view.path_drawn.connect(func(path: Array, done: bool) -> void:
		if done:
			drawn.assign(path)
	)
	var next := Game.board.step_from(actor.coord, "dong")
	press.position = point
	view._gui_input(press)
	var motion := InputEventMouseMotion.new()
	motion.position = view._rect_of(next).get_center()
	view._gui_input(motion)
	release.position = motion.position
	view._gui_input(release)
	assert(clicked.is_empty() and drawn == [next],
		"Kéo vẽ đường không được phát click khi nhấc chuột")
	view.queue_free()


func _isolate_route(start: Vector2i, first: Vector2i, second: Vector2i) -> void:
	for at: Vector2i in [start, first, second]:
		var tile := Game.board.tile_at(at)
		tile.states = []
		tile.road_event_configs = []
		tile.blocked_outgoing_neighbors = []


func _result_of(results: Array, player_id: String, kind: String) -> Dictionary:
	for result: Dictionary in results:
		if result.get("player", "") == player_id and result.get("kind", "") == kind:
			return result
	return {}
