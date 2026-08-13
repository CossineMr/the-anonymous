extends SceneTree

var _failed := false


func _init() -> void:
	var engine := RoadEventEngine.load_default()
	_assert(engine.definitions.size() == 10, "phải nạp đủ 10 Event Definition")

	var board := Board.custom(11, 4242, Catalog.shared())
	engine.configure_board(board, 4242)
	var flooded: Tile = null
	for y in board.size:
		for x in board.size:
			var tile := board.tile_at(Vector2i(x, y))
			_assert(tile.road_event_configs.size() <= 2, "mỗi ô chỉ có tối đa hai biến cố")
			if tile.states.has("FLOODED"):
				flooded = tile

	if flooded != null:
		_assert(flooded.blocked_outgoing_neighbors.size() == 2,
			"ô ngập phải có hai lối ra bị chặn")
		var blocked: Vector2i = flooded.blocked_outgoing_neighbors[0]
		var actor := Player.create("flood-test", "Flood Test", Player.NO_JOB, flooded.coord)
		# Lúc chốt lượt, ô ngập không được lộ ra dưới bất kỳ dạng nào: cả hai chiều
		# đều là nước đi hợp lệ.
		_assert(engine.movement_block_reason(actor, flooded.coord, blocked, board, 1).is_empty(),
			"lối ra bị chặn không được lộ ra lúc chốt lượt")
		_assert(engine.movement_block_reason(actor, blocked, flooded.coord, board, 1).is_empty(),
			"chiều đi vào ô ngập không được bị chặn")
		# Tới lúc đi thật thì chân không nhấc lên nổi.
		var out_trip := engine.trace_route(flooded.coord, [blocked], board)
		_assert((out_trip["path"] as Array).is_empty() and out_trip.get("stopped", false),
			"đi ra theo lối bị nước cuốn thì không rời được ô")
		# Còn đi VÀO ô ngập thì bước vào được, rồi kẹt lại ngay tại đó.
		var into := engine.trace_route(blocked, [flooded.coord], board)
		_assert(into.get("stopped", false) and (into["path"] as Array) == [flooded.coord],
			"đi vào ô ngập phải dừng lại đúng tại ô đó")
	else:
		_assert(false, "bàn test phải sinh ít nhất một ô ngập")

	# Ô bình thường thì lộ trình đi trọn vẹn, không có gì cắt ngang.
	var clear_from := Vector2i(0, 0)
	var clear_path: Array[Vector2i] = []
	var cursor := clear_from
	for key: String in ["dong", "dong"]:
		cursor = board.step_from(cursor, key)
		clear_path.append(cursor)
	var clear_trip := engine.trace_route(clear_from, clear_path, board)
	if not clear_trip.get("stopped", false):
		_assert((clear_trip["path"] as Array).size() == clear_path.size(),
			"lộ trình không gặp trạng thái nào phải đi trọn vẹn")

	# Ô cháy nằm giữa đường: chuyến đi dừng lại đúng tại đó, những ô phía sau coi
	# như chưa từng được đi tới.
	var burning := board.tile_at(clear_path[0])
	burning.states = ["FIRE"]
	var burnt_trip := engine.trace_route(clear_from, clear_path, board)
	_assert(burnt_trip.get("stopped", false) and (burnt_trip["path"] as Array) == [clear_path[0]],
		"gặp ô cháy giữa đường thì chuyến đi dừng lại ngay tại ô đó")
	burning.states = []

	# Mất điện cũng là hiểm họa chỉ lộ khi đặt chân tới, kể cả ban đầu người chơi
	# đã chọn một đích xa hơn ô đó.
	var dark := board.tile_at(clear_path[0])
	dark.states = ["POWER_OUTAGE"]
	var dark_trip := engine.trace_route(clear_from, clear_path, board)
	_assert(dark_trip.get("stopped", false) and (dark_trip["path"] as Array) == [clear_path[0]],
		"gặp ô mất điện giữa đường thì chuyến đi dừng lại ngay tại ô đó")
	dark.states = []

	var actor := Player.create("p1", "Người thử", Player.NO_JOB, Vector2i.ZERO)
	actor.money = 50
	var destination := board.step_from(actor.coord, "dong")
	board.tile_at(destination).road_event_configs = [{"event_id": "robbery", "probability": 1.0}]
	var triggered := engine.try_trigger(actor, [destination], board, [], 2, 4242)
	_assert(not triggered.is_empty(), "cấu hình xác suất 100% phải kích hoạt")
	_assert(actor.money >= 0, "hậu quả mất tiền không được làm ví âm")
	_assert(not actor.pending_road_event.is_empty(), "biến cố phải chờ player action")
	var resolved := engine.resolve_action(actor, engine.encode_action("ignore"), board, [], 3, 4242)
	_assert(resolved.get("ok", false), "action hợp lệ phải giải quyết được biến cố")
	_assert(actor.pending_road_event.is_empty(), "biến cố đã giải quyết phải rời pending state")
	_assert(actor.completed_road_events.has("robbery"), "lịch sử hoàn thành phải được lưu")

	_test_bubble_action_stays_open(engine, board)
	_test_travel_specific_events(engine, board)
	_test_event_tasks_and_penalties(engine, board)
	_test_updated_definitions(engine)

	if _failed:
		quit(1)
	else:
		print("ROAD_EVENT_TESTS_OK")
		quit(0)


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error("ROAD EVENT TEST FAILED: %s" % message)


