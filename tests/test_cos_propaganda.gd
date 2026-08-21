extends Node

var _failed := false


func _ready() -> void:
	_test_documents_load()
	_test_mission_creation_and_spread()
	_test_next_round_delivery_in_game()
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
	var mission_letter: Dictionary = start_res["letter"]
	_assert(mission.status == Mission.Status.ACTIVE and not mission.rewarded,
		"Nhiệm vụ 1 mới giao phải đang làm và chưa nhận thưởng")
	_assert(mission_letter.get("state", "") == Inbox.STATE_ACCEPTED,
		"Thư nhiệm vụ 1 mới giao phải hiển thị Đang làm, không phải Đã nhận thưởng")
	_assert(mission_letter.get("mission", "") == mission.id,
		"Thư nhiệm vụ 1 phải liên kết với thẻ trên Bảng nhiệm vụ")

	var target: Vector2i = start_res["target_coord"]
	_assert(CosRecruitment.has_propaganda_at(actor, target), "Phải xác nhận có nhiệm vụ tại ô mục tiêu")
	_assert(not CosRecruitment.has_propaganda_at(actor, Vector2i(target.x + 1, target.y + 1)), "Không được báo có nhiệm vụ tại ô khác")

	# Di chuyển tới ô mục tiêu và phát tán
	actor.coord = target
	var initial_money := actor.money
	var tile := board.tile_at(target)
	var notice_count_before := Game.round_notices.size()
	var spread_res := CosRecruitment.execute_spread(actor, tile, 1)
	_assert(spread_res.get("ok", false), "Phát tán phải thành công")
	_assert(actor.money == initial_money, "Không được tự động cộng 100$ sau khi phát tán")
	_assert(mission.status == Mission.Status.COMPLETED and not mission.rewarded,
		"Nhiệm vụ 1 hoàn thành phải chờ người chơi tự nhận thưởng")
	_assert(mission_letter.get("state", "") == Inbox.STATE_DONE,
		"FLOW phải mở trạng thái chờ nhận thưởng sau khi nhiệm vụ 1 hoàn thành")
	_assert(Game.round_notices.size() == notice_count_before,
		"Hoàn thành nhiệm vụ 1 không được tạo cửa sổ thông báo hệ thống")
	_assert(tile.events.size() == 1, "Ô phải được cấy 1 sự kiện tin đồn")
	_assert(tile.events[0].get("kind", "") == "cos_rumor", "Loại sự kiện cấy phải là cos_rumor")
	_assert(tile.events[0].get("planter_id", "") == actor.id, "Người cấy phải là actor")
	_assert(actor.mail.size() == 1, "Không được gửi thư nhiệm vụ 2 trong cùng lượt hoàn thành nhiệm vụ 1")
	var sabotage_mission := CosRecruitment.active_sabotage_mission(actor)
	_assert(sabotage_mission == null, "Nhiệm vụ 2 chưa được tạo trong lượt hoàn thành nhiệm vụ 1")
	_assert(CosRecruitment.sabotage_delivery_due(actor, 1) == false \
		and CosRecruitment.sabotage_delivery_due(actor, 2),
		"Thư nhiệm vụ 2 phải được hẹn đúng lượt n+1")
	_assert(not Inbox.check(actor, mission_letter.get("id", ""), Inbox.ACT_CLAIM).get("ok", true),
		"Không được nhận 100$ trong cùng lượt hoàn thành nhiệm vụ 1")

	# Đầu lượt n+1: cùng lúc mở thưởng nhiệm vụ 1 và gửi nhiệm vụ 2.
	var unlocked := CosRecruitment.unlock_propaganda_reward(actor, 2)
	_assert(unlocked.get("ok", false), "Lượt n+1 phải mở khóa thưởng nhiệm vụ 1")
	var next_rng := RandomNumberGenerator.new()
	next_rng.seed = 10001
	var sabotage_res := CosRecruitment.start_sabotage_mission(
		actor, 2, next_rng, "16/08", "08:00")
	sabotage_mission = sabotage_res.get("mission", null)
	_assert(actor.mail.size() == 2, "Lượt n+1 phải gửi thư nhiệm vụ 2 vào FLOW")
	_assert(sabotage_mission != null, "Lượt n+1 phải đưa nhiệm vụ 2 lên Bảng nhiệm vụ")
	_assert(actor.mail[0].get("state", "") == Inbox.STATE_ACCEPTED \
		and actor.mail[0].get("mission", "") == sabotage_mission.id,
		"Thư nhiệm vụ 2 phải ở trạng thái Đang làm và liên kết với Bảng nhiệm vụ")
	_assert(Inbox.check(actor, mission_letter.get("id", ""), Inbox.ACT_CLAIM).get("ok", false),
		"FLOW phải cho phép người chơi tự nhận 100$ ở lượt n+1")
	var claim_text := Inbox.answer(actor, mission_letter.get("id", ""), Inbox.ACT_CLAIM, 2)
	_assert(not claim_text.is_empty() and actor.money == initial_money + 100,
		"Chỉ sau khi người chơi nhấn Nhận thưởng mới cộng 100$")
	_assert(mission.status == Mission.Status.CLAIMED and mission.rewarded \
		and mission_letter.get("state", "") == Inbox.STATE_CLAIMED,
		"FLOW và Bảng nhiệm vụ phải cùng xác nhận đã nhận thưởng nhiệm vụ 1")


