extends Node

var _failed := false


func _ready() -> void:
	var original_locale: String = I18n.current_locale()
	I18n.set_locale("vi")
	var engine := RoadEventEngine.load_default()
	_assert(engine.definitions.size() == 9, "phải nạp đủ 9 Event Definition")
	_assert(engine.event_definition("rumor").is_empty(), "biến cố tin đồn đã bị gỡ")

	var board := Board.custom(11, 4242, Catalog.shared())
	engine.configure_board(board, 4242)
	var flooded: Tile = null
	var total_events := 0
	var total_state_events := 0
	var total_pool_events := 0
	var state_counts := {}
	var pool_counts := {}

	for y in board.size:
		for x in board.size:
			var tile := board.tile_at(Vector2i(x, y))
			_assert(tile.road_event_configs.size() <= 1, "mỗi ô chỉ có tối đa một biến cố")
			if not tile.road_event_configs.is_empty():
				total_events += 1
				var event_id: String = tile.road_event_configs[0].get("event_id", "")
				if not tile.states.is_empty():
					total_state_events += 1
					var s: String = tile.states[0]
					state_counts[s] = state_counts.get(s, 0) + 1
				else:
					total_pool_events += 1
					pool_counts[event_id] = pool_counts.get(event_id, 0) + 1

			for config: Dictionary in tile.road_event_configs:
				if config.get("event_id", "") == "robbery":
					_assert(is_equal_approx(float(config.get("probability", -1.0)), 0.75),
						"mọi ô robbery phải dùng xác suất 75%")
			if tile.states.has("FLOODED"):
				flooded = tile

	_assert(total_events == 20, "bản đồ phải có đúng 20 biến cố")
	_assert(total_state_events == 8, "phải có đúng 8 biến cố ô trạng thái")
	_assert(total_pool_events == 12, "phải có đúng 12 biến cố pool")
	_assert(state_counts.size() == 4, "cả 4 loại trạng thái đều phải xuất hiện ít nhất một lần")
	for s: String in ["FLOODED", "FIRE", "TRAFFIC_JAM", "POWER_OUTAGE"]:
		_assert(state_counts.get(s, 0) >= 1, "trạng thái %s phải xuất hiện ít nhất một lần" % s)
	for p: Dictionary in engine.pool:
		var eid: String = p.get("event_id", "")
		_assert(pool_counts.get(eid, 0) >= 1, "biến cố pool %s phải xuất hiện ít nhất một lần" % eid)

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
		# Việc bước VÀO ô ngập được trace trọn vẹn; case `flooded_road` mới là
		# nguồn quyết định cắt hành trình trong RoadEventEngine/Game.
		var into := engine.trace_route(blocked, [flooded.coord], board)
		_assert(not into.get("stopped", false) and (into["path"] as Array) == [flooded.coord],
			"trace_route không được thay quyền quyết định stop_travel của case")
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

	# Các biến cố không có `stop_travel` không được cắt lộ trình chỉ vì trạng thái
	# ô của chúng. Hỏa hoạn và mất điện đều phải cho phép đi xuyên qua.
	var burning := board.tile_at(clear_path[0])
	burning.states = ["FIRE"]
	var burnt_trip := engine.trace_route(clear_from, clear_path, board)
	_assert(not burnt_trip.get("stopped", false)
		and (burnt_trip["path"] as Array) == clear_path,
		"hỏa hoạn không có stop_travel phải cho phép đi xuyên qua")
	burning.states = []

	var dark := board.tile_at(clear_path[0])
	dark.states = ["POWER_OUTAGE"]
	var dark_trip := engine.trace_route(clear_from, clear_path, board)
	_assert(not dark_trip.get("stopped", false)
		and (dark_trip["path"] as Array) == clear_path,
		"mất điện không có stop_travel phải cho phép đi xuyên qua")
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

	_test_bubble_actions_are_removed(engine)
	_test_travel_specific_events(engine, board)
	_test_event_tasks_and_penalties(engine, board)
	_test_updated_definitions(engine)
	_test_accident_self_treatment(engine, board)
	_test_robbery_money_percentage(engine, board)
	I18n.set_locale(original_locale)

	if _failed:
		get_tree().quit(1)
	else:
		print("ROAD_EVENT_TESTS_OK")
		get_tree().quit(0)


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error("ROAD EVENT TEST FAILED: %s" % message)


