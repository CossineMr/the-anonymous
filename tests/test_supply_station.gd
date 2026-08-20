extends Node

var _failed := false


func _ready() -> void:
	I18n.set_locale("vi")
	Game.start_game([
		{"id": "1", "name": "Supply Test"},
		{"id": "2", "name": "Other Player"},
	], 60606, 15)
	_test_board_tile_and_persistence()
	_test_glow_target()
	_test_mutually_exclusive_benefits()
	_test_posts_and_cos_letter()
	await _test_window()
	if _failed:
		get_tree().quit(1)
	else:
		print("SUPPLY_STATION_TESTS_OK")
		get_tree().quit(0)


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error("SUPPLY STATION TEST FAILED: %s" % message)


func _test_board_tile_and_persistence() -> void:
	var board := Board.custom(15, 60606, Catalog.shared())
	var found: Array[Tile] = []
	for y in board.size:
		for x in board.size:
			var tile := board.tile_at(Vector2i(x, y))
			if SupplyStation.is_station_tile(tile):
				found.append(tile)
	_assert(found.size() == 1, "mỗi bàn phải có đúng một Trạm Tiếp Tế")
	if found.is_empty():
		return
	var station := found[0]
	_assert(board.supply_station_coord == station.coord,
		"board phải lưu đúng tọa độ Trạm Tiếp Tế")
	_assert(station.coord != LotteryStall.get_stall_coord(board)
		and station.coord != LimitedReward.get_stall_coord(board)
		and station.coord != FreeSkillCourse.get_course_coord(board)
		and station.coord != UndergroundTrustExchange.get_exchange_coord(board)
		and not board.limited_reward_badge_coords.has(station.coord),
		"Trạm Tiếp Tế phải có ô riêng, không chồng sự kiện đặc biệt khác")

	var road_events := RoadEventEngine.load_default()
	road_events.configure_board(board, 60606)
	_assert(station.road_event_configs.is_empty() and station.states.is_empty(),
		"sự kiện đường không được ghi đè Trạm Tiếp Tế")
	var saboteur := Player.create("saboteur", "Saboteur", Player.NO_JOB, station.coord)
	saboteur.discover(station.coord)
	_assert(not CosRecruitment.validate_sabotage_tile(saboteur, board,
		station.coord).get("ok", true),
		"Trạm Tiếp Tế không được dùng làm tọa độ giả COS")
	var visitor := Player.create("visitor", "Visitor", Player.NO_JOB, station.coord)
	visitor.life = Player.LIFE_MAX - Player.HEART
	SupplyStation.claim_heart(visitor)
	_assert(SupplyStation.find_tile(board) == station,
		"Trạm Tiếp Tế phải còn nguyên trên bàn sau khi người chơi nhận quyền lợi")


