extends Node


func _ready() -> void:
	I18n.set_locale("vi")
	Game.start_game([
		{"id": "1", "name": "Special Event Buttons"},
		{"id": "2", "name": "Waiting Player"},
	], 97531, 15)
	Lobby.in_match = true
	Lobby.planning_left = Lobby.PLANNING_SECONDS
	var actor: Player = Game.players["1"]
	var match_ui: Control = load("res://scenes/match.tscn").instantiate()
	add_child(match_ui)
	await get_tree().process_frame

	var event_tiles: Array[Tile] = [
		LotteryStall.find_tile(Game.board),
		LimitedReward.find_tile(Game.board),
		FreeSkillCourse.find_tile(Game.board),
		UndergroundTrustExchange.find_tile(Game.board),
		SupplyStation.find_tile(Game.board),
	]
	for tile: Tile in event_tiles:
		assert(tile != null, "Bàn kiểm thử phải có đủ năm ô sự kiện đặc biệt")
		_move_actor(actor, tile.coord)
		match_ui.call("_pin", tile.coord)
		match_ui.call("_set_path", [])
		match_ui.call("_rebuild_actions")
		var labels: Array[String] = []
		var actions: Control = match_ui.get("_actions")
		for button: ActionButton in actions.find_children("*", "ActionButton", true, false):
			labels.append(button.label)
		assert(labels == ["Vào tìm hiểu", "Chia sẻ lên BUBBLE", "Kết thúc lượt"],
			"%s phải có đúng bộ ba nút chuẩn, thực tế: %s" % [tile.display_name, str(labels)])

	match_ui.queue_free()
	await get_tree().process_frame
	print("SPECIAL_EVENT_BUTTON_TESTS_OK")
	get_tree().quit()


func _move_actor(actor: Player, coord: Vector2i) -> void:
	var old_tile := Game.board.tile_at(actor.coord)
	if old_tile != null:
		old_tile.remove_occupant(actor.id)
	actor.coord = coord
	actor.discover(coord)
	Game.board.tile_at(coord).add_occupant(actor.id)
