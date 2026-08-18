extends Node

var _failed := false


func _ready() -> void:
	_test_cos_changes_only_one_field()
	_test_order_sharing_rules()
	_test_road_event_stale_choice_fallback()
	_test_all_road_event_cards()
	_test_reportcos_self_scan()
	_test_player_reporting()
	_test_execution_overtime_can_end_early()
	_test_anonymous_filter()
	_test_bubble_badge_and_player_filter()
	_test_flow_and_bubble_apps_are_split()
	_test_flow_removes_missions_and_keeps_other_mail()
	_test_overlay_click_closes_windows()
	_test_event_video_layout()
	_test_stat_blinking()
	_test_cart_badge()
	_test_tea_stall_order_mechanics()
	_test_fastfood_no_auto_finish_in_planning()
	_test_tea_stall_no_auto_finish_in_planning()
	_test_spread_cos_deterministic_and_guaranteed()
	_test_reputation_below_zero_elimination()
	if _failed:
		get_tree().quit(1)
	else:
		print("REQUESTED_CHANGES_TESTS_OK")
		get_tree().quit(0)


func _test_cos_changes_only_one_field() -> void:
	_assert(is_equal_approx(Cos.INTERCEPT_CHANCE, 1.0),
		"thiết bị nhiễm COS phải bị can thiệp với xác suất 100%")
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
		_assert(item_changed or price_changed,
			"đơn đi qua người nhiễm COS phải thực sự sai một trường")


func _test_order_sharing_rules() -> void:
	Game.start_game([{"id": "1", "name": "Người đứng quầy"}], 20260813, 11)
	var actor: Player = Game.players["1"]
	actor.job = RestaurantEvent.JOB
	var dish_id: String = RestaurantEvent.menu()[0]
	var official := RestaurantEvent.official_price(dish_id)
	var clean := {
		"id": "clean-order", "dish": dish_id, "qty": 1, "official": official,
		"paid": official, "_cos_original_item": dish_id, "_cos_original_paid": official,
	}
	var wrong: Dictionary = clean.duplicate(true)
	wrong["id"] = "wrong-order"
	wrong["paid"] = official + 1
	Game.restaurant_orders.assign([clean, wrong])

	var clean_post := TurnIntent.wait_turn()
	clean_post.orders.append({
		"kind": Game.ORDER_POST, "post": Game.POST_LOG, "text": "Đơn sạch",
		"anon": false, "staff_order_scope": Readout.SCOPE_RESTAURANT,
		"staff_order_id": "clean-order",
	})
	_assert(not Game.check_orders(actor, clean_post).get("ok", true),
		"người đứng quầy không được chia sẻ thẻ đơn đúng")

	var wrong_post := TurnIntent.wait_turn()
	wrong_post.orders.append({
		"kind": Game.ORDER_POST, "post": Game.POST_LOG, "text": "Đơn sai",
		"anon": false, "staff_order_scope": Readout.SCOPE_RESTAURANT,
		"staff_order_id": "wrong-order",
	})
	_assert(Game.check_orders(actor, wrong_post).get("ok", false),
		"người đứng quầy phải chia sẻ được thẻ đơn sai dưới tên công khai")
	wrong_post.orders[0]["anon"] = true
	_assert(not Game.check_orders(actor, wrong_post).get("ok", true),
		"bài chia sẻ của người đứng quầy không được ẩn danh")

	actor.receipts.assign([
		{"order_id": "right-delivery", "ordered": "food-a", "sent": "food-a", "shared": false},
		{"order_id": "wrong-delivery", "ordered": "food-a", "sent": "food-b", "shared": false},
	])
	var receipt_post := TurnIntent.wait_turn()
	receipt_post.orders.append({
		"kind": Game.ORDER_POST, "post": Game.POST_LOG, "text": "Giao sai món",
		"anon": true, "receipt_id": "wrong-delivery",
	})
	_assert(Game.check_orders(actor, receipt_post).get("ok", false),
		"khách phải chia sẻ được đơn giao sai món dưới dạng ẩn danh")
	receipt_post.orders[0]["receipt_id"] = "right-delivery"
	_assert(not Game.check_orders(actor, receipt_post).get("ok", true),
		"khách không được chia sẻ đơn đã giao đúng món")


