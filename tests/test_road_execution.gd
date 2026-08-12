extends Node


func _ready() -> void:
	Game.start_game([{"id": "route-test", "name": "Route Test"}], 97531)
	var actor: Player = Game.players["route-test"]
	var start := actor.coord
	var first := Game.board.step_from(start, "dong")
	var second := Game.board.step_from(first, "dong")

	# Cô lập lộ trình khỏi các cấu hình ngẫu nhiên khác của bàn kiểm thử.
	for at: Vector2i in [start, first, second]:
		var tile := Game.board.tile_at(at)
		tile.states = []
		tile.road_event_configs = []
		tile.blocked_outgoing_neighbors = []
	Game.board.tile_at(first).states = ["FIRE"]
	Game.board.tile_at(first).road_event_configs = [{
		"event_id": "building_fire", "probability": 1.0,
	}]

	var intent := TurnIntent.move_along([first, second])
	assert(Game.check_legality(actor.id, intent).get("ok", false),
		"Giai đoạn chọn phải chấp nhận lộ trình đi xuyên ô cháy ẩn")
	var results := Game.execute_round({actor.id: intent.to_dict()})
	var moved: Dictionary = {}
	var triggered: Dictionary = {}
	for result: Dictionary in results:
		if result.get("player", "") != actor.id:
			continue
		if result.get("kind", "") == "move" and result.get("ok", false):
			moved = result
		elif result.get("kind", "") == "road_event":
			triggered = result

	assert(not moved.is_empty() and moved.get("interrupted", false),
		"Thực thi phải đánh dấu chuyến đi bị cắt ngang")
	assert((moved.get("path", []) as Array) == [first] and actor.coord == first,
		"Quân phải dừng đúng ô cháy, không đi tiếp tới ô đã chọn phía sau")
	assert(not actor.has_discovered(second),
		"Ô nằm sau hiểm họa không được tính là đã đi qua hoặc khám phá")
	assert(triggered.get("event_id", "") == "building_fire"
		and triggered.get("defer_notice_until_stopped", false),
		"Biến cố cháy phải kích hoạt nhưng không được báo trước lúc hoạt ảnh dừng")
	assert(not actor.pending_road_event.is_empty(),
		"Biến cố phải chờ người chơi xử lý sau khi quân đặt chân tới")

	print("ROAD_EXECUTION_TESTS_OK")
	get_tree().quit()
