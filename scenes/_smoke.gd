extends Node

## Kiểm tra vòng lặp lượt: đọc trạng thái, kiểm tra hành động, chốt quyết định
## mà không đụng thế giới, rồi thực thi đồng loạt.

func _ready() -> void:
	Game.start_game([
		{"id": "p1", "name": "An"},
		{"id": "p2", "name": "Bình"},
		{"id": "p3", "name": "Chi"},
		{"id": "p4", "name": "Dũng"},
	], 20260802)

	var an: Player = Game.players["p1"]
	var binh: Player = Game.players["p2"]

	print("=== BƯỚC 1: ĐỌC TRẠNG THÁI ===")
	var snapshot := Game.world_snapshot()
	print("  vòng=%d giai đoạn=%d %s (đã chơi %s)"
		% [snapshot["round"], snapshot["phase"], snapshot["time"], snapshot["elapsed"]])
	assert(snapshot["time"].ends_with("/%d · 07:00" % WorldState.YEAR),
		"Ván phải mở màn vào một ngày của năm %d" % WorldState.YEAR)
	print("  người chơi=%d công trình=%d sự kiện=%d ô có người=%d hoà bình=%s" % [
		snapshot["players"].size(), snapshot["buildings"].size(),
		snapshot["events"].size(), snapshot["occupied_tiles"].size(), snapshot["peaceful"],
	])
	assert(snapshot["players"].size() == 4)
	assert(snapshot["buildings"].size() == Game.catalog.building_order.size(),
		"Mọi công trình trong danh mục đều phải có mặt trên bản đồ")
	assert(snapshot["events"].is_empty(), "Đầu ván chưa được có sự kiện nào")

	print("\n=== BƯỚC 2 & 3: CHỈ THẤY Ô ĐANG ĐỨNG ===")
	print(Game.narrate("p1"))
	var view := Game.observe("p1")
	for forbidden: String in ["board", "tiles", "all_players", "map"]:
		assert(not view.has(forbidden), "observe() lộ dữ liệu %s" % forbidden)
	print("  An mới biết %d/%d ô" % [an.discovered.size(), Game.board.size * Game.board.size])

	print("\n=== ẢNH VÀ LỜI DẪN CỦA MỖI Ô PHẢI ĐI THÀNH CẶP ===")
	# Dựng bảng tra ngược từ lời dẫn sang tấm tranh mà nó tả, rồi soi mọi ô trên
	# bản đồ xem có ô nào ghép nhầm tranh với lời không.
	var art_of := {}
	for scenery_id: String in Game.catalog.scenery_order:
		for variant: Dictionary in Game.catalog.scenery.get(scenery_id, {}).get("variants", []):
			art_of[variant.get("description", "")] = variant.get("image", "")
	var empty_lines: Array = Game.catalog.scenery.get(Catalog.EMPTY_ID, {}).get("lines", [])
	assert(not empty_lines.is_empty(), "Ô trống phải có sẵn danh sách lời dẫn")
	var checked := 0
	var empty_tiles := 0
	for y in Game.board.size:
		for x in Game.board.size:
			var tile := Game.board.tile_at(Vector2i(x, y))
			if tile.is_building():
				assert(not tile.image_path.is_empty(),
					"%s chưa có ảnh riêng" % tile.display_name)
				assert(ResourceLoader.exists(tile.image_path),
					"Không tìm thấy ảnh %s" % tile.image_path)
				assert(Game.catalog.building_icon(tile.building_id()) != null,
					"%s chưa có biểu tượng" % tile.display_name)
			elif tile.is_empty_place():
				# Ô trống thì không tranh, không biểu tượng, chỉ còn lời dẫn.
				assert(empty_lines.has(tile.description),
					"Lời dẫn của ô trống %s không nằm trong danh sách" % tile.coord)
				assert(tile.image_path.is_empty(), "Ô trống %s không được có tranh" % tile.coord)
				assert(Game.catalog.scenery_icon(tile.scenery_id) == null,
					"Ô trống %s không được có biểu tượng" % tile.coord)
				empty_tiles += 1
			else:
				assert(art_of.has(tile.description),
					"Lời dẫn của ô %s không thuộc bộ biến thể nào" % tile.coord)
				assert(art_of[tile.description] == tile.image_path,
					"Ô %s ghép lời dẫn với tấm tranh khác" % tile.coord)
			checked += 1
	print("  soi %d ô: ảnh nào lời dẫn nấy, %d công trình đủ tranh và biểu tượng, %d ô trống"
		% [checked, Game.board.building_ids().size(), empty_tiles])
	assert(empty_tiles > 0, "Bản đồ phải có ô trống xen giữa các khung cảnh")

	print("\n=== BẢN ĐỒ NHỎ NHẤT VẪN CHỨA ĐỦ CÔNG TRÌNH ===")
	var tiny := Board.custom(Board.MIN_SIZE, 7, Game.catalog)
	print("  bản đồ %dx%d đặt được %d/%d công trình" % [
		tiny.size, tiny.size, tiny.building_ids().size(), Game.catalog.building_order.size(),
	])
	assert(tiny.building_ids().size() == Game.catalog.building_order.size(),
		"Bản đồ nhỏ nhất phải đặt đủ mọi công trình")

	print("\n=== MỖI HÀNH ĐỘNG MỘT MÃ RIÊNG ===")
	# action_label() và action_icon() dò khắp mọi công trình rồi lấy mã trùng đầu
	# tiên, nên hai công trình dùng chung một mã sẽ lặng lẽ hiện nhầm nhãn.
	var owner_of := {}
	for building_id: String in Game.catalog.building_order:
		for action: Dictionary in Game.catalog.building_actions(building_id):
			var action_id: String = action.get("id", "")
			assert(not owner_of.has(action_id), "Mã hành động %s dùng ở cả %s lẫn %s"
				% [action_id, owner_of.get(action_id, ""), building_id])
			owner_of[action_id] = building_id
	print("  %d hành động trên %d công trình, không mã nào trùng"
		% [owner_of.size(), Game.catalog.building_order.size()])

	print("\n=== BƯỚC 5: HÀNH ĐỘNG KHÔNG HỢP LỆ BỊ TỪ CHỐI ===")
	# Đẩy An về góc trên bên trái để đứng sát hai cạnh bản đồ.
	Game.board.tile_at(an.coord).remove_occupant("p1")
	an.coord = Vector2i(0, 0)
	Game.board.tile_at(an.coord).add_occupant("p1")

	var bad_move := Game.validate("p1", TurnIntent.move_along([Vector2i(0, -1)]))
	print("  lộ trình mang toạ độ không có thật -> %s | %s" % [bad_move["ok"], bad_move["reason"]])
	assert(not bad_move["ok"], "Toạ độ phải luôn ở dạng chuẩn, cuộn rồi mới gửi đi")

	var jump := Game.validate("p1", TurnIntent.move_along([Vector2i(3, 3)]))
	print("  nhảy tới ô không liền kề -> %s | %s" % [jump["ok"], jump["reason"]])
	assert(not jump["ok"])

	var backtrack := Game.validate("p1", TurnIntent.move_along(
		[Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 0)]))
	print("  đi lại ô đã qua -> %s | %s" % [backtrack["ok"], backtrack["reason"]])
	assert(not backtrack["ok"])

	var two_tiles := Game.validate("p1", TurnIntent.move_along([Vector2i(1, 0), Vector2i(2, 0)]))
	print("  đi 2 ô liền kề -> %s" % two_tiles["ok"])
	assert(two_tiles["ok"])

	# Đôi chân chỉ đi được hai ô mỗi lượt; xa hơn thì phải bỏ tiền gọi xe.
	var far: Array[Vector2i] = [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0),
		Vector2i(4, 0), Vector2i(5, 0)]
	var long_walk := Game.validate("p1", TurnIntent.move_along(far))
	print("  đi bộ 5 ô (chân đi được %d) -> %s | %s"
		% [an.walk_limit(), long_walk["ok"], long_walk["reason"]])
	assert(not long_walk["ok"], "Đi bộ quá sức đôi chân thì phải bị từ chối")
	an.money = Game.ride_fare(far.size())
	print("  gọi xe đi đúng 5 ô ấy, ví %d $ -> %s"
		% [an.money, Game.validate("p1", TurnIntent.ride_along(far))["ok"]])
	assert(Game.validate("p1", TurnIntent.ride_along(far))["ok"],
		"Chuyến xe thì đi bao xa cũng được, miễn đủ tiền")
	an.money = 0
	assert(not Game.validate("p1", TurnIntent.ride_along(far))["ok"],
		"Hết tiền thì chuyến xe cũng hết đường")
	an.money = Player.SUBSIDY

	var bad_action := Game.validate("p1", TurnIntent.interact("publish_news"))
	print("  tương tác khi không có công trình -> %s | %s" % [bad_action["ok"], bad_action["reason"]])
	assert(not bad_action["ok"])

	# Đưa Bình tới tòa soạn để thử điều kiện nghề nghiệp.
	var newsroom_coord := Game.board.coord_of_building("newsroom")
	Game.board.tile_at(binh.coord).remove_occupant("p2")
	binh.coord = newsroom_coord
	Game.board.tile_at(newsroom_coord).add_occupant("p2")
	binh.job = "teacher"
	var wrong_job := Game.validate("p2", TurnIntent.interact("publish_news"))
	print("  giáo viên xuất bản tin của tòa soạn -> %s | %s" % [wrong_job["ok"], wrong_job["reason"]])
	assert(not wrong_job["ok"])
	binh.job = "journalist"
	var right_job := Game.validate("p2", TurnIntent.interact("publish_news"))
	print("  nhà báo làm việc đó -> %s" % right_job["ok"])
	assert(right_job["ok"])

	print("\n=== BƯỚC 5: CHỐT QUYẾT ĐỊNH KHÔNG ĐỔI THẾ GIỚI ===")
	var an_before := an.coord
	assert(Game.record_intent("p1",
		TurnIntent.move_along([Vector2i(1, 0), Vector2i(2, 0)]))["ok"])
	assert(Game.record_intent("p2", TurnIntent.interact("publish_news"))["ok"])
	print("  đã chốt %d/%d người, An vẫn ở %s"
		% [Game.confirmed.size(), Game.player_order.size(), an.coord])
	assert(an.coord == an_before, "Chốt quyết định mà vị trí đã đổi")

	var again := Game.record_intent("p1", TurnIntent.move_along([Vector2i(0, 1)]))
	print("  đổi quyết định sau khi chốt -> %s | %s" % [again["ok"], again["reason"]])
	assert(not again["ok"], "Đã chốt thì không được đổi")

	print("\n=== BƯỚC 6: AI CHƯA CHỐT THÌ ĐỨNG YÊN ===")
	var full := Game.collect_intents()
	print("  gom đủ %d quyết định cho %d người" % [full.size(), Game.player_order.size()])
	assert(full.size() == Game.player_order.size())
	assert(full["p3"]["kind"] == TurnIntent.Kind.WAIT, "Chi chưa chốt, phải mặc định đứng yên")

	print("\n=== BƯỚC 6: THỰC THI ĐỒNG LOẠT ===")
	var chi_before: Vector2i = Game.players["p3"].coord
	var results := Game.execute_round(full)
	for result: Dictionary in results:
		print("  [%s] %s" % ["ok" if result["ok"] else "hỏng", result["text"]])
	assert(an.coord == an_before + Vector2i(2, 0), "An phải đi hết hai ô đã chọn")
	assert(an.has_discovered(an_before + Vector2i(1, 0)), "Ô đi ngang qua cũng phải được khám phá")
	assert(Game.players["p3"].coord == chi_before, "Chi đứng yên nên không được dịch chuyển")
	assert(not Game.board.tile_at(an_before).occupants.has("p1"), "Ô cũ còn giữ An")
	assert(Game.board.tile_at(an.coord).occupants.has("p1"), "Ô mới không ghi nhận An")

	print("\n=== ĐÓI VÀ KHÁT TĂNG THEO SỐ Ô ĐI QUA ===")
	print("  An đi 2 ô -> đói %d/%d, khát %d/%d"
		% [an.hunger, Player.VITAL_MAX, an.thirst, Player.VITAL_MAX])
	assert(an.hunger >= 2 * Player.WALK_COST_MIN and an.hunger <= 2 * Player.WALK_COST_MAX,
		"Hai ô đi bộ phải tốn từ %d tới %d điểm"
			% [2 * Player.WALK_COST_MIN, 2 * Player.WALK_COST_MAX])
	assert(an.thirst == an.hunger, "Đi bộ tính cùng một khoản cho cả hai thanh")
	assert(Game.players["p3"].hunger == 0, "Chi đứng yên nên không tốn gì")
	var an_view: Dictionary = Game.observe("p1")["self"]
	assert(an_view["hunger"] == an.hunger and an_view["thirst"] == an.thirst,
		"observe() phải nêu cả hai thanh")
	assert(an_view["vital_max"] == Player.VITAL_MAX)
	# Nghề của chính mình thì mình được biết; nghề của người khác thì không.
	assert(an_view["job"] == Player.NO_JOB, "Ai cũng vào ván khi chưa có việc làm")
	for person: Dictionary in Game.observe("p1")["people"]:
		assert(not person.has("job"), "Nghề của người khác chưa được công bố")

	print("\n=== TIỀN TRỢ CẤP VÀ UY TÍN CÔNG DÂN ===")
	print("  An vào ván với %d $ và %d điểm uy tín" % [an.money, an.reputation])
	assert(an.money == Player.SUBSIDY, "Lượt 1 phải có sẵn tiền trợ cấp")
	assert(an.reputation == Player.START_REPUTATION)
	assert(an_view["money"] == Player.SUBSIDY and an_view["reputation"] == an.reputation)
	assert(Game.is_subsidy_round(1) and Game.is_subsidy_round(6) and Game.is_subsidy_round(11),
		"Trợ cấp phải rơi vào các lượt 1, 6, 11")
	assert(not Game.is_subsidy_round(2) and not Game.is_subsidy_round(5))

	print("\n=== THANH ĐÓI KHÔNG XUỐNG DƯỚI MỨC KHÁT ===")
	# Đặt mốc cố định để phần này không phụ thuộc quãng đường vừa đi tốn bao nhiêu.
	an.set_thirst(40)
	an.set_hunger(40)
	an.relieve_hunger(15)
	print("  ăn no khi đang khát 40 -> đói %d, khát %d" % [an.hunger, an.thirst])
	assert(an.hunger == 40, "Chưa uống thì đói không hạ xuống dưới mức khát")
	an.relieve_thirst(10)
	print("  uống bớt 10 -> đói %d, khát %d" % [an.hunger, an.thirst])
	assert(an.thirst == 30 and an.hunger == 40, "Hạ khát không tự hạ đói")
	an.relieve_hunger(25)
	print("  ăn tiếp -> đói %d, khát %d" % [an.hunger, an.thirst])
	assert(an.hunger == 30, "Sàn mới của đói là mức khát vừa hạ")

	print("\n=== HAI THANH DỪNG Ở %d ĐIỂM ===" % Player.VITAL_MAX)
	an.add_travel_cost(Player.VITAL_MAX * 2)
	print("  đi thật xa -> đói %d, khát %d, kiệt sức=%s"
		% [an.hunger, an.thirst, an.is_starving()])
	assert(an.hunger == Player.VITAL_MAX and an.thirst == Player.VITAL_MAX)
	assert(an.is_starving() and an.is_parched())
	an.set_thirst(0)
	an.set_hunger(3)
	print("  uống cạn khát rồi ăn -> đói %d, khát %d" % [an.hunger, an.thirst])
	assert(an.thirst == 0 and an.hunger == 3, "Hết khát thì đói mới hạ được sâu")

	print("\n=== GIAI ĐOẠN THỰC THI KÉO DÀI THEO HOẠT ẢNH ===")
	print("  đường dài nhất 2 ô -> thực thi %.2fs, giai đoạn=%s"
		% [Game.execution_seconds,
		"suy nghĩ" if Game.phase == Game.Phase.PLANNING else "thực thi"])
	assert(Game.phase == Game.Phase.EXECUTING, "Chưa chạy xong hoạt ảnh thì chưa mở lượt mới")
	assert(is_equal_approx(Game.execution_seconds,
		Game.MOVE_STEP_SECONDS * 2.0 + Game.EXECUTION_TAIL_SECONDS))
	assert(Game.round_number == 1, "Số vòng chỉ tăng khi lượt mới thật sự mở")

	var date_before := Game.world.timestamp
	Game.begin_next_round()
	print("\n=== SAU THỰC THI: LƯỢT MỚI ===")
	print("  vòng %d, %s, đã chốt %d người"
		% [Game.round_number, Game.world.time_text(), Game.confirmed.size()])
	assert(Game.round_number == 2)
	var days_passed := (Game.world.timestamp - date_before) / WorldState.SECONDS_PER_DAY
	print("  lịch nhảy %d ngày" % days_passed)
	assert(days_passed >= WorldState.MIN_DAY_STEP and days_passed <= WorldState.MAX_DAY_STEP,
		"Mỗi lượt phải trôi qua từ %d tới %d ngày"
			% [WorldState.MIN_DAY_STEP, WorldState.MAX_DAY_STEP])
	assert(Game.confirmed.is_empty(), "Lượt mới phải xoá hết quyết định cũ")
	assert(Game.drafts.is_empty(), "Lượt mới phải xoá hết bản nháp cũ")
	assert(Game.phase == Game.Phase.PLANNING)

	print("\n=== ĐIỆN THOẠI: PIN HAO DẦN, SÓNG THEO HỆ THỐNG MẠNG ===")
	var battery_before: int = an.phone.battery
	Game.execute_round(Game.collect_intents())
	Game.begin_next_round()
	print("  qua một lượt: pin %d -> %d" % [battery_before, an.phone.battery])
	assert(an.phone.battery == battery_before - Phone.BATTERY_PER_ROUND,
		"Mỗi lượt trôi qua phải hao đúng %d%% pin" % Phone.BATTERY_PER_ROUND)
	assert(Game.world.signal_bars() == WorldState.MAX_SIGNAL_BARS,
		"Mạng thành phố đang bình thường thì phải đủ vạch sóng")
	Game.world.city_systems["network"] = "trục trặc"
	print("  mạng thành phố trục trặc -> %d vạch sóng" % Game.world.signal_bars())
	assert(Game.world.signal_bars() < WorldState.MAX_SIGNAL_BARS,
		"Mạng trục trặc thì sóng phải yếu đi")
	Game.world.city_systems["network"] = WorldState.SYSTEM_NORMAL

	print("\n=== ĐI CÙNG LÚC VÀO MỘT Ô ===")
	# Đặt An và Chi cạnh nhau rồi cho cả hai cùng bước vào ô ở giữa.
	var meeting := Vector2i(5, 5)
	_teleport("p1", meeting + Vector2i(-1, 0))
	_teleport("p3", meeting + Vector2i(1, 0))
	assert(Game.record_intent("p1", TurnIntent.move_along([meeting]))["ok"])
	assert(Game.record_intent("p3", TurnIntent.move_along([meeting]))["ok"])
	Game.execute_round(Game.collect_intents())
	var here := Game.board.tile_at(meeting)
	print("  ô %s giờ có: %s" % [meeting, here.occupants])
	assert(here.occupants.has("p1") and here.occupants.has("p3"), "Hai người phải cùng tới nơi")
	Game.begin_next_round()

	print("\n=== HẾT GIỜ THÌ DÙNG LUÔN ĐƯỜNG ĐANG CHỌN DÙ CHƯA XÁC NHẬN ===")
	_teleport("p1", Vector2i(8, 8))
	var draft_target := Vector2i(8, 9)
	Game.record_draft("p1", TurnIntent.move_along([draft_target]))
	print("  An chọn ô %s nhưng không bấm xác nhận, đã chốt=%s"
		% [draft_target, Game.has_confirmed("p1")])
	assert(not Game.has_confirmed("p1"), "Chọn đường thôi thì chưa phải là chốt lượt")
	Game.execute_round(Game.collect_intents())
	print("  sau thực thi An ở %s" % Game.players["p1"].coord)
	assert(Game.players["p1"].coord == draft_target, "Đường đang chọn phải được thực thi")
	Game.begin_next_round()

	print("\n=== ĐI BỘ TỐN NGẪU NHIÊN NHƯNG MỌI MÁY RA CÙNG CON SỐ ===")
	var rng_a := RandomNumberGenerator.new()
	var rng_b := RandomNumberGenerator.new()
	rng_a.seed = hash("cùng một lượt")
	rng_b.seed = hash("cùng một lượt")
	var cost_a := Player.walk_cost(4, rng_a)
	var cost_b := Player.walk_cost(4, rng_b)
	print("  đi 4 ô: máy A tốn %d điểm, máy B tốn %d điểm" % [cost_a, cost_b])
	assert(cost_a == cost_b, "Cùng hạt giống thì phải tốn y hệt nhau")
	assert(cost_a >= 4 * Player.WALK_COST_MIN and cost_a <= 4 * Player.WALK_COST_MAX)

	print("\n=== HAI MÁY CÙNG QUYẾT ĐỊNH THÌ RA CÙNG KẾT QUẢ ===")
	var seed_value := 4242
	var intents := {
		"p1": TurnIntent.wait_turn().to_dict(),
		"p2": TurnIntent.wait_turn().to_dict(),
	}
	var first := _replay(seed_value, intents)
	var second := _replay(seed_value, intents)
	print("  máy A: %s" % [first])
	print("  máy B: %s" % [second])
	assert(first == second, "Cùng hạt giống và cùng quyết định phải ra cùng kết quả")

	_check_wrap()
	await _check_draw()
	await _check_phone()
	_check_newsroom()
	_check_sports()
	_check_school()
	_check_restaurant()
	_check_ride()
	_check_bag()
	_check_history()
	_check_feed()
	_check_inbox()

	print("\n=== HẾT GIỜ SUY NGHĨ THÌ TỰ CHỐT LƯỢT ===")
	Game.start_game([{"id": "1", "name": "Một"}, {"id": "2", "name": "Hai"}], 999)
	var where_before: Vector2i = Game.players["1"].coord
	var round_before := Game.round_number
	Lobby.in_match = true
	Lobby.planning_left = 0.3  # rút ngắn thay cho 50 giây thật
	print("  không ai bấm gì, chờ đồng hồ chạy hết...")
	assert(Lobby.is_authority(), "Chơi một mình thì chính mình phải là bên chốt lượt")
	await Game.round_executed
	await Game.round_started
	Lobby.in_match = false
	print("  tự sang vòng %d, người chơi vẫn ở %s"
		% [Game.round_number, Game.players["1"].coord])
	assert(Game.round_number == round_before + 1, "Hết giờ phải tự chốt lượt")
	assert(Game.players["1"].coord == where_before, "Không ai quyết thì mặc định đứng yên")
	assert(Lobby.planning_left == Lobby.PLANNING_SECONDS, "Lượt mới phải nạp lại đồng hồ")

	print("\nTẤT CẢ KIỂM TRA ĐỀU ĐẠT.")
	get_tree().quit()