func _test_road_event_stale_choice_fallback() -> void:
	Game.start_game([{"id": "1", "name": "Người gặp biến cố"}], 20260813, 11)
	var actor: Player = Game.players["1"]
	actor.pending_road_event = {
		"event_id": "flood", "case_id": "flooded_road", "tile": actor.coord,
		"status": RoadEventEngine.STATUS_WAITING, "selected_actions": ["warn"],
	}
	# Giả lập bản nháp cũ còn sót trên máy chủ: hành động "warn" đã làm rồi nên
	# giờ không còn thuộc danh sách lựa chọn hợp lệ trên cửa sổ.
	Game.drafts[actor.id] = TurnIntent.interact(Game.road_events.encode_action("warn"))
	var collected: Dictionary = Game.collect_intents()
	var recovered := TurnIntent.from_dict(collected[actor.id])
	_assert(Game.road_events.decode_action(recovered.action_id) in ["wait", "another_way"],
		"hết giờ phải thay lựa chọn biến cố cũ bằng lựa chọn kết thúc hợp lệ")
	_assert(Game.check_legality(actor.id, recovered).get("ok", false),
		"phương án tự phục hồi của biến cố phải hợp lệ trước khi thực thi")


func _test_all_road_event_cards() -> void:
	Game.start_game([{"id": "road-card", "name": "Người xem thẻ"}], 20260817, 11)
	var actor: Player = Game.players["road-card"]
	var bubble_actions := 0
	for definition: Dictionary in Game.road_events.definitions.values():
		for event_case: Dictionary in definition.get("cases", []):
			actor.pending_road_event = {
				"event_id": definition.get("id", ""),
				"case_id": event_case.get("id", ""),
				"tile": actor.coord,
				"status": RoadEventEngine.STATUS_WAITING,
				"selected_actions": [],
			}
			var shown := RoadEventPresenter.with_decide_later(
				Game.road_events.pending_page(actor), "later")
			var choices: Array = shown.get("choices", [])
			_assert(not choices.is_empty()
				and (choices[-1] as Dictionary).get("label", "") == "Quyết định sau",
				"mọi thẻ road event phải có lựa chọn Quyết định sau")
			var shown_ids: Array[String] = []
			for choice: Dictionary in choices:
				shown_ids.append(choice.get("id", ""))
			for action: Dictionary in event_case.get("actions", []):
				if not Game.road_events._action_posts_to_bubble(action):
					continue
				bubble_actions += 1
				var action_id: String = action.get("id", "")
				_assert(not shown_ids.has(action_id),
					"thẻ road event vẫn còn lựa chọn chia sẻ BUBBLE: %s/%s/%s" % [
						definition.get("id", ""), event_case.get("id", ""), action_id])
				_assert(not Game.road_events.check_action(actor,
					Game.road_events.encode_action(action_id)).get("ok", true),
					"máy chủ vẫn nhận lựa chọn BUBBLE đã gỡ")
	_assert(bubble_actions > 0,
		"dữ liệu road event phải có hành động BUBBLE cũ để test xác nhận đã gỡ")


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
	actor.money = 200
	Cos.mark_collaborator(actor)
	var registered := Game.request_self_scan(actor.id)
	_assert(registered.get("ok", false), "ReportCOS phải tiếp nhận yêu cầu tự kiểm tra")
	_assert(actor.money == 200 - Game.SELF_SCAN_COST,
		"ReportCOS phải trừ đúng 140 $ ngay khi nhận yêu cầu")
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
	actor.money = Game.SELF_SCAN_COST - 1
	_assert(not Game.request_self_scan(actor.id).get("ok", true),
		"không đủ 140 $ thì không được tự quét")
	actor.money = Game.SELF_SCAN_COST
	_assert(Game.request_self_scan(actor.id).get("ok", false),
		"đúng lượt n+3 phải tự kiểm tra lại được")


func _test_anonymous_filter() -> void:
	Game.feed.assign([
		{"id": "public", "anonymous": false},
		{"id": "anon", "anonymous": true},
	])
	var social := PhoneSocial.new()
	social.bubble_filters = [PhoneSocial.BUBBLE_ANONYMOUS]
	var filtered := social._filtered_bubble_feed()
	_assert(filtered.size() == 1 and filtered[0].get("id", "") == "anon",
		"tag Anonymous phải chỉ giữ bài đăng ẩn danh")
	social.free()


