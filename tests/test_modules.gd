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
	_test_music_system()
	_test_situation_filters_all_buildings()
	_test_staff_orders_cos_immunity()
	_test_staff_bubble_share()
	_test_ngongo_wrong_order_share()
	_test_work_reopening_and_orders_preserved()
	_test_tea_stall_randomness_and_filter()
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


func _test_music_system() -> void:
	Music.play_home()
	_assert(Music._player != null and Music._player.stream == Music.HOME,
		"Music.play_home phải nạp đúng bài HOME")
	Music.fade_out(0.05)
	_assert(Music._tween != null and Music._tween.is_valid(),
		"Music.fade_out phải tạo tween giảm âm lượng")
	Music.play_match(0.05)
	_assert(Music._player.stream == Music.MATCH,
		"Music.play_match phải đổi sang bài MATCH")
	Music.stop()
	_assert(not Music._player.playing,
		"Music.stop phải dừng phát")


func _test_situation_filters_all_buildings() -> void:
	var buildings := [
		{"name": "newsroom", "key": NewsroomEvent.SEEN_SITUATIONS, "filter": Callable(NewsroomEvent, "filter"), "leave": Callable(NewsroomEvent, "resolve_leave")},
		{"name": "sports", "key": SportsEvent.SEEN_SITUATIONS, "filter": Callable(SportsEvent, "filter"), "leave": Callable(SportsEvent, "resolve_leave")},
		{"name": "hospital", "key": HospitalEvent.SEEN_SITUATIONS, "filter": Callable(HospitalEvent, "filter"), "leave": Callable(HospitalEvent, "resolve_leave")},
		{"name": "school", "key": SchoolEvent.SEEN_SITUATIONS, "filter": Callable(SchoolEvent, "filter"), "leave": Callable(SchoolEvent, "resolve_leave")},
		{"name": "rent_house", "key": RentHouseEvent.SEEN_SITUATIONS, "filter": Callable(RentHouseEvent, "filter"), "leave": Callable(RentHouseEvent, "resolve_leave")},
		{"name": "restaurant", "key": RestaurantEvent.SEEN_SITUATIONS, "filter": Callable(RestaurantEvent, "filter"), "leave": Callable(RestaurantEvent, "resolve_leave")},
		{"name": "fastfood", "key": FastfoodEvent.SEEN_SITUATIONS, "filter": Callable(FastfoodEvent, "filter"), "leave": Callable(FastfoodEvent, "resolve_leave")},
		{"name": "tea_stall", "key": TeaStallEvent.SEEN_SITUATIONS, "filter": Callable(TeaStallEvent, "filter"), "leave": Callable(TeaStallEvent, "resolve_leave")},
		{"name": "cafe", "key": CafeEvent.SEEN_SITUATIONS, "filter": Callable(CafeEvent, "filter"), "leave": Callable(CafeEvent, "resolve_leave")},
	]

	for b: Dictionary in buildings:
		var b_name: String = b["name"]
		var key: String = b["key"]
		var filter_fn: Callable = b["filter"]
		var leave_fn: Callable = b["leave"]

		var player := Player.create("test_filter_" + b_name, "Filter Tester", Player.NO_JOB, Vector2i.ZERO)
		var rule: SituationFilter.Rule = filter_fn.call(player)
		_assert(rule != null, "%s: Rule của bộ lọc không được null" % b_name)
		_assert(rule.on, "%s: Bộ lọc tình huống phải được bật (on == true)" % b_name)
		_assert(not rule.situations.is_empty(), "%s: Danh sách tình huống không được rỗng" % b_name)

		var total_open := SituationFilter.open_list(rule, player).size()
		_assert(total_open > 0, "%s: Số tình huống mở phải > 0" % b_name)

		# Bốc từng tình huống qua các lượt
		var seen_ids := {}
		var rng := RandomNumberGenerator.new()
		rng.seed = 123456

		for i in total_open:
			var picked: Dictionary = SituationFilter.pick(filter_fn.call(player), player, rng)
			_assert(not picked.is_empty(), "%s: Lượt %d bốc tình huống không được rỗng" % [b_name, i])
			var pid: String = picked.get("id", "")
			_assert(not seen_ids.has(pid), "%s: Tình huống %s bị lặp lại trước khi hết chu kỳ" % [b_name, pid])
			seen_ids[pid] = true
			leave_fn.call(player, rng)

		_assert(seen_ids.size() == total_open, "%s: Phải bốc đủ %d tình huống mở khác nhau" % [b_name, total_open])
		# Sau khi đi hết chu kỳ (hoặc gặp recruit), danh sách nhớ phải được nạp lại
		_assert((player.seen.get(key, []) as Array).is_empty(), "%s: Sau khi hết chu kỳ, danh sách nhớ phải nạp lại từ đầu" % b_name)