## Chiếc điện thoại: thu phóng và kéo thả không bao giờ được đẩy máy ra ngoài
## màn hình. Đầu máy trôi ra là mất luôn thanh kéo, nút quay lại và hai nút thu
## phóng — mất chúng thì không còn cách nào đưa máy về.
func _check_phone() -> void:
	print("\n=== ĐIỆN THOẠI: PHÓNG CỠ NÀO CŨNG PHẢI NẰM TRỌN TRONG MÀN HÌNH ===")
	Game.start_game([{"id": "p1", "name": "An"}], 20260815, 15)
	# Khổ đúng bằng khung nhìn của ván.
	var screen := Control.new()
	add_child(screen)
	screen.size = Vector2(1600.0, 900.0)
	var phone := PhoneUI.new()
	screen.add_child(phone)
	phone.setup(Game.players["p1"])
	# Hàng vật dụng cao chừng này, PocketBar báo sang lúc vào ván.
	phone.set_bottom_clearance(320.0)
	phone.open()
	await get_tree().process_frame

	var ceiling := phone._max_zoom()
	print("  màn hình %s, máy %s: cỡ lớn nhất %.2f" % [screen.size, PhoneUI.PHONE_SIZE, ceiling])
	assert(ceiling > 1.0, "Phải phóng to được, không thì thu phóng để làm gì")
	assert(ceiling * PhoneUI.PHONE_SIZE.y <= screen.size.y + 0.01,
		"Cỡ lớn nhất mà cao hơn màn hình thì đầu máy trôi ra ngoài")

	for i in 10:
		phone.zoom_by(PhoneUI.ZOOM_STEP)
		await get_tree().process_frame
		assert(_phone_fits(phone, screen),
			"Cỡ %.2f đã đẩy máy ra ngoài màn hình" % phone._zoom)
	print("  phóng hết nấc: cỡ %.2f, máy nằm ở %s" % [phone._zoom, _phone_rect(phone)])
	assert(is_equal_approx(phone._zoom, ceiling), "Phóng hết nấc phải dừng ở cỡ lớn nhất")

	# Kéo máy ra hẳn ngoài mép trên bên phải: nó phải bị ghì lại trong màn hình.
	phone._place_visual(Vector2(1400.0, -200.0))
	await get_tree().process_frame
	print("  kéo ra ngoài mép trên bên phải -> máy nằm ở %s" % _phone_rect(phone))
	assert(_phone_fits(phone, screen), "Kéo ra ngoài mép mà máy vẫn ở ngoài")

	# Bấm đúp thanh đầu máy: về đúng góc cũ, cỡ cũ.
	phone.reset_placement()
	await get_tree().process_frame
	print("  đưa máy về góc -> cỡ %.2f, máy nằm ở %s" % [phone._zoom, _phone_rect(phone)])
	assert(is_equal_approx(phone._zoom, 1.0) and _phone_fits(phone, screen))
	assert(is_equal_approx(_phone_rect(phone).end.y, screen.size.y - 320.0),
		"Về góc thì đuôi máy phải nằm ngay trên hàng vật dụng")
	screen.queue_free()


## Khung máy nhìn thấy được trên màn hình.
func _phone_rect(phone: PhoneUI) -> Rect2:
	return Rect2(phone._visual_top_left(), PhoneUI.PHONE_SIZE * phone._zoom)


func _phone_fits(phone: PhoneUI, screen: Control) -> bool:
	var box := _phone_rect(phone)
	return box.position.x >= -0.01 and box.position.y >= -0.01 \
		and box.end.x <= screen.size.x + 0.01 and box.end.y <= screen.size.y + 0.01


## Bản đồ nối vòng: bước khỏi một cạnh là sang ngay cạnh đối diện.
func _check_wrap() -> void:
	print("\n=== BẢN ĐỒ NỐI VÒNG: KHÔNG CẠNH NÀO LÀ ĐƯỜNG CỤT ===")
	Game.start_game([{"id": "p1", "name": "An"}], 20260811, 15)
	var board := Game.board
	var last := board.size - 1

	# Bốn cặp ô hai bên bốn cạnh phải là hàng xóm của nhau.
	assert(board.is_adjacent(Vector2i(last, 3), Vector2i(0, 3)),
		"Ô ngoài cùng bên phải phải kề ô ngoài cùng bên trái của cùng hàng")
	assert(board.is_adjacent(Vector2i(0, 3), Vector2i(last, 3)))
	assert(board.is_adjacent(Vector2i(5, 0), Vector2i(5, last)),
		"Ô trên cùng phải kề ô dưới cùng của cùng cột")
	assert(board.is_adjacent(Vector2i(5, last), Vector2i(5, 0)))
	assert(not board.is_adjacent(Vector2i(0, 0), Vector2i(last, last)),
		"Hai ô chéo góc thì không kề nhau")

	print("  từ (%d, 3) đi Đông -> %s; từ (0, 3) đi Tây -> %s" % [last,
		board.step_from(Vector2i(last, 3), "dong"), board.step_from(Vector2i(0, 3), "tay")])
	assert(board.step_from(Vector2i(last, 3), "dong") == Vector2i(0, 3))
	assert(board.step_from(Vector2i(0, 3), "tay") == Vector2i(last, 3))
	assert(board.step_from(Vector2i(5, 0), "bac") == Vector2i(5, last))
	assert(board.step_from(Vector2i(5, last), "nam") == Vector2i(5, 0))
	assert(board.exits_from(Vector2i(0, 0)).size() == 4,
		"Đứng ở góc bản đồ vẫn phải đi được đủ bốn hướng")
	assert(Game.observe("p1")["exits"].size() == 4)

	print("\n=== BẢN ĐỒ NỐI VÒNG: ĐI XUYÊN CẠNH LÀ MỘT NƯỚC ĐI THẬT ===")
	_teleport("p1", Vector2i(last, 6))
	var across := TurnIntent.move_along([Vector2i(0, 6), Vector2i(1, 6)])
	var check := Game.validate("p1", across)
	print("  từ (%d, 6) đi sang (0, 6) rồi (1, 6) -> %s" % [last, check["ok"]])
	assert(check["ok"], "Bước qua mép phải sang mép trái phải là nước đi hợp lệ")
	Game.execute_round({"p1": across.to_dict()})
	var an: Player = Game.players["p1"]
	print("  đi xong An đứng ở %s" % an.coord)
	assert(an.coord == Vector2i(1, 6), "Đi vòng qua mép rồi thì phải tới đúng ô bên kia")

	print("\n=== BẢN ĐỒ NỐI VÒNG: ĐO ĐƯỜNG THÌ ĐO CẢ LỐI ĐI VÒNG ===")
	# Đường ngắn nhất từ cột cuối sang cột đầu là một bước, không phải cả bản đồ.
	print("  (%d, 0) -> (0, 0): lệch %s, xa %d ô" % [last,
		board.delta(Vector2i(last, 0), Vector2i(0, 0)),
		board.span(Vector2i(last, 0), Vector2i(0, 0))])
	assert(board.delta(Vector2i(last, 0), Vector2i(0, 0)) == Vector2i(1, 0))
	assert(board.span(Vector2i(last, 0), Vector2i(0, 0)) == 1)
	assert(board.span(Vector2i(0, 0), Vector2i(last, last)) == 1)
	assert(board.wrapped(Vector2i(-1, board.size)) == Vector2i(last, 0))

	# Công trình cũng phải giãn ra theo lối đo mới: hai cái nằm hai bên một cạnh
	# là dính nhau, dù toạ độ của chúng ở tận hai đầu bảng.
	var spots: Array[Vector2i] = []
	for building_id: String in board.building_ids():
		spots.append(board.coord_of_building(building_id))
	var closest := board.size
	for i in spots.size():
		for j in range(i + 1, spots.size()):
			closest = mini(closest, board.span(spots[i], spots[j]))
	print("  %d công trình, hai cái gần nhau nhất cách %d ô" % [spots.size(), closest])
	assert(closest >= 2, "Không công trình nào được dính vào công trình khác qua mép")


