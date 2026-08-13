extends Node

var _failed := false


func _ready() -> void:
	_test_cos_changes_only_one_field()
	_test_reportcos_self_scan()
	_test_player_reporting()
	_test_execution_overtime_can_end_early()
	_test_anonymous_filter()
	_test_flow_and_bubble_apps_are_split()
	if _failed:
		get_tree().quit(1)
	else:
		print("REQUESTED_CHANGES_TESTS_OK")
		get_tree().quit(0)


func _test_cos_changes_only_one_field() -> void:
	Game.start_game([
		{"id": "1", "name": "Chủ phòng"},
		{"id": "2", "name": "Người mua"},
	], 20260812, 11)
	var clerk: Player = Game.players["1"]
	var buyer: Player = Game.players["2"]
	Cos.infect(clerk, 1)
	Cos.infect(buyer, 1)
	Game.round_number = 4
	var menu := RestaurantEvent.menu()
	_assert(menu.size() > 1, "menu quán ăn phải có đủ món để thử COS")
	var real_id: String = menu[0]
	var official := RestaurantEvent.official_price(real_id)
	for i in 80:
		var order := RestaurantEvent.dress_order(clerk, {
			"id": "single-field-%d" % i,
			"dish": real_id,
			"buyer": buyer.id,
			"paid": official,
		}, RandomNumberGenerator.new())
		var item_changed: bool = order.get("dish", "") != real_id
		var price_changed: bool = int(order.get("paid", 0)) != official
		_assert(not (item_changed and price_changed),
			"COS không được đổi cả món và giá trên cùng một đơn")


func _test_execution_overtime_can_end_early() -> void:
	Game.phase = Game.Phase.EXECUTING
	Game.execution_base_seconds = 3.0
	Game.shift_overtime.clear()
	Lobby._execution_left = 20.4
	Lobby._execution_elapsed = 5.0
	Lobby._shift_report("missing", {})
	_assert(is_zero_approx(Lobby._execution_left),
		"xong ca phải bỏ ngay phần 20 giây làm bù còn thừa")


func _test_reportcos_self_scan() -> void:
	Cos.seeding_on = false
	Game.start_game([{"id": "1", "name": "Người quét"}], 15082026, 11)
	var actor: Player = Game.players["1"]
	Cos.mark_collaborator(actor)
	var registered := Game.request_self_scan(actor.id)
	_assert(registered.get("ok", false), "ReportCOS phải tiếp nhận yêu cầu tự kiểm tra")
	_assert(actor.phone.cos_self_scan_result_round == Game.round_number + 1,
		"kết quả phải được hẹn đúng lượt kế tiếp")
	_assert(Cos.infected(actor), "COS không được gỡ ngay trong lượt đăng ký")

	Game.phase = Game.Phase.EXECUTING
	Game.begin_next_round()
	_assert(actor.phone.cos_self_scan_result_round == 0, "đầu lượt sau phải trả kết quả")
	_assert(not Cos.infected(actor), "kết quả lượt sau phải gỡ COS và trả trạng thái Trắng")
	_assert(Cos.state_of(actor) == Cos.STATE_WHITE, "tự kiểm tra phải xóa cả trạng thái Đen")
	_assert(not (Game.round_notices.get(actor.id, {}) as Dictionary).is_empty(),
		"kết quả quét phải hiện thành thông báo đầu lượt")
	_assert(not Game.request_self_scan(actor.id).get("ok", true),
		"chưa đủ ba lượt phải còn hồi chiêu")
	Game.round_number = actor.phone.cos_self_scan_available_round
	_assert(Game.request_self_scan(actor.id).get("ok", false),
		"đúng lượt n+3 phải tự kiểm tra lại được")


