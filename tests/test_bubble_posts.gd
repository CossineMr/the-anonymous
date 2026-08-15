extends Node


func _ready() -> void:
	Game.start_game([
		{"id": "bubble-test", "name": "Bubble Test"},
		{"id": "bubble-reader", "name": "Bubble Reader"},
	], 86420)
	var actor: Player = Game.players["bubble-test"]
	assert(Game.POST_LIMIT == 2, "UI phải đọc được giới hạn đăng bài từ Game")

	var intent := TurnIntent.wait_turn()
	for index in Game.POST_LIMIT:
		intent.orders.append({
			"kind": Game.ORDER_POST,
			"id": "",
			"post": Game.POST_LOG,
			"text": "Bài kiểm thử %d" % index,
		})
	assert(Game.check_orders(actor, intent).get("ok", false),
		"Số bài đúng giới hạn phải được chấp nhận")

	intent.orders.append({
		"kind": Game.ORDER_POST,
		"id": "",
		"post": Game.POST_LOG,
		"text": "Bài vượt giới hạn",
	})
	var rejected := Game.check_orders(actor, intent)
	assert(not rejected.get("ok", true) and "2 bài" in rejected.get("reason", ""),
		"Bài vượt giới hạn phải bị game state từ chối rõ ràng")

	var mission := Missions.create(actor, {
		"title": "Đưa người lạ đến nơi",
		"description": "Đưa người đó tới Bệnh viện trong vòng 4 lượt; chỉ cần đi đến hoặc đi qua nơi này.",
		"kind": Mission.KIND_ACTION,
		"event": Missions.EV_WALK,
		"target": 3,
		"duration": 4,
		"source": Mission.SRC_EVENT,
		"reward": {"money": 80, "reputation": 2},
		"penalty": {"reputation": 3},
		"accepted": true,
	}, Game.round_number)
	Missions.set_progress(actor, mission.id, 1)
	var mission_share := {
		"kind": Game.ORDER_POST,
		"id": "",
		"post": Game.POST_LOG,
		"text": "Bản rút gọn cũ không được đăng.",
		"mission_id": mission.id,
	}
	var share_intent := TurnIntent.wait_turn()
	share_intent.orders.append(mission_share)
	assert(Game.check_orders(actor, share_intent).get("ok", false),
		"bài chia sẻ nhiệm vụ hợp lệ phải được chấp nhận")
	Game._publish(actor.id, mission_share, 0)
	var shared_post := Game.feed[0] as Dictionary
	var shared_text := String(shared_post.get("text", ""))
	for field: String in ["Mô tả:", "Mục tiêu:", "Tiến độ: 1/3", "Thời hạn:",
			"Phần thưởng:", "Nếu thất bại:"]:
		assert(shared_text.contains(field),
			"người đọc BUBBLE phải thấy trường thông tin nhiệm vụ: %s" % field)
	assert(not shared_text.contains("Bản rút gọn cũ"),
		"máy chủ phải thay nội dung rút gọn của máy khách bằng bản nhiệm vụ đầy đủ")
	assert(Game.find_post(shared_post.get("id", "")) == shared_post,
		"bài nhiệm vụ đầy đủ phải nằm trong feed chung để người chơi khác đọc được")

	print("BUBBLE_POST_TESTS_OK")
	get_tree().quit()