## Vẽ lộ trình bằng chuột trên bàn ô đã nối vòng.
##
## Bàn ô dựng ngay trong bài kiểm tra rồi bơm thẳng sự kiện chuột vào: chuyện cần
## soát nằm ở chỗ nét vẽ đi theo tay thế nào, không phải ở chỗ ai gọi hàm nào.
func _check_draw() -> void:
	print("\n=== VẼ LỘ TRÌNH: KÉO QUÁ MÉP THÌ NÉT VẼ VÒNG SANG BÊN KIA ===")
	Game.start_game([{"id": "p1", "name": "An"}], 20260813, 15)
	_teleport("p1", Vector2i(6, 1))

	var view := BoardView.new()
	add_child(view)
	view.setup(Game.board, Game.players["p1"])
	view.size = Vector2(600.0, 600.0)
	# Khổ ô vốn tính lúc vẽ, mà bàn ô trong bài kiểm tra này không được vẽ ra.
	view._recompute_layout()
	# Hàm ẩn danh bắt biến theo giá trị, nên phải sửa ngay trên mảng đã bắt chứ
	# không gán lại — gán lại thì chỉ đổi bản sao nằm trong hàm.
	var drawn: Array = []
	view.path_drawn.connect(func(path: Array, _done: bool) -> void: drawn.assign(path))

	# Đặt bút ở ô đang đứng rồi kéo thẳng lên, mỗi lần một ô, vượt qua mép trên.
	_mouse(view, Vector2(6.5, 1.5), true)
	_mouse(view, Vector2(6.5, 0.5))
	_mouse(view, Vector2(6.5, -0.5))
	_mouse(view, Vector2(6.5, -1.5))
	print("  kéo lên qua mép trên -> %s" % [drawn])
	assert(drawn == [Vector2i(6, 0), Vector2i(6, 14), Vector2i(6, 13)],
		"Kéo lên khỏi mép trên phải nối tiếp ở mép dưới của cùng cột: %s" % [drawn])
	assert(view._hovered == Vector2i(6, 13),
		"Con trỏ ngoài lưới phải chỉ vào ô bên kia mép, không phải một ô không có thật")
	_mouse(view, Vector2(6.5, -1.5), false, false)

	# Kéo ngang qua mép trái, rồi kéo ngược lại để cắt bớt.
	_teleport("p1", Vector2i(1, 5))
	view.show_path([])
	_mouse(view, Vector2(1.5, 5.5), true)
	_mouse(view, Vector2(0.5, 5.5))
	_mouse(view, Vector2(-0.5, 5.5))
	print("  kéo sang qua mép trái -> %s" % [drawn])
	assert(drawn == [Vector2i(0, 5), Vector2i(14, 5)])
	_mouse(view, Vector2(0.5, 5.5))
	print("  kéo ngược lại         -> %s" % [drawn])
	assert(drawn == [Vector2i(0, 5)], "Kéo ngược lại ô đã vẽ thì cắt bớt như thường")
	_mouse(view, Vector2(0.5, 5.5), false, false)

	# Kéo ngược lại để huỷ, tay chệch mất một hàng: đoạn bù phải giẫm lên ô đã
	# vẽ. Nét vẽ phải hiểu đó là tay đang lùi lại trên chính nét cũ, chứ không
	# phải bí đường mà đứng im.
	_teleport("p1", Vector2i(2, 5))
	view.show_path([])
	_mouse(view, Vector2(2.5, 5.5), true)
	_mouse(view, Vector2(1.5, 5.5))
	_mouse(view, Vector2(0.5, 5.5))
	_mouse(view, Vector2(-0.5, 5.5))
	assert(drawn == [Vector2i(1, 5), Vector2i(0, 5), Vector2i(14, 5)],
		"Vẽ sang mép trái phải nối tiếp ở mép phải: %s" % [drawn])
	# Con trỏ giờ nằm ở mép phải; tay đẩy tiếp sang phải hai ô và chệch lên một hàng.
	_mouse(view, Vector2(16.5, 4.5))
	print("  kéo lùi lại, chệch một hàng -> %s" % [drawn])
	assert(drawn == [Vector2i(1, 5), Vector2i(1, 4)],
		"Kéo lùi phải cắt nét về tới chỗ tay đang ở, rồi nối tiếp: %s" % [drawn])
	_mouse(view, Vector2(16.5, 4.5), false, false)

	# Rời khung bản đồ lúc không giữ chuột thì nét chốt lại ngay.
	view._on_mouse_exited()
	assert(not view._dragging)

	print("\n=== VẼ LỘ TRÌNH: CON TRỎ ĐƯỢC DỜI VÀO GIỮA Ô BÊN KIA MÉP ===")
	# Con trỏ phải rơi vào đúng ô mà nét vẽ vừa nối tiếp, và rơi vào GIỮA ô đó —
	# rơi sát mép thì nhích tay một li là vọt ngược trở lại.
	for outside: Vector2 in [Vector2(15.03, 6.4), Vector2(-0.03, 6.4),
			Vector2(6.4, -0.02), Vector2(6.4, 15.9), Vector2(-1.5, 15.5)]:
		var from: Vector2 = view._origin + outside * view._cell
		var to: Vector2 = view._mirrored_position(from)
		var landed: Vector2i = view._coord_at(to)
		var offset: Vector2 = (to - view._origin) / view._cell
		print("  con trỏ ở ô %s -> dời về giữa ô %s" % [outside, landed])
		assert(landed == Game.board.wrapped(view._coord_at(from)),
			"Dời con trỏ phải rơi đúng ô bên kia mép, không phải ô nào khác")
		assert(Game.board.in_bounds(landed), "Chỗ dời tới phải nằm trong lưới")
		# Trục nào vòng qua mép thì vào giữa ô; trục kia giữ nguyên chỗ tay đặt.
		if outside.x < 0.0 or outside.x >= float(Game.board.size):
			assert(is_equal_approx(offset.x, float(landed.x) + 0.5),
				"Trục vòng qua mép phải rơi vào giữa ô: %.2f" % offset.x)
		else:
			assert(is_equal_approx(offset.x, outside.x), "Trục không vòng thì giữ nguyên")
		if outside.y < 0.0 or outside.y >= float(Game.board.size):
			assert(is_equal_approx(offset.y, float(landed.y) + 0.5),
				"Trục vòng qua mép phải rơi vào giữa ô: %.2f" % offset.y)
		else:
			assert(is_equal_approx(offset.y, outside.y), "Trục không vòng thì giữ nguyên")
	# Con trỏ còn trong lưới thì không đụng vào: chỉ vượt mép mới dời.
	var inside := view._origin + Vector2(3.5, 3.5) * view._cell
	assert(view._mirrored_position(inside) == inside, "Chưa ra khỏi lưới thì đừng dời con trỏ")
	# Vừa chớm ra khỏi mép nửa điểm ảnh là đã dời, không phải kéo hẳn ra xa.
	var nudge := view._origin + Vector2(-0.5, view._cell * 6.4)
	assert(view._mirrored_position(nudge) != nudge, "Chạm mép là dời ngay, không chờ")

	print("\n=== DỜI CON TRỎ: TÍNH THEO ĐIỂM ẢNH THẬT CỦA CỬA SỔ ===")
	# Ván chạy cửa sổ phóng to với khung nhìn gốc co giãn ra cho vừa màn hình.
	# Sự kiện chuột đi vào đã được Godot quy về hệ khung nhìn, nhưng lệnh dời con
	# trỏ đi ra thì nhận điểm ảnh thật của cửa sổ — thiếu phép đổi giữa hai hệ là
	# con trỏ rơi lệch đúng bằng tỉ lệ co giãn.
	var root := get_tree().root
	var was_mode := root.content_scale_mode
	var was_factor := root.content_scale_factor
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_factor = 2.0
	await get_tree().process_frame

	var probe := view._origin + Vector2(3.5, 3.5) * view._cell
	var in_canvas: Vector2 = view.get_global_transform_with_canvas() * probe
	var in_window: Vector2 = view._to_window(probe)
	var stretch := get_viewport().get_final_transform().get_scale()
	print("  màn hình co giãn %.1f lần: điểm khung nhìn %s -> điểm ảnh cửa sổ %s"
		% [stretch.x, in_canvas, in_window])
	assert(not is_equal_approx(stretch.x, 1.0), "Bài kiểm tra chưa dựng được tỉ lệ co giãn nào")
	assert(not in_window.is_equal_approx(in_canvas),
		"Đang co giãn mà điểm ảnh cửa sổ vẫn bằng điểm khung nhìn: thiếu phép đổi")
	assert(in_window.is_equal_approx(in_canvas * stretch.x),
		"Điểm ảnh cửa sổ phải bằng điểm khung nhìn nhân đúng tỉ lệ co giãn")

	root.content_scale_factor = was_factor
	root.content_scale_mode = was_mode
	await get_tree().process_frame

	view.queue_free()


## Bơm một sự kiện chuột vào bàn ô, toạ độ tính theo ô chứ không theo điểm ảnh.
func _mouse(view: BoardView, cell: Vector2, press: bool = false,
		pressed: bool = true) -> void:
	var at: Vector2 = view._origin + cell * view._cell
	if press or not pressed:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = at
		view._gui_input(click)
		return
	var motion := InputEventMouseMotion.new()
	motion.position = at
	view._gui_input(motion)


