extends Node

var _failed := false


func _ready() -> void:
	I18n.set_locale("vi")
	_test_board_tile_and_persistence()
	_test_exchange_rules()
	_test_real_and_fake_posts()
	_test_glow_target()
	await _test_window()
	if _failed:
		get_tree().quit(1)
	else:
		print("UNDERGROUND_TRUST_EXCHANGE_TESTS_OK")
		get_tree().quit(0)


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error("UNDERGROUND TRUST EXCHANGE TEST FAILED: %s" % message)


func _test_board_tile_and_persistence() -> void:
	var board := Board.custom(15, 40404, Catalog.shared())
	var found: Array[Tile] = []
	for y in board.size:
		for x in board.size:
			var tile := board.tile_at(Vector2i(x, y))
			if UndergroundTrustExchange.is_exchange_tile(tile):
				found.append(tile)
	_assert(found.size() == 1, "mỗi bàn phải có đúng một ô Sàn Tín Nhiệm Ngầm")
	if found.is_empty():
		return
	var exchange_tile := found[0]
	_assert(board.underground_trust_exchange_coord == exchange_tile.coord,
		"board phải lưu đúng tọa độ Sàn Tín Nhiệm Ngầm")
	_assert(exchange_tile.events.is_empty() and exchange_tile.road_event_configs.is_empty()
		and exchange_tile.states.is_empty(),
		"ô Sàn Tín Nhiệm Ngầm không được chồng sự kiện đường hoặc trạng thái")
	_assert(exchange_tile.coord != LotteryStall.get_stall_coord(board)
		and exchange_tile.coord != LimitedReward.get_stall_coord(board)
		and exchange_tile.coord != FreeSkillCourse.get_course_coord(board)
		and not board.limited_reward_badge_coords.has(exchange_tile.coord),
		"Sàn Tín Nhiệm Ngầm phải nằm trên một ô riêng")

	var road_events := RoadEventEngine.load_default()
	road_events.configure_board(board, 40404)
	_assert(exchange_tile.road_event_configs.is_empty() and exchange_tile.states.is_empty(),
		"gieo sự kiện đường không được ghi đè Sàn Tín Nhiệm Ngầm")
	var sabotage_actor := Player.create("sabotage", "Sabotage", Player.NO_JOB,
		exchange_tile.coord)
	sabotage_actor.discover(exchange_tile.coord)
	_assert(not CosRecruitment.validate_sabotage_tile(sabotage_actor, board,
		exchange_tile.coord).get("ok", true),
		"ô Sàn Tín Nhiệm Ngầm không được dùng làm tọa độ giả cho nhiệm vụ COS")

	var actor := Player.create("persistent", "Persistent", Player.NO_JOB,
		exchange_tile.coord)
	actor.money = 300
	actor.reputation = 50
	UndergroundTrustExchange.exchange_money_for_reputation(actor)
	UndergroundTrustExchange.exchange_reputation_for_money(actor)
	_assert(UndergroundTrustExchange.find_tile(board) == exchange_tile
		and UndergroundTrustExchange.is_exchange_tile(exchange_tile),
		"ô phải còn nguyên sau nhiều giao dịch")


func _test_exchange_rules() -> void:
	var actor := Player.create("trader", "Trader", Player.NO_JOB, Vector2i.ZERO)
	actor.money = 500
	actor.reputation = 50
	var buy_reputation := UndergroundTrustExchange.exchange_money_for_reputation(actor, 2)
	_assert(buy_reputation.get("ok", false) and actor.money == 300
		and actor.reputation == 70,
		"hai đơn vị Tiền → Uy tín phải áp dụng đúng thiết lập hệ thống")
	var buy_money := UndergroundTrustExchange.exchange_reputation_for_money(actor, 1)
	_assert(buy_money.get("ok", false) and actor.money == 400
		and actor.reputation == 60,
		"Uy tín → Tiền phải áp dụng đúng thiết lập hệ thống")

	var before := Vector2i(actor.money, actor.reputation)
	var too_many := UndergroundTrustExchange.exchange_money_for_reputation(actor, 99)
	_assert(not too_many.get("ok", true)
		and Vector2i(actor.money, actor.reputation) == before,
		"giao dịch thiếu tài nguyên phải bị từ chối mà không trừ dở")
	actor.reputation = Player.REPUTATION_MAX
	before = Vector2i(actor.money, actor.reputation)
	var capped := UndergroundTrustExchange.exchange_money_for_reputation(actor)
	_assert(not capped.get("ok", true)
		and Vector2i(actor.money, actor.reputation) == before,
		"không được mua Uy tín vượt giới hạn")