func _test_next_round_delivery_in_game() -> void:
	Game.start_game([
		{"id": "candidate", "name": "Ứng viên"},
		{"id": "observer", "name": "Người quan sát"},
	], 21082026, 11)
	var actor: Player = Game.players["candidate"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 2108
	var mail_before_recruitment := actor.mail.size()
	var started := CosRecruitment.start_propaganda_mission(
		actor, Game.board, Game.round_number, rng, Game.world.date_text(), "08:00")
	var target: Vector2i = started["target_coord"]
	actor.coord = target
	var money_before := actor.money
	var completed := CosRecruitment.execute_spread(
		actor, Game.board.tile_at(target), Game.round_number)
	_assert(completed.get("ok", false), "Phải hoàn thành được nhiệm vụ 1 trong ván thật")
	_assert(actor.mail.size() == mail_before_recruitment + 1 \
		and CosRecruitment.active_sabotage_mission(actor) == null,
		"Trong lượt n, ván thật chưa được giao nhiệm vụ 2")

	Game.phase = Game.Phase.EXECUTING
	Game.begin_next_round()
	var propaganda_mission: Mission = started["mission"]
	_assert(actor.money == money_before,
		"Đầu lượt n+1 chỉ mở thưởng nhiệm vụ 1, không tự cộng 100$")
	_assert(not actor.has_flag(CosRecruitment.FLAG_PROPAGANDA_REWARD_PENDING),
		"Đầu lượt n+1 phải gỡ khóa thưởng nhiệm vụ 1")
	_assert(CosRecruitment.active_sabotage_mission(actor) != null \
		and actor.mail.size() == mail_before_recruitment + 2,
		"Đầu lượt n+1 phải đồng thời gửi thư và tạo thẻ nhiệm vụ 2")
	_assert(int(Game.mail_arrivals.get(actor.id, 0)) >= 1,
		"Thư nhiệm vụ 2 phải được tính là thư mới trong FLOW")
	_assert(Game.check_mission_act(actor, propaganda_mission.id, Game.MISSION_CLAIM).get("ok", false),
		"Đầu lượt n+1 phải cho phép tự nhận 100$ trên Bảng nhiệm vụ")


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
	_assert(visitor_res.get("stop_travel", false),
		"Tin tuyên truyền phải chặn ngay khi người khác bước vào ô")
	_assert(visitor.pending_road_event.get("event_id", "") == "cos_rumor", "pending_road_event phải là cos_rumor")

	# Ô tuyên truyền nằm giữa lộ trình vẫn phải thắng biến cố thường ở ô sau.
	visitor.pending_road_event = {}
	var next_coord := Vector2i(2, 3)
	var next_tile := board.tile_at(next_coord)
	if next_tile != null:
		next_tile.road_event_configs.append({"event_id": "robbery", "probability": 1.0})
	var midway_res := engine.try_trigger(visitor, [Vector2i(2, 2), next_coord],
		board, [], 2, 12345)
	_assert(midway_res.get("event_id", "") == "cos_rumor" \
		and midway_res.get("tile", Vector2i(-1, -1)) == Vector2i(2, 2),
		"Đi ngang ô tuyên truyền phải gặp ngay tin tuyên truyền, không bốc biến cố thường")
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
	Game.board = board
	Game.world = WorldState.new()
	Game.players[actor.id] = actor
	var unvisited_step := Vector2i(3, 3)
	_assert(not actor.has_discovered(unvisited_step), "Ô (3, 3) chưa từng được khám phá")
	Game._apply_move(actor.id, [unvisited_step], true)
	_assert(not actor.has_discovered(unvisited_step), "Di chuyển trong lúc đang tuyển dụng COS không được mở khám phá ô")

	# 3. Kiểm tra miễn nhiễm với biến cố trên đường
	var engine := RoadEventEngine.load_default()
	var road_res := engine.try_trigger(actor, [Vector2i(0, 0), Vector2i(0, 1)], board, [], 1, 12345)
	_assert(road_res.is_empty(), "Người chơi đang trong quy trình tuyển dụng không được bị dính biến cố trên đường")

	# 4. Kiểm tra miễn nhiễm với việc lây nhiễm COS
	Cos.infect(actor, 1)
	_assert(not Cos.infected(actor), "Người chơi đang trong quy trình tuyển dụng không thể bị nhiễm COS")
