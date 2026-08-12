extends Node

var _failed := false


func _ready() -> void:
	_test_protocol_and_economy()
	_test_draft_queries()
	_test_building_rules()
	_test_road_modules()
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


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error("MODULE TEST FAILED: %s" % message)
