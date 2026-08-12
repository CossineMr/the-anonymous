extends Node


func _ready() -> void:
	Game.start_game([{"id": "bubble-test", "name": "Bubble Test"}], 86420)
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

	print("BUBBLE_POST_TESTS_OK")
	get_tree().quit()