func _test_staff_orders_cos_immunity() -> void:
	var staff := Player.create("staff_tester", "Staff Tester", RestaurantEvent.JOB, Vector2i.ZERO)
	staff.phone.cos_since = 1  # Máy nhân viên bị nhiễm COS
	var rng := RandomNumberGenerator.new()
	rng.seed = 998877

	# 1. Đơn hệ thống quán ăn (không có buyer)
	var rest_raw := {"id": "ord_rest_sys", "dish": "com_tam", "qty": 1}
	var rest_order := RestaurantEvent.dress_order(staff, rest_raw, rng)
	_assert(not Cos.order_has_error(rest_order), "Đơn hệ thống quán ăn không được bị COS làm sai")
	_assert(rest_order.get("dish", "") == "com_tam", "Món trên đơn hệ thống quán ăn phải giữ nguyên")
	_assert(rest_order.get("paid", 0) == RestaurantEvent.official_price("com_tam"), "Giá trên đơn hệ thống quán ăn phải giữ nguyên")

	# 2. Đơn hệ thống Fast Food
	var fast_raw := {"id": "ord_fast_sys", "items": ["burger", "khoai_tay"], "paid": FastfoodEvent.dish_price("burger") + FastfoodEvent.dish_price("khoai_tay")}
	var fast_order := FastfoodEvent.dress_order(staff, fast_raw, rng)
	_assert(not Cos.order_has_error(fast_order), "Đơn hệ thống Fast Food không được bị COS làm sai")
	_assert(fast_order.get("items", []) == ["burger", "khoai_tay"], "Món Fast Food hệ thống phải giữ nguyên")

	# 3. Đơn hệ thống Quán nước
	var tea_raw := {"id": "ord_tea_sys", "drink": "tra_da", "qty": 2}
	var tea_order := TeaStallEvent.dress_order(staff, tea_raw, rng)
	_assert(not Cos.order_has_error(tea_order), "Đơn hệ thống Quán nước không được bị COS làm sai")
	_assert(tea_order.get("drink", "") == "tra_da", "Món Quán nước hệ thống phải giữ nguyên")

	# 4. Đơn hệ thống Quán Cà phê
	var cafe_raw := {"id": "ord_cafe_sys", "drink": "bac_xiu", "qty": 1}
	var cafe_order := CafeEvent.dress_order(staff, cafe_raw, rng)
	_assert(not Cos.order_has_error(cafe_order), "Đơn hệ thống Cà phê không được bị COS làm sai")
	_assert(cafe_order.get("drink", "") == "bac_xiu", "Món Cà phê hệ thống phải giữ nguyên")


