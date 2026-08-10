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
		_assert(not engine.movement_block_reason(actor, flooded.coord, blocked, board, 1).is_empty(),
			"chiều đi ra từ ô ngập phải bị chặn")
		_assert(engine.movement_block_reason(actor, blocked, flooded.coord, board, 1).is_empty(),
			"chiều đi vào ô ngập không được bị chặn")
	else:
		_assert(false, "bàn test phải sinh ít nhất một ô ngập")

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