## Ô trung tâm thể thao: hai chương trình rèn luyện và cái giá phải trả cho chúng.
func _check_sports() -> void:
	print("\n=== TRUNG TÂM THỂ THAO: BỐN TÌNH HUỐNG, GẶP RỒI THÌ THÔI ===")
	Game.start_game([{"id": "p1", "name": "An"}], 20260817, 15)
	var an: Player = Game.players["p1"]
	_teleport("p1", Game.board.coord_of_building(SportsEvent.BUILDING_ID))
	assert(SportsEvent.data().get("situations", []).size() == 4,
		"Tài liệu thiết kế viết ra 4 tình huống")

	var seen := {}
	for i in 4:
		var picked := SportsEvent.situation(an, Game.event_rng(Game.SPORTS_PURPOSE, "p1"))
		print("  lượt %d gặp: %s" % [Game.round_number, picked["title"]])
		assert(not seen.has(picked["id"]), "Tình huống %s hiện lại lần nữa" % picked["id"])
		seen[picked["id"]] = true
		Game.phase = Game.Phase.PLANNING
		Game.execute_round({"p1": TurnIntent.interact(SportsEvent.ACT_LEAVE).to_dict()})
		Game.begin_next_round()

	print("\n=== KHÓA RÈN LUYỆN: MẤT PHÍ, KHOÁ 4 LƯỢT, KHÔNG ĐÓI KHÁT THÊM ===")
	an.money = 500
	an.set_thirst(30)
	an.set_hunger(40)
	var purse := an.money
	var fee := int(SportsEvent.program(SportsEvent.COURSE).get("fee", 0))
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": TurnIntent.interact(SportsEvent.ACT_JOIN_COURSE).to_dict()})
	print("  ghi danh: trừ %d $ (còn %d $), khoá %d lượt" % [fee, an.money, an.busy_left])
	assert(an.money == purse - fee, "Phí phải trừ đúng lúc ghi danh")
	assert(an.busy_left == 4 and an.busy_kind == Player.BUSY_TRAINING)
	assert(not Game.check_legality("p1", TurnIntent.move_along([an.coord + Vector2i(1, 0)]))["ok"],
		"Đang tập thì không đi đâu được")

	var hunger := an.hunger
	var thirst := an.thirst
	var limit := an.vital_limit
	var closing := ""
	for i in 4:
		Game.begin_next_round()
		Game.phase = Game.Phase.PLANNING
		var results := Game.execute_round({"p1": TurnIntent.wait_turn().to_dict()})
		for result: Dictionary in results:
			if result.get("kind", "") == "sports" and result.get("done", false):
				closing = result["text"]
	print("  qua 4 lượt tập: đói %d (trước %d), khát %d (trước %d), còn bận=%s"
		% [an.hunger, hunger, an.thirst, thirst, an.is_busy()])
	assert(an.hunger == hunger and an.thirst == thirst,
		"Suốt khóa tập thì không được đói khát thêm")
	assert(not an.is_busy(), "Hết 4 lượt là khóa tập xong")

	print("\n=== KHÓA RÈN LUYỆN: XONG THÌ BỐC MỘT TRONG HAI PHẦN THƯỞNG ===")
	var got_limit := an.vital_limit > limit
	var got_stride := an.has_passive(Player.LONG_STRIDE)
	print("  %s" % closing.get_slice("\n", closing.count("\n")))
	print("  nới trần: %s · sải chân dài: %s" % [got_limit, got_stride])
	assert(got_limit != got_stride, "Phải nhận đúng một trong hai phần thưởng")
	if got_stride:
		# Phần thưởng này chỉ có nghĩa vì đi bộ vốn bị giới hạn: nó nới đúng cái
		# giới hạn ấy.
		print("  chân sau khi rèn: đi được %d ô mỗi lượt" % an.walk_limit())
		assert(an.walk_limit() == Player.WALK_LIMIT + 1)
		var three: Array[Vector2i] = []
		for i in 3:
			three.append(an.coord + Vector2i(i + 1, 0))
		Game.phase = Game.Phase.PLANNING
		assert(Game.check_legality("p1", TurnIntent.move_along(three))["ok"],
			"Rèn xong thì đi bộ 3 ô phải hợp lệ")
	if got_limit:
		assert(an.vital_limit == limit + 20, "Nới trần phải đúng 20 điểm cho cả hai thanh")
		an.set_hunger(999)
		print("  ăn no hết cỡ: đói %d/%d" % [an.hunger, an.vital_limit])
		assert(an.hunger == an.vital_limit, "Trần mới phải là trần thật của thanh đói")
		assert(Game.observe("p1")["self"]["vital_max"] == an.vital_limit)

	print("\n=== SẢI CHÂN DÀI: 2 Ô LÊN 3 Ô, MÀ ĐI 3 Ô TỐN NHƯ ĐI 2 Ô CŨ ===")
	var walker := Player.create("x", "Thường", Player.NO_JOB, Vector2i.ZERO)
	var runner := Player.create("y", "Dẻo dai", Player.NO_JOB, Vector2i.ZERO)
	runner.add_passive(Player.LONG_STRIDE)
	print("  chân thường đi được %d ô, chân đã rèn đi được %d ô"
		% [walker.walk_limit(), runner.walk_limit()])
	assert(walker.walk_limit() == Player.WALK_LIMIT and runner.walk_limit() == 3,
		"Rèn xong phải đi được thêm đúng một ô")
	# Cái giá: đi trọn 3 ô của người đã rèn phải xấp xỉ đi trọn 2 ô hồi chưa rèn.
	var was := walker.travel_cost(2, _seeded(99))
	var now := runner.travel_cost(3, _seeded(99))
	print("  đi hết sức mình: chưa rèn 2 ô tốn %d, rèn rồi 3 ô tốn %d" % [was, now])
	assert(absi(now - was) <= 5, "Đi xa thêm một ô mà không được mệt thêm bao nhiêu")
	assert(runner.travel_cost(3, _seeded(7)) < walker.travel_cost(3, _seeded(7)),
		"Cùng ba ô thì người đã rèn phải tốn ít hơn")

	print("\n=== NGÀY HỘI: KHÔNG MẤT PHÍ, KHOÁ 2 LƯỢT, NỚI NHẸ TRẦN ===")
	Game.start_game([{"id": "p1", "name": "An"}], 20260818, 15)
	var binh: Player = Game.players["p1"]
	_teleport("p1", Game.board.coord_of_building(SportsEvent.BUILDING_ID))
	var wallet := binh.money
	var before := binh.vital_limit
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": TurnIntent.interact(SportsEvent.ACT_JOIN_FESTIVAL).to_dict()})
	assert(binh.money == wallet, "Ngày hội không thu phí")
	assert(binh.busy_left == 2, "Ngày hội khoá đúng 2 lượt")
	for i in 2:
		Game.begin_next_round()
		Game.phase = Game.Phase.PLANNING
		Game.execute_round({"p1": TurnIntent.wait_turn().to_dict()})
	var bonus := int(SportsEvent.program(SportsEvent.FESTIVAL).get("vital_bonus", 0))
	print("  xong ngày hội: trần %d -> %d, còn bận=%s"
		% [before, binh.vital_limit, binh.is_busy()])
	assert(not binh.is_busy() and binh.vital_limit == before + bonus)

	print("\n=== KHÓA RÈN LUYỆN: KHÔNG ĐỦ TIỀN THÌ KHÔNG GHI DANH ĐƯỢC ===")
	binh.money = fee - 1
	Game.phase = Game.Phase.PLANNING
	var results2 := Game.execute_round({
		"p1": TurnIntent.interact(SportsEvent.ACT_JOIN_COURSE).to_dict()})
	for result: Dictionary in results2:
		if result.get("kind", "") == "sports":
			print("  ví %d $ -> %s" % [binh.money, result["text"]])
			assert(not result.get("success", true))
	assert(not binh.is_busy(), "Không ghi danh được thì không bị khoá lượt nào")


## Ô quán ăn: từ khách ghé thăm tới nhân viên quán, rồi mười ca làm.
func _check_restaurant() -> void:
	print("\n=== QUÁN ĂN: TÌNH HUỐNG LỌC DẦN TỚI BẢNG TUYỂN DỤNG ===")
	Game.start_game([{"id": "p1", "name": "An"}, {"id": "p2", "name": "Bình"}], 20260820, 15)
	var an: Player = Game.players["p1"]
	var binh: Player = Game.players["p2"]
	var quan := Game.board.coord_of_building(RestaurantEvent.BUILDING_ID)
	_teleport("p1", quan)
	assert(RestaurantEvent.data().get("situations", []).size() == 5,
		"Tài liệu thiết kế nêu đúng 5 tình huống")
	assert(RestaurantEvent.dishes().size() == 25, "Bể món ăn phải đủ 25 món")

	var landed: Array = []
	for i in 24:
		landed.append(RestaurantEvent.situation(an,
			Game.event_rng(Game.RESTAURANT_PURPOSE, "p1")).get("id", ""))
		Game.phase = Game.Phase.PLANNING
		Game.execute_round({"p1": TurnIntent.interact(RestaurantEvent.ACT_LEAVE).to_dict()})
		Game.begin_next_round()
	print("  ghé %d lần, ba lần cuối gặp: %s" % [landed.size(), landed.slice(landed.size() - 3)])
	for id: String in landed.slice(landed.size() - 3):
		assert(id == "tuyen_dung", "Lọc hết rồi thì phải dừng lại ở bảng tuyển dụng")

	print("\n=== QUÁN ĂN: BẢNG TUYỂN DỤNG CHỈ HIỆN VỚI NGƯỜI CÒN XIN VIỆC ĐƯỢC ===")
	var notice := {}
	for entry: Dictionary in RestaurantEvent.data().get("situations", []):
		if entry.get("recruit", false):
			notice = entry
	assert(RestaurantEvent._is_open(notice, binh), "Người chưa có việc phải thấy bảng tuyển dụng")
	binh.job = "teacher"
	assert(not RestaurantEvent._is_open(notice, binh), "Người đang có việc thì thôi mời")
	binh.job = Player.NO_JOB
	binh.add_flag(RestaurantEvent.FORMER_FLAG)
	assert(not RestaurantEvent._is_open(notice, binh), "Người từng làm ở quán rồi cũng thôi")
	binh.remove_flag(RestaurantEvent.FORMER_FLAG)

	print("\n=== QUÁN ĂN: ĐĂNG KÍ LÀ NHẬN VIỆC, KHOÁ ĐÚNG 10 LƯỢT, CÓ MENU BAN ĐẦU ===")
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": TurnIntent.interact(RestaurantEvent.ACT_APPLY).to_dict()})
	print("  nghề=%s lương=%d khoá=%d lượt uy tín nghề=%d"
		% [an.job, an.salary, an.busy_left, an.career])
	assert(an.job == RestaurantEvent.JOB, "Quán thiếu người thì ghi tên là nhận")
	assert(an.busy_left == RestaurantEvent.lock_turns(),
		"Hợp đồng phải khoá đúng %d lượt" % RestaurantEvent.lock_turns())
	var menu: Array = an.work_state.get(RestaurantEvent.KEY_MENU, [])
	print("  menu ban đầu: %s" % [menu])
	assert(menu.size() == RestaurantEvent.menu_size(),
		"Quán phải tự bốc %d món làm menu ban đầu" % RestaurantEvent.menu_size())
	assert(not Game.check_legality("p1", TurnIntent.move_along([an.coord + Vector2i(1, 0)]))["ok"],
		"Đang trong hợp đồng thì không đi đâu được")

	print("\n=== QUÁN ĂN: HAI LƯỢT ĐẦU LÀ HỌC VIỆC, ĐƠN KHÔNG BẤT THƯỜNG ===")
	for i in RestaurantEvent.training_turns():
		Game.begin_next_round()
		var shift := RestaurantEvent.plan(an, Game.event_rng(Game.RESTAURANT_PURPOSE, "p1"))
		print("  ca %d: %d việc, %d bước, đơn lệch=%s" % [
			int(shift["shift"]), (shift["tasks"] as Array).size(),
			(shift["steps"] as Array).size(), shift["order"]["flaw"]])
		assert(shift["training"], "Hai ca đầu phải là học việc")
		assert(shift["order"]["flaw"] == RestaurantEvent.FLAW_NONE,
			"Học việc thì chưa được gặp đơn bất thường")
		assert(not shift["pending"], "Học việc thì chưa có đơn dồn cuối lượt")
		_work_shift("p1", true)
	assert(not RestaurantEvent.is_training(an), "Qua hai ca là hết học việc")

	print("\n=== QUÁN ĂN: MỖI BƯỚC CỦA CA PHẢI DỰNG RA ĐƯỢC MỘT TRANG CÓ LỰA CHỌN ===")
	Game.begin_next_round()
	var walk := RestaurantEvent.plan(an, Game.event_rng(Game.RESTAURANT_PURPOSE, "p1"))
	var so_far: Array[int] = []
	for i in (walk["steps"] as Array).size():
		var page := RestaurantEvent.page(RestaurantEvent.step_page_id(i), an,
			Game.event_rng(Game.RESTAURANT_PURPOSE, "p1"), so_far)
		var step: Dictionary = walk["steps"][i]
		assert(not String(page.get("title", "")).is_empty(), "Bước %d không có tiêu đề" % i)
		assert(not String(page.get("body", "")).is_empty(), "Bước %d không có nội dung" % i)
		assert((page["choices"] as Array).size() == (step["options"] as Array).size(),
			"Bước %d dựng thiếu lựa chọn" % i)
		# Giao diện gửi lại mã lựa chọn dạng chuỗi, phải đọc ngược ra đúng số.
		var pick: String = page["choices"][0]["id"]
		assert(RestaurantEvent.option_index_of(pick) == 0, "Mã lựa chọn đọc ngược không ra")
		assert(RestaurantEvent.step_index_of(RestaurantEvent.step_page_id(i)) == i,
			"Mã trang của bước đọc ngược không ra")
		so_far.append(RestaurantEvent.answer_at(walk, i, so_far))
	print("  %d bước, trang nào cũng dựng được" % (walk["steps"] as Array).size())
	# Giao diện dựng ca lúc người chơi còn đang bấm, Giai đoạn Thực thi dựng lại nó
	# lúc chấm — hai lần ấy phải ra đúng một ca, nếu không thì máy nào chấm theo
	# máy nấy.
	assert(walk == RestaurantEvent.plan(an, Game.event_rng(Game.RESTAURANT_PURPOSE, "p1")),
		"Cùng hạt giống phải dựng ra đúng một ca làm")
	assert(RestaurantEvent.page(RestaurantEvent.step_page_id(
		(walk["steps"] as Array).size()), an,
		Game.event_rng(Game.RESTAURANT_PURPOSE, "p1"), so_far).is_empty(),
		"Quá bước cuối thì không còn trang nào")
	_work_shift("p1", true)

	print("\n=== QUÁN ĂN: LÀM ĐÚNG HẾT THÌ UY TÍN NGHỀ ĐI LÊN, MENU ĐỔI THEO ===")
	var served := 0
	var menu_changes := 0
	for i in 4:
		Game.begin_next_round()
		var before: Array = (an.work_state.get(RestaurantEvent.KEY_MENU, []) as Array).duplicate()
		var shift := RestaurantEvent.plan(an, Game.event_rng(Game.RESTAURANT_PURPOSE, "p1"))
		var due: bool = not (shift["wanted"] as Array).is_empty()
		_work_shift("p1", true)
		var after: Array = an.work_state.get(RestaurantEvent.KEY_MENU, [])
		print("  ca %d: cập nhật menu=%s · uy tín nghề=%d · đơn đang giao=%s" % [
			int(shift["shift"]), due, an.career,
			not (an.work_state.get(RestaurantEvent.KEY_DELIVERING, {}) as Dictionary).is_empty()])
		if due:
			menu_changes += 1
			assert(after == shift["wanted"],
				"Menu mới phải đúng năm món quán yêu cầu, và chỉ có hiệu lực từ lượt sau")
		else:
			assert(after == before, "Lượt không có nhiệm vụ menu thì menu phải giữ nguyên")
		served += int(an.work_state.get(RestaurantEvent.KEY_SERVED, 0))
	print("  bốn ca làm thật: %d lần đổi menu, uy tín nghề %d/%d"
		% [menu_changes, an.career, SchoolEvent.career_max()])
	assert(menu_changes == 2, "Cứ hai ca thì một lần cập nhật menu")
	assert(an.career == SchoolEvent.career_max(), "Làm đúng hết thì uy tín nghề phải chạm đỉnh")

	print("\n=== QUÁN ĂN: HẾT HỢP ĐỒNG THÌ TỰ DO, VÀ QUÁN KHÔNG NHẬN LẠI ===")
	var last := {}
	while an.is_busy():
		Game.begin_next_round()
		last = _work_shift("p1", true)
	print("  %s" % last.get("title", ""))
	assert(last.get("done", false), "Ca thứ mười phải khép lại hợp đồng")
	assert(not an.has_job() and an.former_job == RestaurantEvent.JOB)
	assert(an.work_state.is_empty(), "Hết việc thì dọn sạch trạng thái công việc")
	assert(an.has_flag(RestaurantEvent.FORMER_FLAG) and not RestaurantEvent.can_apply(an))
	Game.begin_next_round()
	Game.phase = Game.Phase.PLANNING
	assert(Game.check_legality("p1", TurnIntent.move_along([an.coord + Vector2i(1, 0)]))["ok"],
		"Hết hợp đồng là đi lại được như thường")

	print("\n=== QUÁN ĂN: LÀM SAI MÃI THÌ MẤT VIỆC GIỮA CHỪNG ===")
	Game.start_game([{"id": "p1", "name": "An"}], 20260821, 15)
	var chi: Player = Game.players["p1"]
	_teleport("p1", Game.board.coord_of_building(RestaurantEvent.BUILDING_ID))
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": TurnIntent.interact(RestaurantEvent.ACT_APPLY).to_dict()})
	var fired := {}
	var shifts := 0
	while chi.is_busy() and shifts < RestaurantEvent.lock_turns():
		Game.begin_next_round()
		fired = _work_shift("p1", false)
		shifts += 1
		if fired.get("fired", false):
			break
	print("  sai bét %d ca: %s" % [shifts, fired.get("title", "")])
	assert(fired.get("fired", false), "Cạn uy tín nghề là mất việc ngay trong ca")
	assert(not chi.has_job() and not chi.is_busy(), "Mất việc thì cũng hết bị khoá chân")
	assert(chi.reputation < Player.START_REPUTATION, "Bị đuổi thì mất cả uy tín công dân")