func _test_bubble_actions_are_removed(engine: RoadEventEngine) -> void:
	var actor := Player.create("bubble-test", "Bubble Test", Player.NO_JOB, Vector2i.ZERO)
	var removed := 0
	for definition: Dictionary in engine.definitions.values():
		for event_case: Dictionary in definition.get("cases", []):
			actor.pending_road_event = {
				"event_id": definition.get("id", ""),
				"case_id": event_case.get("id", ""),
				"tile": actor.coord,
				"status": RoadEventEngine.STATUS_WAITING,
				"selected_actions": [],
			}
			var page := engine.pending_page(actor)
			var shown_ids: Array[String] = []
			for choice: Dictionary in page.get("choices", []):
				shown_ids.append(choice.get("id", ""))
				_assert(not String(choice.get("desc", "")).is_empty(),
					"trang biến cố phải chuyển mô tả tới giao diện cho mọi lựa chọn")
			for action: Dictionary in event_case.get("actions", []):
				if not engine._action_posts_to_bubble(action):
					continue
				removed += 1
				var action_id: String = action.get("id", "")
				_assert(not shown_ids.has(action_id),
					"lựa chọn BUBBLE không được hiện trên thẻ: %s/%s/%s" % [
						definition.get("id", ""), event_case.get("id", ""), action_id])
				_assert(not engine.check_action(actor, engine.encode_action(action_id)).get(
					"ok", true), "máy chủ không được nhận lựa chọn BUBBLE đã gỡ")
	_assert(removed > 0, "bộ dữ liệu thử phải có lựa chọn BUBBLE để kiểm tra")

	actor.pending_road_event = {
		"event_id": "flood", "case_id": "flooded_road", "tile": actor.coord,
		"status": RoadEventEngine.STATUS_WAITING, "selected_actions": [],
	}
	var page := RoadEventPresenter.with_decide_later(engine.pending_page(actor), "later")
	var choices: Array = page.get("choices", [])
	var later: Dictionary = choices[-1] if not choices.is_empty() else {}
	_assert(later.get("id", "") == "later"
		and later.get("label", "") == "Quyết định sau",
		"mọi thẻ road event phải được bổ sung lựa chọn Quyết định sau")
	var fallback := engine.fallback_action(actor)
	_assert(engine.decode_action(fallback) in ["wait", "another_way"]
		and engine.check_action(actor, fallback).get("ok", false),
		"hết giờ phải tự chọn một hành động hợp lệ không đăng BUBBLE")