func _test_bubble_badge_and_player_filter() -> void:
	Game.start_game([
		{"id": "p-author", "name": "Người Viết"},
		{"id": "p-reader", "name": "Người Đọc"},
	], 20260819, 11)
	var author: Player = Game.players["p-author"]
	var reader: Player = Game.players["p-reader"]

	# Đăng bài công khai
	Game._publish(author.id, {
		"kind": Game.ORDER_POST,
		"id": "",
		"post": Game.POST_LOG,
		"text": "Bài viết công khai",
	}, 0)

	# Đăng bài ẩn danh
	Game._publish(author.id, {
		"kind": Game.ORDER_POST,
		"id": "",
		"post": Game.POST_LOG,
		"text": "Bài viết ẩn danh",
		"anon": true,
	}, 1)

	_assert(reader.unread_bubble_count(Game.feed) == 2,
		"người đọc phải có 2 bài BUBBLE chưa đọc")
	_assert(author.unread_bubble_count(Game.feed) == 0,
		"người viết tự động tính là đã đọc bài của mình")

	var phone := PhoneUI.new()
	phone.player = reader
	_assert(phone.bubble_waiting_count() == 2,
		"PhoneUI phải tính đúng số badge cho BUBBLE")

	var social := PhoneSocial.new()
	social.tab = PhoneSocial.BUBBLE
	social.setup(reader)

	# Kiểm tra các bộ lọc
	social.bubble_filters = [PhoneSocial.BUBBLE_ALL]
	_assert(social._filtered_bubble_feed().size() == 2,
		"bộ lọc Tất cả phải trả về 2 bài")

	social.bubble_filters = [PhoneSocial.BUBBLE_ANONYMOUS]
	_assert(social._filtered_bubble_feed().size() == 1,
		"bộ lọc Ẩn danh phải trả về đúng 1 bài")

	social.bubble_filters = ["p-author"]
	var author_posts := social._filtered_bubble_feed()
	_assert(author_posts.size() == 1 and not author_posts[0].get("anonymous", false),
		"bộ lọc theo Người Viết chỉ trả về bài công khai")

	social.bubble_filters = ["p-reader"]
	_assert(social._filtered_bubble_feed().is_empty(),
		"bộ lọc theo Người Đọc phải rỗng vì chưa đăng bài nào")

	# Đánh dấu đã đọc khi xem
	_assert(reader.unread_bubble_count(Game.feed) == 0,
		"mở BUBBLE xong thì số bài chưa đọc phải về 0")

	social.free()
	phone.free()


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
func _test_flow_removes_missions_and_keeps_other_mail() -> void:
	Game.start_game([{"id": "flow-cleanup", "name": "Người nhận thư"}], 20260818, 11)
	var actor: Player = Game.players["flow-cleanup"]

	# Mô phỏng một ván cũ đã nhận thư nhiệm vụ trước khi tính năng này bị gỡ.
	var old_mission := Missions.create(actor, {
		"title": "Nhiệm vụ FLOW cũ",
		"kind": Mission.KIND_ACTION,
		"event": Missions.EV_WALK,
		"target": 1,
		"source": Mission.SRC_NPC,
		"source_id": "legacy-flow-quest",
	}, Game.round_number)
	var quest := {
		"id": "legacy-flow-quest",
		"kind": Inbox.KIND_QUEST,
		"mission": old_mission.id,
		"state": Inbox.STATE_NEW,
		"read": false,
	}
	actor.mail.push_front(quest)
	_assert(old_mission != null and old_mission.source == Mission.SRC_NPC,
		"thiết lập kiểm thử phải mô phỏng được nhiệm vụ FLOW cũ")
	_assert(Inbox._open(actor, {"id": "blocked-flow-quest"}, Inbox.KIND_QUEST,
		Game.round_number).is_empty(),
		"chốt dựng thư phải từ chối mọi nhiệm vụ FLOW mới")

	var system_letter := Inbox._open(actor, {
		"id": "keep-system", "from": "FLOW", "subject": "Thông báo hệ thống",
		"body": "Nội dung không phải nhiệm vụ.",
	}, Inbox.KIND_SYSTEM, Game.round_number)
	var story_letter := Inbox._open(actor, {
		"id": "keep-story", "from": "Người quan sát", "subject": "Thư cốt truyện",
		"body": "Nội dung không phải nhiệm vụ.",
	}, Inbox.KIND_STORY, Game.round_number)
	actor.mail.push_front(system_letter)
	actor.mail.push_front(story_letter)

	Inbox.remove_quest_content(actor)
	_assert(Inbox.find(actor, "legacy-flow-quest").is_empty(),
		"thư nhiệm vụ FLOW cũ phải bị gỡ khỏi hộp thư")
	_assert(Inbox.find(actor, "keep-system") == system_letter
		and Inbox.find(actor, "keep-story") == story_letter,
		"thư hệ thống và thư cốt truyện không phải nhiệm vụ phải được giữ lại")
	for mission: Mission in actor.missions:
		_assert(mission.source != Mission.SRC_NPC,
			"nhiệm vụ do FLOW tạo không được còn trên Bảng nhiệm vụ")
	_assert((Inbox.data().get("quests", []) as Array).is_empty(),
		"dữ liệu FLOW không được còn mẫu thư nhiệm vụ")

	# Việc giao thư ở các lượt sau chỉ được trả về thư không phải nhiệm vụ.
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260818
	var arrived := Inbox.deliver(actor, 50, rng, Game.board)
	for letter: Dictionary in arrived:
		_assert(letter.get("kind", "") != Inbox.KIND_QUEST,
			"FLOW không được phát sinh nhiệm vụ mới ở bất kỳ lượt nào")