## Làm trọn một ca ở quán: dựng lại đúng ca mà giao diện sẽ thấy, trả lời từng
## bước rồi đem cả chuỗi đi thực thi như một quyết định của lượt.
func _work_shift(player_id: String, well: bool) -> Dictionary:
	var actor: Player = Game.players[player_id]
	var shift := RestaurantEvent.plan(actor,
		Game.event_rng(Game.RESTAURANT_PURPOSE, player_id))
	var picks: Array[int] = []
	for i in (shift["steps"] as Array).size():
		var step: Dictionary = shift["steps"][i]
		var right := RestaurantEvent.answer_at(shift, i, picks)
		if well or int(step.get("weight", 1)) <= 0:
			picks.append(right)
		else:
			# Cố tình bấm khác đáp án đúng, mà vẫn phải là một lựa chọn có thật.
			picks.append((right + 1) % (step["options"] as Array).size())
	Game.phase = Game.Phase.PLANNING
	var results := Game.execute_round({
		player_id: TurnIntent.interact_steps(RestaurantEvent.ACT_SHIFT, picks).to_dict()})
	for result: Dictionary in results:
		if result.get("kind", "") == "eatery":
			return result
	return {}


## Ô tòa soạn: từ khách ghé thăm tới nhà truyền thông, rồi dùng quyền của nghề.
func _check_newsroom() -> void:
	print("\n=== TÒA SOẠN: TÌNH HUỐNG ĐÃ GẶP THÌ KHÔNG GẶP LẠI ===")
	Game.start_game([{"id": "p1", "name": "An"}, {"id": "p2", "name": "Bình"}], 20260816, 15)
	var an: Player = Game.players["p1"]
	var binh: Player = Game.players["p2"]
	var newsroom := Game.board.coord_of_building(NewsroomEvent.BUILDING_ID)
	_teleport("p1", newsroom)

	var seen := {}
	for i in 4:
		var picked := NewsroomEvent.situation(an, Game.event_rng(Game.NEWSROOM_PURPOSE, "p1"))
		print("  lượt %d gặp: %s" % [Game.round_number, picked["title"]])
		assert(not seen.has(picked["id"]), "Tình huống %s hiện lại lần nữa" % picked["id"])
		seen[picked["id"]] = true
		Game.phase = Game.Phase.PLANNING
		Game.execute_round({"p1": TurnIntent.interact(NewsroomEvent.ACT_LEAVE).to_dict()})
		Game.begin_next_round()
	assert(NewsroomEvent.data().get("situations", []).size() == 5,
		"Tài liệu thiết kế nêu đúng 5 tình huống")

	print("\n=== TÒA SOẠN: LỌC DẦN CHO TỚI KHI GẶP BẢNG TUYỂN DỤNG ===")
	# Ghé mãi thì bốn tình huống kia rụng hết, còn bảng tuyển dụng thì không rụng:
	# nó là điểm dừng của quá trình lọc, đọc rồi bỏ đi thì lần sau vẫn còn đó.
	for i in 8:
		Game.phase = Game.Phase.PLANNING
		Game.execute_round({"p1": TurnIntent.interact(NewsroomEvent.ACT_LEAVE).to_dict()})
		Game.begin_next_round()
	var landed: Array = []
	for i in 3:
		landed.append(NewsroomEvent.situation(an,
			Game.event_rng(Game.NEWSROOM_PURPOSE, "p1")).get("id", ""))
		Game.phase = Game.Phase.PLANNING
		Game.execute_round({"p1": TurnIntent.interact(NewsroomEvent.ACT_LEAVE).to_dict()})
		Game.begin_next_round()
	print("  ghé thêm ba lần nữa, lần nào cũng gặp: %s" % [landed])
	for id: String in landed:
		assert(id == "tuyen_dung",
			"Lọc hết rồi thì phải dừng ở bảng tuyển dụng, không quay lại tình huống cũ")

	print("\n=== TÒA SOẠN: BẢNG TUYỂN DỤNG CHỈ HIỆN VỚI NGƯỜI CÒN XIN VIỆC ĐƯỢC ===")
	var notice := {}
	for entry: Dictionary in NewsroomEvent.data().get("situations", []):
		if entry.get("recruit", false):
			notice = entry
	assert(not notice.is_empty(), "Phải có một tình huống là bảng tuyển dụng")
	print("  chưa nghề: %s · đã có nghề: %s · từng làm rồi: %s" % [
		NewsroomEvent.can_apply(an), NewsroomEvent._is_open(notice, binh),
		NewsroomEvent.can_apply(an)])
	assert(NewsroomEvent._is_open(notice, an), "Người chưa có việc phải thấy bảng tuyển dụng")
	binh.job = "teacher"
	assert(not NewsroomEvent._is_open(notice, binh), "Người đang có việc thì thôi mời")
	binh.job = Player.NO_JOB
	binh.add_flag(NewsroomEvent.FORMER_FLAG)
	assert(not NewsroomEvent._is_open(notice, binh), "Người từng làm nghề này rồi cũng thôi")
	binh.remove_flag(NewsroomEvent.FORMER_FLAG)

	print("\n=== TÒA SOẠN: TRÚNG TUYỂN LÀ CÓ NGHỀ VÀ CÓ KĨ NĂNG NGƯỜI THẠO TIN ===")
	# Nộp hồ sơ tới khi trúng: quy trình có bốc may rủi từng vòng.
	var tries := 0
	while not an.has_job() and tries < 40:
		tries += 1
		Game.phase = Game.Phase.PLANNING
		Game.execute_round({"p1": TurnIntent.interact(NewsroomEvent.ACT_APPLY).to_dict()})
		Game.begin_next_round()
	print("  nộp %d lần thì trúng: nghề %s, lương %d $, kĩ năng %s"
		% [tries, Game.catalog.job_name(an.job), an.salary, an.passives])
	assert(an.has_job() and an.job == NewsroomEvent.JOB)
	assert(an.has_passive(Player.INFORMED), "Trúng tuyển phải kèm kĩ năng Người thạo tin")
	assert(not an.is_busy(), "Nghề này làm việc trên BUBBLE, không giữ chân ai ở tòa soạn")
	assert(NewsroomEvent.is_public_job(an), "Nghề nhà truyền thông phải được công khai")

	print("\n=== TÒA SOẠN: NGHỀ NHÀ TRUYỀN THÔNG LÀ NGHỀ CÔNG KHAI ===")
	_teleport("p2", an.coord)
	var view := Game.observe("p2")
	var met: Dictionary = (view["people"] as Array)[0]
	print("  Bình nhìn An: %s (%s)" % [met["name"], met["job_name"]])
	assert(met["job_name"] == "Nhà truyền thông", "Cả bàn phải biết ai là nhà truyền thông")
	binh.job = "teacher"
	view = Game.observe("p1")
	met = (view["people"] as Array)[0]
	assert(met.get("job_name", "") == "", "Nghề khác vẫn là chuyện riêng của mỗi người")
	binh.job = Player.NO_JOB

	print("\n=== BUBBLE: PHẢN ĐỐI CỦA NHÀ TRUYỀN THÔNG NẶNG HƠN NGƯỜI THƯỜNG ===")
	var tell := TurnIntent.wait_turn()
	tell.orders.append({"kind": Game.ORDER_POST, "post": Game.POST_TILE,
		"x": binh.coord.x, "y": binh.coord.y, "anon": false})
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p2": tell.to_dict()})
	var post: Dictionary = Game.feed[0]
	print("  Bình đăng một bài, mã %s" % post["id"])
	assert(post.get("author_id", "") == "p2", "Bài ký tên phải tìm được về người đăng")
	assert(not post.get("fake", true), "Bài người chơi kể lại nơi mình đã tới thì không phải tin giả")

	var before := binh.reputation
	var boo := TurnIntent.wait_turn()
	boo.orders.append({"kind": Game.ORDER_DISLIKE, "id": post["id"]})
	Game.phase = Game.Phase.PLANNING
	assert(Game.validate("p1", boo)["ok"])
	assert(binh.reputation == before, "Bấm phản đối đã trừ uy tín ngay")
	var results := Game.execute_round({"p1": boo.to_dict()})
	print("  An (nhà truyền thông) phản đối: uy tín Bình %d -> %d" % [before, binh.reputation])
	assert(binh.reputation == before - Game.DISLIKE_WEIGHT_COMMUNICATOR,
		"Phản đối của nhà truyền thông phải nặng %d điểm" % Game.DISLIKE_WEIGHT_COMMUNICATOR)
	var told := ""
	for result: Dictionary in results:
		if result.get("player", "") == "p2" and result.get("kind", "") == "bubble":
			told = result["text"]
	print("  Bình nhận được: %s" % told)
	assert(told.find("Nhà truyền thông") >= 0, "Người bị phản đối phải biết nghề của người bấm")

	print("\n=== BUBBLE: MỖI NGƯỜI CHỈ PHẢN ĐỐI MỘT BÀI MỘT LẦN ===")
	Game.phase = Game.Phase.PLANNING
	var again := Game.validate("p1", boo)
	print("  phản đối lại bài ấy -> %s | %s" % [again["ok"], again["reason"]])
	assert(not again["ok"])
	var own := TurnIntent.wait_turn()
	own.orders.append({"kind": Game.ORDER_DISLIKE, "id": post["id"]})
	var mine := Game.validate("p2", own)
	print("  Bình phản đối bài của chính mình -> %s | %s" % [mine["ok"], mine["reason"]])
	assert(not mine["ok"])

	print("\n=== BUBBLE: BÀI ẨN DANH THÌ KHÔNG AI CHỊU TRẬN ===")
	var hidden := TurnIntent.wait_turn()
	hidden.orders.append({"kind": Game.ORDER_POST, "post": Game.POST_LOG,
		"text": "Tôi nghe nói cầu Trà sắp đóng.", "where": false, "anon": true})
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p2": hidden.to_dict()})
	var secret: Dictionary = Game.feed[0]
	assert(secret.get("author_id", "") == "", "Bài ẩn danh không được ghi lại người đăng")
	for key: String in secret:
		assert(str(secret[key]).find(binh.display_name) < 0,
			"Tên người đăng còn sót trong bài ẩn danh ở khoá %s" % key)
	var quiet := binh.reputation
	var boo2 := TurnIntent.wait_turn()
	boo2.orders.append({"kind": Game.ORDER_DISLIKE, "id": secret["id"]})
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": boo2.to_dict()})
	print("  phản đối bài ẩn danh: uy tín Bình %d -> %d, bài có %d lượt phản đối"
		% [quiet, binh.reputation, (secret["dislikes"] as Array).size()])
	assert(binh.reputation == quiet, "Không ai biết tác giả thì không ai mất uy tín")
	assert((secret["dislikes"] as Array).size() == 1, "Lượt phản đối vẫn phải được ghi nhận")


