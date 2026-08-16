extends Node

var _failed := false


func _ready() -> void:
	_test_sabotage_campaigns_load()
	_test_auto_transition_from_mission_1()
	_test_coord_selection()
	_test_anonymous_bubble_publish()
	_test_recruitment_restrictions_continue()
	_test_cannot_share_secret_cos_mission_on_bubble()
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
	_assert(String(camp_lottery.get("template", "")).to_lower().contains("sổ số"), "Template xổ số phải chứa từ khoá")

	var camp_reward := CosRecruitment.find_sabotage_campaign("sab_limited_reward")
	_assert(camp_reward.get("code", "") == "RW200", "Chiến dịch quà giới hạn phải có mã RW200")

	var camp_course := CosRecruitment.find_sabotage_campaign("sab_free_course")
	_assert(camp_course.get("code", "") == "CR300", "Chiến dịch khóa học phải có mã CR300")

	var camp_res := CosRecruitment.find_sabotage_campaign("sab_resource_exchange")
	_assert(camp_res.get("code", "") == "EX400", "Chiến dịch trao đổi tài nguyên phải có mã EX400")

	var camp_food := CosRecruitment.find_sabotage_campaign("sab_free_buffet")
	_assert(camp_food.get("code", "") == "FD500", "Chiến dịch ăn uống phải có mã FD500")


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
	_assert(actor.money == initial_money + 100, "Người chơi nhận 100$ thưởng từ nhiệm vụ 1")

	# Kiểm tra tự động chuyển tiếp sang Nhiệm vụ 2 (Phá hoại thông tin)
	_assert(actor.mail.size() == 2, "Người chơi phải nhận ngay thư thứ 2 từ tổ chức COS trong Inbox")
	_assert(actor.has_flag(CosRecruitment.FLAG_SABOTAGE_ACTIVE), "Cờ FLAG_COS_SABOTAGE_ACTIVE phải được bật")
	_assert(actor.has_flag(CosRecruitment.FLAG_SABOTAGE_STEP_COORD), "Cờ FLAG_COS_SABOTAGE_STEP_COORD phải được bật")

	var sabotage_mission := CosRecruitment.active_sabotage_mission(actor)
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

	# 5. Kiểm tra nội dung bài đăng được chuẩn bị
	var post_text := CosRecruitment.get_sabotage_post_text(actor, board)
	_assert(not post_text.is_empty(), "Nội dung bài đăng không được rỗng")
	_assert(post_text.contains(Board.coord_label(empty_coord)), "Nội dung bài đăng phải chứa nhãn tọa độ đã chọn")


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
	_assert(actor.money == initial_money + 150, "Người chơi phải nhận đủ 150$ thưởng sau khi hoàn thành nhiệm vụ 2")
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
			_assert(m.status == Mission.Status.COMPLETED or m.status == Mission.Status.CLAIMED, "Nhiệm vụ 2 phải ở trạng thái hoàn thành")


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