func _test_staff_bubble_share() -> void:
	var faulty_order := {
		"id": "err_1",
		"dish": "pho_bo",
		"paid": 15,
		"_cos_original_item": "bun_bo",
		"_cos_original_paid": 20,
	}
	_assert(Cos.order_has_error(faulty_order), "Cos.order_has_error phải phát hiện đơn bị bẻ thông tin")

	var normal_order := {
		"id": "norm_1",
		"dish": "pho_bo",
		"paid": 20,
		"_cos_original_item": "pho_bo",
		"_cos_original_paid": 20,
	}
	_assert(not Cos.order_has_error(normal_order), "Cos.order_has_error phải trả về false cho đơn chuẩn")

	# Kiểm tra MatchDraftQueries trích xuất đơn ca làm và biên nhận đang chờ chia sẻ
	var draft_orders := [
		{
			"kind": TurnOrderKinds.POST,
			"post": BubbleRules.POST_LOG,
			"staff_order_scope": Readout.SCOPE_FASTFOOD,
			"staff_order_id": "fo_err_1",
		},
		{
			"kind": TurnOrderKinds.POST,
			"post": BubbleRules.POST_LOG,
			"receipt_id": "rec_wrong_1",
		},
	]
	var pending_fast := MatchDraftQueries.pending_staff_order_shares(draft_orders, Readout.SCOPE_FASTFOOD)
	_assert(pending_fast.has("fo_err_1"), "MatchDraftQueries phải nhận diện staff_order_id của Fast Food")
	_assert(not MatchDraftQueries.pending_staff_order_shares(draft_orders, Readout.SCOPE_CAFE).has("fo_err_1"),
		"MatchDraftQueries phải lọc đúng theo scope")
	var pending_rec := MatchDraftQueries.pending_receipt_shares(draft_orders)
	_assert(pending_rec.has("rec_wrong_1"), "MatchDraftQueries phải nhận diện receipt_id pending")

	# Kiểm tra nút chia sẻ trên FastfoodWork
	var fast_work := preload("res://scripts/fastfood_work.gd").new()
	var staff_p := Player.create("p_staff", "Staff", FastfoodEvent.JOB, Vector2i.ZERO)
	var ff_faulty := {
		"id": "ff_1",
		"items": ["burger"],
		"total": 15,
		"paid": 10,
		"_cos_original_item": "burger",
		"_cos_original_paid": 15,
	}
	fast_work.begin(staff_p, [ff_faulty])
	var card_unshared := fast_work._order_card(ff_faulty)
	var btn_unshared: Button = null
	for child in card_unshared.get_child(0).get_children():
		if child is Button and child.text == tr("Chia sẻ lên BUBBLE"):
			btn_unshared = child
	_assert(btn_unshared != null and not btn_unshared.disabled,
		"Đơn sai chưa chia sẻ phải có nút Chia sẻ lên BUBBLE sáng và bấm được")
	card_unshared.free()

	# Khi đơn đã nằm trong pending_shared
	fast_work.pending_shared = {"ff_1": true}
	var card_pending := fast_work._order_card(ff_faulty)
	var btn_pending: Button = null
	for child in card_pending.get_child(0).get_children():
		if child is Button and child.text == tr("Đã chia sẻ lên BUBBLE"):
			btn_pending = child
	_assert(btn_pending != null and btn_pending.disabled,
		"Đơn sai đã xếp chia sẻ trong lượt phải chuyển nút thành 'Đã chia sẻ lên BUBBLE' và bị disabled")
	card_pending.free()

	# Khi đơn đã chốt bubble_shared = true
	var ff_already_shared := ff_faulty.duplicate()
	ff_already_shared["bubble_shared"] = true
	fast_work.pending_shared.clear()
	var card_shared := fast_work._order_card(ff_already_shared)
	var btn_shared: Button = null
	for child in card_shared.get_child(0).get_children():
		if child is Button and child.text == tr("Đã chia sẻ lên BUBBLE"):
			btn_shared = child
	_assert(btn_shared != null and btn_shared.disabled,
		"Đơn sai đã bubble_shared phải chuyển nút thành 'Đã chia sẻ lên BUBBLE' và bị disabled")
	# Kiểm tra định dạng nội dung chia sẻ mới: không chứa mã đơn, không chứa tên nhân viên, có giá niêm yết
	Game.players[staff_p.id] = staff_p
	Game.fastfood_orders.assign([ff_faulty])
	var share_text := SocialDraftController.order_share_text(Readout.SCOPE_FASTFOOD, "ff_1", staff_p)
	_assert(not share_text.is_empty(), "order_share_text phải tạo được nội dung cho đơn sai")
	_assert(not share_text.contains("ff_1"), "Nội dung bài đăng không được chứa mã đơn hàng")
	_assert(not share_text.contains("p_staff") and not share_text.contains("Staff"),
		"Nội dung bài đăng không được chứa tên nhân viên")
	_assert(share_text.contains("Đơn Fast Food"), "Nội dung bài đăng phải nêu rõ quán")
	_assert(share_text.contains("giá niêm yết"), "Nội dung bài đăng phải nêu rõ giá niêm yết")
	_assert(share_text.contains("10 $") and share_text.contains("15 $"),
		"Nội dung bài đăng phải thể hiện số tiền khách trả và giá niêm yết")

	# 1. Restaurant order share text test
	var staff_rest := Player.create("p_rest", "Rest Staff", RestaurantEvent.JOB, Vector2i.ZERO)
	Game.players[staff_rest.id] = staff_rest
	var rest_faulty := {
		"id": "ro_err_1",
		"dish": "com_tam",
		"qty": 1,
		"official": 20,
		"paid": 15,
		"_cos_original_item": "com_tam",
		"_cos_original_paid": 20,
	}
	Game.restaurant_orders.assign([rest_faulty])
	var text_rest := SocialDraftController.order_share_text(Readout.SCOPE_RESTAURANT, "ro_err_1", staff_rest)
	_assert(text_rest.contains("Đơn quán ăn") and text_rest.contains("15 $") and text_rest.contains("20 $") and not text_rest.contains("ro_err_1") and not text_rest.contains("Rest Staff"),
		"Restaurant share text phải đúng format mới")

	# 2. Tea stall order share text test
	var staff_tea := Player.create("p_tea", "Tea Staff", TeaStallEvent.JOB, Vector2i.ZERO)
	Game.players[staff_tea.id] = staff_tea
	var tea_faulty := {
		"id": "to_err_1",
		"drink": "tra_da",
		"qty": 1,
		"price": 5,
		"paid": 3,
		"_cos_original_item": "tra_da",
		"_cos_original_paid": 5,
	}
	Game.tea_stall_orders.assign([tea_faulty])
	var text_tea := SocialDraftController.order_share_text(Readout.SCOPE_TEA_STALL, "to_err_1", staff_tea)
	_assert(text_tea.contains("Đơn quán nước") and text_tea.contains("3 $") and text_tea.contains("5 $") and not text_tea.contains("to_err_1") and not text_tea.contains("Tea Staff"),
		"Tea stall share text phải đúng format mới")

	# 3. Cafe order share text test
	var staff_cafe := Player.create("p_cafe", "Cafe Staff", CafeEvent.JOB, Vector2i.ZERO)
	Game.players[staff_cafe.id] = staff_cafe
	var cafe_faulty := {
		"id": "co_err_1",
		"drink": "ca_phe_den",
		"qty": 1,
		"price": 10,
		"paid": 8,
		"_cos_original_item": "ca_phe_den",
		"_cos_original_paid": 10,
	}
	Game.cafe_orders.assign([cafe_faulty])
	var text_cafe := SocialDraftController.order_share_text(Readout.SCOPE_CAFE, "co_err_1", staff_cafe)
	_assert(text_cafe.contains("Đơn quán cà phê") and text_cafe.contains("8 $") and text_cafe.contains("10 $") and not text_cafe.contains("co_err_1") and not text_cafe.contains("Cafe Staff"),
		"Cafe share text phải đúng format mới")

	card_shared.free()
	fast_work.free()