## Ô trường học: từ khách vãng lai tới giáo viên, rồi mất việc.
func _check_school() -> void:
	print("\n=== TRƯỜNG HỌC: TÌNH HUỐNG ĐÃ GẶP THÌ KHÔNG GẶP LẠI ===")
	Game.start_game([{"id": "p1", "name": "An"}], 20260805)
	var an: Player = Game.players["p1"]
	var school := Game.board.coord_of_building("school")
	_teleport("p1", school)

	assert(not an.has_job(), "Chưa đi làm thì chưa có nghề")
	assert(SchoolEvent.opening_page(an) == SchoolEvent.PAGE_INTRO)
	var first := SchoolEvent.situation(an, Game.event_rng(Game.SCHOOL_PURPOSE, "p1"))
	print("  lượt %d gặp: %s" % [Game.round_number, first["title"]])
	Game.execute_round({"p1": TurnIntent.interact(SchoolEvent.ACT_LEAVE).to_dict()})
	assert(an.has_seen(SchoolEvent.SEEN_SITUATIONS, first["id"]),
		"Rời đi rồi thì tình huống vừa gặp phải được ghi nhớ")
	Game.begin_next_round()
	var second := SchoolEvent.situation(an, Game.event_rng(Game.SCHOOL_PURPOSE, "p1"))
	print("  lượt %d gặp: %s" % [Game.round_number, second["title"]])
	assert(second["id"] != first["id"], "Tình huống đã trải qua không được hiện lại")

	print("\n=== BẢNG TUYỂN DỤNG CHỈ HIỆN VỚI NGƯỜI CÒN XIN VIỆC ĐƯỢC ===")
	# Chưa có nghề thì bảng tuyển dụng vẫn nằm trong danh sách bốc.
	assert(SchoolEvent.can_apply(an), "Người chưa có việc phải còn nộp hồ sơ được")
	assert(_can_meet(an, "tuyen_dung"), "Chưa có nghề thì phải gặp được tình huống tuyển dụng")

	# Đã đi dạy thì đọc bảng tuyển dụng cũng chẳng nộp hồ sơ được nữa.
	an.job = SchoolEvent.JOB
	assert(not _can_meet(an, "tuyen_dung"), "Có nghề rồi thì bảng tuyển dụng phải biến mất")
	assert(_can_meet(an, "lop_an_toan"), "Lớp cộng đồng thì ai cũng học lại được")
	an.job = Player.NO_JOB

	# Bị đuổi việc là cánh cửa đóng hẳn.
	an.add_flag(SchoolEvent.BANNED_FLAG)
	assert(not _can_meet(an, "tuyen_dung"), "Bị cấm rồi thì không còn thấy bảng tuyển dụng")
	an.remove_flag(SchoolEvent.BANNED_FLAG)
	print("  chưa nghề: có · đã đi dạy: không · bị cấm: không")

	print("\n=== QUY TRÌNH TUYỂN DỤNG: HỎNG BƯỚC NÀO CÓ LÝ DO BƯỚC ĐÓ ===")
	var steps := SchoolEvent.step_names()
	assert(steps.size() == 5, "Quy trình tuyển dụng phải đủ năm bước")
	var passed := 0
	var failed := 0
	for i in 200:
		var outcome := SchoolEvent.hiring(_seeded(i))
		if outcome["ok"]:
			passed += 1
			continue
		failed += 1
		var at: int = outcome["reached"]
		assert(at >= 0 and at < steps.size(), "Bước hỏng phải nằm trong quy trình")
		assert(SchoolEvent.recruit()["steps"][at]["failures"].has(outcome["reason"]),
			"Lý do hỏng phải thuộc đúng bước đã dừng")
	print("  200 lượt thử: %d trúng tuyển, %d trượt" % [passed, failed])
	assert(passed > 0 and failed > 0, "Xác suất 90% mỗi bước phải cho cả hai kết cục")

	print("\n=== TRÚNG TUYỂN THÌ BỊ KHOÁ DI CHUYỂN 5 LƯỢT ===")
	var hired: Player = null
	for i in 100:
		var trial: Player = Player.create("h", "Thử", Player.NO_JOB, Vector2i.ZERO)
		if SchoolEvent.resolve_apply(trial, _seeded(i))["ok"]:
			hired = trial
			break
	assert(hired != null, "Thử 100 lần mà không ai trúng tuyển")
	print("  vừa nhận việc: khoá %d lượt, uy tín nghề %d/%d, lương %d $"
		% [hired.busy_left, hired.career, SchoolEvent.career_max(), hired.salary])
	assert(hired.busy_left == 5, "Nhận việc xong phải bị khoá di chuyển đúng 5 lượt")
	assert(hired.busy_left == int(SchoolEvent.recruit()["lock_turns"]),
		"Số lượt khoá phải khớp với con số khai trong school.json")
	assert(hired.job_turns == 0, "Thâm niên bắt đầu đếm từ 0")
	for i in 5:
		assert(hired.is_busy(), "Trong 5 lượt đầu thì vẫn phải bị khoá di chuyển")
		SchoolEvent.resolve_teaching_turn(hired, _seeded(i), -1)
	print("  qua 5 buổi đứng lớp: còn bận=%s" % hired.is_busy())
	assert(not hired.is_busy(), "Hết 5 lượt thì phải được đi lại tự do")

	print("\n=== ĐĂNG KÍ HỌC: BA LƯỢT KHÔNG RỜI CHỖ ===")
	an.reputation = 10
	SchoolEvent.resolve_enroll(an, Game.event_rng(Game.SCHOOL_PURPOSE, "p1"))
	assert(an.is_busy() and an.busy_left == 3, "Khóa học phải giữ chân đúng ba lượt")
	var blocked := Game.validate("p1", TurnIntent.move_along([school + Vector2i(1, 0)]))
	print("  đang học mà đòi đi -> %s | %s" % [blocked["ok"], blocked["reason"]])
	assert(not blocked["ok"], "Đang theo khóa học thì không rời ô được")
	for i in 3:
		Game.execute_round({"p1": TurnIntent.wait_turn().to_dict()})
		Game.begin_next_round()
	print("  học xong, uy tín công dân %d, còn bận=%s" % [an.reputation, an.is_busy()])
	assert(not an.is_busy(), "Hết ba lượt thì khóa học phải khép lại")
	assert(an.reputation >= 40 and an.reputation <= 61,
		"Ba buổi học phải cho 30-51 điểm uy tín công dân")
	assert(an.seen[SchoolEvent.SEEN_STORIES].size() == 3, "Mỗi buổi học một mẩu chuyện")
	assert(an.seen[SchoolEvent.SEEN_RUMORS].size() == 3, "Mỗi buổi học một tin đồn")
	# Học lớp cộng đồng không đóng cánh cửa nghề giáo: vẫn còn xin việc được.
	assert(_can_meet(an, "tuyen_dung"), "Đi học rồi vẫn phải được gặp bảng tuyển dụng")

	print("\n=== ĐỨNG LỚP: CƯ XỬ ĐÚNG SAI ĐỔI UY TÍN NGHỀ ===")
	an.job = SchoolEvent.JOB
	an.job_level = 1
	an.salary = int(SchoolEvent.teaching()["salary"])
	an.career = int(SchoolEvent.teaching()["credit_start"])
	an.start_busy(Player.BUSY_WORK, 5)
	assert(SchoolEvent.opening_page(an) == SchoolEvent.PAGE_CASE)

	var before := an.career
	_teach_with("p1", "wrong")
	print("  cư xử sai -> uy tín nghề %d" % an.career)
	assert(an.career == before - 1, "Cư xử sai phải trừ một điểm")
	_teach_with("p1", "half")
	print("  cư xử hơi đúng -> uy tín nghề %d" % an.career)
	assert(an.career == before - 1, "Cư xử hơi đúng thì giữ nguyên điểm")
	_teach_with("p1", "right")
	print("  cư xử đúng -> uy tín nghề %d" % an.career)
	assert(an.career == before, "Cư xử đúng phải cộng một điểm")

	print("\n=== CÓ VIỆC THÌ NHẬN LƯƠNG, THÔI NHẬN TRỢ CẤP ===")
	an.money = 0
	Game.execute_round({"p1": TurnIntent.wait_turn().to_dict()})
	Game.begin_next_round()
	print("  lượt mới: %d $ trong túi (lương %d)" % [an.money, SchoolEvent.wage(an)])
	assert(an.money == SchoolEvent.wage(an), "Có việc thì mỗi lượt nhận đúng một lần lương")
	an.career = 1
	print("  uy tín nghề còn 1 -> lương %d $" % SchoolEvent.wage(an))
	assert(SchoolEvent.wage(an) == int(SchoolEvent.teaching()["salary_warning"]),
		"Uy tín nghề chạm đáy thì lương bị cắt")

	print("\n=== ĐI TRỌN NHIỆM KỲ THÌ TỰ RỜI TRƯỜNG ===")
	# Đặt sát mốc nhiệm kỳ rồi cho trôi thêm một lượt.
	an.job = SchoolEvent.JOB
	an.job_level = 1
	an.career = 4
	an.job_turns = SchoolEvent.tenure_turns() - 1
	an.busy_kind = ""
	an.busy_left = 0
	var standing_before := an.reputation
	Game.execute_round({"p1": TurnIntent.wait_turn().to_dict()})
	Game.begin_next_round()
	var goodbye: Dictionary = Game.round_notices.get("p1", {})
	print("  lượt thứ %d: %s" % [SchoolEvent.tenure_turns(), goodbye.get("title", "")])
	assert(goodbye.get("label", "") == "Rời đi", "Lời chia tay chỉ có đúng một lựa chọn [Rời đi]")
	assert(not goodbye.get("text", "").is_empty(), "Thiếu lời chia tay khi hết nhiệm kỳ")
	assert(not an.has_job(), "Hết nhiệm kỳ thì thôi làm giáo viên")
	assert(an.has_flag(SchoolEvent.RETIRED_FLAG), "Rời trường trong danh dự phải được ghi nhận")
	assert(not an.has_flag(SchoolEvent.BANNED_FLAG), "Tự rời đi không phải là bị đuổi")
	assert(an.reputation == standing_before, "Tự rời đi thì không mất uy tín công dân")
	assert(an.former_job == SchoolEvent.JOB)

	print("\n=== QUAY LẠI TRƯỜNG: GẶP LẠI NGƯỜI CŨ, KHÔNG CÒN BẢNG TUYỂN DỤNG ===")
	assert(not _can_meet(an, "tuyen_dung"), "Đã đi dạy rồi thì không ứng tuyển lại nữa")
	assert(_can_meet(an, "nguoi_cu_tro_ve"), "Người cũ quay lại phải gặp được buổi hội ngộ")
	assert(_can_meet(an, "gio_ra_choi"), "Vẫn còn gặp các tình huống thường")
	# Gặp rồi thì lọc bỏ như mọi tình huống khác.
	an.mark_seen(SchoolEvent.SEEN_SITUATIONS, "nguoi_cu_tro_ve")
	assert(not _can_meet(an, "nguoi_cu_tro_ve"), "Buổi hội ngộ đã gặp thì phải bị lọc bỏ")
	an.seen.erase(SchoolEvent.SEEN_SITUATIONS)
	print("  danh sách còn: 1, 2, 4, 5, 6 và tình huống 7 hội ngộ")

	print("\n=== THĂNG CHỨC: ĐỦ ĐIỂM MỚI ĐƯỢC MỜI ===")
	an.remove_flag(SchoolEvent.RETIRED_FLAG)
	an.former_job = ""
	an.job = SchoolEvent.JOB
	an.job_level = 1
	an.job_turns = 0
	an.career = int(SchoolEvent.teaching()["credit_promotion"])
	an.busy_kind = ""
	an.busy_left = 0
	assert(SchoolEvent.opening_page(an) == SchoolEvent.PAGE_PROMOTION,
		"Đủ điểm uy tín nghề thì phải hiện lời mời thăng chức")
	var wins := 0
	for i in 200:
		var trial: Player = Player.create("t", "Thử", SchoolEvent.JOB, Vector2i.ZERO)
		trial.job_level = 1
		trial.mark_seen(SchoolEvent.SEEN_SITUATIONS, "gio_ra_choi")
		if SchoolEvent.resolve_promotion(trial, _seeded(i))["ok"]:
			wins += 1
			assert(trial.job_level == 2 and trial.has_passive(Player.RESPECTABLE),
				"Thăng chức thành công phải mở kĩ năng NGƯỜI ĐÁNG KÍNH")
			assert(trial.salary == int(SchoolEvent.teaching()["salary_level2"]))
			assert(not trial.has_seen(SchoolEvent.SEEN_SITUATIONS, "gio_ra_choi"),
				"Vừa lên NGƯỜI ĐÁNG KÍNH thì danh sách tình huống phải được reset")
			assert(not _can_meet(trial, "tuyen_dung"),
				"NGƯỜI ĐÁNG KÍNH là giáo viên nên chỉ còn gặp 1, 2, 4, 5, 6")
		else:
			assert(trial.has_seen(SchoolEvent.SEEN_SITUATIONS, "gio_ra_choi"),
				"Ứng cử trượt thì bộ nhớ tình huống phải giữ nguyên")
	var chance := float(SchoolEvent.teaching()["promotion_chance"])
	var rate := float(wins) / 200.0
	print("  200 lần ứng cử: %d lần thành công (%.0f%%, khai báo %.0f%%)"
		% [wins, rate * 100.0, chance * 100.0])
	assert(absf(rate - chance) < 0.1,
		"Tỉ lệ thăng chức thật phải bám sát mức %.0f%% đã khai báo" % (chance * 100.0))

	print("\n=== KĨ NĂNG ĐÃ MỞ PHẢI CÓ CHỖ HIỆN RA ===")
	# Kĩ năng nào cũng phải có tên và lời giải thích trong dữ liệu, nếu không
	# bảng điều khiển sẽ hiện ra một cái mã trần trụi.
	for skill: String in [Player.RESPECTABLE]:
		var skill_name := Game.catalog.skill_name(skill)
		print("  %s -> \"%s\" · %s" % [skill, skill_name, Game.catalog.skill_note(skill)])
		assert(skill_name != skill, "Kĩ năng %s chưa được đặt tên trong dữ liệu" % skill)
		assert(not Game.catalog.skill_note(skill).is_empty(),
			"Kĩ năng %s chưa có lời giải thích" % skill)
		assert(not Game.catalog.skill_source(skill).is_empty(),
			"Kĩ năng %s chưa nói rõ mở ra từ đâu" % skill)

	print("\n=== HẾT UY TÍN NGHỀ THÌ LƯỢT SAU MẤT VIỆC ===")
	an.career = 0
	var reputation_before := an.reputation
	Game.execute_round({"p1": TurnIntent.wait_turn().to_dict()})
	Game.begin_next_round()
	print("  %s" % Game.round_notices.get("p1", {}).get("text", ""))
	assert(not an.has_job(), "Cạn uy tín nghề thì phải bị cho thôi việc")
	assert(an.has_flag(SchoolEvent.BANNED_FLAG), "Mất việc là mất luôn đường quay lại")
	assert(an.former_job == SchoolEvent.JOB,
		"Thất nghiệp rồi thì vẫn phải được ghi nhận là cựu giáo viên")
	assert(an.reputation == maxi(reputation_before - 40, 0),
		"Bị đuổi việc phải trừ 40 điểm uy tín công dân")
	_teleport("p1", school)
	var barred := Game.validate("p1", TurnIntent.interact(SchoolEvent.ACT_APPLY))
	print("  nộp hồ sơ lại -> %s | %s" % [barred["ok"], barred["reason"]])
	assert(not barred["ok"], "Đã bị đuổi thì không ứng tuyển lại được nữa")


## Bốc thật nhiều lần xem tình huống này có còn nằm trong danh sách của người
## chơi không. Tình huống bị lọc bỏ thì bốc bao nhiêu lần cũng không ra.
func _can_meet(actor: Player, situation_id: String) -> bool:
	for i in 60:
		if SchoolEvent.situation(actor, _seeded(i)).get("id", "") == situation_id:
			return true
	return false


## Chạy một lượt đứng lớp với cách cư xử ở mức chỉ định.
func _teach_with(player_id: String, grade: String) -> void:
	var actor: Player = Game.players[player_id]
	var picked := SchoolEvent.teaching_case(actor, Game.event_rng(Game.SCHOOL_PURPOSE, player_id))
	var choice := -1
	var options: Array = picked.get("choices", [])
	for i in options.size():
		if options[i].get("grade", "") == grade:
			choice = i
	assert(choice >= 0, "Tình huống %s thiếu cách cư xử mức %s" % [picked.get("id", ""), grade])
	Game.execute_round({
		player_id: TurnIntent.interact(SchoolEvent.ACT_TEACH, choice).to_dict(),
	})
	Game.begin_next_round()