func _test_bubble_action_stays_open(engine: RoadEventEngine, board: Board) -> void:
	var actor := Player.create("bubble-test", "Bubble Test", Player.NO_JOB, Vector2i.ZERO)
	actor.pending_road_event = {
		"event_id": "flood", "case_id": "flooded_road", "tile": actor.coord,
		"status": RoadEventEngine.STATUS_WAITING, "selected_actions": [],
	}
	var page := engine.pending_page(actor)
	for choice: Dictionary in page.get("choices", []):
		_assert(not String(choice.get("desc", "")).is_empty(),
			"trang biến cố phải chuyển mô tả tới giao diện cho mọi lựa chọn")
	var before := actor.reputation
	var feed: Array = []
	var posted := engine.resolve_action(actor, engine.encode_action("warn"), board, feed,
		2, 4242)
	_assert(posted.get("ok", false) and not posted.get("resolved", true),
		"đăng Bubble phải giữ biến cố mở")
	_assert(not actor.pending_road_event.is_empty(),
		"sau bài Bubble vẫn phải còn các hành động khác")
	_assert(actor.reputation == before + 5, "cảnh báo ngập phải cộng 5 uy tín")
	_assert(feed.size() == 1, "hành động Bubble phải tạo đúng một bài đăng")
	_assert(not engine.check_action(actor, engine.encode_action("warn")).get("ok", true),
		"không được đăng lặp lại cùng một hành động")
	var fallback := engine.fallback_action(actor)
	_assert(engine.decode_action(fallback) in ["wait", "another_way"]
		and engine.check_action(actor, fallback).get("ok", false),
		"hết giờ phải tự chọn một hành động hợp lệ có thể kết thúc biến cố")
	var closed := engine.resolve_action(actor, engine.encode_action("another_way"), board,
		feed, 3, 4242)
	_assert(closed.get("resolved", false) and actor.pending_road_event.is_empty(),
		"một hành động thường phải kết thúc biến cố")


func _test_travel_specific_events(engine: RoadEventEngine, board: Board) -> void:
	var start := Vector2i.ZERO
	var first := board.step_from(start, "dong")
	var second := board.step_from(first, "dong")
	board.tile_at(first).states = ["TRAFFIC_JAM"]
	board.tile_at(first).road_event_configs = [{"event_id": "traffic_jam", "probability": 1.0}]
	board.tile_at(second).road_event_configs = []
	var rider := Player.create("jam-car", "Jam Car", Player.NO_JOB, start)
	var jam := engine.try_trigger(rider, [first, second], board, [], 4, 4242, true)
	_assert(jam.get("case_id", "") == "jam_car" and jam.get("stop_travel", false),
		"kẹt xe ViVu phải chọn case xe và chặn giữa lộ trình")
	_assert(jam.get("tile", Vector2i(-1, -1)) == first,
		"ViVu phải dừng đúng ô kẹt xe")

	board.tile_at(first).states = ["POWER_OUTAGE"]
	board.tile_at(first).road_event_configs = [{"event_id": "power_outage", "probability": 1.0}]
	var passer := Player.create("power-pass", "Power Pass", Player.NO_JOB, start)
	_assert(engine.try_trigger(passer, [first, second], board, [], 5, 4242).is_empty(),
		"đi qua ô mất điện không được kích hoạt hiệu ứng")
	var stopper := Player.create("power-stop", "Power Stop", Player.NO_JOB, start)
	_assert(not engine.try_trigger(stopper, [first], board, [], 5, 4242).is_empty(),
		"dừng tại ô mất điện phải kích hoạt biến cố")


