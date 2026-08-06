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
	# Đẩy An ra góc để có hướng chắc chắn ra ngoài bản đồ.
	Game.board.tile_at(an.coord).remove_occupant("p1")
	an.coord = Vector2i(0, 0)
	Game.board.tile_at(an.coord).add_occupant("p1")

	var bad_move := Game.validate("p1", TurnIntent.move_along([Vector2i(0, -1)]))
	print("  đi ra ngoài bản đồ -> %s | %s" % [bad_move["ok"], bad_move["reason"]])
	assert(not bad_move["ok"])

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

	# Số ô mỗi lượt không còn giới hạn, đường dài vẫn hợp lệ nếu liền mạch.
	var long_walk := Game.validate("p1", TurnIntent.move_along(
		[Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0), Vector2i(5, 0)]))
	print("  đi 5 ô liền kề -> %s" % long_walk["ok"])
	assert(long_walk["ok"])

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

	_check_school()
	_check_ride()
	_check_bag()
	_check_history()
	_check_feed()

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
	# Đúng ngần ấy tiền thì đi được, và đi bộ thì bao xa cũng chẳng tốn đồng nào.
	assert(Game.validate("p1", TurnIntent.ride_along(route.slice(0, 4)))["ok"])
	assert(Game.validate("p1", TurnIntent.move_along(route))["ok"])

	print("\n=== GỌI XE: TRẢ BẰNG TIỀN, KHÔNG TRẢ BẰNG SỨC ===")
	var walker := Player.create("p2", "Bình", Player.NO_JOB, Vector2i(2, 6))
	walker.color = Color.WHITE
	Game.players["p2"] = walker
	Game.player_order.append("p2")
	Game.board.tile_at(walker.coord).add_occupant("p2")
	var walk_route: Array[Vector2i] = []
	for i in 4:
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
	print("  đi bộ 4 ô: ví %d $, đói %d, khát %d" % [walker.money, walker.hunger, walker.thirst])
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

	# Lấy ra dùng: cũng phải qua một lượt nữa.
	Game.phase = Game.Phase.PLANNING
	var use := TurnIntent.wait_turn()
	use.order(Game.ORDER_USE, drink)
	assert(Game.validate("p1", use)["ok"])
	Game.execute_round({"p1": use.to_dict()})
	print("  dùng xong: khát %d, trong túi %d món" % [an.thirst, an.item_count()])
	assert(an.thirst == 60 - int(goods["thirst"]), "Dùng xong phải hạ khát đúng mức")
	assert(an.item_count() == 0, "Dùng xong phải hết món trong túi")

	print("\n=== TÚI ĐỒ: KHÔNG ĐẶT QUÁ VÍ, KHÔNG DÙNG ĐỒ KHÔNG CÓ ===")
	Game.phase = Game.Phase.PLANNING
	an.money = int(goods["price"])
	var two := TurnIntent.wait_turn()
	two.order(Game.ORDER_BUY, drink)
	two.order(Game.ORDER_BUY, drink)
	var over := Game.validate("p1", two)
	print("  ví %d $, đặt 2 phần -> %s | %s" % [an.money, over["ok"], over["reason"]])
	assert(not over["ok"])

	var ghost := TurnIntent.wait_turn()
	ghost.order(Game.ORDER_USE, PhoneData.goods_id(0))
	var missing := Game.validate("p1", ghost)
	print("  dùng món không có trong túi -> %s | %s" % [missing["ok"], missing["reason"]])
	assert(not missing["ok"])

	# Mua rồi dùng ngay trong cùng một lượt thì hợp lệ: túi được đếm nhẩm theo
	# đúng thứ tự đã bấm.
	var both := TurnIntent.wait_turn()
	both.order(Game.ORDER_BUY, drink)
	both.order(Game.ORDER_USE, drink)
	print("  mua rồi dùng ngay trong một lượt -> %s" % Game.validate("p1", both)["ok"])
	assert(Game.validate("p1", both)["ok"])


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