func _test_overlay_click_closes_windows() -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true

	var board := MissionBoard.new()
	add_child(board)
	board.setup(Player.create("board-close", "Board Close", Player.NO_JOB, Vector2i.ZERO))
	board.show_board()
	board._on_dim_input(click)
	_assert(not board.is_open(), "bấm ngoài Bảng nhiệm vụ phải đóng cửa sổ")
	board.free()

	var pocket := PocketWindow.new()
	add_child(pocket)
	pocket.setup(Player.create("pocket-close", "Pocket Close", Player.NO_JOB, Vector2i.ZERO))
	pocket.show_bag()
	pocket._on_dim_input(click)
	_assert(not pocket.is_open(), "bấm ngoài Túi đồ/Nhật ký phải đóng cửa sổ")
	pocket.free()


func _test_event_video_layout() -> void:
	var screen := Control.new()
	add_child(screen)
	screen.size = Vector2(1600.0, 900.0)
	var event := EventWindow.new()
	screen.add_child(event)
	event.set_anchors_preset(Control.PRESET_TOP_LEFT)
	event.size = screen.size
	event.setup_avatar(Player.create("event-layout", "Event Layout", Player.NO_JOB,
		Vector2i.ZERO))
	event._video_content_visible = false
	event._layout_video_frame()
	var before_center: Vector2 = event._avatar.position + event._avatar.size * 0.5
	event._video_content_visible = true
	event._layout_video_frame()
	var after_center: Vector2 = event._avatar.position + event._avatar.size * 0.5
	_assert(before_center == after_center,
		"avatar sự kiện không được đổi vị trí khi video phát xong")
	_assert(event._ellipses.content_rect().has_point(event._center.get_rect().get_center()),
		"nội dung sự kiện phải được đặt bên trong elip lớn")
	screen.free()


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