func _test_ngongo_wrong_order_share() -> void:
	var buyer := Player.create("buyer_tester", "Buyer Tester", Player.NO_JOB, Vector2i.ZERO)
	buyer.receipts.assign([
		{
			"order_id": "rec_correct",
			"ordered": "com_tam",
			"sent": "com_tam",
			"paid": 20,
			"shared": false,
		},
		{
			"order_id": "rec_wrong",
			"ordered": "com_tam",
			"sent": "pho_bo",
			"paid": 20,
			"shared": false,
		},
		{
			"order_id": "rec_already_shared",
			"ordered": "com_tam",
			"sent": "bun_bo",
			"paid": 20,
			"shared": true,
		},
	])

	# 1. Đơn đúng món không được phép chia sẻ
	var share_correct := SocialDraftController.receipt_for_share("rec_correct", buyer)
	_assert(share_correct.is_empty(), "Đơn giao đúng món không được phép chia sẻ lên BUBBLE")

	# 2. Đơn sai món và chưa chia sẻ phải được phép chia sẻ
	var share_wrong := SocialDraftController.receipt_for_share("rec_wrong", buyer)
	_assert(not share_wrong.is_empty(), "Đơn giao sai món phải được phép chia sẻ lên BUBBLE")
	_assert(share_wrong.get("order_id", "") == "rec_wrong", "Phải lấy đúng biên nhận giao sai")

	# 3. Đơn đã chia sẻ rồi không được phép chia sẻ lại
	var share_again := SocialDraftController.receipt_for_share("rec_already_shared", buyer)
	_assert(share_again.is_empty(), "Đơn đã chia sẻ rồi không được phép chia sẻ lần nữa")


