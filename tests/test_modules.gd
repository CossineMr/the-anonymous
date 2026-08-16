extends Node

var _failed := false


func _ready() -> void:
	_test_protocol_and_economy()
	_test_draft_queries()
	_test_building_rules()
	_test_road_modules()
	_test_commerce_system()
	_test_shift_system()
	_test_building_action_dispatcher()
	_test_life_rent_system()
	_test_work_theme()
	_test_catalog_and_two_player_movement()
	await _test_game_loader()
	if _failed:
		get_tree().quit(1)
	else:
		print("MODULE_TESTS_OK")
		get_tree().quit(0)



func _test_protocol_and_economy() -> void:
	_assert(BubbleRules.ORDER_POST == TurnOrderKinds.POST,
		"module Bubble phải dùng chung giao thức thao tác")
	_assert(BubbleRules.POST_LIMIT == 2,
		"giới hạn bài đăng phải nằm trong module Bubble")
	var actor := Player.create("module-economy", "Module Economy", Player.NO_JOB,
		Vector2i.ZERO)
	actor.money = 48
	_assert(EconomyRules.ride_fare(3) == 36,
		"module kinh tế phải tính giá xe theo số ô")
	_assert(EconomyRules.ride_limit(actor) == 4,
		"EconomyRules phải tính giới hạn chuyến xe theo ví")


func _test_draft_queries() -> void:
	var orders: Array = [
		{"kind": TurnOrderKinds.POST, "post": BubbleRules.POST_LOG,
			"history_id": "history-1"},
		{"kind": TurnOrderKinds.POST, "post": BubbleRules.POST_TILE},
		{"kind": TurnOrderKinds.LIKE, "id": "post-1"},
	]
	_assert(MatchDraftQueries.posts_queued(orders) == 2,
		"module bản nháp phải đếm đúng bài chờ đăng")
	_assert(MatchDraftQueries.posts_left(orders, 2) == 0,
		"module bản nháp phải áp dụng giới hạn bài")
	_assert(MatchDraftQueries.pending_history_posts(orders).has("history-1"),
		"module bản nháp phải khóa đúng dòng nhật ký đã chọn")
	_assert(MatchDraftQueries.pending_mail(orders).get("post-1", "") \
		== TurnOrderKinds.LIKE, "module bản nháp phải ghi nhận lượt tán thành")


func _test_building_rules() -> void:
	var actor := Player.create("module-building", "Module Building", Player.NO_JOB,
		Vector2i.ZERO)
	var action := {"jobs": ["teacher"]}
	_assert(not BuildingActionRules.is_open(action, actor),
		"hành động có yêu cầu nghề phải đóng với người thất nghiệp")
	_assert(not BuildingActionRules.blocking_reason(action, actor, Catalog.shared()).is_empty(),
		"module phải giải thích được lý do hành động bị khóa")


func _test_road_modules() -> void:
	var actor := Player.create("module-road", "Module Road", Player.NO_JOB,
		Vector2i.ZERO)
	actor.temporary_effects.append({
		"type": "free_movement", "value": 2, "active": true, "expires_turn": 3,
	})
	_assert(RoadRoutePolicy.free_movement_tiles(actor, 3) == 2,
		"module lộ trình phải đọc hiệu ứng đi miễn phí")
	_assert(RoadEventPresenter.effect_summary([
		{"type": "modify_reputation", "amount": 5},
	]).contains("+5"), "module trình bày phải mô tả đúng thay đổi uy tín")


func _test_commerce_system() -> void:
	var commerce := CommerceSystem.new()
	commerce.set_shop_menu(["dish1", "dish2"], 1)
	_assert(commerce.shop_menu().size() == 2, "CommerceSystem phải lưu menu quán ăn")
	_assert(commerce.shop_slots_left() == commerce.shop_order_cap(),
		"CommerceSystem mới khởi tạo phải còn nguyên slot đơn")


func _test_shift_system() -> void:
	var shifts := ShiftSystem.new()
	var actor := Player.create("shift-test", "Shift Test", Player.NO_JOB, Vector2i.ZERO)
	_assert(not shifts.has_work_screen(actor), "Người thất nghiệp không có màn hình làm việc")
	actor.job = RestaurantEvent.JOB
	_assert(shifts.has_work_screen(actor), "Nhân viên quán ăn phải có màn hình làm việc")


func _test_building_action_dispatcher() -> void:
	var res := BuildingActionDispatcher.sports_result("p1", "sports_leave", {"ok": true, "text": "Rời đi"})
	_assert(res.get("kind", "") == "sports", "BuildingActionDispatcher phải format đúng kết quả thể thao")
	_assert(res.get("ok", false), "BuildingActionDispatcher phải đánh dấu kết quả ok")


func _test_life_rent_system() -> void:
	_assert(LifeRentSystem.is_subsidy_round(1), "Lượt 1 phải là kỳ phát trợ cấp")
	_assert(not LifeRentSystem.is_subsidy_round(2), "Lượt 2 không phải là kỳ phát trợ cấp")
	_assert(LifeRentSystem.is_subsidy_round(6), "Lượt 6 phải là kỳ phát trợ cấp")


func _test_work_theme() -> void:
	_assert(WorkTheme.FONT_TITLE == 15, "WorkTheme phải giữ đúng cỡ chữ tiêu đề")
	_assert(WorkTheme.FONT_BIG == 19, "WorkTheme phải giữ đúng cỡ chữ lớn")


func _test_game_loader() -> void:
	var loader := GameLoader.new()
	_assert(loader.progress == 0.0, "GameLoader ban đầu phải có tiến độ 0.0")
	var completed := false
	loader.load_completed.connect(func() -> void: completed = true)
	await loader.load_all_async(get_tree(), [{"id": "1", "name": "Test"}], 12345)
	_assert(completed, "GameLoader phải hoàn thành nạp tài nguyên")
	_assert(loader.progress == 1.0, "GameLoader sau khi xong phải đạt 1.0")


func _test_catalog_and_two_player_movement() -> void:
	var cat := Catalog.shared()
	cat.load_all()
	var count_1 := cat.building_order.size()
	cat.load_all()
	var count_2 := cat.building_order.size()
	cat.load_all()
	var count_3 := cat.building_order.size()
	_assert(count_1 > 0 and count_1 == count_2 and count_2 == count_3,
		"Catalog.load_all() phải idempotent, không được nhân đôi building_order")

	# Kiểm tra 2 người chơi trong trận đấu
	var roster: Array = [{"id": "p1", "name": "Người 1"}, {"id": "p2", "name": "Người 2"}]
	var test_seed := 888999
	Game.start_game(roster, test_seed)
	var p2 := Game.player("p2")
	_assert(p2 != null, "Game phải khởi tạo người chơi 2")

	var step_coord := Game.board.wrapped(p2.coord + Vector2i(1, 0))
	var move_intent := TurnIntent.move_along([step_coord])
	var result := Game.validate("p2", move_intent)
	_assert(result.get("ok", false), "Người chơi 2 phải di chuyển được sang ô liền kề: %s" % result.get("reason", ""))


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error("MODULE TEST FAILED: %s" % message)

