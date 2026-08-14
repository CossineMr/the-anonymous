extends Node


func _ready() -> void:
	I18n.set_locale("vi")
	var player := Player.create("flag-test", "Flag Test", Player.NO_JOB, Vector2i.ZERO)
	var unknown := Vector2i(2, 3)

	assert(not player.has_discovered(unknown),
		"Ô thử nghiệm phải còn chưa khám phá trước khi gắn cờ")
	assert(player.set_tile_flag(unknown, Player.TILE_FLAG_BUILDING),
		"Phải gắn được cờ công trình lên ô chưa khám phá")
	assert(player.tile_flag(unknown) == Player.TILE_FLAG_BUILDING,
		"Cờ công trình phải được ghi đúng loại")
	assert(not player.has_discovered(unknown),
		"Gắn cờ tuyệt đối không được khám phá ô")

	assert(player.set_tile_flag(unknown, Player.TILE_FLAG_NEUTRAL_EVENT),
		"Phải đổi được dự đoán sang sự kiện không nguy hiểm")
	assert(player.tile_flag(unknown) == Player.TILE_FLAG_NEUTRAL_EVENT,
		"Đổi cờ phải thay loại cũ thay vì tạo thêm trạng thái")

	assert(player.set_tile_flag(unknown, Player.TILE_FLAG_HAZARD_EVENT),
		"Phải đổi được dự đoán sang sự kiện nguy hiểm")
	assert(not player.set_tile_flag(Vector2i(4, 4), "not-a-flag"),
		"Loại cờ lạ phải bị từ chối")

	player.clear_tile_flag(unknown)
	assert(player.tile_flag(unknown).is_empty(), "Gỡ cờ phải xóa ghi chú của ô")
	assert(player.set_tile_flag(unknown, Player.TILE_FLAG_BUILDING),
		"Phải gắn lại được cờ sau khi gỡ")
	player.discover(unknown)
	assert(player.has_discovered(unknown), "Khám phá thật phải mở ô như trước")
	assert(player.tile_flag(unknown).is_empty(),
		"Khi tự khám phá ô, dự đoán cũ phải được dọn khỏi bản đồ")
	assert(not player.set_tile_flag(unknown, Player.TILE_FLAG_HAZARD_EVENT),
		"Không được gắn cờ lên ô đã khám phá")

	# Kiểm tra trọn luồng giao diện: Bubble chỉ soi ô, cú click sau đó mới mở bộ
	# chọn; chọn cờ không khám phá ô; click lại cùng ô đóng bộ chọn.
	Game.start_game([{"id": "1", "name": "Flag UI"}], 86421, 7)
	Lobby.in_match = true
	Lobby.planning_left = Lobby.PLANNING_SECONDS
	var match_ui: Control = load("res://scenes/match.tscn").instantiate()
	add_child(match_ui)
	await get_tree().process_frame

	var actor: Player = Game.players["1"]
	var target := _unknown_tile(actor)
	assert(target != Vector2i(-1, -1), "Bàn thử nghiệm phải có một ô chưa khám phá")
	match_ui.call("_on_show_place", target)
	var board_view := match_ui.get_node("%BoardView") as BoardView
	assert(board_view.selected == target and board_view.get("_flash_at") == target,
		"Bấm tọa độ Bubble phải ghim và làm nhấp nháy đúng ô")
	assert(match_ui.get("_flag_picker_at") == Vector2i(-1, -1),
		"Bubble không được tự chọn cờ thay người chơi")

	match_ui.call("_on_tile_clicked", target)
	assert(match_ui.get("_flag_picker_at") == target,
		"Click ô chưa khám phá phải mở bộ chọn cờ")
	var labels: Array[String] = []
	for button: Button in match_ui.find_children("*", "Button", true, false):
		labels.append(button.text.trim_prefix("✓ "))
	assert(labels.has("Công trình") and labels.has("Sự kiện không nguy hiểm")
		and labels.has("Sự kiện nguy hiểm"),
		"Bộ chọn phải hiện đủ ba loại cờ")

	match_ui.call("_set_tile_flag", Player.TILE_FLAG_HAZARD_EVENT)
	assert(actor.tile_flag(target) == Player.TILE_FLAG_HAZARD_EVENT,
		"Nút cờ nguy hiểm phải ghi đúng dự đoán")
	assert(not actor.has_discovered(target),
		"Chọn cờ trong giao diện không được khám phá ô")
	assert(match_ui.get("_flag_picker_at") == Vector2i(-1, -1),
		"Chọn xong cờ phải đóng bộ chọn")

	match_ui.call("_on_tile_clicked", target)
	match_ui.call("_on_tile_clicked", target)
	assert(match_ui.get("_flag_picker_at") == Vector2i(-1, -1),
		"Click lại cùng ô phải đóng bộ chọn mà không đổi cờ")
	assert(actor.tile_flag(target) == Player.TILE_FLAG_HAZARD_EVENT,
		"Đóng bộ chọn không được làm mất cờ đã gắn")

	print("TILE_FLAG_TESTS_OK")
	get_tree().quit()


func _unknown_tile(player: Player) -> Vector2i:
	for y in Game.board.size:
		for x in Game.board.size:
			var at := Vector2i(x, y)
			if not player.has_discovered(at):
				return at
	return Vector2i(-1, -1)