func _test_travel_specific_events(engine: RoadEventEngine, board: Board) -> void:
	var start := Vector2i.ZERO
	var first := board.step_from(start, "dong")
	var second := board.step_from(first, "dong")
	board.tile_at(first).states = ["TRAFFIC_JAM"]
	board.tile_at(first).road_event_configs = [{"event_id": "traffic_jam", "probability": 1.0}]
	board.tile_at(second).road_event_configs = []
	var rider := Player.create("jam-car", "Jam Car", Player.NO_JOB, start)
	var jam := engine.try_trigger(rider, [first, second], board, [], 4, 4242, true)
	_assert(not jam.is_empty() and jam.get("case_id", "") == "jam_car"
		and jam.get("stop_travel", false),
		"đi vào ô kẹt xe khi đi ViVu phải kích hoạt và buộc dừng hành trình ngay")

	board.tile_at(first).states = ["POWER_OUTAGE"]
	board.tile_at(first).road_event_configs = [{"event_id": "power_outage", "probability": 1.0}]
	var passer := Player.create("power-pass", "Power Pass", Player.NO_JOB, start)
	_assert(engine.try_trigger(passer, [first, second], board, [], 5, 4242).is_empty()
		and passer.marked_road_events.has(first),
		"đi qua ô mất điện chỉ được đánh dấu, chưa được hiển thị")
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
	_assert(not escort.description.contains("tại ô") and not escort.description.contains("ô này"),
		"thông tin nhiệm vụ không được chứa tọa độ của địa điểm cần đến")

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

	var robbery_probability := 0.0
	for config: Dictionary in engine.pool:
		if config.get("event_id", "") == "robbery":
			robbery_probability = float(config.get("probability", 0.0))
			_assert(not config.has("probabilities"),
				"robbery must not be split into probability tiers")
	_assert(is_equal_approx(robbery_probability, 0.12),
		"robbery probability must always be 12%")

	var blackout: Dictionary = engine._case_by_id(
		engine.event_definition("power_outage"), "blackout")
	var blackout_actions: Array = blackout.get("actions", [])
	var skip_action: Dictionary = blackout_actions[0] if not blackout_actions.is_empty() else {}
	_assert(skip_action.get("id", "") == "ignore"
		and skip_action.get("name", "") == "Bỏ qua và tiếp tục di chuyển"
		and (skip_action.get("effects", []) as Array).is_empty(),
		"power outage must offer a no-stun continue action")

	var accident: Dictionary = engine.event_definition("traffic_accident")
	var involved: Dictionary = engine._case_by_id(accident, "involved")
	var involved_actions: Array = involved.get("actions", [])
	_assert(involved_actions.size() == 2
		and involved_actions[0].get("id", "") == "call_sos"
		and involved_actions[0].get("name", "") == "Gọi cấp cứu"
		and involved_actions[0].get("calls_sos", false)
		and involved_actions[1].get("id", "") == "handle"
		and involved_actions[1].get("name", "") == "Tự xử lí",
		"gặp tai nạn phải có đúng hai lựa chọn Gọi cấp cứu và Tự xử lí")
	_assert(String(involved_actions[0].get("description", "")).contains("điện thoại"),
		"Gọi cấp cứu phải nói rõ dùng cùng cơ chế với app trong điện thoại")
	var handle_effects: Array = involved_actions[1].get("effects", [])
	_assert(handle_effects.size() == 1
		and handle_effects[0].get("type", "") == "delay_event_statuses"
		and int(handle_effects[0].get("amount", 0)) == 1,
		"Tự xử lí chỉ được lùi hạn trạng thái tai nạn đúng 1 lượt")
	for definition: Dictionary in engine.definitions.values():
		for event_case: Dictionary in definition.get("cases", []):
			for action: Dictionary in event_case.get("actions", []):
				_assert(action.get("id", "") != "hospital",
					"road event không được còn lựa chọn Đi viện")
				for effect: Dictionary in action.get("effects", []):
					_assert(not (effect.get("type", "") == "teleport"
						and effect.get("building_id", "") == "hospital"),
						"road event không được tự dịch chuyển người chơi tới Bệnh viện")
	_assert(involved.get("stop_travel", false),
		"tình huống Gặp tai nạn phải buộc dừng hành trình")
	var witness: Dictionary = engine._case_by_id(accident, "witness")
	_assert(not witness.get("stop_travel", false),
		"tình huống Chứng kiến tai nạn phải cho phép đi xuyên qua")
	var witness_ignore: Dictionary = {}
	for action: Dictionary in witness.get("actions", []):
		if action.get("id", "") == "ignore":
			witness_ignore = action
	_assert(witness_ignore.get("name", "") == "Không quan tâm",
		"Chứng kiến tai nạn phải có hành động Không quan tâm")
	var ignore_effects: Array = witness_ignore.get("effects", [])
	_assert(ignore_effects.size() == 1
		and ignore_effects[0].get("type", "") == "modify_reputation"
		and int(ignore_effects[0].get("amount", 0)) == -10,
		"Không quan tâm phải trừ 10 uy tín và không gây choáng")
	var flood: Dictionary = engine._case_by_id(engine.event_definition("flood"), "flooded_road")
	_assert(flood.get("stop_travel", false), "ngập lụt phải buộc dừng hành trình")
	var jam_car: Dictionary = engine._case_by_id(engine.event_definition("traffic_jam"), "jam_car")
	_assert(jam_car.get("stop_travel", false), "kẹt xe ViVu phải buộc dừng hành trình")
	var jam_walk: Dictionary = engine._case_by_id(engine.event_definition("traffic_jam"), "jam_walk")
	_assert(jam_walk.get("stop_travel", false), "kẹt xe đi bộ phải buộc dừng hành trình")
	for definition: Dictionary in engine.definitions.values():
		for event_case: Dictionary in definition.get("cases", []):
			if event_case.get("stop_travel", false):
				_assert(definition.get("id", "") == "flood" or (definition.get("id", "") \
					== "traffic_accident" and event_case.get("id", "") == "involved") \
					or definition.get("id", "") == "traffic_jam",
					"chỉ flood, traffic_accident/involved và traffic_jam được phép buộc dừng")
	_assert(ResourceLoader.exists("res://art/UTILITIES/exclamation.png"),
		"ảnh exclamation.png dùng để đánh dấu biến cố phải nạp được")
	var mugged: Dictionary = engine._case_by_id(engine.event_definition("robbery"), "mugged")
	var chase: Dictionary = (mugged.get("actions", []) as Array)[0]
	var chase_preview := engine._action_preview(preview_actor, chase)
	_assert(chase_preview.contains("45%") and chase_preview.contains("55%"),
		"mô tả hành động may rủi phải hiển thị xác suất từng kết quả")
	var robbery_witness := engine._case_by_id(engine.event_definition("robbery"), "witness")
	var witness_chase: Dictionary = (robbery_witness.get("actions", []) as Array)[0]
	var caught_outcome: Dictionary = (witness_chase.get("outcomes", []) as Array)[0]
	_assert(String(caught_outcome.get("text", "")).contains("Uy tín công dân +10"),
		"bắt được cướp phải thông báo rõ người chơi nhận +10 uy tín công dân")
	var lost_elder: Dictionary = engine._case_by_id(
		engine.event_definition("stranger_help"), "lost_elder")
	var escort: Dictionary = (lost_elder.get("actions", []) as Array)[0]
	_assert(engine._action_preview(preview_actor, escort).contains("Nhận một nhiệm vụ"),
		"mô tả hành động tạo nhiệm vụ phải báo trước cho người chơi")