func _test_stat_blinking() -> void:
	Game.start_game([
		{"id": "p1", "name": "Người chơi kiểm thử"},
	], 86420, 7)
	var player: Player = Game.players["p1"]

	# 1. Đói > 75
	player.hunger = 50
	player.thirst = 0
	player.life = Player.LIFE_MAX
	var vitals := VitalBars.new()
	add_child(vitals)
	vitals.setup(player)
	_assert(not vitals.is_processing(), "đói <= 75 không được bật process")
	_assert(not vitals._should_process(), "đói <= 75 không kích hoạt _should_process")

	player.hunger = 76
	vitals.refresh()
	_assert(vitals.is_processing(), "đói > 75 phải kích hoạt process để nháy viền")
	_assert(vitals._should_process(), "đói > 75 phải thỏa mãn _should_process")

	vitals._process(VitalBars.EASE_SECONDS + 0.1)
	_assert(vitals.is_processing(), "đói vẫn > 75 sau khi trôi xong vẫn phải tiếp tục nháy")

	player.hunger = 70
	vitals.refresh()
	vitals._process(VitalBars.EASE_SECONDS + 0.1)
	_assert(not vitals.is_processing(), "đói <= 75 và trôi xong phải tắt process")
	_assert(not vitals._should_process(), "đói <= 75 không còn thỏa mãn _should_process")

	# 2. Khát > 75
	player.thirst = 80
	vitals.refresh()
	_assert(vitals.is_processing(), "khát > 75 phải kích hoạt process để nháy viền")
	_assert(vitals._should_process(), "khát > 75 phải thỏa mãn _should_process")

	player.thirst = 75
	vitals.refresh()
	vitals._process(VitalBars.EASE_SECONDS + 0.1)
	_assert(not vitals.is_processing(), "khát <= 75 và trôi xong phải tắt process")

	# 3. Mất tim trong 3s
	player.life = 200
	vitals.refresh()
	_assert(vitals._heart_blink_timer == VitalBars.HEART_BLINK_DURATION,
		"mất tim phải kích hoạt timer đúng 3 giây")
	_assert(vitals.is_processing(), "mất tim phải bật process")

	vitals._process(1.5)
	_assert(is_equal_approx(vitals._heart_blink_timer, 1.5), "sau 1.5s timer phải còn đúng 1.5s")
	_assert(vitals.is_processing(), "trong 3s mất tim process vẫn phải chạy")

	vitals._process(1.6)
	_assert(vitals._heart_blink_timer == 0.0, "hết 3s timer phải về 0")
	_assert(not vitals.is_processing(), "hết 3s nháy tim process phải tắt")
	vitals.free()

	# 4. Uy tín < 25
	player.reputation = 50
	var wallet := WalletRow.new()
	add_child(wallet)
	wallet.setup(player)
	_assert(not wallet.is_processing(), "uy tín >= 25 không được bật process")

	player.reputation = 20
	wallet.refresh()
	_assert(wallet.is_processing(), "uy tín < 25 phải bật process để nháy viền")
	_assert(wallet._should_process(), "uy tín < 25 phải thỏa mãn _should_process")

	player.reputation = 30
	wallet.refresh()
	wallet._process(0.016)
	_assert(not wallet.is_processing(), "uy tín >= 25 phải tắt nháy và tắt process")
	_assert(not wallet._should_process(), "uy tín >= 25 không còn thỏa mãn _should_process")
	wallet.free()


func _test_cart_badge() -> void:
	var food := PhoneFood.new()
	add_child(food)
	food.cart = {}

	# 1. Giỏ hàng trống
	var tabs_empty: HBoxContainer = food._tabs()
	var cart_btn_empty := tabs_empty.get_child(1) as Button
	_assert(cart_btn_empty != null and cart_btn_empty.text == "Giỏ hàng",
		"giỏ hàng trống phải hiện chữ 'Giỏ hàng'")
	_assert(cart_btn_empty.find_child("CartCountBadge", true, false) == null,
		"giỏ hàng trống không được có badge")
	tabs_empty.free()

	# 2. Giỏ có 1 món
	food.cart = {"dish_1": 1}
	var tabs_one: HBoxContainer = food._tabs()
	var cart_btn_one := tabs_one.get_child(1) as Button
	_assert(cart_btn_one != null and cart_btn_one.text == "",
		"khi có badge button.text phải để rỗng")
	var badge_one := cart_btn_one.find_child("CartCountBadge", true, false) as Label
	_assert(badge_one != null and badge_one.text == "1",
		"giỏ có 1 món phải có badge hiển thị 1")
	var style_one := badge_one.get_theme_stylebox("normal") as StyleBoxFlat
	_assert(style_one != null and style_one.bg_color == Color("#e0574f"),
		"badge giỏ hàng phải có nền đỏ #e0574f")
	tabs_one.free()

	# 3. Giỏ có nhiều món
	food.cart = {"dish_1": 2, "dish_2": 3}
	var tabs_multi: HBoxContainer = food._tabs()
	var cart_btn_multi := tabs_multi.get_child(1) as Button
	var badge_multi := cart_btn_multi.find_child("CartCountBadge", true, false) as Label
	_assert(badge_multi != null and badge_multi.text == "5",
		"badge phải hiển thị tổng số lượng 5")
	tabs_multi.free()
	food.free()


