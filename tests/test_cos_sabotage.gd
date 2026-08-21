extends Node

var _failed := false


func _ready() -> void:
	_test_sabotage_campaigns_load()
	_test_special_event_post_content_is_shared()
	_test_auto_transition_from_mission_1()
	_test_coord_selection()
	_test_anonymous_bubble_publish()
	_test_synchronized_bubble_order()
	_test_recruitment_restrictions_continue()
	_test_cannot_share_secret_cos_mission_on_bubble()
	await _test_share_buttons_use_one_pending_state()
	if _failed:
		get_tree().quit(1)
	else:
		print("COS_SABOTAGE_TESTS_OK")
		get_tree().quit(0)


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failed = true
		push_error("FAIL: %s" % msg)


func _test_sabotage_campaigns_load() -> void:
	var camps := CosRecruitment.sabotage_campaigns()
	_assert(camps.size() == 5, "Phải nạp đủ 5 chiến dịch phá hoại thông tin từ cos_documents.json, thực tế: %d" % camps.size())
	
	var camp_lottery := CosRecruitment.find_sabotage_campaign("sab_lottery")
	_assert(camp_lottery.get("code", "") == "SX100", "Chiến dịch xổ số phải có mã SX100")
	_assert(camp_lottery.get("template", "") == SpecialEventPosts.LOTTERY_TEMPLATE,
		"Template xổ số COS phải dùng đúng nội dung chuẩn")

	var camp_reward := CosRecruitment.find_sabotage_campaign("sab_limited_reward")
	_assert(camp_reward.get("code", "") == "RW200", "Chiến dịch quà giới hạn phải có mã RW200")
	_assert(camp_reward.get("template", "") == SpecialEventPosts.LIMITED_REWARD_TEMPLATE,
		"Template phần thưởng COS phải dùng đúng nội dung chuẩn")

	var camp_course := CosRecruitment.find_sabotage_campaign("sab_free_course")
	_assert(camp_course.get("code", "") == "CR300", "Chiến dịch khóa học phải có mã CR300")
	_assert(camp_course.get("template", "") == SpecialEventPosts.FREE_SKILL_COURSE_TEMPLATE,
		"Template khóa học COS phải dùng đúng nội dung chuẩn")

	var camp_res := CosRecruitment.find_sabotage_campaign("sab_resource_exchange")
	_assert(camp_res.get("code", "") == "EX400"
		and camp_res.get("title", "") == "Sàn Tín Nhiệm Ngầm",
		"Chiến dịch Sàn Tín Nhiệm Ngầm phải có mã EX400 và tên chính thức")

	var camp_station := CosRecruitment.find_sabotage_campaign("sab_free_buffet")
	_assert(camp_station.get("code", "") == "FD500"
		and camp_station.get("title", "") == "Trạm Tiếp Tế",
		"Chiến dịch Trạm Tiếp Tế phải có mã FD500 và tên mới")
	_assert(camp_station.get("template", "") == SpecialEventPosts.SUPPLY_STATION_FAKE_TEMPLATE,
		"Thư và bài giả COS của Trạm Tiếp Tế phải dùng đúng mẫu riêng")


func _test_special_event_post_content_is_shared() -> void:
	var coord := Vector2i(4, 7)
	_assert(LotteryStall.get_share_text(null, coord) == SpecialEventPosts.LOTTERY_TEMPLATE,
		"Bài Quầy sổ số thật và giả phải dùng cùng nội dung")
	_assert(LimitedReward.get_share_text(null, coord) == SpecialEventPosts.text(
		SpecialEventPosts.LIMITED_REWARD, coord),
		"Bài Phần thưởng giới hạn thật và giả phải dùng cùng nội dung/tọa độ")
	_assert(FreeSkillCourse.get_share_text(null, coord) == SpecialEventPosts.FREE_SKILL_COURSE_TEMPLATE,
		"Bài Khóa học kỹ năng miễn phí thật và giả phải dùng cùng nội dung")
	_assert(UndergroundTrustExchange.get_share_text(null, coord) == SpecialEventPosts.text(
		SpecialEventPosts.UNDERGROUND_TRUST_EXCHANGE, coord),
		"Bài thật Sàn Tín Nhiệm Ngầm phải dùng nội dung chuẩn")
	_assert(CosRecruitment.find_sabotage_campaign("sab_resource_exchange").get(
		"template", "") == SpecialEventPosts.UNDERGROUND_TRUST_EXCHANGE_FAKE_TEMPLATE,
		"Bài giả Sàn Tín Nhiệm Ngầm phải dùng mẫu COS riêng")
	_assert(SupplyStation.get_share_text(null, coord) == SpecialEventPosts.text(
		SpecialEventPosts.SUPPLY_STATION, coord),
		"Bài thật Trạm Tiếp Tế phải dùng nội dung chuẩn")
	_assert(CosRecruitment.find_sabotage_campaign("sab_free_buffet").get(
		"template", "") == SpecialEventPosts.SUPPLY_STATION_FAKE_TEMPLATE,
		"Bài giả Trạm Tiếp Tế phải dùng mẫu COS riêng")