func _test_anonymous_filter() -> void:
	Game.feed.assign([
		{"id": "public", "anonymous": false},
		{"id": "anon", "anonymous": true},
	])
	var social := PhoneSocial.new()
	social.bubble_filter = PhoneSocial.BUBBLE_ANONYMOUS
	var filtered := social._filtered_bubble_feed()
	_assert(filtered.size() == 1 and filtered[0].get("id", "") == "anon",
		"tag Anonymous phải chỉ giữ bài đăng ẩn danh")
	social.free()


func _test_flow_and_bubble_apps_are_split() -> void:
	var flow_app: Dictionary = {}
	var bubble_app: Dictionary = {}
	for app: Dictionary in PhoneUI.APPS:
		if app.get("id", "") == PhoneUI.APP_SOCIAL:
			flow_app = app
		elif app.get("id", "") == PhoneUI.APP_BUBBLE:
			bubble_app = app
	_assert(not flow_app.is_empty(), "FLOW phải còn là một ứng dụng riêng")
	_assert(bubble_app.get("art", "") == "res://art/UTILITIES/bubble.png",
		"BUBBLE phải là ứng dụng riêng dùng biểu tượng bubble.png")
	_assert(is_equal_approx(float(bubble_app.get("art_inset", 0.0)), 0.10),
		"hình Bubble phải được thu nhỏ cân đối trong nền biểu tượng")

	var phone := PhoneUI.new()
	phone.player = Player.create("phone-app-test", "Phone App Test", Player.NO_JOB,
		Vector2i.ZERO)
	var flow_page := phone._page_node(PhoneUI.APP_SOCIAL) as PhoneSocial
	var bubble_page := phone._page_node(PhoneUI.APP_BUBBLE) as PhoneSocial
	_assert(flow_page != bubble_page, "FLOW và BUBBLE phải có hai khung độc lập")
	_assert(flow_page.tab == PhoneSocial.INBOX, "FLOW chỉ được mở hộp thư INBOX")
	_assert(bubble_page.tab == PhoneSocial.BUBBLE, "app BUBBLE chỉ được mở bảng tin")
	flow_page.free()
	bubble_page.free()
	phone.free()


func _test_player_reporting() -> void:
	Game.start_game([
		{"id": "1", "name": "Người báo cáo"},
		{"id": "2", "name": "Công dân Xám"},
		{"id": "3", "name": "Công dân Trắng"},
		{"id": "4", "name": "Công dân Đen"},
	], 20260816, 11)
	var reporter: Player = Game.players["1"]
	reporter.reputation = 100
	Cos.infect(Game.players["2"], Game.round_number)
	var gray := Game.apply_player_report("1", "2")
	_assert(gray.get("correct", false) and Game.players["2"].is_dead(),
		"báo cáo Xám phải loại mục tiêu")
	_assert(reporter.reputation == 100,
		"báo cáo đúng phải hoàn lại đủ 20 điểm uy tín")
	var after_gray := reporter.reputation
	var repeated := Game.apply_player_report("1", "2")
	_assert(not repeated.get("ok", true) and reporter.reputation == after_gray,
		"báo cáo người đã bị loại phải bị từ chối mà không trừ uy tín")

	var white := Game.apply_player_report("1", "3")
	_assert(not white.get("correct", true) and Game.players["3"].is_playing(),
		"báo cáo Trắng phải sai và không loại mục tiêu")
	_assert(reporter.reputation == 50,
		"báo cáo sai phải mất tổng cộng 50 điểm uy tín")

	Cos.mark_collaborator(Game.players["4"])
	var black := Game.apply_player_report("1", "4")
	_assert(black.get("correct", false) and Game.players["4"].is_dead(),
		"báo cáo Đen phải loại mục tiêu")
	_assert(reporter.reputation == 50,
		"báo cáo Đen đúng phải hoàn lại 20 điểm đã thu")

	var targets := Game.report_targets("1")
	_assert(targets.size() == 1 and targets[0].get("id", "") == "3",
		"danh sách chỉ được có người khác vẫn còn trong ván")


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error("REQUESTED CHANGE TEST FAILED: %s" % message)
