extends Node


func _ready() -> void:
	I18n.set_locale("vi")
	Game.start_game([
		{"id": "1", "name": "Người đã chốt"},
		{"id": "2", "name": "Người đang nghĩ"},
	], 86424, 7)
	Lobby.in_match = true
	Lobby.planning_left = Lobby.PLANNING_SECONDS
	Lobby.departed.clear()

	var match_ui: Control = load("res://scenes/match.tscn").instantiate()
	add_child(match_ui)
	await get_tree().process_frame

	var actor: Player = Game.players["1"]
	var submitted := Lobby.submit_intent(TurnIntent.wait_turn())
	assert(submitted.get("ok", false) and Game.has_confirmed(actor.id),
		"người chơi thứ nhất phải chốt được lượt")
	assert(Game.phase == Game.Phase.PLANNING and Lobby.waiting_for() == ["2"],
		"pha quyết định phải còn mở vì vẫn đang chờ người chơi thứ hai")

	var goods_id := PhoneData.goods_id(0)
	var goods := PhoneData.goods(goods_id)
	assert(not goods.is_empty(), "dữ liệu kiểm thử phải có món hàng đầu tiên")
	var money_before := actor.money
	match_ui.call("_on_ordered", [{"id": goods_id, "qty": 1}])
	var amended: TurnIntent = Game.my_intent(actor.id)
	assert(amended != null and amended.orders.size() == 1
		and amended.orders[0].get("kind", "") == Game.ORDER_BUY,
		"đơn NgonGo phải được nối vào quyết định đã chốt")
	assert(Game.has_confirmed(actor.id) and Game.phase == Game.Phase.PLANNING,
		"đặt hàng muộn không được mở khóa quyết định hay kết thúc pha đang chờ")

	var forbidden := amended.orders.duplicate(true)
	forbidden.append({"kind": Game.ORDER_POST, "post": Game.POST_LOG, "text": "Không hợp lệ"})
	assert(not Game.check_confirmed_purchase_amendment(actor.id, forbidden).get("ok", true),
		"sau khi chốt chỉ được nối thêm đơn mua, không được sửa quyết định khác")

	Game.record_intent("2", TurnIntent.wait_turn())
	var too_late := amended.orders.duplicate(true)
	too_late.append({"kind": Game.ORDER_BUY, "id": goods_id, "qty": 1})
	assert(not Game.check_confirmed_purchase_amendment(actor.id, too_late).get("ok", true),
		"khi không còn ai phải chờ thì không được đặt thêm hàng")

	Game.execute_round(Game.collect_intents())
	assert(actor.money == money_before - int(goods.get("price", 0)),
		"đơn bổ sung sau khi chốt phải thật sự được thanh toán ở pha thực thi")

	match_ui.queue_free()
	await get_tree().process_frame
	print("LATE_ORDER_TESTS_OK")
	get_tree().quit()