func _test_mutually_exclusive_benefits() -> void:
	var heart_actor := Player.create("heart", "Heart", Player.NO_JOB, Vector2i.ZERO)
	heart_actor.life = Player.LIFE_MAX - Player.HEART
	heart_actor.hunger = 70
	heart_actor.thirst = 40
	var heart_result := SupplyStation.claim_heart(heart_actor)
	_assert(heart_result.get("ok", false) and heart_actor.life == Player.LIFE_MAX,
		"phương án A phải hồi đúng một trái tim")
	_assert(heart_actor.hunger == 70 and heart_actor.thirst == 40
		and heart_actor.item_count() == 0,
		"phương án A không được giảm Đói/Khát hoặc tặng vật phẩm")
	_assert(not SupplyStation.claim_supplies(heart_actor, {}).get("ok", true),
		"đã hồi tim thì không được nhận tiếp tế lần hai")

	var goods := SupplyStation.available_goods()
	_assert(goods.size() >= 2, "Trạm phải có danh sách đồ ăn/thức uống để lựa chọn")
	if goods.size() < 2:
		return
	var supply_actor := Player.create("supplies", "Supplies", Player.NO_JOB,
		Vector2i.ZERO)
	supply_actor.life = Player.LIFE_MAX - Player.HEART
	supply_actor.hunger = 90
	supply_actor.thirst = 60
	var original_life := supply_actor.life
	var selections := {
		String(goods[0].get("id", "")): 4,
		String(goods[1].get("id", "")): 6,
	}
	var supply_result := SupplyStation.claim_supplies(supply_actor, selections)
	_assert(supply_result.get("ok", false) and supply_actor.hunger == 0
		and supply_actor.thirst == 0 and supply_actor.item_count() == 10,
		"phương án B phải hạ cả Đói/Khát về 0 và trao tối đa 10 món đã chọn")
	_assert(supply_actor.life == original_life,
		"phương án B tuyệt đối không được hồi trái tim")
	_assert(not SupplyStation.claim_heart(supply_actor).get("ok", true),
		"đã nhận tiếp tế thì không được hồi tim lần sau")

	var invalid_actor := Player.create("invalid", "Invalid", Player.NO_JOB,
		Vector2i.ZERO)
	invalid_actor.hunger = 50
	invalid_actor.thirst = 30
	var invalid := SupplyStation.claim_supplies(invalid_actor,
		{String(goods[0].get("id", "")): 11})
	_assert(not invalid.get("ok", true) and not SupplyStation.has_used(invalid_actor)
		and invalid_actor.hunger == 50 and invalid_actor.thirst == 30
		and invalid_actor.item_count() == 0,
		"chọn quá 10 món phải bị từ chối nguyên tử, không mất quyền lợi")


func _test_glow_target() -> void:
	var board := Board.custom(15, 70707, Catalog.shared())
	var station_coord := SupplyStation.get_station_coord(board)
	var glow_coords := BoardDrawHelper.supply_station_glow_coords(board)
	_assert(glow_coords.is_empty() and not glow_coords.has(station_coord),
		"Trạm Tiếp Tế phải bị loại hoàn toàn khỏi hiệu ứng phát sáng")
	_assert(not glow_coords.has(UndergroundTrustExchange.get_exchange_coord(board)),
		"Sàn Tín Nhiệm Ngầm không được nằm trong danh sách phát sáng")


func _test_posts_and_cos_letter() -> void:
	var coord := Vector2i(4, 7)
	var real := SupplyStation.get_share_text(null, coord)
	var campaign := CosRecruitment.find_sabotage_campaign("sab_free_buffet")
	_assert(real == SpecialEventPosts.text(SpecialEventPosts.SUPPLY_STATION, coord),
		"bài thật phải dùng mẫu Trạm Tiếp Tế chuẩn")
	_assert(campaign.get("title", "") == SupplyStation.DISPLAY_NAME
		and campaign.get("template", "") == SpecialEventPosts.SUPPLY_STATION_FAKE_TEMPLATE,
		"bài giả COS phải dùng tên và mẫu riêng của Trạm Tiếp Tế")
	_assert(not String(campaign.get("template", "")).contains(
		"Chương trình cung cấp dịch vụ ăn uống"),
		"bài giả không được còn tên chương trình cũ")

	var selected_seed := -1
	for seed_value in 1000:
		var probe := RandomNumberGenerator.new()
		probe.seed = seed_value
		if CosRecruitment.pick_sabotage_campaign(probe).get("id", "") == "sab_free_buffet":
			selected_seed = seed_value
			break
	_assert(selected_seed >= 0, "phải tìm được seed bốc chiến dịch Trạm Tiếp Tế")
	if selected_seed < 0:
		return
	var actor := Player.create("white", "Trắng", Player.NO_JOB, Vector2i.ZERO)
	var rng := RandomNumberGenerator.new()
	rng.seed = selected_seed
	var started := CosRecruitment.start_sabotage_mission(actor, 2, rng,
		"16/08", "09:00")
	var body := String(started.get("letter", {}).get("body", ""))
	_assert(body.contains("Trạm Tiếp Tế")
		and body.contains(SpecialEventPosts.SUPPLY_STATION_FAKE_TEMPLATE.replace(
			"{coord}", "[TỌA ĐỘ BẠN CHỌN]")),
		"thư nhiệm vụ 2 phải chứa đúng tên và nội dung bài giả Trạm Tiếp Tế")