func _test_real_and_fake_posts() -> void:
	var coord := Vector2i(4, 7)
	var real_text := UndergroundTrustExchange.get_share_text(null, coord)
	_assert(real_text == SpecialEventPosts.text(
		SpecialEventPosts.UNDERGROUND_TRUST_EXCHANGE, coord),
		"bài đăng thật phải dùng nguyên mẫu đã thiết kế sẵn")
	var fake := CosRecruitment.find_sabotage_campaign("sab_resource_exchange")
	_assert(fake.get("title", "") == UndergroundTrustExchange.DISPLAY_NAME,
		"chiến dịch EX400 phải dùng tên chính thức")
	_assert(fake.get("template", "") \
		== SpecialEventPosts.UNDERGROUND_TRUST_EXCHANGE_FAKE_TEMPLATE,
		"bài đăng giả EX400 phải dùng đúng mẫu riêng đã thiết kế")
	_assert(not String(fake.get("template", "")).contains(
		"Chương trình trao đổi tài nguyên"), "không được còn tên cũ trong bài giả")
	var poster := Player.create("poster", "Poster", Player.NO_JOB, coord)
	var feed: Array = [{"author_id": poster.id, "text": real_text}]
	_assert(MatchDraftQueries.is_special_event_shared([], poster,
		SpecialEventPosts.UNDERGROUND_TRUST_EXCHANGE, feed),
		"hệ thống phải nhận ra bài thật đã được chia sẻ và khóa nút đăng lại")


func _test_glow_target() -> void:
	var board := Board.custom(15, 50505, Catalog.shared())
	var exchange_coord := UndergroundTrustExchange.get_exchange_coord(board)
	var glow_coords := BoardDrawHelper.underground_exchange_glow_coords(board)
	_assert(glow_coords.is_empty() and not glow_coords.has(exchange_coord),
		"Sàn Tín Nhiệm Ngầm phải bị loại hoàn toàn khỏi hiệu ứng phát sáng")


func _test_window() -> void:
	var window := UndergroundTrustExchangeWindow.new()
	add_child(window)
	await get_tree().process_frame
	var actor := Player.create("window", "Window", Player.NO_JOB, Vector2i.ZERO)
	actor.money = 300
	actor.reputation = 50
	window.open(actor)
	await get_tree().process_frame
	var texts: Array[String] = []
	for label: Label in window.find_children("*", "Label", true, false):
		texts.append(label.text)
	_assert(texts.has("Tiền → Uy tín công dân")
		and texts.has("Uy tín công dân → Tiền"),
		"cửa sổ phải tách riêng hai chiều giao dịch")
	_assert(window.visible, "nút tìm hiểu phải có thể mở cửa sổ nhỏ")
	var panel: PanelContainer = window.get("_panel")
	_assert(panel.size.x <= 600.0 and panel.size.y <= 430.0,
		"cửa sổ Sàn Tín Nhiệm Ngầm phải nhỏ gọn, thực tế: %s" % panel.size)
	var close_button: Button = window.get("_close_button")
	_assert(close_button != null and close_button.visible and close_button.text == "✕",
		"nút đóng phải luôn hiện rõ trên thanh tiêu đề")

	var original_position := panel.position
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.global_position = panel.global_position + Vector2(80, 16)
	window.call("_on_drag_handle_gui_input", press)
	var motion := InputEventMouseMotion.new()
	motion.global_position = press.global_position + Vector2(45, 30)
	window.call("_input", motion)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.global_position = motion.global_position
	window.call("_input", release)
	_assert(panel.position != original_position,
		"kéo thanh tiêu đề phải thay đổi vị trí cửa sổ")
	var window_bounds: Vector2 = window.call("_window_bounds")
	_assert(panel.position.x >= 0 and panel.position.y >= 0
		and panel.position.x + panel.size.x <= window_bounds.x
		and panel.position.y + panel.size.y <= window_bounds.y,
		"cửa sổ kéo thả phải luôn nằm trong khung nhìn")
	var money_button: Button = window.get("_money_trade_button")
	money_button.pressed.emit()
	_assert(actor.money == 200 and actor.reputation == 60,
		"nút giao dịch trong cửa sổ phải thực hiện đúng chiều Tiền → Uy tín")
	close_button.pressed.emit()
	_assert(not window.visible, "cửa sổ phải đóng được mà không xóa ô sự kiện")
	window.queue_free()
	await get_tree().process_frame
