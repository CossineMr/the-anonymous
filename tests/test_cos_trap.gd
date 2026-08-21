extends Node

var _failed := false


func _ready() -> void:
	Cos.seeding_on = false
	_test_trap_data_and_filtered_draw()
	_test_next_round_delivery_and_reward()
	_test_trap_effects_and_one_shot()
	_test_two_turn_deadline()
	if _failed:
		get_tree().quit(1)
	else:
		print("COS_TRAP_TESTS_OK")
		get_tree().quit(0)


func _assert(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error("FAIL: %s" % message)


func _test_trap_data_and_filtered_draw() -> void:
	var traps := CosRecruitment.trap_campaigns()
	_assert(traps.size() == 5, "Phải nạp đủ 5 loại bẫy COS")
	_assert(CosRecruitment.find_trap_campaign("trap_robbery").get("effects", []).size() == 1,
		"Bẫy cướp tiền phải có dữ liệu hiệu ứng")

	var rng := RandomNumberGenerator.new()
	rng.seed = 30032026
	var drawn: Array[String] = []
	var first_cycle: Dictionary = {}
	for i in 5:
		var picked := CosRecruitment.draw_trap_campaign(rng, drawn)
		var picked_id: String = picked.get("id", "")
		_assert(not picked_id.is_empty(), "Mỗi lần bốc phải trả về một loại bẫy")
		_assert(not first_cycle.has(picked_id),
			"Không được lặp loại bẫy trước khi hết chu kỳ: %s" % picked_id)
		first_cycle[picked_id] = true
	_assert(first_cycle.size() == 5, "Chu kỳ đầu phải đi qua đủ 5 loại bẫy")
	_assert(drawn.is_empty(), "Lịch sử bốc phải reset ngay sau loại thứ năm")
	var sixth := CosRecruitment.draw_trap_campaign(rng, drawn)
	_assert(not sixth.is_empty() and drawn.size() == 1,
		"Lần thứ sáu phải mở chu kỳ mới và ghi nhớ loại đầu tiên")


func _test_next_round_delivery_and_reward() -> void:
	Game.start_game([
		{"id": "planter", "name": "Người đặt"},
		{"id": "visitor", "name": "Người đi đường"},
	], 17032026, 11)
	var actor: Player = Game.players["planter"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 8811
	CosRecruitment.start_sabotage_mission(actor, Game.round_number, rng,
		Game.world.date_text(), "08:00")
	var target := _empty_target(Game.board)
	actor.discover(target)
	var selected := CosRecruitment.select_sabotage_coord(actor, Game.board, target)
	_assert(selected.get("ok", false), "Phải chọn được tọa độ hợp lệ cho nhiệm vụ 2")

	var mail_before := actor.mail.size()
	var sabotage_letter: Dictionary = actor.mail[0]
	var money_before_publish := actor.money
	var published := CosRecruitment.execute_sabotage_publish(
		actor, Game.board, Game.world, Game.feed, 9001, "08:30", Game.round_number)
	_assert(published.get("ok", false), "Nhiệm vụ 2 phải hoàn thành để lên lịch nhiệm vụ 3")
	_assert(actor.money == money_before_publish,
		"Nhiệm vụ 2 chưa được trả 150$ trong lượt hoàn thành")
	_assert(actor.mail.size() == mail_before,
		"Không được gửi thư nhiệm vụ 3 ngay trong lượt hoàn thành nhiệm vụ 2")
	_assert(CosRecruitment.active_trap_mission(actor) == null,
		"Nhiệm vụ 3 chưa được tạo trong cùng lượt")

	Game.phase = Game.Phase.EXECUTING
	Game.begin_next_round()
	var trap_mission := CosRecruitment.active_trap_mission(actor)
	var sabotage_mission: Mission = null
	for candidate: Mission in actor.missions:
		if candidate.source == "cos_sabotage":
			sabotage_mission = candidate
			break
	_assert(actor.money == money_before_publish,
		"Lượt kế tiếp chỉ mở thưởng, không được tự động cộng 150$")
	_assert(sabotage_mission != null and sabotage_mission.status == Mission.Status.COMPLETED \
		and not sabotage_mission.rewarded,
		"Nhiệm vụ 2 phải chờ người chơi tự nhận thưởng ở lượt kế tiếp")
	_assert(not actor.has_flag(CosRecruitment.FLAG_SABOTAGE_REWARD_PENDING),
		"Lượt kế tiếp phải gỡ khóa nhận thưởng nhiệm vụ 2")
	_assert(trap_mission != null, "Sang lượt kế tiếp phải nhận nhiệm vụ 3")
	_assert(actor.mail.size() == mail_before + 1, "Inbox phải có thêm thư nhiệm vụ 3")
	_assert(String(actor.mail[0].get("subject", "")).contains("Nhiệm vụ 3: Thiết lập bẫy"),
		"Thư mới nhất phải là thư Thiết lập bẫy")
	_assert(actor.mail[0].get("state", "") == Inbox.STATE_ACCEPTED \
		and actor.mail[0].get("mission", "") == trap_mission.id,
		"Thư nhiệm vụ 3 phải hiện Đang làm và liên kết với Bảng nhiệm vụ")
	var task_two_notice: Dictionary = Game.round_notices.get(actor.id, {})
	_assert(not String(task_two_notice.get("title", "")).contains("Nhiệm vụ 2") \
		and not String(task_two_notice.get("text", "")).contains("150"),
		"Mở thưởng 150$ và giao nhiệm vụ 3 không được mở popup dư thừa")
	_assert(Game.check_mission_act(actor, sabotage_mission.id, Game.MISSION_CLAIM).get("ok", false),
		"Bảng nhiệm vụ phải cho phép tự nhận 150$ ở lượt kế tiếp")
	_assert(Inbox.check(actor, sabotage_letter.get("id", ""), Inbox.ACT_CLAIM).get("ok", false),
		"FLOW phải cho phép tự nhận 150$ ở lượt kế tiếp")
	var sabotage_claim_text := Inbox.answer(
		actor, sabotage_letter.get("id", ""), Inbox.ACT_CLAIM, Game.round_number)
	_assert(not sabotage_claim_text.is_empty() \
		and actor.money == money_before_publish + CosRecruitment.SABOTAGE_REWARD,
		"Chỉ sau khi người chơi nhấn Nhận thưởng mới cộng 150$")
	_assert(sabotage_mission.status == Mission.Status.CLAIMED and sabotage_mission.rewarded \
		and sabotage_letter.get("state", "") == Inbox.STATE_CLAIMED,
		"FLOW và Bảng nhiệm vụ phải cùng xác nhận đã nhận thưởng nhiệm vụ 2")
	_assert(trap_mission.duration == 2 and trap_mission.accepted_turn == Game.round_number,
		"Nhiệm vụ 3 phải tự bắt đầu với thời hạn đúng 2 lượt")
	_assert(CosRecruitment.selected_sabotage_coord(actor) == target,
		"Nhiệm vụ 3 phải giữ nguyên tọa độ nhiệm vụ 2")

	var wrong := Vector2i((target.x + 1) % Game.board.size, target.y)
	var wrong_result := CosRecruitment.execute_place_trap(
		actor, Game.board.tile_at(wrong), Game.round_number)
	_assert(not wrong_result.get("ok", false), "Không được đặt bẫy ở tọa độ khác")

	actor.coord = target
	var action_ids: Array[String] = []
	for action: Dictionary in Game.available_actions(actor.id):
		action_ids.append(action.get("id", ""))
	_assert(action_ids.has("cos_set_trap"),
		"Đứng đúng tọa độ phải mở hành động Thiết lập bẫy")
	var money_before_trap := actor.money
	var placed := CosRecruitment.execute_place_trap(
		actor, Game.board.tile_at(target), Game.round_number)
	_assert(placed.get("ok", false), "Đặt bẫy tại đúng tọa độ phải thành công")
	_assert(actor.money == money_before_trap, "Không được cộng 170$ ngay lúc đặt bẫy")
	_assert(actor.has_flag(CosRecruitment.FLAG_TRAP_REWARD_PENDING),
		"Sau khi đặt phải có trạng thái chờ trả thưởng lượt sau")
	_assert(trap_mission.status == Mission.Status.COMPLETED,
		"Đặt bẫy xong phải đánh dấu nhiệm vụ hoàn thành ngay")
	_assert(not Game.check_mission_act(actor, trap_mission.id, Game.MISSION_CLAIM).get("ok", true),
		"Không được nhận 170$ thủ công trước lượt chuyển tiền")
	var trap_letter: Dictionary = actor.mail[0]
	_assert(trap_letter.get("state", "") == Inbox.STATE_DONE,
		"Đặt bẫy xong phải đồng bộ FLOW sang trạng thái chờ nhận thưởng")
	_assert(not Inbox.check(actor, trap_letter.get("id", ""), Inbox.ACT_CLAIM).get("ok", true),
		"FLOW cũng phải khóa nút nhận 170$ trước lượt kế tiếp")
	_assert(_cos_traps_at(Game.board.tile_at(target)).size() == 1,
		"Ô mục tiêu phải chứa đúng một bẫy COS")

	Game.phase = Game.Phase.EXECUTING
	Game.begin_next_round()
	_assert(actor.money == money_before_trap,
		"Mở lượt sau chỉ mở khóa thưởng, không được tự động cộng 170$")
	_assert(not actor.has_flag(CosRecruitment.FLAG_TRAP_REWARD_PENDING),
		"Sau khi mở lượt kế tiếp phải xóa khóa chờ")
	_assert(actor.has_flag(CosRecruitment.FLAG_TRAP_DONE),
		"Nhiệm vụ 3 phải được đánh dấu hoàn thành")
	_assert(trap_mission.status == Mission.Status.COMPLETED and not trap_mission.rewarded,
		"Nhiệm vụ phải tiếp tục chờ người chơi tự nhận thưởng")
	_assert(Game.check_mission_act(actor, trap_mission.id, Game.MISSION_CLAIM).get("ok", false),
		"Bảng nhiệm vụ phải mở nút nhận 170$ ở lượt kế tiếp")
	_assert(Inbox.check(actor, trap_letter.get("id", ""), Inbox.ACT_CLAIM).get("ok", false),
		"FLOW phải mở nút nhận 170$ ở lượt kế tiếp")
	var trap_reward_notice: Dictionary = Game.round_notices.get(actor.id, {})
	_assert(not String(trap_reward_notice.get("title", "")).contains("Nhiệm vụ 3") \
		and not String(trap_reward_notice.get("text", "")).contains("Khoản 170"),
		"Mở thưởng nhiệm vụ 3 không được tạo popup 170$ đã sẵn sàng")
	var claim_text := Inbox.answer(actor, trap_letter.get("id", ""), Inbox.ACT_CLAIM, Game.round_number)
	_assert(not claim_text.is_empty(), "Người chơi phải tự nhận được thưởng nhiệm vụ 3 qua FLOW")
	_assert(actor.money == money_before_trap + CosRecruitment.TRAP_REWARD,
		"Chỉ sau khi tự nhấn Nhận thưởng mới cộng đúng 170$")
	_assert(trap_mission.status == Mission.Status.CLAIMED and trap_mission.rewarded,
		"Bảng nhiệm vụ phải xác nhận đã nhận thưởng sau cú nhấn")
	_assert(trap_letter.get("state", "") == Inbox.STATE_CLAIMED,
		"FLOW phải xác nhận đã nhận thưởng sau cùng cú nhấn")
	_assert(_cos_traps_at(Game.board.tile_at(target)).size() == 1,
		"Bẫy vẫn phải tồn tại sau khi nhiệm vụ đã được trả thưởng")


func _test_trap_effects_and_one_shot() -> void:
	var cases := [
		{"id": "trap_robbery", "check": "money"},
		{"id": "trap_reputation", "check": "reputation"},
		{"id": "trap_vitals", "check": "vitals"},
		{"id": "trap_heart", "check": "heart"},
		{"id": "trap_adverse_status", "check": "status"},
	]
	for case: Dictionary in cases:
		var board := Board.for_players(2, 701 + cases.find(case))
		var tile := board.tile_at(Vector2i(0, 0))
		tile.events.clear()
		tile.road_event_configs.clear()
		var planter := Player.create("planter_%s" % case.id, "Người đặt", Player.NO_JOB, tile.coord)
		var visitor := Player.create("visitor_%s" % case.id, "Nạn nhân", Player.NO_JOB, tile.coord)
		visitor.money = 101
		var trap := CosRecruitment.find_trap_campaign(case.id)
		tile.events.append({
			"kind": "cos_trap",
			"trap_id": case.id,
			"planter_id": planter.id,
			"event_card": (trap.get("event_card", {}) as Dictionary).duplicate(true),
			"effects": (trap.get("effects", []) as Array).duplicate(true),
			"place_name": "Ô kiểm thử",
		})
		var engine := RoadEventEngine.load_default()
		var self_result := engine.try_trigger(planter, [tile.coord], board, [], 4, 9900)
		_assert(self_result.is_empty() and tile.events.size() == 1,
			"Người đặt không được tự kích hoạt bẫy %s" % case.id)

		var result := engine.try_trigger(visitor, [tile.coord], board, [], 4, 9900)
		_assert(result.get("event_id", "") == "cos_trap" and result.get("stop_travel", false),
			"Người khác đi vào phải kích hoạt và dừng tại bẫy %s" % case.id)
		_assert(tile.events.is_empty(), "Bẫy %s phải biến mất ngay sau một lần kích hoạt" % case.id)
		match String(case.check):
			"money": _assert(visitor.money == 51, "Bẫy cướp phải lấy 50% của 101$, làm tròn xuống")
			"reputation": _assert(visitor.reputation == Player.START_REPUTATION - 20,
				"Bẫy uy tín phải trừ đúng 20 điểm")
			"vitals": _assert(visitor.hunger == 20 and visitor.thirst == 15,
				"Bẫy Đói/Khát phải cộng đúng 20/15")
			"heart": _assert(visitor.life == Player.LIFE_MAX - Player.HEART,
				"Bẫy Trái tim phải trừ đúng một trái tim")
			"status": _assert(not visitor.statuses.is_empty() or _has_cos_stun(visitor),
				"Bẫy trạng thái phải gắn một trạng thái cho phép hoặc Choáng")
		_assert(visitor.pending_road_event.is_empty(),
			"Bẫy phải áp hậu quả và khép ngay, không giữ nạn nhân sang lượt sau")
		_assert(not String(result.get("popup_title", "")).is_empty() \
			and not String(result.get("popup_body", "")).is_empty(),
			"Kết quả bẫy phải mang nội dung cho cửa sổ thông báo tức thì")

	# Metadata người đặt chỉ được đưa vào hàng thông báo riêng, không nằm lại trong
	# kết quả công khai mà người bị bẫy và các máy khác dùng để dựng hoạt ảnh.
	Game.cos_trap_trigger_notices.clear()
	Game.round_notices.clear()
	var private_result := {
		"event_id": "cos_trap",
		"planter_id": "secret_planter",
		"place_name": "Ô A1",
		"trap_title": "Bẫy cướp tiền",
	}
	Game._queue_cos_trap_notice(private_result)
	_assert(not private_result.has("planter_id"), "Kết quả công khai không được lộ người đặt")
	Game._flush_cos_trap_notices()
	_assert(Game.round_notices.has("secret_planter") and Game.round_notices.size() == 1,
		"Thông báo kích hoạt chỉ được gửi cho người đặt")

	# Nạn nhân có lịch sử riêng nhưng cả nút UI lẫn validator đều cấm đăng lại.
	Game.start_game([
		{"id": "victim", "name": "Nạn nhân"},
		{"id": "other", "name": "Người khác"},
	], 22082026, 11)
	var victim: Player = Game.players["victim"]
	Game._record_cos_trap_history(victim.id, {
		"event_id": "cos_trap",
		"tile": victim.coord,
		"popup_title": "Bạn đã dính bẫy",
		"effect_text": "Bạn mất 20 điểm Uy tín công dân.",
	})
	_assert(victim.history.size() == 1 \
		and not victim.history[0].get("bubble_shareable", true),
		"Dính bẫy phải được ghi vào lịch sử với cờ cấm chia sẻ")
	var pocket := PocketWindow.new()
	var history_row := pocket._history_row(victim.history[0])
	_assert(_button_count(history_row) == 0,
		"Dòng lịch sử dính bẫy không được dựng nút Đăng lên BUBBLE")
	history_row.free()
	pocket.free()
	var blocked := Game._check_post(victim, {
		"kind": Game.ORDER_POST,
		"post": Game.POST_LOG,
		"history_id": victim.history[0].get("id", ""),
		"text": victim.history[0].get("text", ""),
	})
	_assert(not blocked.get("ok", false),
		"Validator phải chặn tuyệt đối việc đăng lịch sử dính bẫy lên BUBBLE")


func _test_two_turn_deadline() -> void:
	var actor := Player.create("deadline", "Thử hạn", Player.NO_JOB, Vector2i.ZERO)
	actor.flags.append("cos_sabotage_coord_0_0")
	var rng := RandomNumberGenerator.new()
	rng.seed = 22
	var drawn: Array[String] = []
	var started := CosRecruitment.start_trap_mission(actor, 5, rng, "15/08", "08:00", drawn)
	var mission: Mission = started.get("mission", null)
	_assert(mission != null and mission.deadline_turn == 6,
		"Nhận ở lượt 5 phải được làm trong lượt 5 và 6")
	Missions.advance_turn(actor, 6)
	_assert(mission.status == Mission.Status.ACTIVE, "Lượt 6 vẫn phải còn hạn")
	Missions.advance_turn(actor, 7)
	_assert(mission.status == Mission.Status.FAILED, "Sang lượt 7 nhiệm vụ phải quá hạn")
	_assert(not CosRecruitment.can_place_trap(actor, Vector2i.ZERO),
		"Nhiệm vụ quá hạn không còn cho phép đặt bẫy")


func _empty_target(board: Board) -> Vector2i:
	for y in board.size:
		for x in board.size:
			var coord := Vector2i(x, y)
			var tile := board.tile_at(coord)
			if tile != null and tile.is_empty_place() and tile.events.is_empty() \
					and tile.road_event_configs.is_empty() and tile.states.is_empty():
				return coord
	return Vector2i.ZERO


func _cos_traps_at(tile: Tile) -> Array:
	var result: Array = []
	for event: Dictionary in tile.events:
		if event.get("kind", "") == "cos_trap":
			result.append(event)
	return result


func _has_cos_stun(actor: Player) -> bool:
	for effect: Dictionary in actor.temporary_effects:
		if effect.get("type", "") == "stun" and effect.get("source_event_id", "") == "cos_trap":
			return true
	return false


func _button_count(node: Node) -> int:
	var total := 1 if node is Button else 0
	for child: Node in node.get_children():
		total += _button_count(child)
	return total
