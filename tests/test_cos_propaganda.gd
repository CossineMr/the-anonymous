extends Node

const GameState = preload("res://scripts/game_state.gd")

var _failed := false


func _ready() -> void:
	_test_documents_load()
	_test_mission_creation_and_spread()
	_test_rumor_trigger_and_shuffle()
	_test_mission_not_shareable_on_bubble()
	_test_recruitment_immunity_and_fog_block()
	if _failed:
		get_tree().quit(1)
	else:
		print("COS_PROPAGANDA_TESTS_OK")
		get_tree().quit(0)


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failed = true
		push_error("FAIL: %s" % msg)


func _test_documents_load() -> void:
	var docs := CosRecruitment.documents()
	_assert(docs.size() == 4, "Phải nạp đủ 4 chiến dịch tuyên truyền từ cos_documents.json, thực tế: %d" % docs.size())
	var doc := CosRecruitment.find_document("campaign_0xz142")
	_assert(doc.get("code", "") == "0XZ142", "Phải tìm đúng chiến dịch 0XZ142")
	_assert(doc.get("event_card", {}).get("choices", []).size() == 4, "Thẻ sự kiện phải có đủ 4 lựa chọn")


func _test_mission_creation_and_spread() -> void:
	var board := Board.for_players(4, 12345)
	var actor := Player.create("player_white", "Trắng", Player.NO_JOB, Vector2i(0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 9999

	# Bắt đầu nhiệm vụ
	var start_res := CosRecruitment.start_propaganda_mission(actor, board, 1, rng, "15/08", "08:00")
	_assert(not start_res.is_empty(), "Phải khởi tạo thành công nhiệm vụ tuyển dụng")
	_assert(actor.mail.size() == 1, "Người chơi phải nhận được thư tài liệu mật")
	_assert(actor.missions.size() == 1, "Bảng nhiệm vụ phải có nhiệm vụ tuyên truyền")
	
	var mission: Mission = start_res["mission"]
	_assert(mission.duration == 3, "Thời hạn nhiệm vụ phải là 3 lượt")
	_assert(mission.reward.get("money", 0) == 100, "Phần thưởng phải là 100$")

	var target: Vector2i = start_res["target_coord"]
	_assert(CosRecruitment.has_propaganda_at(actor, target), "Phải xác nhận có nhiệm vụ tại ô mục tiêu")
	_assert(not CosRecruitment.has_propaganda_at(actor, Vector2i(target.x + 1, target.y + 1)), "Không được báo có nhiệm vụ tại ô khác")

	# Di chuyển tới ô mục tiêu và phát tán
	actor.coord = target
	var initial_money := actor.money
	var tile := board.tile_at(target)
	var spread_res := CosRecruitment.execute_spread(actor, tile, 1)
	_assert(spread_res.get("ok", false), "Phát tán phải thành công")
	_assert(actor.money == initial_money + 100, "Người chơi phải nhận được 100$ thưởng sau khi phát tán")
	_assert(tile.events.size() == 1, "Ô phải được cấy 1 sự kiện tin đồn")
	_assert(tile.events[0].get("kind", "") == "cos_rumor", "Loại sự kiện cấy phải là cos_rumor")
	_assert(tile.events[0].get("planter_id", "") == actor.id, "Người cấy phải là actor")
	_assert(actor.mail.size() == 2, "Người chơi phải nhận ngay thư nhiệm vụ 2 phá hoại thông tin trong Inbox")
	_assert(CosRecruitment.active_sabotage_mission(actor) != null, "Nhiệm vụ 2 phá hoại thông tin phải được giao ngay lập tức")


func _test_rumor_trigger_and_shuffle() -> void:
	var board := Board.for_players(4, 12345)
	var planter := Player.create("planter", "Người cấy", Player.NO_JOB, Vector2i(2, 2))
	var visitor := Player.create("visitor", "Người đọc", Player.NO_JOB, Vector2i(2, 2))
	var tile := board.tile_at(Vector2i(2, 2))
	var doc := CosRecruitment.find_document("campaign_0xz142")

	tile.events.append({
		"kind": "cos_rumor",
		"planter_id": planter.id,
		"campaign_id": "campaign_0xz142",
		"event_card": (doc.get("event_card", {}) as Dictionary).duplicate(true),
		"planted_round": 1,
		"place_name": tile.display_name,
	})

	var engine := RoadEventEngine.load_default()
	
	# Người cấy bước vào ô của mình -> Không kích hoạt
	var planter_res := engine.try_trigger(planter, [Vector2i(2, 2)], board, [], 1, 12345)
	_assert(planter_res.is_empty(), "Người cấy bước vào ô của chính mình thì không kích hoạt sự kiện")

	# Người khác bước vào ô -> Kích hoạt sự kiện tin đồn
	var visitor_res := engine.try_trigger(visitor, [Vector2i(2, 2)], board, [], 1, 12345)
	_assert(not visitor_res.is_empty(), "Người khác bước vào ô phải kích hoạt sự kiện")
	_assert(visitor.pending_road_event.get("event_id", "") == "cos_rumor", "pending_road_event phải là cos_rumor")
	
	var page := engine.pending_page(visitor)
	_assert(page.get("title", "") == "TIN ĐỒN VỀ LỄ HỘI ÁNH SÁNG", "Tiêu đề trang phải đúng với event card")
	var choices: Array = page.get("choices", [])
	_assert(choices.size() == 4, "Phải có 4 lựa chọn được sinh ra")

	# Người đọc chọn 1 lựa chọn
	var first_choice_id: String = choices[0].get("id", "")
	var initial_rep := visitor.reputation
	var rep_expected := int(choices[0].get("reputation", 0))
	var resolve_res := engine.resolve_action(visitor, first_choice_id, board, [], 1, 12345)
	_assert(resolve_res.get("ok", false), "Resolve action phải thành công")
	_assert(visitor.reputation == initial_rep + rep_expected, "Điểm uy tín phải thay đổi đúng theo lựa chọn (%d -> %d)" % [initial_rep, initial_rep + rep_expected])
	_assert(resolve_res.get("planter_id", "") == planter.id, "Resolve action phải trả về planter_id để thông báo")


func _test_mission_not_shareable_on_bubble() -> void:
	var board := Board.for_players(4, 12345)
	var actor := Player.create("player_white", "Trắng", Player.NO_JOB, Vector2i(0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 9999

	var start_res := CosRecruitment.start_propaganda_mission(actor, board, 1, rng, "15/08", "08:00")
	var mission: Mission = start_res["mission"]

	var mission_board := MissionBoard.new()
	mission_board.player = actor
	var buttons: Array = mission_board._buttons(mission)
	for btn: Button in buttons:
		_assert(btn.text != "Chia sẻ lên BUBBLE", "Nhiệm vụ bí mật của COS không được có nút Chia sẻ lên BUBBLE")
	mission_board.free()

	# Kiểm tra Game._check_post từ chối
	var check_res := Game._check_post(actor, {
		"kind": Game.ORDER_POST,
		"post": "log",
		"mission_id": mission.id,
		"text": "Tiết lộ nhiệm vụ COS",
	})
	_assert(not check_res.get("ok", false), "Game._check_post phải từ chối chia sẻ nhiệm vụ COS lên BUBBLE")


func _test_recruitment_immunity_and_fog_block() -> void:
	var board := Board.for_players(4, 12345)
	var actor := Player.create("player_recruiting", "Người Tuyển Dụng", Player.NO_JOB, Vector2i(0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 8888

	CosRecruitment.start_propaganda_mission(actor, board, 1, rng, "15/08", "08:00")
	_assert(CosRecruitment.is_in_recruitment(actor), "Người chơi phải đang trong quy trình tuyển dụng")

	# 1. Kiểm tra miễn phí tiền xe ViVu và không giới hạn bước đi
	_assert(EconomyRules.ride_fare(10, actor) == 0, "Tiền xe ViVu phải bằng 0 $ khi đang trong tuyển dụng COS")
	_assert(EconomyRules.ride_limit(actor) == 999, "Hạn mức đi xe ViVu không bị giới hạn bởi tiền khi đang tuyển dụng COS")

	# 2. Kiểm tra khóa cơ chế khám phá ô khi đang trong quy trình tuyển dụng
	var game_state := GameState.new()
	game_state.board = board
	game_state.world = WorldState.new()
	game_state.players[actor.id] = actor
	var unvisited_step := Vector2i(3, 3)
	_assert(not actor.has_discovered(unvisited_step), "Ô (3, 3) chưa từng được khám phá")
	game_state._apply_move(actor.id, [unvisited_step], true)
	_assert(not actor.has_discovered(unvisited_step), "Di chuyển trong lúc đang tuyển dụng COS không được mở khám phá ô")

	# 3. Kiểm tra miễn nhiễm với biến cố trên đường
	var engine := RoadEventEngine.load_default()
	var road_res := engine.try_trigger(actor, [Vector2i(0, 0), Vector2i(0, 1)], board, [], 1, 12345)
	_assert(road_res.is_empty(), "Người chơi đang trong quy trình tuyển dụng không được bị dính biến cố trên đường")

	# 4. Kiểm tra miễn nhiễm với việc lây nhiễm COS
	Cos.infect(actor, 1)
	_assert(not Cos.infected(actor), "Người chơi đang trong quy trình tuyển dụng không thể bị nhiễm COS")