func _test_window() -> void:
	var window := SupplyStationWindow.new()
	add_child(window)
	await get_tree().process_frame
	var actor := Player.create("window", "Window", Player.NO_JOB, Vector2i.ZERO)
	actor.life = Player.LIFE_MAX - Player.HEART
	window.open(actor)
	await get_tree().process_frame
	var labels: Array[String] = []
	for label: Label in window.find_children("*", "Label", true, false):
		labels.append(label.text)
	_assert(labels.has("Phương án A — Hồi phục trái tim")
		and labels.has("Phương án B — Thực phẩm và nhu cầu cơ bản"),
		"cửa sổ phải tách rõ hai phương án loại trừ lẫn nhau")
	var panel: PanelContainer = window.get("_panel")
	var viewport_size := window.size if window.size.x > 0 and window.size.y > 0 \
		else window.get_viewport_rect().size
	_assert(panel.size.x <= 730.0 and panel.size.y <= 640.0,
		"danh sách món không được kéo giãn cửa sổ, thực tế: %s" % panel.size)
	_assert(panel.position.x >= 0 and panel.position.y >= 0
		and panel.position.x + panel.size.x <= viewport_size.x
		and panel.position.y + panel.size.y <= viewport_size.y,
		"cửa sổ Trạm Tiếp Tế phải nằm trọn trong khung nhìn")
	var title_label: Label = window.get("_title_label_control")
	var close_button: Button = window.get("_close_button")
	var goods_grid: GridContainer = window.get("_goods_grid")
	var supply_button: Button = window.get("_supply_button")
	var status_label: RichTextLabel = window.get("_status_label")
	_assert(title_label.visible and title_label.is_visible_in_tree()
		and title_label.get_global_rect().intersects(panel.get_global_rect()),
		"tiêu đề Trạm Tiếp Tế phải thực sự nằm trong vùng cửa sổ nhìn thấy")
	_assert(close_button.visible and close_button.text == "✕",
		"nút đóng phải hiển thị ở đầu cửa sổ")
	_assert(goods_grid.get_child_count() > 0 and supply_button.visible,
		"danh sách món và nút nhận tiếp tế phải được dựng, không được để cửa sổ trống")
	window.call("_set_status",
		"Thông báo hệ thống phải luôn nằm gọn trong cửa sổ dù nội dung dài hơn một dòng.",
		false)
	await get_tree().process_frame
	var panel_rect := panel.get_global_rect()
	var status_rect := status_label.get_global_rect()
	_assert(status_rect.position.y >= panel_rect.position.y
		and status_rect.end.y <= panel_rect.end.y,
		"dòng trạng thái hệ thống không được chèn ra ngoài đáy cửa sổ")
	_assert(supply_button.get_global_rect().end.y <= panel_rect.end.y,
		"nút nhận tiếp tế phải còn nằm trọn trong cửa sổ sau dòng trạng thái")
	var heart_button: Button = window.get("_heart_button")
	heart_button.pressed.emit()
	_assert(SupplyStation.has_used(actor) and actor.life == Player.LIFE_MAX,
		"nút hồi tim phải áp dụng quyền lợi và đánh dấu đã sử dụng")
	var choices: VBoxContainer = window.get("_choices_box")
	_assert(not choices.visible,
		"sau khi sử dụng, các nút lựa chọn phải không còn xuất hiện")
	close_button.pressed.emit()
	_assert(not window.visible, "nút đóng phải đóng được cửa sổ Trạm Tiếp Tế")
	window.queue_free()
	await get_tree().process_frame