func _test_work_reopening_and_orders_preserved() -> void:
	# 1. RestaurantWork
	var rest_work := preload("res://scripts/restaurant_work.gd").new()
	var staff_rest := Player.create("test_rest_staff", "Rest Staff", RestaurantEvent.JOB, Vector2i.ZERO)
	var rest_orders := [
		{"id": "ro_1", "dish": "com_tam", "qty": 1, "official": 20, "paid": 20, "customer": "Khách 1"},
		{"id": "ro_2", "dish": "pho_bo", "qty": 1, "official": 25, "paid": 25, "customer": "Khách 2"},
	]
	rest_work.begin(staff_rest, rest_orders, ["com_tam", "pho_bo"])
	rest_work.takes["ro_1"] = RestaurantEvent.TAKE_CONFIRM
	rest_work.served["ro_1"] = "com_tam"
	rest_work.takes["ro_2"] = RestaurantEvent.TAKE_CONFIRM
	rest_work.served["ro_2"] = "pho_bo"
	rest_work.finish()
	_assert(rest_work.reported, "RestaurantWork phải ở trạng thái reported = true")
	_assert(rest_work.served.size() == 2, "RestaurantWork phải giữ nguyên 2 đơn đã phục vụ")
	_assert(rest_work.orders.size() == 2, "RestaurantWork phải giữ nguyên danh sách đơn")
	rest_work.refresh()
	_assert(rest_work.orders.size() == 2, "Sau khi refresh() lại RestaurantWork vẫn phải giữ đủ các đơn")

	# 2. FastfoodWork
	var fast_work := preload("res://scripts/fastfood_work.gd").new()
	var staff_fast := Player.create("test_fast_staff", "Fast Staff", FastfoodEvent.JOB, Vector2i.ZERO)
	var fast_orders := [
		{"id": "fo_1", "items": ["burger"], "total": 15, "paid": 15, "customer": "Khách 1"},
	]
	fast_work.begin(staff_fast, fast_orders)
	fast_work.takes["fo_1"] = FastfoodEvent.TAKE_SERVE
	fast_work.served["fo_1"] = ["burger"]
	fast_work.finish()
	_assert(fast_work.reported, "FastfoodWork phải ở trạng thái reported = true")
	_assert(fast_work.served.size() == 1, "FastfoodWork phải giữ nguyên đơn đã phục vụ")
	fast_work.refresh()
	_assert(fast_work.orders.size() == 1, "Sau khi refresh() lại FastfoodWork vẫn phải giữ đủ các đơn")

	# 3. TeaStallWork
	var tea_work := preload("res://scripts/tea_stall_work.gd").new()
	var staff_tea := Player.create("test_tea_staff", "Tea Staff", TeaStallEvent.JOB, Vector2i.ZERO)
	var tea_orders := [
		{"id": "to_1", "drink": "tra_da", "qty": 1, "price": 5, "paid": 5, "customer": "Khách 1"},
	]
	tea_work.begin(staff_tea, tea_orders)
	tea_work.served["to_1"] = "tra_da"
	tea_work.finish()
	_assert(tea_work.reported, "TeaStallWork phải ở trạng thái reported = true")
	_assert(tea_work.served.size() == 1, "TeaStallWork phải giữ nguyên đơn đã phục vụ")
	tea_work.refresh()
	_assert(tea_work.orders.size() == 1, "Sau khi refresh() lại TeaStallWork vẫn phải giữ đủ các đơn")

	# 4. CafeWork
	var cafe_work := preload("res://scripts/cafe_work.gd").new()
	var staff_cafe := Player.create("test_cafe_staff", "Cafe Staff", CafeEvent.JOB, Vector2i.ZERO)
	var cafe_orders := [
		{"id": "co_1", "drink": "ca_phe_den", "qty": 1, "price": 10, "paid": 10, "customer": "Khách 1"},
	]
	cafe_work.begin(staff_cafe, cafe_orders)
	cafe_work.served["co_1"] = "ca_phe_den"
	cafe_work.finish()
	_assert(cafe_work.reported, "CafeWork phải ở trạng thái reported = true")
	_assert(cafe_work.served.size() == 1, "CafeWork phải giữ nguyên đơn đã phục vụ")
	cafe_work.refresh()
	_assert(cafe_work.orders.size() == 1, "Sau khi refresh() lại CafeWork vẫn phải giữ đủ các đơn")

	_assert(RestaurantEvent.ACT_SHIFT == "eatery_shift", "Restaurant shift action phải là eatery_shift")
	_assert(FastfoodEvent.ACT_SHIFT == "fast_shift", "Fastfood shift action phải là fast_shift")
	_assert(TeaStallEvent.ACT_SHIFT == "tea_shift", "TeaStall shift action phải là tea_shift")
	_assert(CafeEvent.ACT_SHIFT == "cafe_shift", "Cafe shift action phải là cafe_shift")

	rest_work.free()
	fast_work.free()
	tea_work.free()
	cafe_work.free()


