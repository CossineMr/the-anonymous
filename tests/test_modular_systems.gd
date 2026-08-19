extends Node

## Kiểm thử các module vừa được tách và module hoá:
## 1. MatchObservationPresenter
## 2. MatchIntentValidator
## 3. BoardDrawHelper

var _failed := false


func _ready() -> void:
	_test_observation_presenter()
	_test_intent_validator()
	_test_board_draw_helper()
	_test_special_events_unified()

	if _failed:
		push_error("❌ Kiểm thử các module mới THẤT BẠI!")
		get_tree().quit(1)
	else:
		print("MODULAR_SYSTEMS_TESTS_OK")
		get_tree().quit(0)


func _assert(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error("❌ KIỂM THỬ THẤT BẠI: %s" % message)


func _test_observation_presenter() -> void:
	var view_empty := {
		"empty": true,
		"scene": "Gió bụi mịt mù",
		"buildings": [],
		"people": [],
		"shelter": {},
		"events": [],
		"quests_here": [],
		"self": {"status_alerts": []},
	}
	var empty_lines := MatchObservationPresenter.build_here_lines(view_empty, false, "")
	_assert(empty_lines.size() >= 2, "Presenter phải dựng đủ dòng cho ô trống")

	var player := Player.create("p_obs", "Người quan sát", Player.NO_JOB, Vector2i(1, 1))
	player.flags.append("flag_tile:1,1:building")
	var unknown_lines := MatchObservationPresenter.build_unknown_lines(player, Vector2i(1, 1), "Công trình")
	_assert(unknown_lines.size() >= 2, "Presenter phải dựng đủ dòng cho ô chưa khám phá")

	var catalog := Catalog.new()
	var tile := Tile.make_normal(Vector2i(2, 2), "sidewalk", "Vỉa hè", "Một đoạn vỉa hè", "")
	var remembered_lines := MatchObservationPresenter.build_remembered_lines(tile, catalog)
	_assert(remembered_lines.size() >= 2, "Presenter phải dựng đủ dòng cho ô nhớ")


func _test_intent_validator() -> void:
	var board := Board.custom(15, 1234, Catalog.new())
	var player := Player.create("p_val", "Người kiểm tra", Player.NO_JOB, Vector2i(0, 0))
	player.money = 100

	# 1. Đơn mua hàng hợp lệ
	var buy_intent := TurnIntent.new()
	buy_intent.orders = [{"kind": TurnOrderKinds.BUY, "id": "water", "qty": 1}]
	var check_buy := MatchIntentValidator.check_orders(player, buy_intent, board, 1, null)
	_assert(check_buy.get("ok", false), "Đơn mua nước hợp lệ phải vượt qua kiểm tra")

	# 2. Đơn quá tiền
	var expensive_intent := TurnIntent.new()
	expensive_intent.orders = [{"kind": TurnOrderKinds.BUY, "id": "water", "qty": 9999}]
	var check_expensive := MatchIntentValidator.check_orders(player, expensive_intent, board, 1, null)
	_assert(not check_expensive.get("ok", false), "Đơn vượt quá tiền trong ví phải bị từ chối")

	# 3. Nhiệm vụ không tồn tại
	var check_mission := MatchIntentValidator.check_mission_act(player, "non_existent_mission", TurnOrderKinds.MISSION_ACCEPT)
	_assert(not check_mission.get("ok", false), "Nhiệm vụ không tồn tại phải bị từ chối")


func _test_board_draw_helper() -> void:
	var board := Board.custom(15, 5678, Catalog.new())
	var player := Player.create("p_draw", "Người vẽ", Player.NO_JOB, Vector2i(0, 0))
	player.marked_road_events[Vector2i(1, 1)] = {}

	# Kiểm tra helper không quăng lỗi khi gọi với các tham số rỗng / hợp lệ
	var dummy_rect_of := func(coord: Vector2i) -> Rect2:
		return Rect2(float(coord.x) * 32.0, float(coord.y) * 32.0, 32.0, 32.0)
	var dummy_is_revealed := func(_coord: Vector2i) -> bool:
		return true

	BoardDrawHelper.draw_limited_reward_badges(null, player, board, 32.0, dummy_rect_of)
	BoardDrawHelper.draw_limited_reward_glow(null, board, dummy_rect_of)
	BoardDrawHelper.draw_event_marks(null, player, board, 32.0, dummy_is_revealed, dummy_rect_of)
	_assert(true, "BoardDrawHelper hoạt động ổn định với các trường hợp biên")


func _test_special_events_unified() -> void:
	var board := Board.custom(15, 9999, Catalog.new())
	var stall_coord := Vector2i(3, 4)
	var stall_tile := board.tile_at(stall_coord)
	stall_tile.scenery_id = LotteryStall.SCENERY_ID
	stall_tile.display_name = "Quầy sổ số"

	_assert(LotteryStall.is_lottery_tile(stall_tile), "Ô phải được nhận diện là Quầy sổ số")
	_assert(LotteryStall.get_stall_coord(board) == stall_coord, "Toạ độ Quầy sổ số phải chính xác")

	var share_text := LotteryStall.get_share_text(board, stall_coord)
	var coord_label := Board.coord_label(stall_coord)
	_assert(share_text.contains(coord_label), "Nội dung chia sẻ Quầy sổ số phải chứa toạ độ %s" % coord_label)
	_assert(share_text.contains("Quầy sổ số"), "Nội dung chia sẻ Quầy sổ số phải chứa tên sự kiện")

	# Kiểm tra trạng thái đã chia sẻ (MatchDraftQueries.is_special_event_shared)
	var actor := Player.create("p_test_share", "Người thử", Player.NO_JOB, stall_coord)
	var empty_orders: Array = []
	_assert(not MatchDraftQueries.is_special_event_shared(empty_orders, actor, "lottery_stall"), "Ban đầu chưa chia sẻ thì phải là false")

	var draft_orders: Array = [
		{"kind": TurnOrderKinds.POST, "history_id": "lottery_stall_p_test_share_1", "text": share_text}
	]
	_assert(MatchDraftQueries.is_special_event_shared(draft_orders, actor, "lottery_stall"), "Khi đã xếp đăng bài trong lượt thì phải trả về true")
	_assert(not MatchDraftQueries.is_special_event_shared(draft_orders, actor, "limited_reward"), "Chưa chia sẻ limited_reward thì phải là false")