func _test_accident_self_treatment(engine: RoadEventEngine, board: Board) -> void:
	var actor := Player.create("accident-delay-test", "Accident Delay Test", Player.NO_JOB,
		Vector2i.ZERO)
	var accident := engine.event_definition("traffic_accident")
	var involved := engine._case_by_id(accident, "involved")
	engine._activate_trigger(actor, {
		"at": actor.coord,
		"event_id": "traffic_accident",
		"definition": accident,
		"selected_case": involved,
		"context": {},
	}, board, [], 3, 4242)
	var applied: Array = actor.pending_road_event.get("applied_statuses", [])
	_assert(applied.size() == 1 and actor.has_status(applied[0]),
		"tai nạn phải nhớ đúng trạng thái bất lợi vừa gây ra")
	var status := String(applied[0])
	var before := actor.status_left(status)
	var result := engine.resolve_action(actor, engine.encode_action("handle"), board, [],
		4, 4242)
	_assert(result.get("ok", false) and actor.status_left(status) == before + 1,
		"Tự xử lí phải cộng đúng 1 lượt vào đồng hồ của trạng thái do tai nạn gây ra")


func _test_robbery_money_percentage(engine: RoadEventEngine, board: Board) -> void:
	var actor := Player.create("robbery-money-test", "Robbery Money Test", Player.NO_JOB,
		Vector2i.ZERO)
	actor.money = 500
	var mugged: Dictionary = engine._case_by_id(engine.event_definition("robbery"), "mugged")
	engine._apply_effects(actor, mugged.get("initial_effects", []), board, [], 1, 4242,
		"robbery", "", {})
	_assert(actor.money == 100, "bị cướp trấn áp phải mất 80% số tiền hiện có")