func _test_tea_stall_randomness_and_filter() -> void:
	var actor := Player.create("player_tea_tester", "Tea Tester", Player.NO_JOB, Vector2i.ZERO)
	var first_picks: Array = []

	# Thử nghiệm 10 ván với các seed khác nhau xem lần ghé đầu tiên có bị cố định một tình huống hay không
	for test_seed in range(100, 110):
		var rng := RandomNumberGenerator.new()
		var h: int = hash("%d:quannuoc:1:%s" % [test_seed, actor.id])
		h = (h ^ (h >> 30)) * -4658895280553007687
		h = (h ^ (h >> 27)) * -7723592293117605633
		h = h ^ (h >> 31)
		rng.seed = h
		rng.randi()
		var picked := SituationFilter.pick(TeaStallEvent.filter(actor), actor, rng)
		first_picks.append(picked.get("id", ""))

	var unique_first := {}
	for id: String in first_picks:
		unique_first[id] = true
	_assert(unique_first.size() > 1, "Tình huống bốc lần đầu của Quán nước phải đa dạng ngẫu nhiên, không bị cố định một kết quả")

	# Kiểm tra cơ chế ghi nhớ và reset chu kỳ
	actor.seen.clear()
	var seen_in_cycle: Dictionary = {}
	var rng_cycle := RandomNumberGenerator.new()
	rng_cycle.seed = 424242

	for round_num in range(1, 15):
		var rule := TeaStallEvent.filter(actor)
		var picked := SituationFilter.pick(rule, actor, rng_cycle)
		var pid: String = picked.get("id", "")

		if SituationFilter.is_recruit(picked):
			# Gặp tuyển dụng thì chu kỳ reset
			SituationFilter.note(rule, actor, picked)
			_assert((actor.seen.get(TeaStallEvent.SEEN_SITUATIONS, []) as Array).is_empty(), "Gặp tuyển dụng phải reset danh sách đã xem")
			seen_in_cycle.clear()
		else:
			_assert(not seen_in_cycle.has(pid), "Trong cùng một chu kỳ, tình huống thường không được trùng lặp: %s" % pid)
			seen_in_cycle[pid] = true
			SituationFilter.note(rule, actor, picked)
			if seen_in_cycle.size() == 4: # Đã thấy hết 4 tình huống thường
				_assert((actor.seen.get(TeaStallEvent.SEEN_SITUATIONS, []) as Array).is_empty(), "Hết chu kỳ phải reset danh sách đã xem")
				seen_in_cycle.clear()


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error("MODULE TEST FAILED: %s" % message)