func _seeded(value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("thu:%d" % value)
	return rng


## Dịch vụ tài xế online: giá theo ô, không vẽ quá ví, và đi xe thì trả bằng
## tiền chứ không bằng sức.
func _check_ride() -> void:
	print("\n=== GỌI XE: GIÁ TÍNH THEO Ô, KHÔNG VẼ QUÁ VÍ ===")
	Game.start_game([{"id": "p1", "name": "An"}], 20260805, 15)
	var an: Player = Game.players["p1"]
	_teleport("p1", Vector2i(2, 2))

	assert(Game.ride_fare(0) == 0)
	assert(Game.ride_fare(3) == Game.RIDE_FARE_PER_TILE * 3)
	an.money = Game.RIDE_FARE_PER_TILE * 4
	print("  ví %d $, giá %d $ mỗi ô -> đi được nhiều nhất %d ô"
		% [an.money, Game.RIDE_FARE_PER_TILE, Game.ride_limit(an)])
	assert(Game.ride_limit(an) == 4)

	# Ví chỉ đủ 4 ô thì chuyến 5 ô phải bị chặn, dù đường đi vẫn liền mạch.
	var route: Array[Vector2i] = []
	for i in 5:
		route.append(Vector2i(3 + i, 2))
	var too_far := Game.validate("p1", TurnIntent.ride_along(route))
	print("  chuyến 5 ô -> %s | %s" % [too_far["ok"], too_far["reason"]])
	assert(not too_far["ok"])
	# Đúng ngần ấy tiền thì đi được. Còn đi bộ thì tiền không phải chỗ chặn —
	# đôi chân mới là, nên đúng quãng đường ấy đi bộ cũng không xong.
	assert(Game.validate("p1", TurnIntent.ride_along(route.slice(0, 4)))["ok"])
	assert(not Game.validate("p1", TurnIntent.move_along(route))["ok"],
		"5 ô thì quá sức đôi chân, dù không tốn đồng nào")
	assert(Game.validate("p1", TurnIntent.move_along(
		route.slice(0, Game.players["p1"].walk_limit())))["ok"],
		"Trong sức đôi chân thì đi bộ vẫn không mất tiền")

	print("\n=== GỌI XE: TRẢ BẰNG TIỀN, KHÔNG TRẢ BẰNG SỨC ===")
	var walker := Player.create("p2", "Bình", Player.NO_JOB, Vector2i(2, 6))
	walker.color = Color.WHITE
	Game.players["p2"] = walker
	Game.player_order.append("p2")
	Game.board.tile_at(walker.coord).add_occupant("p2")
	# Đi bộ thì chỉ được hai ô mỗi lượt, nên hai người đi hai quãng khác nhau: cái
	# đang so ở đây là cái giá phải trả, không phải quãng đường.
	var walk_route: Array[Vector2i] = []
	for i in walker.walk_limit():
		walk_route.append(Vector2i(3 + i, 6))
	walker.money = an.money

	var results := Game.execute_round({
		"p1": TurnIntent.ride_along(route.slice(0, 4)).to_dict(),
		"p2": TurnIntent.move_along(walk_route).to_dict(),
	})
	for result: Dictionary in results:
		print("  [%s] %s" % ["ok" if result["ok"] else "hỏng", result["text"]])
	var ride_result := {}
	for result: Dictionary in results:
		if result.get("player", "") == "p1" and result.get("kind", "") == "move":
			ride_result = result

	assert(ride_result.get("by_car", false), "Chuyến xe phải được ghi nhận là đi xe")
	assert(an.coord == route[3], "Xe phải chở tới đúng điểm đến đã vẽ")
	assert(an.money == 0, "Tiền xe phải trừ đúng bằng giá của lộ trình")
	assert(ride_result["fare"] == Game.RIDE_FARE_PER_TILE * 4)
	assert(an.hunger == 0 and an.thirst == 0, "Ngồi xe thì không đói khát thêm")
	print("  đi xe 4 ô: ví %d $, đói %d, khát %d" % [an.money, an.hunger, an.thirst])
	print("  đi bộ %d ô: ví %d $, đói %d, khát %d"
		% [walk_route.size(), walker.money, walker.hunger, walker.thirst])
	assert(walker.coord == walk_route[-1], "Đi bộ trong sức mình thì phải tới nơi")
	assert(walker.money == Game.RIDE_FARE_PER_TILE * 4, "Đi bộ thì không mất đồng nào")
	assert(walker.hunger > 0 and walker.thirst > 0, "Đi bộ thì phải tốn sức")

	print("\n=== GỌI XE: HẾT TIỀN THÌ CHUYẾN BỊ TỪ CHỐI ===")
	# Lượt vừa rồi còn đang thực thi nên hỏi thẳng phần xét tính hợp lệ, khỏi
	# vướng cái chốt "đang thực thi thì không nhận quyết định mới".
	var next_tile := route[3] + Vector2i(0, 1)
	var broke := Game.check_legality("p1", TurnIntent.ride_along([next_tile]))
	print("  ví %d $, gọi thêm chuyến 1 ô -> %s | %s" % [an.money, broke["ok"], broke["reason"]])
	assert(not broke["ok"])
	assert(Game.check_legality("p1", TurnIntent.move_along([next_tile]))["ok"],
		"Hết tiền thì vẫn phải đi bộ được")


## Đặt hàng qua điện thoại: tiền trừ ở Giai đoạn Thực thi, hàng vào túi, mở túi
## ra dùng thì mới hạ đói khát.
func _check_bag() -> void:
	print("\n=== TÚI ĐỒ: MUA XONG HÀNG VÀO TÚI, DÙNG MỚI CÓ TÁC DỤNG ===")
	Game.start_game([{"id": "p1", "name": "An"}], 20260806, 15)
	var an: Player = Game.players["p1"]
	an.set_hunger(60)
	an.set_thirst(60)
	var wallet := an.money

	var drink := PhoneData.goods_id(4)
	var goods := PhoneData.goods(drink)
	print("  đặt %s giá %d $ (đói −%d, khát −%d)"
		% [goods["name"], goods["price"], goods["hunger"], goods["thirst"]])

	# Đặt hàng mà chưa thực thi thì ví và túi chưa được đụng tới.
	var order := TurnIntent.wait_turn()
	order.order(Game.ORDER_BUY, drink)
	assert(Game.validate("p1", order)["ok"])
	assert(an.money == wallet and an.inventory.is_empty(), "Bấm đặt hàng đã trừ tiền ngay")

	Game.execute_round({"p1": order.to_dict()})
	print("  sau lượt: ví %d $, trong túi %d món" % [an.money, an.item_count()])
	assert(an.money == wallet - int(goods["price"]), "Tiền hàng phải trừ đúng giá")
	assert(an.item_count() == 1, "Hàng mua xong phải nằm trong túi")
	assert(an.thirst == 60, "Chưa dùng thì chưa được hạ khát")

	print("\n=== TÚI ĐỒ: DÙNG LÀ CÓ TÁC DỤNG NGAY, KHÔNG CHỜ HẾT LƯỢT ===")
	# Lấy ra dùng: khác mọi thứ khác trong lượt, cái này ăn thua ngay tại chỗ.
	Game.phase = Game.Phase.PLANNING
	var sip := Game.consume_item("p1", drink)
	print("  %s" % sip["text"])
	print("  ngay sau khi bấm: khát %d, trong túi %d món" % [an.thirst, an.item_count()])
	assert(sip["ok"])
	assert(an.thirst == 60 - int(goods["thirst"]), "Dùng xong phải hạ khát ngay")
	assert(an.item_count() == 0, "Dùng xong phải hết món trong túi")
	assert(an.history[0]["kind"] == Game.LOG_BAG, "Dùng đồ phải được chép vào nhật ký ngay")

	print("\n=== TÚI ĐỒ: KHÔNG ĐẶT QUÁ VÍ, KHÔNG DÙNG ĐỒ KHÔNG CÓ ===")
	Game.phase = Game.Phase.PLANNING
	an.money = int(goods["price"])
	var two := TurnIntent.wait_turn()
	two.order(Game.ORDER_BUY, drink)
	two.order(Game.ORDER_BUY, drink)
	var over := Game.validate("p1", two)
	print("  ví %d $, đặt 2 phần -> %s | %s" % [an.money, over["ok"], over["reason"]])
	assert(not over["ok"])

	var missing := Game.consume_item("p1", PhoneData.goods_id(0))
	print("  dùng món không có trong túi -> %s | %s" % [missing["ok"], missing["reason"]])
	assert(not missing["ok"])

	# Hàng đặt trong lượt phải chờ cuối lượt mới vào túi, nên chưa dùng ngay được.
	var later := TurnIntent.wait_turn()
	later.order(Game.ORDER_BUY, drink)
	assert(Game.validate("p1", later)["ok"])
	var too_soon := Game.consume_item("p1", drink)
	print("  vừa đặt hàng, dùng luôn -> %s | %s" % [too_soon["ok"], too_soon["reason"]])
	assert(not too_soon["ok"], "Hàng chưa về túi thì chưa dùng được")

	# Đang thực thi thì thôi: lúc ấy đói khát còn đang bị nước đi cộng trừ.
	Game.execute_round({"p1": later.to_dict()})
	var mid := Game.consume_item("p1", drink)
	print("  đòi dùng giữa Giai đoạn Thực thi -> %s | %s" % [mid["ok"], mid["reason"]])
	assert(not mid["ok"])
	assert(an.item_count() == 1, "Bị từ chối thì món vẫn phải còn nguyên trong túi")

	print("\n=== THANH ĐÓI KHÁT: TỤT DẦN CHỨ KHÔNG NHẢY CÁI RỤP ===")
	an.set_thirst(0)
	an.set_hunger(80)
	var bars := VitalBars.new()
	add_child(bars)
	bars.setup(an)
	assert(is_equal_approx(bars._shown_hunger, 80.0),
		"Vừa dựng thì thanh đã đúng mức của nhân vật, không trôi từ số 0 lên")

	# Ăn một suất: số liệu đổi ngay, còn thanh thì mới bắt đầu chạy theo.
	an.set_hunger(30)
	bars.refresh()
	assert(is_equal_approx(bars._shown_hunger, 80.0), "Thanh không được nhảy ngay tới mức mới")
	bars._process(0.1)
	print("  đói 80 -> 30: sau 0,1 giây thanh mới ở %.1f" % bars._shown_hunger)
	assert(bars._shown_hunger < 80.0 and bars._shown_hunger > 30.0,
		"Thanh phải đang trên đường tụt xuống")
	for i in 40:
		bars._process(0.05)
	print("  trôi xong: thanh ở %.1f, đúng mức thật %d" % [bars._shown_hunger, an.hunger])
	assert(is_equal_approx(bars._shown_hunger, float(an.hunger)),
		"Trôi xong phải dừng đúng mức thật, không lệch một li")
	assert(not bars.is_processing(), "Tới nơi rồi thì thôi chạy mỗi khung hình")
	bars.queue_free()


## Nhật ký hoạt động: ghi lộ trình, chốt chuyện ở một ô khi đã rời đi, và giờ
## giấc thì riêng ai nấy giữ trừ việc có người khác trong cuộc.
func _check_history() -> void:
	print("\n=== NHẬT KÝ: RỜI Ô RỒI CHUYỆN Ở ĐÓ MỚI ĐƯỢC CHÉP LẠI ===")
	Game.start_game([{"id": "p1", "name": "An"}, {"id": "p2", "name": "Bình"}], 20260807, 15)
	var an: Player = Game.players["p1"]
	var binh: Player = Game.players["p2"]
	var school := Game.board.coord_of_building("school")
	_teleport("p1", school)
	_teleport("p2", school)

	# Một lượt đứng yên tại trường: chuyện được ghi dở chứ chưa vào nhật ký.
	Game.execute_round({})
	print("  đứng ở trường: nhật ký %d dòng, đang ghi dở %d chuyện"
		% [an.history.size(), an.pending_here.size()])
	assert(an.history.is_empty(), "Còn đứng ở ô thì chưa được chép vào nhật ký")
	assert(an.pending_here.size() >= 2, "Phải ghi dở cả công trình lẫn người cùng ô")

	# Bước đi một ô ở lượt sau: giờ chuyện ở trường mới được chốt lại, và nó
	# phải mang ngày của cái hôm nó xảy ra chứ không phải ngày rời đi.
	var noted_day := Game.world.date_text()
	Game.begin_next_round()
	var day := Game.world.date_text()
	print("  lịch nhảy từ %s sang %s" % [noted_day, day])
	assert(day != noted_day, "Lượt mới phải sang ngày khác")
	var step := school + Vector2i(1, 0)
	if not Game.board.in_bounds(step):
		step = school + Vector2i(-1, 0)
	Game.execute_round({"p1": TurnIntent.move_along([step]).to_dict()})

	var kinds := {}
	for entry: Dictionary in an.history:
		kinds[entry["kind"]] = true
		print("  %s · %s (%d, %d) — %s" % [entry["time"], entry["date"],
			(entry["coord"] as Vector2i).x, (entry["coord"] as Vector2i).y, entry["text"]])
	assert(kinds.has(Game.LOG_MOVE), "Lộ trình của lượt phải được ghi lại")
	assert(kinds.has(Game.LOG_PLACE), "Công trình đã ghé phải được ghi lại")
	assert(kinds.has(Game.LOG_MEET), "Chạm mặt người khác phải được ghi lại")
	for entry: Dictionary in an.history:
		if entry["kind"] == Game.LOG_MOVE:
			assert((entry["coord"] as Vector2i) == step, "Dòng lộ trình phải ghi nơi vừa tới")
			assert(entry["date"] == day, "Dòng lộ trình phải mang ngày của lượt vừa đi")
		else:
			assert((entry["coord"] as Vector2i) == school, "Chuyện ở trường phải ghi toạ độ trường")
			assert(entry["date"] == noted_day,
				"Chuyện ở một ô phải mang ngày nó xảy ra, không phải ngày rời đi")

	print("\n=== NHẬT KÝ: GIỜ RIÊNG THÌ KHÁC NHAU, GIỜ CHUNG THÌ KHỚP ===")
	# Bình vẫn đứng ở trường nên chuyện chạm mặt của anh ta còn ghi dở, đem so
	# thẳng với dòng đã chép của An.
	var mine := ""
	for entry: Dictionary in an.history:
		if entry["kind"] == Game.LOG_MEET:
			mine = entry["time"]
	var theirs := ""
	for note: Dictionary in binh.pending_here:
		if note["kind"] == Game.LOG_MEET:
			theirs = note["time"]
	print("  chạm mặt nhau: An ghi %s, Bình ghi %s" % [mine, theirs])
	assert(not mine.is_empty() and mine == theirs, "Việc có hai người phải cùng một giờ")

	var walk_time := ""
	for entry: Dictionary in an.history:
		if entry["kind"] == Game.LOG_MOVE:
			walk_time = entry["time"]
	print("  giờ đi đường của An: %s (khác giờ chạm mặt)" % walk_time)
	assert(walk_time != mine, "Hai việc khác nhau trong cùng lượt không được trùng giờ")


## Mục BUBBLE: bài chỉ lên mạng ở Giai đoạn Thực thi, cả bàn đọc chung một
## bảng, và bài ẩn danh thì không để lại dấu vết nào của người viết.
func _check_feed() -> void:
	print("\n=== BUBBLE: BÀI CHỈ LÊN MẠNG Ở CUỐI LƯỢT ===")
	Game.start_game([{"id": "p1", "name": "An"}, {"id": "p2", "name": "Bình"}], 20260809, 15)
	var an: Player = Game.players["p1"]
	var here := an.coord
	assert(Game.feed.is_empty(), "Đầu ván bảng tin phải trống")

	var tell := TurnIntent.wait_turn()
	tell.orders.append({"kind": Game.ORDER_POST, "post": Game.POST_TILE,
		"x": here.x, "y": here.y, "anon": false})
	assert(Game.validate("p1", tell)["ok"])
	assert(Game.feed.is_empty(), "Bấm đăng đã đưa bài lên mạng ngay")

	Game.execute_round({"p1": tell.to_dict()})
	print("  bảng tin có %d bài" % Game.feed.size())
	assert(Game.feed.size() == 1, "Bài phải lên mạng đúng một lần")
	var post: Dictionary = Game.feed[0]
	print("  %s · %s %s (%d, %d) — %s" % [post["author"], post["time"], post["date"],
		(post["coord"] as Vector2i).x, (post["coord"] as Vector2i).y, post["text"]])
	assert(post["author"] == an.display_name, "Bài công khai phải mang tên người đăng")
	assert((post["coord"] as Vector2i) == here, "Bài kể về một ô phải kèm đúng toạ độ")
	assert(post["text"] == Game.board.tile_at(here).description,
		"Nội dung bài phải là chính lời dẫn của ô đó")

	print("\n=== BUBBLE: BÀI ẨN DANH KHÔNG ĐỂ LẠI TÊN ===")
	Game.phase = Game.Phase.PLANNING
	var hidden := TurnIntent.wait_turn()
	hidden.orders.append({"kind": Game.ORDER_POST, "post": Game.POST_LOG,
		"text": "Tôi thấy một chuyện lạ ở gần đây.", "where": false, "anon": true})
	Game.execute_round({"p1": hidden.to_dict()})
	var secret: Dictionary = Game.feed[0]
	print("  %s · %s" % [secret["author"], secret["text"]])
	assert(secret["author"] == Game.ANONYMOUS_NAME, "Bài ẩn danh không được mang tên thật")
	assert(secret["coord"] == null, "Chọn giấu vị trí thì bài không được kèm toạ độ")
	for key: String in secret:
		assert(str(secret[key]).find(an.display_name) < 0,
			"Tên người đăng vẫn còn sót lại trong bài ẩn danh ở khoá %s" % key)

	print("\n=== BUBBLE: CHỈ KỂ ĐƯỢC VỀ NƠI MÌNH ĐÃ THẤY ===")
	Game.phase = Game.Phase.PLANNING
	var unseen := Vector2i(-1, -1)
	for y in Game.board.size:
		for x in Game.board.size:
			if not an.has_discovered(Vector2i(x, y)):
				unseen = Vector2i(x, y)
				break
		if unseen.x >= 0:
			break
	var faked := TurnIntent.wait_turn()
	faked.orders.append({"kind": Game.ORDER_POST, "post": Game.POST_TILE,
		"x": unseen.x, "y": unseen.y, "anon": false})
	var refused := Game.validate("p1", faked)
	print("  kể về ô %s chưa từng tới -> %s | %s" % [unseen, refused["ok"], refused["reason"]])
	assert(not refused["ok"])

	print("\n=== BUBBLE: CẢ BÀN ĐỌC CHUNG MỘT BẢNG, CÙNG MỘT GIỜ ===")
	# Bảng tin dựng trong execute_round nên máy nào chạy cùng bộ quyết định cũng
	# ra đúng một bảng: đem chạy lại lần nữa từ đầu và so từng mẩu.
	var first := Game.feed.duplicate(true)
	Game.start_game([{"id": "p1", "name": "An"}, {"id": "p2", "name": "Bình"}], 20260809, 15)
	Game.execute_round({"p1": tell.to_dict()})
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": hidden.to_dict()})
	print("  máy A: %d bài, máy B: %d bài, giờ bài mới nhất %s / %s"
		% [first.size(), Game.feed.size(), first[0]["time"], Game.feed[0]["time"]])
	assert(first == Game.feed, "Hai máy phải dựng ra đúng cùng một bảng tin")


## Hộp thư INBOX: thư tới, nhận việc, làm xong rồi lấy thưởng.
func _check_inbox() -> void:
	print("\n=== INBOX: LƯỢT ĐẦU ĐÃ CÓ LỜI CHÀO CỦA FLOW ===")
	Game.start_game([{"id": "p1", "name": "An"}], 20260810, 15)
	var an: Player = Game.players["p1"]
	print("  hộp thư có %d thư: %s" % [an.mail.size(), an.mail[0]["subject"]])
	assert(an.mail.size() == 1, "Lượt đầu chỉ có đúng lời chào của ứng dụng")
	assert(an.mail[0]["kind"] == Inbox.KIND_SYSTEM, "Lời chào là thông báo hệ thống")
	assert(Inbox.attention_count(an) == 1, "Thư chưa đọc phải được đếm là đang chờ")

	print("\n=== INBOX: THƯ NHỜ VIỆC LÀ MỘT NHIỆM VỤ ===")
	# Đẩy tới khi có người thuê việc tìm tới. Thư bốc ngẫu nhiên và cố ý thưa, nên
	# phải chạy một quãng; cùng hạt giống thì lượt nào có thư vẫn luôn là lượt ấy.
	var quest := {}
	for i in 40:
		Game.phase = Game.Phase.PLANNING
		Game.execute_round({"p1": TurnIntent.wait_turn().to_dict()})
		Game.begin_next_round()
		for letter: Dictionary in an.mail:
			if letter["kind"] == Inbox.KIND_QUEST and letter["state"] == Inbox.STATE_NEW:
				quest = letter
				break
		if not quest.is_empty():
			break
	assert(not quest.is_empty(), "Chơi tới lượt %d mà chưa ai thuê việc" % Game.round_number)
	assert(Game.round_number >= Inbox.FIRST_QUEST_ROUND,
		"Người thuê việc không được tìm tới trước lượt %d" % Inbox.FIRST_QUEST_ROUND)
	print("  lượt %d, %s viết: %s" % [Game.round_number, quest["from"], quest["subject"]])
	print("  điều kiện: %s · thưởng %s · %s" % [Inbox.goal_text(quest),
		Inbox.reward_text(quest), Inbox.deadline_text(quest, Game.round_number)])
	assert(not Inbox.goal_text(quest).is_empty(), "Nhiệm vụ nào cũng phải nói rõ điều kiện")
	assert(not Inbox.reward_text(quest).is_empty(), "Nhiệm vụ nào cũng phải có phần thưởng")

	print("\n=== INBOX: NHẬN VIỆC CŨNG PHẢI CHỜ TỚI CUỐI LƯỢT ===")
	var accept := TurnIntent.wait_turn()
	accept.orders.append({"kind": Game.ORDER_MAIL, "id": quest["id"], "act": Inbox.ACT_ACCEPT})
	assert(Game.validate("p1", accept)["ok"])
	assert(quest["state"] == Inbox.STATE_NEW, "Bấm nhận đã đổi trạng thái thư ngay")
	# Trả lời hai lần trong một lượt thì hai câu chọi nhau, không nhận.
	var twice := TurnIntent.wait_turn()
	twice.orders.append({"kind": Game.ORDER_MAIL, "id": quest["id"], "act": Inbox.ACT_ACCEPT})
	twice.orders.append({"kind": Game.ORDER_MAIL, "id": quest["id"], "act": Inbox.ACT_DECLINE})
	var clash := Game.validate("p1", twice)
	print("  vừa nhận vừa từ chối một bức -> %s | %s" % [clash["ok"], clash["reason"]])
	assert(not clash["ok"])

	Game.execute_round({"p1": accept.to_dict()})
	print("  sau lượt: %s · %s" % [quest["state"], Inbox.deadline_text(quest, Game.round_number)])
	assert(quest["state"] == Inbox.STATE_ACCEPTED, "Cuối lượt thư mới thật sự được trả lời")
	assert(Inbox.active_quests(an).size() == 1, "Việc đã nhận phải nằm trong danh sách đang làm")

	print("\n=== INBOX: LÀM XONG MỚI CÓ THƯỞNG, VÀ PHẢI TỰ ĐI NHẬN ===")
	# Ép cho việc xong ngay, dù đó là việc gì: điều kiện của từng kiểu nhiệm vụ đã
	# được luật riêng của nó lo, ở đây chỉ soát khâu trả công.
	quest["progress"] = Inbox.target(quest)
	Game.phase = Game.Phase.PLANNING
	var early := TurnIntent.wait_turn()
	early.orders.append({"kind": Game.ORDER_MAIL, "id": quest["id"], "act": Inbox.ACT_CLAIM})
	var refused := Game.validate("p1", early)
	print("  đòi thưởng khi thư còn ghi đang làm -> %s | %s" % [refused["ok"], refused["reason"]])
	assert(not refused["ok"], "Chưa chốt xong thì chưa có gì để nhận")

	Game.execute_round({"p1": TurnIntent.wait_turn().to_dict()})
	print("  cuối lượt thư chuyển sang: %s" % quest["state"])
	assert(quest["state"] == Inbox.STATE_DONE, "Đủ điều kiện thì Giai đoạn Thực thi phải chốt lại")

	var purse := an.money
	var respect := an.reputation
	Game.phase = Game.Phase.PLANNING
	var claim := TurnIntent.wait_turn()
	claim.orders.append({"kind": Game.ORDER_MAIL, "id": quest["id"], "act": Inbox.ACT_CLAIM})
	assert(Game.validate("p1", claim)["ok"])
	assert(an.money == purse, "Bấm nhận thưởng đã trả tiền ngay")
	Game.execute_round({"p1": claim.to_dict()})
	print("  ví %d -> %d $, uy tín %d -> %d" % [purse, an.money, respect, an.reputation])
	assert(quest["state"] == Inbox.STATE_CLAIMED)
	assert(an.money == purse + int((quest["reward"] as Dictionary).get("money", 0)),
		"Tiền công phải vào ví đúng bằng phần thưởng đã hứa")
	assert(an.reputation == respect + int((quest["reward"] as Dictionary).get("reputation", 0)))
	assert(Game.validate("p1", claim)["ok"] == false, "Không lấy thưởng được lần thứ hai")

	print("\n=== INBOX: HAI MÁY NHẬN ĐÚNG NHỮNG BỨC THƯ NHƯ NHAU ===")
	# Thư bốc theo hạt giống ván nên không có gì phải gửi qua mạng: chạy lại ván
	# ấy từ đầu và so từng bức.
	var played := Game.round_number
	var first: Array = []
	for letter: Dictionary in an.mail:
		first.append("%s/%s" % [letter["id"], letter["state"]])
	Game.start_game([{"id": "p1", "name": "An"}], 20260810, 15)
	for i in played:
		Game.phase = Game.Phase.PLANNING
		Game.execute_round({"p1": TurnIntent.wait_turn().to_dict()})
		Game.begin_next_round()
	var second: Array = []
	for letter: Dictionary in (Game.players["p1"] as Player).mail:
		second.append(letter["id"])
	print("  máy A: %s" % [first])
	print("  máy B: %s" % [second])
	for id: String in second:
		assert(first.has("%s/%s" % [id, Inbox.STATE_NEW])
			or first.has("%s/%s" % [id, Inbox.STATE_CLAIMED]),
			"Máy B nhận được bức thư %s mà máy A không có" % id)

	print("\n=== INBOX: THƯ PHẢI TỚI THƯA, VÀ THEO TIẾN TRÌNH CHƠI ===")
	# Chơi liền một quãng dài mà không đụng vào hộp thư: đếm xem người chơi bị
	# gọi bao nhiêu lần, và có bao giờ hai bức dồn vào cùng một lượt không.
	var span := 40
	Game.start_game([{"id": "p1", "name": "An"}], 20260812, 15)
	var quiet: Player = Game.players["p1"]
	for i in span:
		Game.phase = Game.Phase.PLANNING
		Game.execute_round({"p1": TurnIntent.wait_turn().to_dict()})
		Game.begin_next_round()
	var when: Array = []
	var jobs := 0
	for letter: Dictionary in quiet.mail:
		when.push_front(int(letter["round"]))
		if letter["kind"] == Inbox.KIND_QUEST:
			jobs += 1
	print("  %d lượt nhận %d thư (%d lá nhờ việc), ở các lượt %s"
		% [span, quiet.mail.size(), jobs, when])
	assert(quiet.mail.size() <= span / 4,
		"Hộp thư ồn quá: %d bức trong %d lượt" % [quiet.mail.size(), span])
	assert(quiet.mail.size() >= 3, "Hộp thư im quá, cả ván không có gì để đọc")
	for i in range(1, when.size()):
		assert(int(when[i]) > int(when[i - 1]), "Hai bức thư không được rơi vào cùng một lượt")


func _teleport(player_id: String, to: Vector2i) -> void:
	var actor: Player = Game.players[player_id]
	Game.board.tile_at(actor.coord).remove_occupant(player_id)
	actor.coord = to
	actor.discover(to)
	Game.board.tile_at(to).add_occupant(player_id)


## Dựng lại một ván từ đầu với cùng hạt giống, chạy một lượt rồi trả về vị trí
## cuối — mô phỏng hai máy chạy độc lập.
func _replay(seed_value: int, intents: Dictionary) -> Array:
	Game.start_game([{"id": "p1", "name": "An"}, {"id": "p2", "name": "Bình"}], seed_value)
	Game.execute_round(intents)
	var out: Array = []
	for id: String in Game.player_order:
		var actor: Player = Game.players[id]
		out.append("%s@%s/%s/đói%d" % [id, actor.coord, actor.job, actor.hunger])
	return out