func _test_event_tasks_and_penalties(engine: RoadEventEngine, board: Board) -> void:
	var actor := Player.create("escort-test", "Escort Test", Player.NO_JOB, Vector2i.ZERO)
	actor.pending_road_event = {
		"event_id": "stranger_help", "case_id": "lost_elder", "tile": actor.coord,
		"status": RoadEventEngine.STATUS_WAITING, "selected_actions": [],
	}
	var result := engine.resolve_action(actor, engine.encode_action("escort"), board, [],
		6, 4242)
	_assert(result.get("task_created", false) and actor.missions.size() == 1,
		"dẫn người lạ phải tạo nhiệm vụ trên taskboard")
	var escort: Mission = actor.missions[0]
	_assert(escort.event == Missions.EV_VISIT and not escort.tag.is_empty()
		and escort.duration == 4, "nhiệm vụ dẫn đường phải có đích cụ thể và hạn 4 lượt")

	var helper := Player.create("aid-test", "Aid Test", Player.NO_JOB, Vector2i.ZERO)
	var mission := Missions.create(helper, {
		"title": "Hỗ trợ người bị thương", "event": Missions.EV_VISIT,
		"tag": "hospital", "accepted": true,
		"recurring_penalty": {"reputation": 10},
	}, 7)
	var before := helper.reputation
	Missions.advance_turn(helper, 8)
	_assert(mission != null and helper.reputation == before - 10,
		"mỗi lượt trễ đưa người bị thương tới viện phải trừ 10 uy tín")


func _test_updated_definitions(engine: RoadEventEngine) -> void:
	_assert(engine.definitions.has("ghost_encounter"), "phải có biến cố gặp ma")
	_assert(not engine.definitions.has("road_breakdown"),
		"phải bỏ biến cố phương tiện hỏng giữa đường")
	var preview_actor := Player.create("preview-test", "Preview Test", Player.NO_JOB,
		Vector2i.ZERO)
	for definition: Dictionary in engine.definitions.values():
		for event_case: Dictionary in definition.get("cases", []):
			for action: Dictionary in event_case.get("actions", []):
				_assert(not engine._action_preview(preview_actor, action).is_empty(),
					"mọi hành động đề xuất phải có mô tả: %s/%s/%s" % [
						definition.get("id", ""), event_case.get("id", ""),
						action.get("id", "")])
	var ghost_probability := 0.0
	for config: Dictionary in engine.pool:
		if config.get("event_id", "") == "ghost_encounter":
			ghost_probability = float(config.get("probability", 0.0))
	_assert(is_equal_approx(ghost_probability, 0.05), "xác suất gặp ma phải là 5%")

	var accident: Dictionary = engine.event_definition("traffic_accident")
	var involved: Dictionary = engine._case_by_id(accident, "involved")
	_assert((involved.get("actions", []) as Array).size() == 2,
		"gặp tai nạn chỉ còn Tự xử lý và Đi viện")
	var mugged: Dictionary = engine._case_by_id(engine.event_definition("robbery"), "mugged")
	var chase: Dictionary = (mugged.get("actions", []) as Array)[0]
	var chase_preview := engine._action_preview(preview_actor, chase)
	_assert(chase_preview.contains("45%") and chase_preview.contains("55%"),
		"mô tả hành động may rủi phải hiển thị xác suất từng kết quả")
	var lost_elder: Dictionary = engine._case_by_id(
		engine.event_definition("stranger_help"), "lost_elder")
	var escort: Dictionary = (lost_elder.get("actions", []) as Array)[0]
	_assert(engine._action_preview(preview_actor, escort).contains("Nhận một nhiệm vụ"),
		"mô tả hành động tạo nhiệm vụ phải báo trước cho người chơi")