func _test_auto_transition_from_mission_1() -> void:
	var board := Board.for_players(4, 12345)
	var actor := Player.create("player_white", "Trắng", Player.NO_JOB, Vector2i(0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234

	# Khởi tạo Nhiệm vụ 1 (Tuyên truyền)
	var start_prop := CosRecruitment.start_propaganda_mission(actor, board, 1, rng, "15/08", "08:00")
	_assert(actor.mail.size() == 1, "Lúc đầu người chơi có 1 thư nhiệm vụ 1")
	_assert(actor.missions.size() == 1, "Bảng nhiệm vụ có 1 nhiệm vụ tuyên truyền")

	# Di chuyển tới ô mục tiêu và hoàn thành Nhiệm vụ 1
	var target: Vector2i = start_prop["target_coord"]
	actor.coord = target
	var initial_money := actor.money
	var tile := board.tile_at(target)
	var spread_res := CosRecruitment.execute_spread(actor, tile, 1, board, rng, "15/08", "08:30")

	_assert(spread_res.get("ok", false), "Phát tán phải thành công")
	_assert(actor.money == initial_money, "Nhiệm vụ 1 không được tự động trả 100$")
	var propaganda_mission: Mission = start_prop["mission"]
	_assert(propaganda_mission.status == Mission.Status.COMPLETED and not propaganda_mission.rewarded,
		"Nhiệm vụ 1 phải chờ người chơi tự nhận thưởng")
	_assert(not Missions.claim(actor, propaganda_mission.id).get("ok", true),
		"Không được nhận 100$ ngay trong lượt hoàn thành nhiệm vụ 1")
	_assert(actor.mail.size() == 1 and CosRecruitment.active_sabotage_mission(actor) == null,
		"Không được giao nhiệm vụ 2 ngay trong lượt hoàn thành nhiệm vụ 1")

	# Sang lượt kế tiếp mới đồng thời mở thưởng nhiệm vụ 1 và giao nhiệm vụ 2.
	var unlocked := CosRecruitment.unlock_propaganda_reward(actor, 2)
	_assert(unlocked.get("ok", false), "Lượt kế tiếp phải mở thưởng nhiệm vụ 1")
	var sabotage_res := CosRecruitment.start_sabotage_mission(actor, 2, rng, "16/08", "08:00")
	var propaganda_claim := Missions.claim(actor, propaganda_mission.id)
	_assert(propaganda_claim.get("ok", false) and actor.money == initial_money + 100,
		"Người chơi tự nhận phải được đúng 100$ thưởng nhiệm vụ 1")

	# Kiểm tra chuyển tiếp sang Nhiệm vụ 2 (Phá hoại thông tin) ở lượt n+1.
	_assert(actor.mail.size() == 2, "Lượt n+1 phải nhận thư thứ 2 từ tổ chức COS trong Inbox")
	_assert(actor.has_flag(CosRecruitment.FLAG_SABOTAGE_ACTIVE), "Cờ FLAG_COS_SABOTAGE_ACTIVE phải được bật")
	_assert(actor.has_flag(CosRecruitment.FLAG_SABOTAGE_STEP_COORD), "Cờ FLAG_COS_SABOTAGE_STEP_COORD phải được bật")

	var sabotage_mission: Mission = sabotage_res.get("mission", null)
	_assert(sabotage_mission != null, "Phải có nhiệm vụ phá hoại thông tin active trên bảng nhiệm vụ")
	_assert(sabotage_mission.reward.get("money", 0) == 150, "Phần thưởng nhiệm vụ 2 phải là 150$")
	_assert(sabotage_mission.duration == 3, "Thời hạn nhiệm vụ 2 phải là 3 lượt")
	_assert(sabotage_mission.description.contains("đã khám phá"), "Mô tả nhiệm vụ phải ghi rõ điều kiện ô đã khám phá")
	var sabotage_letter: Dictionary = actor.mail[0]
	_assert(String(sabotage_letter.get("body", "")).contains("ĐÃ TỪNG KHÁM PHÁ"), "Nội dung thư phải ghi rõ điều kiện ô đã khám phá")
	_assert(String(sabotage_letter.get("body", "")).contains("KHÔNG CHỨA"), "Nội dung thư phải ghi rõ điều kiện ô không chứa sự kiện hay công trình")


func _test_coord_selection() -> void:
	var board := Board.for_players(4, 12345)
	var actor := Player.create("player_sabotage", "Người Phá Hoại", Player.NO_JOB, Vector2i(0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5678

	CosRecruitment.start_sabotage_mission(actor, 1, rng, "15/08", "08:00")
	var mission := CosRecruitment.active_sabotage_mission(actor)
	_assert(mission != null, "Nhiệm vụ phá hoại thông tin phải đang active")

	# 1. Chọn tọa độ ngoài bản đồ -> Thất bại, yêu cầu chọn lại
	var invalid_res := CosRecruitment.select_sabotage_coord(actor, board, Vector2i(-1, 99))
	_assert(not invalid_res.get("ok", false), "Chọn tọa độ ngoài biên phải thất bại")
	_assert(CosRecruitment.selected_sabotage_coord(actor) == null, "Chưa được lưu tọa độ khi chọn sai")

	# Tìm 1 ô công trình và 1 ô trống không sự kiện
	var building_coord := Vector2i(-1, -1)
	var empty_coord := Vector2i(-1, -1)
	for y in board.size:
		for x in board.size:
			var at := Vector2i(x, y)
			var tile := board.tile_at(at)
			if tile != null:
				if tile.is_building() and building_coord == Vector2i(-1, -1):
					building_coord = at
				elif tile.is_empty_place() and tile.events.is_empty() and tile.road_event_configs.is_empty() and tile.states.is_empty() and empty_coord == Vector2i(-1, -1):
					empty_coord = at

	if empty_coord == Vector2i(-1, -1):
		empty_coord = Vector2i(1, 1)

	# 2. Chọn ô CHƯA ĐƯỢC KHÁM PHÁ -> Thất bại
	actor.discovered.erase(empty_coord)
	actor.glimpsed.erase(empty_coord)
	var undiscovered_res := CosRecruitment.select_sabotage_coord(actor, board, empty_coord)
	_assert(not undiscovered_res.get("ok", false), "Chọn ô chưa được khám phá phải bị từ chối")

	# 3. Chọn ô ĐÃ KHÁM PHÁ nhưng có công trình/sự kiện -> Thất bại
	if building_coord != Vector2i(-1, -1):
		actor.discovered[building_coord] = true
		var building_res := CosRecruitment.select_sabotage_coord(actor, board, building_coord)
		_assert(not building_res.get("ok", false), "Chọn ô có công trình/sự kiện phải bị từ chối")

	# 4. Chọn tọa độ hợp lệ (ĐÃ KHÁM PHÁ VÀ KHÔNG CHỨA SỰ KIỆN/CÔNG TRÌNH) -> Thành công, chuyển sang bước 2
	actor.discovered[empty_coord] = true
	var valid_res := CosRecruitment.select_sabotage_coord(actor, board, empty_coord)
	_assert(valid_res.get("ok", false), "Chọn tọa độ ô đã khám phá không sự kiện phải thành công")
	_assert(CosRecruitment.selected_sabotage_coord(actor) == empty_coord, "Tọa độ đã chọn phải được lưu chính xác")
	_assert(actor.has_flag(CosRecruitment.FLAG_SABOTAGE_STEP_POST), "Cờ FLAG_COS_SABOTAGE_STEP_POST phải được bật")
	_assert(mission.description.contains("Bubble"), "Mô tả nhiệm vụ phải chuyển sang yêu cầu đăng lên Bubble")

	# Cấu hình biến cố tiềm năng và trạng thái môi trường ẩn không phải một sự
	# kiện đang tồn tại. Đây là trường hợp ô Đường phố nhìn bình thường trong game.
	var ordinary_tile := board.tile_at(empty_coord)
	ordinary_tile.road_event_configs.append({"event_id": "test_hidden_config", "probability": 1.0})
	ordinary_tile.states.append("test_hidden_state")
	var configured_res := CosRecruitment.validate_sabotage_tile(actor, board, empty_coord)
	_assert(configured_res.get("ok", false),
		"Ô đã khám phá chỉ có cấu hình biến cố/trạng thái ẩn vẫn phải hợp lệ")
	ordinary_tile.events.append({"kind": "test_active_event"})
	var active_event_res := CosRecruitment.validate_sabotage_tile(actor, board, empty_coord)
	_assert(not active_event_res.get("ok", true),
		"Ô có sự kiện thực sự trong tile.events vẫn phải bị từ chối")
	ordinary_tile.events.clear()
	ordinary_tile.road_event_configs.clear()
	ordinary_tile.states.clear()

	# 5. Kiểm tra nội dung bài đăng được chuẩn bị
	var post_text := CosRecruitment.get_sabotage_post_text(actor, board)
	_assert(not post_text.is_empty(), "Nội dung bài đăng không được rỗng")
	var source_template: String = CosRecruitment.find_sabotage_campaign(mission.source_id).get("template", "")
	if source_template.contains("{coord}"):
		_assert(post_text.contains(Board.coord_label(empty_coord)), "Mẫu có {coord} phải chèn nhãn tọa độ đã chọn")
	else:
		_assert(post_text == source_template, "Mẫu không có {coord} phải giữ nguyên nội dung chuẩn")


func _test_anonymous_bubble_publish() -> void:
	var board := Board.for_players(4, 12345)
	var world := WorldState.new()
	var actor := Player.create("player_pub", "Người Đăng Bài", Player.NO_JOB, Vector2i(0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 9999
	var feed: Array = []

	CosRecruitment.start_sabotage_mission(actor, 1, rng, "15/08", "08:00")
	var target_coord := Vector2i(-1, -1)
	for y in board.size:
		for x in board.size:
			var at := Vector2i(x, y)
			var tile := board.tile_at(at)
			if tile != null and tile.is_empty_place() and tile.events.is_empty() and tile.road_event_configs.is_empty():
				target_coord = at
				break
		if target_coord != Vector2i(-1, -1):
			break
	if target_coord == Vector2i(-1, -1):
		target_coord = Vector2i(0, 0)

	actor.discovered[target_coord] = true
	CosRecruitment.select_sabotage_coord(actor, board, target_coord)

	var initial_money := actor.money
	var pub_res := CosRecruitment.execute_sabotage_publish(actor, board, world, feed, 101, "08:45")

	_assert(pub_res.get("ok", false), "Đăng bài ẩn danh lên Bubble phải thành công")
	_assert(actor.money == initial_money, "Không được trả 150$ ngay trong lượt hoàn thành nhiệm vụ 2")
	_assert(actor.has_flag(CosRecruitment.FLAG_SABOTAGE_REWARD_PENDING),
		"Nhiệm vụ 2 hoàn thành phải chờ trả thưởng đến lượt giao nhiệm vụ 3")
	_assert(actor.has_flag(CosRecruitment.FLAG_SABOTAGE_DONE), "Cờ FLAG_COS_SABOTAGE_DONE phải được bật")
	_assert(not actor.has_flag(CosRecruitment.FLAG_SABOTAGE_ACTIVE), "Cờ FLAG_COS_SABOTAGE_ACTIVE phải được tắt")

	# Kiểm tra tính chất bài đăng trên Bubble
	_assert(feed.size() == 1, "Feed phải có 1 bài đăng mới")
	var post: Dictionary = feed[0]
	_assert(post.get("author", "") == BubbleRules.ANONYMOUS_NAME, "Tác giả bài đăng phải là 'Người ẩn danh'")
	_assert(post.get("author_id", "") == "", "author_id bài đăng phải rỗng (ẩn danh hoàn toàn)")
	_assert(bool(post.get("anonymous", false)) == true, "anonymous phải là true")
	_assert(bool(post.get("fake", false)) == true, "fake phải là true (tin phá hoại của COS)")
	_assert(post.get("coord", null) == target_coord, "Toạ độ bài đăng phải đúng với toạ độ người chơi đã chọn")

	# Kiểm tra nhiệm vụ chuyển sang COMPLETED
	var mission := Missions.find(actor, "cos_mission_sabotage_" + pub_res.get("post", {}).get("id", ""))
	for m: Mission in actor.missions:
		if m.source == "cos_sabotage":
			_assert(m.status == Mission.Status.COMPLETED and not m.rewarded,
				"Nhiệm vụ 2 phải hoàn thành nhưng chưa nhận thưởng trong lượt đăng bài")
			_assert(not Missions.claim(actor, m.id).get("ok", false),
				"Không được nhận 150$ trước lượt giao nhiệm vụ 3")


func _test_synchronized_bubble_order() -> void:
	Game.start_game([
		{"id": "saboteur", "name": "Đục"},
		{"id": "observer", "name": "Người quan sát"},
	], 21082026, 11)
	var actor: Player = Game.players["saboteur"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260821
	CosRecruitment.start_sabotage_mission(actor, Game.round_number, rng,
		Game.world.date_text(), "08:00")
	var target := Vector2i(-1, -1)
	for y in Game.board.size:
		for x in Game.board.size:
			var at := Vector2i(x, y)
			var tile := Game.board.tile_at(at)
			if tile != null and tile.is_empty_place() and tile.events.is_empty():
				target = at
				break
		if target != Vector2i(-1, -1):
			break
	_assert(target != Vector2i(-1, -1), "Phải tìm được ô cho bài đồng bộ")
	actor.discover(target)
	var intent := TurnIntent.wait_turn()
	intent.orders.append({
		"kind": Game.ORDER_POST,
		"id": "",
		"post": Game.POST_LOG,
		"anon": true,
		"cos_action": TurnOrderKinds.COS_SABOTAGE_POST,
		"x": target.x,
		"y": target.y,
	})
	var check := Game.check_orders(actor, intent)
	_assert(check.get("ok", false), "Chủ phòng phải duyệt được lệnh đăng COS")
	var results := Game.execute_round({
		"saboteur": intent.to_dict(),
		"observer": TurnIntent.wait_turn().to_dict(),
	})
	_assert(Game.feed.size() == 1 and Game.feed[0].get("fake", false),
		"Lệnh lượt phải thêm bài COS vào feed chung đúng một lần")
	_assert(CosRecruitment.active_sabotage_mission(actor) == null \
		and actor.has_flag(CosRecruitment.FLAG_SABOTAGE_DONE),
		"Cùng lệnh đăng phải đồng bộ cả tiến độ nhiệm vụ 2")
	var publish_results := results.filter(func(result: Dictionary) -> bool:
		return result.get("player", "") == actor.id \
			and result.get("kind", "") == "phone" \
			and result.get("order", "") == Game.ORDER_POST)
	_assert(publish_results.size() == 1 and publish_results[0].get("ok", false),
		"Giai đoạn thực thi phải trả đúng một kết quả đăng BUBBLE")


func _test_recruitment_restrictions_continue() -> void:
	var board := Board.for_players(4, 12345)
	var actor := Player.create("player_during_sab", "Ứng Viên", Player.NO_JOB, Vector2i(0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7777

	CosRecruitment.start_sabotage_mission(actor, 1, rng, "15/08", "08:00")
	_assert(CosRecruitment.is_in_recruitment(actor), "Người chơi đang làm nhiệm vụ 2 phải tiếp tục ở trạng thái tuyển dụng")

	# 1. Người chơi vẫn có thể khám phá ô bản đồ khi đang làm nhiệm vụ
	var new_tile := Vector2i(4, 4)
	actor.discover(new_tile)
	_assert(actor.has_discovered(new_tile), "Trong thời gian làm nhiệm vụ 2, người chơi vẫn khám phá được các ô bình thường")

	# 2. Miễn nhiễm lây nhiễm COS
	Cos.infect(actor, 1)
	_assert(not Cos.infected(actor), "Người chơi đang trong quy trình tuyển dụng không thể bị nhiễm COS tự động")


func _test_cannot_share_secret_cos_mission_on_bubble() -> void:
	var board := Board.for_players(4, 12345)
	var actor := Player.create("player_secret", "Bí Mật", Player.NO_JOB, Vector2i(0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 3333

	var start_res := CosRecruitment.start_sabotage_mission(actor, 1, rng, "15/08", "08:00")
	var mission: Mission = start_res["mission"]

	var mission_board := MissionBoard.new()
	mission_board.player = actor
	var buttons: Array = mission_board._buttons(mission)
	for btn: Button in buttons:
		_assert(btn.text != "Chia sẻ lên BUBBLE", "Nhiệm vụ phá hoại thông tin của COS không được có nút Chia sẻ lên BUBBLE")
	mission_board.free()


func _test_share_buttons_use_one_pending_state() -> void:
	Game.start_game([{"id": "1", "name": "Đục"}], 23082026, 11)
	Lobby.in_match = true
	Lobby.planning_left = Lobby.PLANNING_SECONDS
	var actor: Player = Game.players["1"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 23082026
	var started := CosRecruitment.start_sabotage_mission(actor, Game.round_number, rng,
		Game.world.date_text(), "08:00")
	var mission: Mission = started.get("mission", null)
	var target := _empty_sabotage_target(actor, Game.board)
	_assert(mission != null and target != Vector2i(-1, -1),
		"Phải chuẩn bị được nhiệm vụ và tọa độ để kiểm tra hai nút đăng")
	actor.discover(target)
	_assert(CosRecruitment.select_sabotage_coord(actor, Game.board, target).get("ok", false),
		"Phải gán được tọa độ trước khi dựng hai nút đăng")

	var match_ui: Control = load("res://scenes/match.tscn").instantiate()
	add_child(match_ui)
	await get_tree().process_frame
	match_ui.call("_pin", target)
	match_ui.call("_refresh")
	var board: MissionBoard = match_ui.get("_missions")
	board.show_board()
	board.open_id = mission.id
	board.refresh()

	# Bấm từ Bảng nhiệm vụ: không đăng ngay, chỉ sinh đúng một lệnh dùng chung.
	var board_publish := _find_text_button(board, "Đăng lên BUBBLE (Ẩn danh)")
	_assert(board_publish != null and not board_publish.disabled,
		"Bảng nhiệm vụ phải có nút đăng COS đang hoạt động")
	var feed_before := Game.feed.size()
	board_publish.pressed.emit()
	await get_tree().process_frame
	var queued_orders: Array = match_ui.get("_orders")
	_assert(Game.feed.size() == feed_before and queued_orders.size() == 1 \
		and MatchDraftQueries.cos_sabotage_post_queued(queued_orders),
		"Nút Bảng nhiệm vụ chỉ được xếp một lệnh chung, không đăng trực tiếp")
	_assert(_has_disabled_text_button(board, "Đã xếp đăng lên BUBBLE"),
		"Sau cú bấm, nút Bảng nhiệm vụ phải đổi trạng thái và bị khóa")
	_assert(_has_disabled_action(match_ui.get_node("%Actions"),
		"Đã xếp đăng bài COS trong lượt"),
		"Bấm ở Bảng nhiệm vụ phải khóa ngay nút Quản lý thông tin")

	# Xóa bản nháp để kiểm tra chiều ngược lại trên cùng nhiệm vụ.
	queued_orders.clear()
	Game.clear_draft(actor.id)
	match_ui.call("_refresh")
	board.open_id = mission.id
	board.refresh()
	var management_publish := _find_action(match_ui.get_node("%Actions"),
		"Đăng bài COS lên BUBBLE")
	_assert(management_publish != null and not management_publish.disabled,
		"Khi chưa xếp bài, nút Quản lý thông tin phải hoạt động")
	management_publish.pressed.emit()
	await get_tree().process_frame
	queued_orders = match_ui.get("_orders")
	_assert(queued_orders.size() == 1 \
		and MatchDraftQueries.cos_sabotage_post_queued(queued_orders),
		"Nút Quản lý thông tin phải sinh đúng cùng một loại lệnh")
	_assert(_has_disabled_text_button(board, "Đã xếp đăng lên BUBBLE"),
		"Bấm ở Quản lý thông tin phải khóa ngay nút trong Bảng nhiệm vụ")

	match_ui.queue_free()
	await get_tree().process_frame


func _empty_sabotage_target(actor: Player, board: Board) -> Vector2i:
	for y in board.size:
		for x in board.size:
			var coord := Vector2i(x, y)
			actor.discover(coord)
			if CosRecruitment.validate_sabotage_tile(actor, board, coord).get("ok", false):
				return coord
	return Vector2i(-1, -1)


func _find_text_button(node: Node, label: String) -> Button:
	if node is Button and (node as Button).text == label:
		return node as Button
	for child: Node in node.get_children():
		var found := _find_text_button(child, label)
		if found != null:
			return found
	return null


func _has_disabled_text_button(node: Node, label: String) -> bool:
	var button := _find_text_button(node, label)
	return button != null and button.disabled


func _find_action(node: Node, label: String) -> ActionButton:
	if node is ActionButton and (node as ActionButton).label == label:
		return node as ActionButton
	for child: Node in node.get_children():
		var found := _find_action(child, label)
		if found != null:
			return found
	return null


func _has_disabled_action(node: Node, label: String) -> bool:
	var button := _find_action(node, label)
	return button != null and button.disabled