func _test_tea_stall_order_mechanics() -> void:
	Cos.seeding_on = false
	Game.start_game([
		{"id": "clerk", "name": "Người Đứng Quầy"},
		{"id": "buyer1", "name": "Người Mua 1"},
		{"id": "buyer2", "name": "Người Mua 2"},
	], 20260817, 11)

	var clerk: Player = Game.players["clerk"]
	var buyer1: Player = Game.players["buyer1"]
	var buyer2: Player = Game.players["buyer2"]

	clerk.job = TeaStallEvent.JOB
	clerk.work_state = {
		TeaStallEvent.KEY_SHIFT: 2, # chính thức
		TeaStallEvent.KEY_CONTRACT: 10,
		TeaStallEvent.KEY_SERVED: 0,
		TeaStallEvent.KEY_EARNED: 0,
		TeaStallEvent.KEY_PEAKED: false,
		TeaStallEvent.KEY_PERFECT: true,
		TeaStallEvent.KEY_EXTENDED: false,
		TeaStallEvent.KEY_OFFER: false,
	}

	buyer1.money = 100
	buyer2.money = 100

	# 1. Đặt đơn từ 2 người chơi khác nhau
	var intent1 := TurnIntent.wait_turn()
	intent1.orders.append({"kind": Game.ORDER_BUY, "id": "tea:tra_da", "qty": 2})

	var intent2 := TurnIntent.wait_turn()
	intent2.orders.append({"kind": Game.ORDER_BUY, "id": "tea:tra_chanh", "qty": 1})

	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"buyer1": intent1.to_dict(), "buyer2": intent2.to_dict()})
	Game.begin_next_round()

	var orders: Array = Game.tea_stall_order_queue("clerk")
	_assert(orders.size() == 2, "Người đứng quầy phải nhận đủ 2 đơn từ người chơi khác, nhận được: %d" % orders.size())
	_assert(orders[0].get("buyer", "") == "buyer1" or orders[1].get("buyer", "") == "buyer1", "Đơn phải có buyer1")
	_assert(orders[0].get("buyer", "") == "buyer2" or orders[1].get("buyer", "") == "buyer2", "Đơn phải có buyer2")

	# 2. Phục vụ đơn và settle
	var report := {
		"served": {
			orders[0].get("id", ""): orders[0].get("drink", ""),
			orders[1].get("id", ""): orders[1].get("drink", ""),
		},
		"left": 0,
	}
	Lobby.apply_shift("clerk", report)
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({})
	Game.begin_next_round()

	# 3. Lượt sau không ai đặt đơn -> Hệ thống phải tự sinh đơn NPC
	var npc_orders_list: Array = Game.tea_stall_order_queue("clerk")
	_assert(not npc_orders_list.is_empty(), "Khi không có người chơi đặt, hệ thống phải tự tạo đơn cho người đứng quầy")
	for npc_ord: Dictionary in npc_orders_list:
		_assert(npc_ord.get("buyer", "").is_empty(), "Đơn do hệ thống tự tạo không có buyer là người chơi")
		_assert(not Cos.order_has_error(npc_ord), "Đơn do hệ thống tự tạo KHÔNG được bị COS làm sai")
		_assert(npc_ord.get("paid", 0) == npc_ord.get("price", 0), "Đơn hệ thống giá niêm yết và số tiền ghi nhận phải bằng nhau")

	# 4. Kiểm tra đơn do hệ thống tự tạo kể cả khi nhân viên nhiễm COS cũng không bị COS can thiệp
	Cos.infect(clerk, 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var cos_clerk_npc_orders := TeaStallEvent.npc_orders(clerk, rng)
	for ord: Dictionary in cos_clerk_npc_orders:
		_assert(not Cos.order_has_error(ord), "Đơn hệ thống npc_orders không bao giờ bị COS can thiệp kể cả khi nhân viên nhiễm")
		_assert(ord.get("paid", 0) == ord.get("price", 0), "Đơn hệ thống phải giữ nguyên giá gốc")


func _test_fastfood_no_auto_finish_in_planning() -> void:
	var fast_work := FastfoodWork.new()
	add_child(fast_work)
	var staff := Player.create("fast_tester", "Tester", FastfoodEvent.JOB, Vector2i.ZERO)
	var orders := [
		{"id": "f_1", "customer": "Khách 1", "items": ["burger"], "total": 15, "paid": 15},
	]
	fast_work.begin(staff, orders)
	var reported_emitted := false
	fast_work.shift_reported.connect(func(_r: Dictionary) -> void: reported_emitted = true)

	# Đóng gói và giao đơn
	fast_work.packed = ["burger"]
	fast_work._on_parcel_dropped("f_1")

	# Trong planning phase (overtime = false), hoàn thành hết đơn không được tự động finish/chốt lượt
	_assert(fast_work.is_done(), "Đơn đã giao xong thì is_done() phải là true")
	_assert(not fast_work.reported, "Trong lượt ra quyết định, giao xong đơn không được tự động reported = true")
	_assert(not reported_emitted, "Trong lượt ra quyết định, giao xong đơn không được tự động bắn signal shift_reported")

	# Khi sang overtime (start_overtime), nếu is_done() = true thì hệ thống tự động finish luôn
	fast_work.start_overtime()
	_assert(fast_work.reported, "Khi hết giờ chuyển sang overtime mà đã làm xong đơn thì hệ thống phải tự động finish")
	_assert(reported_emitted, "Khi hết giờ chuyển sang overtime mà đã làm xong đơn thì phải bắn shift_reported")

	fast_work.queue_free()


func _test_tea_stall_no_auto_finish_in_planning() -> void:
	var tea_work := TeaStallWork.new()
	add_child(tea_work)
	var staff := Player.create("tea_tester", "Tester", TeaStallEvent.JOB, Vector2i.ZERO)
	var orders := [
		{"id": "t_1", "customer": "Khách 1", "drink": "tra_da", "qty": 1, "price": 5, "paid": 5},
	]
	tea_work.begin(staff, orders)
	var reported_emitted := false
	tea_work.shift_reported.connect(func(_r: Dictionary) -> void: reported_emitted = true)

	# Pha nước và giao đơn
	tea_work.served["t_1"] = "tra_da"

	# Trong planning phase (overtime = false), hoàn thành hết đơn không được tự động finish/chốt lượt
	_assert(tea_work.is_done(), "Đơn đã giao xong thì is_done() phải là true")
	_assert(not tea_work.reported, "Trong lượt ra quyết định, giao xong đơn không được tự động reported = true")
	_assert(not reported_emitted, "Trong lượt ra quyết định, giao xong đơn không được tự động bắn signal shift_reported")

	# Khi sang overtime (start_overtime), nếu is_done() = true thì hệ thống tự động finish luôn
	tea_work.start_overtime()
	_assert(tea_work.reported, "Khi hết giờ chuyển sang overtime mà đã làm xong đơn thì hệ thống phải tự động finish")
	_assert(reported_emitted, "Khi hết giờ chuyển sang overtime mà đã làm xong đơn thì phải bắn shift_reported")

	tea_work.queue_free()


func _test_spread_cos_deterministic_and_guaranteed() -> void:
	Cos.seeding_on = true
	var p1 := Player.create("p1", "Player 1", Player.NO_JOB, Vector2i.ZERO)
	var p2 := Player.create("p2", "Player 2", Player.NO_JOB, Vector2i.ZERO)
	var players_dict := {"p1": p1, "p2": p2}
	var living_ids := ["p1", "p2"]
	var test_seed := 123456

	# 1. Tính toán target_round kỳ vọng từ test_seed
	var rng_round := RandomNumberGenerator.new()
	var h: int = hash("%d:cos:seed_round" % test_seed)
	h = (h ^ (h >> 30)) * -4658895280553007687
	h = (h ^ (h >> 27)) * -7723592293117605633
	h = h ^ (h >> 31)
	rng_round.seed = h
	rng_round.randi()
	var expected_target_round := rng_round.randi_range(5, 15)

	# 2. Trước target_round: không được ai bị nhiễm
	for r in range(1, expected_target_round):
		LifeRentSystem.spread_cos(living_ids, players_dict, r, test_seed)
		_assert(not Cos.infected(p1) and not Cos.infected(p2),
			"Trước target_round (%d), không ai được bị nhiễm COS (lượt %d)" % [expected_target_round, r])

	# 3. Tại đúng target_round: chắc chắn 1 người bị nhiễm
	LifeRentSystem.spread_cos(living_ids, players_dict, expected_target_round, test_seed)
	var infected_count := (1 if Cos.infected(p1) else 0) + (1 if Cos.infected(p2) else 0)
	_assert(infected_count == 1,
		"Tại target_round (%d), phải có đúng 1 người bị nhiễm COS" % expected_target_round)

	# 4. Các lượt sau target_round (ví dụ tới lượt 41): không được gieo thêm
	for r in range(expected_target_round + 1, 42):
		LifeRentSystem.spread_cos(living_ids, players_dict, r, test_seed)
		var current_infected := (1 if Cos.infected(p1) else 0) + (1 if Cos.infected(p2) else 0)
		_assert(current_infected == 1,
			"Các lượt sau target_round không được gieo thêm COS cho người thứ 2 (lượt %d)" % r)

	# 5. Kiểm thử fallback: nếu một ván bị bỏ lỡ đến lượt 20 mới chạy spread_cos lần đầu (khi chưa ai nhiễm)
	Cos.cleanse(p1)
	Cos.cleanse(p2)
	LifeRentSystem.spread_cos(living_ids, players_dict, 20, test_seed)
	_assert(Cos.infected(p1) or Cos.infected(p2),
		"Khi round_number > target_round mà chưa ai nhiễm thì spread_cos vẫn phải gieo ngay cho 1 người")

	Cos.cleanse(p1)
	Cos.cleanse(p2)


func _test_reputation_below_zero_elimination() -> void:
	var p := Player.create("rep_tester", "Rep Tester", Player.NO_JOB, Vector2i.ZERO)
	p.reputation = 50

	# 1. Trừ điểm nhưng chưa xuống dưới 0 (còn 10 điểm) -> vẫn sống
	p.change_reputation(-40)
	_assert(p.reputation == 10, "50 - 40 phải bằng 10 uy tín")
	_assert(p.is_playing() and not p.is_dead(), "Uy tín = 10 thì người chơi vẫn đang chơi")

	# 2. Trừ điểm về đúng 0 -> BẰNG 0 THÌ CHƯA BỊ LOẠI
	p.change_reputation(-10)
	_assert(p.reputation == 0, "10 - 10 phải bằng 0 uy tín")
	_assert(not p.is_dead(), "Uy tín BẰNG 0 thì is_dead() phải trả về false")
	_assert(p.is_playing(), "Uy tín BẰNG 0 thì is_playing() phải trả về true (chưa bị loại)")

	# 3. Trừ điểm xuống DƯỚI 0 (ví dụ -1) -> BỊ LOẠI
	p.change_reputation(-1)
	_assert(p.reputation == -1, "0 - 1 phải bằng -1 uy tín")
	_assert(p.is_dead(), "Uy tín DƯỚI 0 (-1) thì is_dead() phải trả về true")
	_assert(not p.is_playing(), "Uy tín DƯỚI 0 (-1) thì is_playing() phải trả về false (đã bị loại)")

	# 4. Kiểm thử qua LifeRentSystem.settle_life
	var players_dict := {"rep_tester": p}
	var living_order := ["rep_tester"]
	var notices := {}
	var eliminated_called := false
	var mock_eliminate := func(pid: String) -> void:
		if pid == "rep_tester":
			eliminated_called = true
			p.eliminate()

	LifeRentSystem.settle_life(living_order, players_dict, func(_a: Player) -> bool: return false,
		mock_eliminate, notices)
	_assert(eliminated_called, "LifeRentSystem.settle_life phải gọi hàm loại bỏ khi uy tín < 0")
	_assert(p.life <= 0, "Sau khi eliminate, p.life phải <= 0")


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error("REQUESTED CHANGE TEST FAILED: %s" % message)


func _free_controls(controls: Array) -> void:
	for control: Control in controls:
		control.free()
