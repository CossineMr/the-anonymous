extends Node

## Kiểm tra vòng lặp lượt: đọc trạng thái, kiểm tra hành động, chốt quyết định
## mà không đụng thế giới, rồi thực thi đồng loạt.

func _ready() -> void:
	# COS không tự đi gieo trong lúc kiểm thử. Một phép thử về ví tiền hay về nút
	# phản đối mà vướng phải một con COS gieo trúng giữa chừng thì nó không còn đo
	# cái nó định đo nữa — mà nó vẫn ĐÚNG, chỉ là đúng theo luật khác. `_check_cos()`
	# tự bật lại trong phần của mình rồi tắt đi.
	Cos.seeding_on = false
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
	for player_id: String in Game.player_order:
		var start_tile := Game.board.tile_at(Game.players[player_id].coord)
		assert(start_tile != null and not start_tile.is_building(),
			"Người chơi %s không được xuất phát trên công trình" % player_id)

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
	var start_rng := RandomNumberGenerator.new()
	start_rng.seed = 20260811
	var safe_starts := tiny.random_coords(tiny.size * tiny.size, start_rng)
	assert(safe_starts.size() == tiny.size * tiny.size,
		"Mọi người chơi phải nhận được một điểm xuất phát")
	for start: Vector2i in safe_starts:
		assert(not tiny.tile_at(start).is_building(),
			"Điểm xuất phát %s không được nằm trên công trình" % start)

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
	_check_situation_filter()
	_check_newsroom()
	_check_sports()
	_check_school()
	_check_restaurant()
	_check_restaurant_screen()
	_check_food_app()
	_check_fastfood()
	_check_tea_stall()
	await _check_tea_stall_bench()
	_check_cafe()
	await _check_cafe_bench()
	_check_hospital()
	_check_rent_house()
	_check_ride()
	_check_bag()
	_check_history()
	_check_feed()
	_check_inbox()
	await _check_missions()
	_check_cos()

	print("\n=== READOUT: ĐƯỜNG ỐNG THẲNG KHI CHƯA AI BẺ ===")
	Readout.clear()
	assert(Readout.name_of(Readout.SCOPE_RESTAURANT, "o1", "Phở bò") == "Phở bò",
		"Chưa bẻ thì hỏi gì trả về nấy")
	assert(Readout.amount(Readout.SCOPE_RESTAURANT, "o1", Readout.FIELD_TOTAL, 70) == 70)
	assert(Readout.money(Readout.SCOPE_NGON_GO, "g1", Readout.FIELD_PRICE, 35) == "35 $",
		"Đuôi tiền chỉ viết ở một chỗ")
	assert(not Readout.is_bent(Readout.SCOPE_RESTAURANT, "o1", Readout.FIELD_NAME))

	print("\n=== READOUT: BẺ ĐÚNG MỘT Ô CHỮ, KHÔNG ĐỤNG Ô BÊN CẠNH ===")
	Readout.bend(Readout.SCOPE_RESTAURANT, "o1", Readout.FIELD_NAME, "Phở gà")
	Readout.bend(Readout.SCOPE_RESTAURANT, "o1", Readout.FIELD_TOTAL, 90)
	print("  bẻ tên+tiền của đơn o1 ở màn quán ăn:")
	print("    o1 tên  -> %s (thật: Phở bò)"
		% Readout.name_of(Readout.SCOPE_RESTAURANT, "o1", "Phở bò"))
	print("    o1 tiền -> %s (thật: 70 $)"
		% Readout.money(Readout.SCOPE_RESTAURANT, "o1", Readout.FIELD_TOTAL, 70))
	print("    o2 tên  -> %s · Ngon Go o1 -> %s"
		% [Readout.name_of(Readout.SCOPE_RESTAURANT, "o2", "Bún chả"),
			Readout.name_of(Readout.SCOPE_NGON_GO, "o1", "Phở bò")])
	assert(Readout.name_of(Readout.SCOPE_RESTAURANT, "o1", "Phở bò") == "Phở gà")
	assert(Readout.money(Readout.SCOPE_RESTAURANT, "o1", Readout.FIELD_TOTAL, 70) == "90 $")
	# Ba phần của một chỗ hiển thị phải khớp cả ba thì mới bẻ: khác đơn, khác loại
	# ô, hay khác màn hình đều là chỗ khác.
	assert(Readout.name_of(Readout.SCOPE_RESTAURANT, "o2", "Bún chả") == "Bún chả",
		"Bẻ đơn này không được đụng đơn kia")
	assert(Readout.name_of(Readout.SCOPE_NGON_GO, "o1", "Phở bò") == "Phở bò",
		"Bẻ màn hình này không được đụng màn hình kia")
	assert(Readout.amount(Readout.SCOPE_RESTAURANT, "o1", Readout.FIELD_PAID, 70) == 70,
		"Bẻ ô thành tiền không được đụng ô khách đã trả")

	Readout.unbend(Readout.SCOPE_RESTAURANT, "o1", Readout.FIELD_NAME)
	assert(Readout.name_of(Readout.SCOPE_RESTAURANT, "o1", "Phở bò") == "Phở bò",
		"Gỡ lệnh bẻ là ô chữ về lại sự thật")
	Readout.bend(Readout.SCOPE_NGON_GO, "g9", Readout.FIELD_PRICE, 1)
	Readout.clear(Readout.SCOPE_RESTAURANT)
	assert(Readout.amount(Readout.SCOPE_RESTAURANT, "o1", Readout.FIELD_TOTAL, 70) == 70
			and Readout.amount(Readout.SCOPE_NGON_GO, "g9", Readout.FIELD_PRICE, 20) == 1,
		"Dọn một màn hình thì chỉ màn hình ấy sạch")
	Readout.clear()
	assert(not Readout.is_bent(Readout.SCOPE_NGON_GO, "g9", Readout.FIELD_PRICE))
	# Ván mới phải tự dọn, vì kho lệnh bẻ là static nên nó sống qua cả lần chơi.
	Readout.bend(Readout.SCOPE_CAFE, "c1", Readout.FIELD_NAME, "Trà sữa")
	Game.start_game([{"id": "p1", "name": "An"}], 20260101, 15)
	print("  mở ván mới -> còn lệnh bẻ nào không: %s"
		% Readout.is_bent(Readout.SCOPE_CAFE, "c1", Readout.FIELD_NAME))
	assert(not Readout.is_bent(Readout.SCOPE_CAFE, "c1", Readout.FIELD_NAME),
		"Mở ván mới là mọi lệnh bẻ của ván trước phải bay hết")

	print("\n=== BIỂU TƯỢNG TÚI ĐỒ: BẤM XONG PHẢI VỀ LẠI TẤM ẢNH THƯỜNG ===")
	# Nút thường của Godot bấm xong là giữ tiêu điểm, mà bản trước coi "đang có
	# tiêu điểm" cũng là một dạng chạm tay — nên bấm để đóng túi xong, tấm ảnh kẹt
	# luôn ở BAG_TOUCH dù chuột đã rời đi.
	var bag_icon := ArtButton.make(Sticker.BAG, Sticker.BAG_TOUCH, 44.0, "Túi đồ")
	add_child(bag_icon)
	bag_icon.active = true
	assert(bag_icon.focus_mode == Control.FOCUS_NONE,
		"Biểu tượng túi đồ không được nhận tiêu điểm")
	bag_icon.active = false
	await get_tree().process_frame
	print("  đóng túi -> đang mở=%s, có tiêu điểm=%s, con trỏ chỉ vào=%s"
		% [bag_icon.active, bag_icon.has_focus(), bag_icon.is_hovered()])
	assert(not bag_icon.has_focus(),
		"Bấm xong nút không được giữ tiêu điểm, nếu không ảnh kẹt ở trạng thái chạm tay")
	assert(not bag_icon.active and not bag_icon.is_hovered(),
		"Đóng cửa sổ rồi mà chuột đã rời đi thì không còn cớ gì để sáng nữa")
	bag_icon.queue_free()

	print("\n=== TÚI ĐỒ: HÀNG MỚI VỀ THÌ CÓ CHẤM BÁO, MỞ TÚI RA LÀ TẮT ===")
	var owner: Player = Player.create("p1", "An", Player.NO_JOB, Vector2i.ZERO)
	assert(owner.fresh_goods == 0, "Túi trống thì không có gì để báo")
	owner.store_goods({"id": "food:0", "name": "Bánh mì", "price": 10})
	owner.store_goods({"id": "food:0", "name": "Bánh mì", "price": 10})
	owner.store_goods({"id": "food:1", "name": "Trà đá", "price": 11})
	print("  ba món về túi -> chấm báo %d, túi có %d loại"
		% [owner.fresh_goods, owner.inventory.size()])
	assert(owner.fresh_goods == 3, "Đếm từng món về, kể cả món trùng loại")
	owner.clear_fresh_goods()
	assert(owner.fresh_goods == 0, "Mở túi ra là chấm tắt")

	print("\n=== FAST FOOD: MỖI ĐƠN MỘT MÀU RIÊNG ===")
	var tints: Array = []
	for i in 7:
		tints.append(FastfoodEvent.index_color(i))
	print("  bảy đơn -> %s" % [tints])
	assert(tints.slice(0, 5).size() == 5)
	for i in 5:
		for j in range(i + 1, 5):
			assert(tints[i] != tints[j], "Năm đơn đầu phải năm màu khác nhau")
	assert(tints[5] == tints[0] and tints[6] == tints[1],
		"Quá năm đơn thì màu xoay vòng chứ không hết màu")

	print("\n=== TẠM DỪNG: ĐỒNG HỒ ĐỨNG LẠI, VÀ CHỈ CHO VÁN MỘT MÌNH ===")
	Game.start_game([{"id": "p1", "name": "An"}], 20261201)
	Lobby.in_match = true
	Lobby.planning_left = 30.0
	assert(Lobby.may_pause(), "Chơi một mình thì tạm dừng được")
	assert(Lobby.toggle_pause(), "Bấm lần đầu là dừng")
	var frozen := Lobby.planning_left
	Lobby._process(5.0)
	print("  dừng 5 giây: đồng hồ %0.1f -> %0.1f" % [frozen, Lobby.planning_left])
	assert(is_equal_approx(Lobby.planning_left, frozen), "Đang dừng thì đồng hồ không chạy")
	assert(not Lobby.toggle_pause(), "Bấm lần nữa là chạy tiếp")
	Lobby._process(5.0)
	print("  chạy tiếp 5 giây: đồng hồ còn %0.1f" % Lobby.planning_left)
	assert(Lobby.planning_left < frozen, "Chạy tiếp thì đồng hồ đếm lại")
	Lobby.in_match = false
	Lobby.paused = false
	assert(not Lobby.may_pause(), "Chưa vào ván thì không có gì để dừng")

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
	# Bốn lượt của khoá phải cho ra ba buổi tập KHÁC nhau rồi mới tới ngày tổng
	# kết. Bản trước đếm buổi theo số buổi chứ không theo độ dài khoá nên lượt 1
	# và lượt 2 cùng ra "làm quen với thể lực".
	var lessons: Array = []
	for i in 4:
		lessons.append(SportsEvent.session(an).get("id", ""))
		Game.begin_next_round()
		Game.phase = Game.Phase.PLANNING
		var results := Game.execute_round({"p1": TurnIntent.wait_turn().to_dict()})
		for result: Dictionary in results:
			if result.get("kind", "") == "sports" and result.get("done", false):
				closing = result["text"]
	print("  bốn lượt lần lượt gặp: %s" % [lessons])
	assert(lessons == ["buoi_1", "buoi_2", "buoi_3", "tong_ket"],
		"Ba buổi tập khác nhau rồi mới tới ngày tổng kết, không buổi nào lặp lại")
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


## Ô quán ăn: từ khách ghé thăm tới nhân viên quán, rồi từng ca làm trong bếp.
##
## Kiểm phần LUẬT của ca chứ không kiểm cái màn hình: bàn tay người chơi trên
## thanh gia tốc thì không giả lập được, nên chỗ nào cần điểm bếp thì đưa thẳng
## con số vào bản báo cáo, đúng như màn hình sẽ gửi lên.
func _check_restaurant() -> void:
	print("\n=== QUÁN ĂN: TÌNH HUỐNG LỌC DẦN TỚI BẢNG TUYỂN DỤNG ===")
	Game.start_game([{"id": "p1", "name": "An"}, {"id": "p2", "name": "Bình"}], 20260820, 15)
	var an: Player = Game.players["p1"]
	var binh: Player = Game.players["p2"]
	_teleport("p1", Game.board.coord_of_building(RestaurantEvent.BUILDING_ID))
	Game.shift_resolved.connect(_on_shift_for_test)
	assert(RestaurantEvent.data().get("situations", []).size() == 5,
		"Tài liệu thiết kế nêu đúng 5 tình huống")
	assert(RestaurantEvent.dishes().size() == 25, "Bể món ăn phải đủ 25 món")

	# Cũng như tòa soạn: bảng tuyển dụng không rụng, nên danh sách phải nạp lại khi
	# gặp hết lượt mấy tình huống thường — nếu không thì ghé lần nào cũng chỉ ra nó.
	var landed := {}
	for i in 30:
		var id: String = RestaurantEvent.situation(an,
			Game.event_rng(Game.RESTAURANT_PURPOSE, "p1")).get("id", "")
		landed[id] = int(landed.get(id, 0)) + 1
		Game.phase = Game.Phase.PLANNING
		Game.execute_round({"p1": TurnIntent.interact(RestaurantEvent.ACT_LEAVE).to_dict()})
		Game.begin_next_round()
	print("  ghé 30 lần: %s" % [landed])
	assert(landed.size() == 5, "Ghé đủ nhiều thì cả năm tình huống đều phải gặp lại")
	assert(int(landed.get("tuyen_dung", 0)) < 15,
		"Bảng tuyển dụng không được chiếm quá nửa số lần ghé")

	print("\n=== CẨM NANG: MỌI CÔNG THỨC CHỈ DÙNG NGUYÊN LIỆU CÓ THẬT TRÊN KỆ ===")
	var shelf := RestaurantEvent.ingredients()
	print("  %d nguyên liệu chia %d nhóm" % [shelf.size(), RestaurantEvent.groups().size()])
	assert(shelf.size() >= 79, "Danh sách tổng hợp của cẩm nang có 79 nguyên liệu")
	for entry: Dictionary in RestaurantEvent.dishes():
		var dish_id: String = entry.get("id", "")
		var need := RestaurantEvent.recipe(dish_id)
		assert(not need.is_empty(), "%s chưa có công thức" % dish_id)
		for id: String in need:
			assert(shelf.has(id),
				"Công thức %s gọi nguyên liệu %s không có trên kệ" % [dish_id, id])

	print("\n=== QUÁN ĂN: BẢNG TUYỂN DỤNG CHỈ HIỆN VỚI NGƯỜI CÒN XIN VIỆC ĐƯỢC ===")
	var notice := {}
	for entry: Dictionary in RestaurantEvent.data().get("situations", []):
		if entry.get("recruit", false):
			notice = entry
	var notice_id: String = notice.get("id", "")
	assert(SituationFilter.is_open(RestaurantEvent.filter(binh), binh, notice_id),
		"Người chưa có việc phải thấy bảng tuyển dụng")
	binh.job = "teacher"
	assert(not SituationFilter.is_open(RestaurantEvent.filter(binh), binh, notice_id),
		"Người đang có việc thì thôi mời")
	binh.job = Player.NO_JOB
	binh.add_flag(RestaurantEvent.FORMER_FLAG)
	assert(not SituationFilter.is_open(RestaurantEvent.filter(binh), binh, notice_id),
		"Người từng làm ở quán rồi cũng thôi")
	binh.remove_flag(RestaurantEvent.FORMER_FLAG)

	print("\n=== QUÁN ĂN: ĐĂNG KÍ LÀ NHẬN VIỆC, KHOÁ ĐÚNG 10 LƯỢT, CÓ MENU BAN ĐẦU ===")
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": TurnIntent.interact(RestaurantEvent.ACT_APPLY).to_dict()})
	print("  nghề=%s lương=%d khoá=%d lượt uy tín nghề=%d"
		% [an.job, an.salary, an.busy_left, an.career])
	assert(an.job == RestaurantEvent.JOB, "Quán thiếu người thì ghi tên là nhận")
	assert(an.busy_left == RestaurantEvent.lock_turns(),
		"Hợp đồng phải khoá đúng %d lượt" % RestaurantEvent.lock_turns())
	assert(Game.shop_menu().size() == RestaurantEvent.menu_size(),
		"Quán phải tự bốc %d món làm menu ban đầu" % RestaurantEvent.menu_size())
	assert(not Game.check_legality("p1", TurnIntent.move_along([an.coord + Vector2i(1, 0)]))["ok"],
		"Đang trong hợp đồng thì không đi đâu được")

	print("\n=== NGON GO: CẢ BÀN NHÌN THẤY MENU QUÁN ĐANG TREO ===")
	var listing := PhoneData.listing()
	var on_app: Array = []
	for card: Dictionary in listing:
		if String(card.get("id", "")).begins_with(PhoneData.SHOP_PREFIX):
			on_app.append(String(card["id"]).trim_prefix(PhoneData.SHOP_PREFIX))
	print("  Ngon Go có %d món, trong đó %d món của quán" % [listing.size(), on_app.size()])
	assert(on_app == Game.shop_menu(), "Ngon Go phải treo đúng menu quán đang công khai")
	var first: Dictionary = PhoneData.goods(PhoneData.shop_goods_id(on_app[0]))
	assert(int(first["price"]) == RestaurantEvent.dish_price(on_app[0]),
		"Giá trên Ngon Go phải đúng giá món của quán")

	print("\n=== QUÁN ĂN: HAI CA THỬ VIỆC — KHÁCH MÁY TRẢ ĐÚNG GIÁ ===")
	for i in RestaurantEvent.training_turns():
		Game.begin_next_round()
		assert(RestaurantEvent.is_training(an), "Hai ca đầu phải là thử việc")
		var queue := Game.restaurant_order_queue("p1")
		assert(queue.size() == 1, "Thử việc thì mỗi ca đúng một đơn cho quen tay")
		var order: Dictionary = queue[0]
		print("  ca %d: %s ×%d · menu %d $ · khách trả %d $" % [
			RestaurantEvent.shift_index(an), RestaurantEvent.dish_name(order["dish"]),
			int(order["qty"]), int(order["official"]) * int(order["qty"]),
			int(order["paid"])])
		# Đơn chỉ giữ sự thật, và khách máy thì trả đúng giá niêm yết. Máy của người
		# đứng quầy đang sạch nên con số hiện trên đơn cũng khớp nốt — không nút
		# báo lỗi thanh toán nào ở màn này nữa, thẻ đơn chỉ còn để đọc.
		assert(not RestaurantEvent.really_off(order))
		assert(Game.restaurant_menu_task("p1").is_empty(), "Thử việc thì chưa phải đổi menu")
		_serve("p1", 400)
	assert(not RestaurantEvent.is_training(an), "Qua hai ca là hết thử việc")

	print("\n=== CHẢO: KHÍT CÔNG THỨC NÀO THÌ RA MÓN ẤY, THỪA THIẾU LÀ KHÔNG RA GÌ ===")
	var probe_dish := "pho_bo"
	var full := RestaurantEvent.recipe(probe_dish)
	print("  %d nguyên liệu của %s -> %s" % [full.size(),
		RestaurantEvent.dish_name(probe_dish),
		RestaurantEvent.dish_name(RestaurantEvent.dish_for_ingredients(full))])
	assert(RestaurantEvent.dish_for_ingredients(full) == probe_dish)
	assert(RestaurantEvent.dish_for_ingredients(full.slice(0, full.size() - 1)).is_empty(),
		"Thiếu một thứ thì chảo không ra món nào")
	assert(RestaurantEvent.dish_for_ingredients(full + ["que"]).is_empty()
			or not full.has("que"),
		"Thừa một thứ thì cũng không ra món nào")

	print("\n=== BẾP: BỐN LẦN CANH VẠCH QUYẾT ĐỊNH UY TÍN NGHỀ ===")
	print("  đúng tâm %d điểm · sát tâm %d · gần %d · trượt %d" % [
		RestaurantEvent.cook_score(0.0), RestaurantEvent.cook_score(0.08),
		RestaurantEvent.cook_score(0.15), RestaurantEvent.cook_score(0.5)])
	assert(RestaurantEvent.cook_score(0.0) > RestaurantEvent.cook_score(0.08))
	assert(RestaurantEvent.cook_score(0.08) > RestaurantEvent.cook_score(0.15))
	assert(RestaurantEvent.cook_score(0.15) > RestaurantEvent.cook_score(0.5))
	for probe: Array in [[380, 1], [250, 0], [150, -1], [40, -2]]:
		var band := RestaurantEvent.cook_band(int(probe[0]))
		print("  %d điểm -> uy tín nghề %+d" % [int(probe[0]), int(band["career"])])
		assert(int(band["career"]) == int(probe[1]), "Bậc điểm bếp không khớp thiết kế")
	# Vạch chạy nhanh dần qua từng lần canh.
	for i in RestaurantEvent.cook_rounds() - 1:
		assert(RestaurantEvent.cook_speed(i) < RestaurantEvent.cook_speed(i + 1),
			"Lần canh sau phải nhanh hơn lần trước")

	print("\n=== COS: MÁY SẠCH THÌ KHÔNG MỘT CON SỐ NÀO BỊ ĐỤNG ===")
	# Đây là ràng buộc chặt nhất của cả cơ chế. Không nhiễm thì không có ngoại lệ
	# nào: đơn của khách máy luôn khớp giá, và ứng dụng luôn hiện giá thật. Nhờ vậy
	# "bị COS" mới đúng nghĩa là "có nguy cơ nhận tin đã bị đổi".
	Readout.clear()
	Cos.cleanse(an)
	var dressed := 0
	var any_dish: String = RestaurantEvent.dishes()[0].get("id", "")
	for i in 300:
		var raw := {"id": "cos%d" % i, "dish": any_dish, "qty": 1}
		var dish_order := RestaurantEvent.dress_order(an, raw, _seeded(9000 + i))
		dressed += 1
		assert(int(dish_order["paid"])
				== int(dish_order["official"]) * int(dish_order["qty"]),
			"Khách máy phải trả đúng giá niêm yết")
		assert(not RestaurantEvent.really_off(dish_order),
			"Máy sạch (cả khách lẫn quầy) thì không đơn nào lệch")
	var honest := 0
	for item: Dictionary in PhoneData.listing():
		var goods_id: String = item.get("id", "")
		var real := int(item.get("price", 0))
		assert(Cos.price_seen(an, Cos.goods_key(goods_id), real) == real,
			"Máy sạch mà giá %s đã bị bẻ" % goods_id)
		honest += 1
	print("  %d đơn khách máy + %d món trên Ngon Go: không con số nào bị đụng"
		% [dressed, honest])

	print("\n=== COS: BỐC TẤT ĐỊNH, VÀ MỖI LƯỢT BỐC LẠI ===")
	Cos.infect(an, Game.round_number)
	assert(Cos.infected(an), "Gieo xong thì máy phải nhiễm")
	# Hỏi hai lần trong CÙNG một lượt phải ra y hệt: giao diện dựng lại chục lần
	# mà con số nhảy là tự nó tố cáo COS.
	var shown_now: Array = []
	var shown_twice: Array = []
	var moved := 0
	for item: Dictionary in PhoneData.listing():
		var item_id: String = item.get("id", "")
		var real := int(item.get("price", 0))
		shown_now.append(Cos.price_seen(an, Cos.goods_key(item_id), real))
		shown_twice.append(Cos.price_seen(an, Cos.goods_key(item_id), real))
		if int(shown_now[-1]) != real:
			moved += 1
	assert(shown_now == shown_twice, "Trong một lượt thì con số phải đứng yên")
	print("  %d/%d món bị bẻ trong lượt này (xác suất chặn %d %%)"
		% [moved, shown_now.size(), int(Cos.INTERCEPT_CHANCE * 100.0)])

	# Sang lượt khác là một lần truyền tin mới. Không đòi con số phải KHÁC — chặn
	# hay không là chuyện của xác suất — nhưng qua nhiều lượt thì một mã hàng bất
	# kỳ phải đọc ra được nhiều hơn một giá trị, không thì "mỗi lượt bốc lại" chỉ
	# là lời nói suông.
	var probe_id: String = PhoneData.listing()[0].get("id", "")
	var probe_real := int(PhoneData.listing()[0].get("price", 0))
	var was_round := Game.round_number
	var seen_values := {}
	for r in 20:
		Game.round_number = was_round + r
		seen_values[Cos.price_seen(an, Cos.goods_key(probe_id), probe_real)] = true
	Game.round_number = was_round
	print("  qua 20 lượt, %s đọc ra %d giá trị khác nhau" % [probe_id, seen_values.size()])
	assert(seen_values.size() > 1, "Mỗi lượt phải là một lần truyền tin mới")
	assert(seen_values.has(probe_real), "Có lượt COS không chặn thì phải ra giá thật")

	print("\n=== COS: ĐƠN GHI SẴN LỜI NÓI DỐI, NGƯỜI ĐỨNG QUẦY KHÔNG CÒN CÁCH NÀO BIẾT ===")
	# Không còn Readout cho đơn hàng nữa: từ giờ COS nướng thẳng lệch giá / lệch
	# món vào chính đơn ngay lúc nó dựng lên, qua hai lớp độc lập — khách mua và
	# người đứng quầy — xem `RestaurantEvent.dress_order()`.
	Cos.cleanse(an)
	Cos.cleanse(binh)

	# Khách là người chơi (Bình) nhưng máy Bình sạch: đơn phải trung thực dù có
	# "buyer" gắn vào, vì infected() đòi hỏi thật.
	var honest_buyer := 0
	for i in 200:
		var raw := {"id": "buy%d" % i, "dish": any_dish, "qty": 1, "buyer": "p2"}
		var order := RestaurantEvent.dress_order(an, raw, _seeded(9100 + i))
		assert(not RestaurantEvent.really_off(order), "Khách sạch thì đơn phải khớp giá")
		assert(order["dish"] == any_dish, "Khách sạch thì tên món trên đơn phải thật")
		honest_buyer += 1

	# Nhiễm máy Bình (khách mua): đơn tới quầy phải có lúc lệch giá, có lúc lệch
	# món — độc lập với việc máy người đứng quầy (An) vẫn đang sạch.
	Cos.infect(binh, Game.round_number)
	var buyer_paid_off := 0
	var buyer_dish_off := 0
	for i in 300:
		var raw := {"id": "buy%d" % i, "dish": any_dish, "qty": 1, "buyer": "p2"}
		var order := RestaurantEvent.dress_order(an, raw, _seeded(9400 + i))
		if RestaurantEvent.really_off(order):
			buyer_paid_off += 1
		if order["dish"] != any_dish:
			buyer_dish_off += 1
	print("  khách nhiễm, quầy sạch, %d đơn: %d lệch giá, %d lệch tên món"
		% [300, buyer_paid_off, buyer_dish_off])
	assert(buyer_paid_off > 0 and buyer_dish_off > 0,
		"Máy khách nhiễm thì phải có lúc đơn tới quầy sai giá, sai tên món")
	assert(buyer_paid_off < 300 and buyer_dish_off < 300,
		"COS chỉ chặn một phần luồng tin, không phải mọi lần")
	Cos.cleanse(binh)

	# Khách máy (không phải người chơi) nhưng người ĐỨNG QUẦY (An) nhiễm: đơn vẫn
	# phải lệch được, vì lớp thứ hai đứng độc lập với lớp thứ nhất.
	Cos.infect(an, Game.round_number)
	var staff_paid_off := 0
	var staff_dish_off := 0
	for i in 300:
		var raw := {"id": "npc%d" % i, "dish": any_dish, "qty": 1}
		var order := RestaurantEvent.dress_order(an, raw, _seeded(9700 + i))
		if RestaurantEvent.really_off(order):
			staff_paid_off += 1
		if order["dish"] != any_dish:
			staff_dish_off += 1
	print("  khách máy, quầy nhiễm, %d đơn: %d lệch giá, %d lệch tên món"
		% [300, staff_paid_off, staff_dish_off])
	assert(staff_paid_off > 0 and staff_dish_off > 0,
		"Máy quầy nhiễm thì phải tự thấy lệch cả trên đơn của khách máy")

	# Tất định: dựng lại đúng một đơn hai lần với cùng hạt giống ván phải ra đúng
	# một kết quả — không thì hai máy trong ván sẽ đọc hai đơn khác nhau.
	var raw_probe := {"id": "buy7", "dish": any_dish, "qty": 1, "buyer": "p2"}
	Cos.infect(binh, Game.round_number)
	var first_pass := RestaurantEvent.dress_order(an, raw_probe, _seeded(1))
	var second_pass := RestaurantEvent.dress_order(an, raw_probe, _seeded(2))
	assert(first_pass["paid"] == second_pass["paid"] and first_pass["dish"] == second_pass["dish"],
		"Cùng một đơn, cùng một lượt thì phải bốc ra đúng một kết quả dù rng ngoài khác nhau")

	Cos.cleanse(an)
	Cos.cleanse(binh)
	print("  %d đơn khách sạch không lệch — hàm giữ đúng khi 'buyer' có gắn mà máy sạch"
		% honest_buyer)

	print("\n=== QUÁN ĂN: TỚI CA THỨ BA MỚI PHẢI ĐỔI MENU, VÀ MENU LÊN SÓNG Ở CA SAU ===")
	var changes := 0
	for i in 5:
		Game.begin_next_round()
		var w := RestaurantEvent.work_shift_number(an)
		var before := Game.shop_menu().duplicate()
		var task := Game.restaurant_menu_task("p1")
		var seen_by_table: Array = []
		for card: Dictionary in PhoneData.listing():
			if String(card.get("id", "")).begins_with(PhoneData.SHOP_PREFIX):
				seen_by_table.append(String(card["id"]).trim_prefix(PhoneData.SHOP_PREFIX))
		assert(seen_by_table == before, "Trong lượt này cả bàn vẫn phải thấy menu cũ")
		print("  ca làm thật %d: đổi menu=%s" % [w, not task.is_empty()])
		assert(task.is_empty() == (w != 3 and w != 5 and w != 7),
			"Nhiệm vụ menu phải rơi vào ca làm thật thứ 3, 5, 7")
		_serve("p1", 400, task)
		if not task.is_empty():
			changes += 1
			assert(Game.shop_menu() == task,
				"Menu mới phải đúng năm món quán yêu cầu")
			assert(Game.shop_menu() != before, "Menu phải thật sự đổi")
	assert(changes == 2, "Năm ca làm thật đầu có đúng hai lần đổi menu: ca 3 và ca 5")
	assert(an.career == RestaurantEvent.career_max(),
		"Làm đúng hết thì uy tín nghề phải chạm đỉnh")

	print("\n=== QUÁN ĂN: QUÁ GIỜ LÀM NỐT THÌ HỆ THỐNG TỰ GỬI MÓN VÀ PHẠT ===")
	Game.begin_next_round()
	var before_career := an.career
	Game.phase = Game.Phase.PLANNING
	var out := Game.execute_round({"p1": TurnIntent.wait_turn().to_dict()})
	var got_overtime := false
	for result: Dictionary in out:
		if result.get("kind", "") == "eatery" and result.get("overtime", false):
			got_overtime = true
	print("  hết lượt mà ca chưa xong -> được làm nốt: %s, giai đoạn thực thi dài %.1f giây"
		% [got_overtime, Game.execution_seconds])
	assert(got_overtime, "Ca chưa xong thì phải được làm nốt trong Giai đoạn Thực thi")
	assert(Game.execution_seconds >= RestaurantEvent.overtime_seconds(),
		"Giai đoạn Thực thi phải đủ dài cho %d giây làm nốt"
		% int(RestaurantEvent.overtime_seconds()))
	Game.begin_next_round()
	print("  không kịp: uy tín nghề %d -> %d" % [before_career, an.career])
	assert(an.career == before_career - int(RestaurantEvent.work()["overtime_penalty"]),
		"Quá giờ mà chưa xong thì bị phạt đúng một điểm")

	print("\n=== QUÁN ĂN: HẾT HỢP ĐỒNG THÌ TỰ DO, VÀ QUÁN KHÔNG NHẬN LẠI ===")
	print("  vào chặng cuối: ca %d/%d · còn khoá %d lượt · uy tín nghề %d" % [
		RestaurantEvent.shift_index(an), RestaurantEvent.contract_turns(an),
		an.busy_left, an.career])
	while an.is_busy():
		Game.begin_next_round()
		_serve("p1", 400, Game.restaurant_menu_task("p1"))
	print("  %s" % _last_shift.get("title", ""))
	assert(_last_shift.get("done", false), "Ca cuối phải khép lại hợp đồng")
	assert(not _last_shift.get("offer", false),
		"Đã lỡ một ca quá giờ thì không còn được mời ở lại")
	assert(not an.has_job() and an.former_job == RestaurantEvent.JOB)
	assert(an.work_state.is_empty(), "Hết việc thì dọn sạch trạng thái công việc")
	assert(an.has_flag(RestaurantEvent.FORMER_FLAG) and not RestaurantEvent.can_apply(an))
	Game.begin_next_round()
	Game.phase = Game.Phase.PLANNING
	assert(Game.check_legality("p1", TurnIntent.move_along([an.coord + Vector2i(1, 0)]))["ok"],
		"Hết hợp đồng là đi lại được như thường")

	print("\n=== QUÁN ĂN: GIỮ TAY NGHỀ ĐỈNH SUỐT HỢP ĐỒNG THÌ ĐƯỢC MỜI Ở LẠI ===")
	Game.start_game([{"id": "p1", "name": "An"}], 20260822, 15)
	var gioi: Player = Game.players["p1"]
	_teleport("p1", Game.board.coord_of_building(RestaurantEvent.BUILDING_ID))
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": TurnIntent.interact(RestaurantEvent.ACT_APPLY).to_dict()})
	_last_shift = {}
	while gioi.is_busy():
		Game.begin_next_round()
		_serve("p1", 400, Game.restaurant_menu_task("p1"))
	print("  đi trọn %d ca không sai đơn nào: uy tín nghề %d/%d · được mời ở lại: %s" % [
		RestaurantEvent.contract_turns(gioi), gioi.career, RestaurantEvent.career_max(),
		_last_shift.get("offer", false)])
	assert(_last_shift.get("offer", false), "Tay nghề đỉnh suốt hợp đồng thì phải được mời ở lại")
	assert(RestaurantEvent.offer_open(gioi), "Lời mời phải đang chờ trả lời")
	var was := RestaurantEvent.contract_turns(gioi)
	Game.apply_extend("p1", true)
	print("  nhận lời: hợp đồng %d -> %d ca, khoá thêm %d lượt"
		% [was, RestaurantEvent.contract_turns(gioi), gioi.busy_left])
	assert(RestaurantEvent.contract_turns(gioi) == was + RestaurantEvent.extension_turns())
	assert(gioi.busy_left == RestaurantEvent.extension_turns() and gioi.has_job())
	assert(not RestaurantEvent.offer_open(gioi), "Trả lời rồi thì lời mời khép lại")
	assert(not RestaurantEvent.may_extend(gioi), "Chỉ được mời ở lại đúng một lần")

	print("\n=== QUÁN ĂN: KHÔNG TRẢ LỜI LỜI MỜI THÌ COI NHƯ TỪ CHỐI ===")
	Game.start_game([{"id": "p1", "name": "An"}], 20260823, 15)
	var ngai: Player = Game.players["p1"]
	_teleport("p1", Game.board.coord_of_building(RestaurantEvent.BUILDING_ID))
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": TurnIntent.interact(RestaurantEvent.ACT_APPLY).to_dict()})
	while ngai.is_busy():
		Game.begin_next_round()
		_serve("p1", 400, Game.restaurant_menu_task("p1"))
	assert(RestaurantEvent.offer_open(ngai))
	Game.begin_next_round()
	print("  bỏ lửng lời mời -> nghề=%s, cựu nghề=%s" % [ngai.job, ngai.former_job])
	assert(not ngai.has_job() and ngai.former_job == RestaurantEvent.JOB,
		"Bỏ lửng lời mời thì lượt sau chủ quán tự hiểu là từ chối")

	print("\n=== QUÁN ĂN: LÀM BÉT MÃI THÌ BỊ ĐUỔI, VÀ QUÁN KHÔNG NHẬN LẠI ===")
	Game.start_game([{"id": "p1", "name": "An"}], 20260821, 15)
	var chi: Player = Game.players["p1"]
	_teleport("p1", Game.board.coord_of_building(RestaurantEvent.BUILDING_ID))
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": TurnIntent.interact(RestaurantEvent.ACT_APPLY).to_dict()})
	_last_shift = {}
	var shifts := 0
	while chi.is_busy() and shifts < RestaurantEvent.lock_turns():
		Game.begin_next_round()
		_serve("p1", 0)
		shifts += 1
		if _last_shift.get("fired", false):
			break
	print("  bét %d ca: %s" % [shifts, _last_shift.get("title", "")])
	assert(_last_shift.get("fired", false), "Cạn uy tín nghề là mất việc ngay trong ca")
	assert(not chi.has_job() and not chi.is_busy(), "Mất việc thì cũng hết bị khoá chân")
	assert(chi.reputation < Player.START_REPUTATION, "Bị đuổi thì mất cả uy tín công dân")
	assert(chi.has_flag(RestaurantEvent.FORMER_FLAG) and not RestaurantEvent.can_apply(chi),
		"Bị đuổi rồi thì không bao giờ vào làm lại được")

	print("\n=== QUÁN KHÔNG NGƯỜI LÀM: VẪN ĐỔI MENU, VẪN NHẬN ĐƠN, CHỈ LÀ KHÔNG CÓ COS ===")
	assert(Game.restaurant_staff() == null, "Bị đuổi rồi thì quán đang trống người")
	var still := Game.shop_menu().duplicate()
	print("  menu vẫn treo %d món dù quán không ai làm" % still.size())
	assert(still.size() == RestaurantEvent.menu_size(),
		"Quán vẫn phải treo menu để khách còn đặt được")
	var rotated := false
	for i in RestaurantEvent.menu_every() + 1:
		Game.phase = Game.Phase.PLANNING
		Game.execute_round({"p1": TurnIntent.wait_turn().to_dict()})
		Game.begin_next_round()
		if Game.shop_menu() != still:
			rotated = true
	print("  sau %d lượt: quán tự đổi menu = %s, đang có %d đơn trên máy" % [
		RestaurantEvent.menu_every() + 1, rotated, Game.restaurant_orders.size()])
	assert(rotated, "Không có ai làm thì quán vẫn tự đổi menu theo nhịp cũ")
	assert(not Game.restaurant_orders.is_empty(),
		"Quán trống người vẫn phải nhận đơn, khách không được biết bếp có ai hay không")
	for entry: Dictionary in Game.restaurant_orders:
		assert(int(entry.get("paid", 0))
				== int(entry.get("official", 0)) * int(entry.get("qty", 1)),
			"Khách máy trả đúng giá niêm yết, quán có người hay không cũng vậy")
	assert(Game.restaurant_orders.size() <= Game.shop_order_cap(),
		"Mỗi lượt quán chỉ ôm được %d đơn" % Game.shop_order_cap())
	Game.shift_resolved.disconnect(_on_shift_for_test)


## Màn hình làm việc năm khu: đi trọn một ca bằng chính những hàm mà cú bấm và
## cú kéo thả của người chơi gọi tới, rồi soi bản báo cáo nó gói lại.
func _check_restaurant_screen() -> void:
	print("\n=== MÀN HÌNH QUÁN ĂN: MỘT CA ĐI TRỌN TỪ ĐƠN TỚI LÚC GIAO MÓN ===")
	Game.start_game([{"id": "p1", "name": "An"}], 20260824, 15)
	var an: Player = Game.players["p1"]
	_teleport("p1", Game.board.coord_of_building(RestaurantEvent.BUILDING_ID))
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": TurnIntent.interact(RestaurantEvent.ACT_APPLY).to_dict()})
	Game.begin_next_round()

	var screen := RestaurantWork.new()
	add_child(screen)
	var queue := Game.restaurant_order_queue("p1")
	screen.begin(an, queue, Game.restaurant_menu_task("p1"))
	var order: Dictionary = queue[0]
	var id: String = order["id"]
	var need := RestaurantEvent.recipe(order["dish"])
	print("  %d đơn trên máy · đơn đầu: %s ×%d · công thức %d nguyên liệu" % [
		queue.size(), RestaurantEvent.dish_name(order["dish"]),
		int(order["qty"]), need.size()])
	assert(screen.pending_orders() == queue.size(), "Mở ca ra là mọi đơn đều đang chờ")

	print("\n=== CHẢO: NGUYÊN LIỆU THẢ VÀO THÌ TRÔI TRONG CHẢO, NHẤC RA ĐƯỢC ===")
	var stranger := ""
	for item: String in RestaurantEvent.ingredients():
		if not need.has(item):
			stranger = item
			break
	screen._on_ingredient_dropped(stranger)
	print("  thả %s (không thuộc công thức) -> trong chảo %d thứ, khít món: '%s'" % [
		RestaurantEvent.ingredient_name(stranger), screen.basket.size(),
		RestaurantEvent.dish_for_ingredients(screen.basket)])
	assert(screen.basket.size() == 1, "Chảo nhận mọi thứ, đúng sai tính sau")
	assert(RestaurantEvent.dish_for_ingredients(screen.basket).is_empty(),
		"Một thứ lạc loài thì chảo chưa khít công thức nào")
	# Thả lại chính nó là nhấc nó ra khỏi chảo.
	screen._on_ingredient_dropped(stranger)
	assert(screen.basket.is_empty(), "Thả lại thứ đã ở trong chảo là nhấc nó ra")

	for item: String in need:
		screen._on_ingredient_dropped(item)
	print("  thả đủ %d nguyên liệu -> chảo khít %s" % [screen.basket.size(),
		RestaurantEvent.dish_name(RestaurantEvent.dish_for_ingredients(screen.basket))])
	assert(RestaurantEvent.dish_for_ingredients(screen.basket) == order["dish"])

	print("\n=== BẾP: BỐN LẦN CANH RỒI MÓN MỚI RA KHAY ===")
	screen._on_stove_lit()
	for i in RestaurantEvent.cook_rounds():
		screen._on_stove_struck(0.0)
	print("  canh đúng tâm %d lần -> khay: %s, chảo còn %d thứ" % [
		RestaurantEvent.cook_rounds(), RestaurantEvent.dish_name(screen.plated),
		screen.basket.size()])
	assert(screen.plated == order["dish"], "Món ra khay phải đúng thứ chảo đang khít")
	assert(screen.basket.is_empty(), "Nấu xong thì chảo sạch, sẵn cho nồi sau")
	assert(screen.cook_scores.size() == RestaurantEvent.cook_rounds())
	assert(not screen.is_done(), "Chưa gửi đơn nào thì ca chưa xong")

	print("\n=== KHU 4: NHẬN ĐƠN RỒI MỚI THẢ MÓN VÀO THẺ ĐƠN ĐƯỢC ===")
	screen._on_dish_served(id)
	assert(not screen.served.has(id), "Chưa nhận đơn thì thẻ đơn chưa nhận món")
	screen._on_take(id, RestaurantEvent.TAKE_CONFIRM)
	assert(screen.takes[id] == RestaurantEvent.TAKE_CONFIRM)

	var sent := []
	screen.shift_reported.connect(func(r: Dictionary) -> void: sent.append(r))
	# Gửi hết mọi đơn trên máy; đơn nào chưa có món thì nấu thêm một nồi.
	screen._on_dish_served(id)
	print("  thả khay vào thẻ đơn -> đã gửi %s, khay trống=%s" % [
		RestaurantEvent.dish_name(screen.served.get(id, "")), screen.plated.is_empty()])
	assert(screen.served.get(id, "") == order["dish"] and screen.plated.is_empty())
	for other: Dictionary in queue:
		var other_id: String = other["id"]
		if screen.served.has(other_id):
			continue
		screen._on_take(other_id, RestaurantEvent.TAKE_CONFIRM)
		for item: String in RestaurantEvent.recipe(other["dish"]):
			screen._on_ingredient_dropped(item)
		screen._on_stove_lit()
		for i in RestaurantEvent.cook_rounds():
			screen._on_stove_struck(0.0)
		screen._on_dish_served(other_id)
	print("  gửi hết %d đơn -> xong ca=%s, báo cáo gửi đi=%s" % [
		queue.size(), screen.is_done(), sent.size() == 1])
	assert(screen.is_done() and sent.size() == 1,
		"Gửi hết đơn là ca khép lại và bản báo cáo được gửi đi")
	var packet: Dictionary = sent[0]
	assert((packet["served"] as Dictionary).size() == queue.size())
	assert(not packet["overtime"], "Làm xong trong lượt thì không tính là quá giờ")

	print("\n=== KHU 4: THẢ NHẦM THẺ LÀ GỬI NHẦM MÓN, KHÔNG AI CHẶN TAY ===")
	Game.begin_next_round()
	var many := Game.restaurant_order_queue("p1")
	while many.size() < 2:
		_serve("p1", 400)
		Game.begin_next_round()
		many = Game.restaurant_order_queue("p1")
	screen.begin(an, many, Game.restaurant_menu_task("p1"))
	var first: Dictionary = many[0]
	var second: Dictionary = many[1]
	screen._on_take(second["id"], RestaurantEvent.TAKE_CONFIRM)
	for item: String in RestaurantEvent.recipe(first["dish"]):
		screen._on_ingredient_dropped(item)
	screen._on_stove_lit()
	for i in RestaurantEvent.cook_rounds():
		screen._on_stove_struck(0.0)
	screen._on_dish_served(second["id"])
	print("  nấu %s rồi thả vào thẻ của đơn %s -> hộp gửi đi: %s" % [
		RestaurantEvent.dish_name(first["dish"]),
		RestaurantEvent.dish_name(second["dish"]),
		RestaurantEvent.dish_name(screen.served.get(second["id"], ""))])
	assert(screen.served.get(second["id"], "") == first["dish"],
		"Thả nhầm thẻ thì đơn ấy nhận đúng cái món vừa thả, không phải món khách đặt")

	print("\n=== MÀN HÌNH QUÁN ĂN: MENU LƯỢT ĐỔI ĐƯỢC MÁY TỰ BỐC VÀ ĐĂNG NGAY LÚC VÀO CA ===")
	while Game.restaurant_menu_task("p1").is_empty():
		Game.begin_next_round()
		_serve("p1", 400)
	var task := Game.restaurant_menu_task("p1")
	var shift_queue := Game.restaurant_order_queue("p1")
	screen.begin(an, shift_queue, task)
	print("  quán tự bốc %d món cho menu lượt sau, có %d đơn phải làm"
		% [task.size(), shift_queue.size()])
	assert(task.size() == RestaurantEvent.menu_size())
	assert(screen.new_menu == task,
		"Vào ca là menu mới phải lên bảng ngay, khỏi cần người chơi chọn lại")
	sent.clear()
	for entry: Dictionary in shift_queue:
		var entry_id: String = entry["id"]
		screen._on_take(entry_id, RestaurantEvent.TAKE_CONFIRM)
		for item: String in RestaurantEvent.recipe(entry["dish"]):
			screen._on_ingredient_dropped(item)
		screen._on_stove_lit()
		for i in RestaurantEvent.cook_rounds():
			screen._on_stove_struck(0.0)
		screen._on_dish_served(entry_id)
	print("  gửi hết đơn -> xong ca: %s, báo cáo mang theo %d món"
		% [screen.is_done(), (sent[0]["menu"] as Array).size()])
	assert(screen.is_done() and sent.size() == 1,
		"Gửi hết đơn là xong ca: menu đã tự đăng từ lúc vào ca rồi")
	assert(sent[0]["menu"] == task, "Bản báo cáo phải mang đúng menu máy đã bốc")

	print("\n=== MÀN HÌNH QUÁN ĂN: ĐƠN ĐÃ XONG THÌ VIỀN THÔI MÀU ===")
	var live_queue := Game.restaurant_order_queue("p1")
	while live_queue.size() < 2:
		_serve("p1", 400)
		Game.begin_next_round()
		live_queue = Game.restaurant_order_queue("p1")
	screen.begin(an, live_queue, [])
	var busy_id: String = live_queue[0]["id"]
	screen._on_take(busy_id, RestaurantEvent.TAKE_CONFIRM)
	var live_line := _card_border(screen, live_queue[0], 0)
	assert(live_line != RestaurantWork.PANEL_LINE,
		"Đơn đang nhận thì viền phải mang màu của đơn")
	# Đơn còn chưa nhận thì màu trung tính; giao xong một đơn thì cũng về màu
	# trung tính — không nút báo lỗi nào ở đây nữa để huỷ đơn kia.
	var idle_line := _card_border(screen, live_queue[1], 1)
	for item: String in RestaurantEvent.recipe(live_queue[0]["dish"]):
		screen._on_ingredient_dropped(item)
	screen._on_stove_lit()
	for i in RestaurantEvent.cook_rounds():
		screen._on_stove_struck(0.0)
	screen._on_dish_served(busy_id)
	var done_line := _card_border(screen, live_queue[0], 0)
	print("  viền đơn đang làm %s -> đã giao %s · chưa nhận %s"
		% [live_line.to_html(false), done_line.to_html(false), idle_line.to_html(false)])
	assert(done_line == RestaurantWork.PANEL_LINE,
		"Đơn đã giao thì viền phải về màu trung tính, không còn màu của đơn")
	assert(idle_line == RestaurantWork.PANEL_LINE, "Đơn chưa nhận cũng màu trung tính")

	print("\n=== MÀN HÌNH QUÁN ĂN: QUÁ HAI MƯƠI GIÂY LÀM NỐT THÌ TỰ CHỐT ===")
	Game.begin_next_round()
	screen.begin(an, Game.restaurant_order_queue("p1"), Game.restaurant_menu_task("p1"))
	sent.clear()
	screen.start_overtime()
	assert(screen.overtime and is_equal_approx(screen.overtime_left,
		RestaurantEvent.overtime_seconds()))
	# Cho đồng hồ chạy hết trong một nhịp.
	screen._process(RestaurantEvent.overtime_seconds() + 0.1)
	print("  bỏ dở giữa chừng: đã gửi báo cáo=%s, tính là quá giờ=%s"
		% [sent.size() == 1, sent[0]["overtime"] if sent.size() == 1 else false])
	assert(sent.size() == 1 and sent[0]["overtime"]
			and (sent[0]["served"] as Dictionary).is_empty(),
		"Hết hai mươi giây mà chưa gửi đơn nào thì hệ thống tự chốt và ghi là quá giờ")
	screen.queue_free()


## Màu viền của một thẻ đơn trên màn hình quán ăn, dựng lại đúng như lúc vẽ.
func _card_border(screen: RestaurantWork, order: Dictionary, index: int) -> Color:
	var card := screen._order_card(order, index)
	var style := card.get_theme_stylebox("panel") as StyleBoxFlat
	card.queue_free()
	return style.border_color if style != null else Color.BLACK


## Ngon Go: giỏ hàng, hai lượt mới có hàng, và nút báo lỗi khi quán gửi nhầm món.
func _check_food_app() -> void:
	print("\n=== NGON GO: ĐẶT LƯỢT NÀY THÌ HAI LƯỢT NỮA HÀNG MỚI VÀO TÚI ===")
	Game.start_game([{"id": "p1", "name": "An"}, {"id": "p2", "name": "Bình"}], 20260825, 15)
	var an: Player = Game.players["p1"]
	an.money = 500
	var goods_id := PhoneData.goods_id(0)
	var goods := PhoneData.goods(goods_id)
	var purse := an.money

	Game.phase = Game.Phase.PLANNING
	var intent := TurnIntent.wait_turn()
	intent.orders.append({"kind": Game.ORDER_BUY, "id": goods_id, "qty": 2})
	Game.execute_round({"p1": intent.to_dict()})
	print("  đặt %s ×2: ví %d -> %d $, trong túi %d món" % [
		goods["name"], purse, an.money, an.item_count()])
	assert(an.money == purse - int(goods["price"]) * 2, "Tiền trừ ngay cuối lượt đặt")
	assert(an.item_count() == 0, "Hàng chưa về ngay trong lượt đặt")

	Game.begin_next_round()
	print("  lượt sau: trong túi %d món" % an.item_count())
	assert(an.item_count() == 0, "Một lượt sau hàng vẫn còn trên đường")
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": TurnIntent.wait_turn().to_dict()})
	Game.begin_next_round()
	print("  hai lượt sau: trong túi %d món, biên nhận %d tờ"
		% [an.item_count(), an.receipts.size()])
	assert(an.item_count() == 2, "Hai lượt sau thì hàng vào túi, đủ số lượng")
	assert(an.receipts.size() == 1, "Hàng tới nơi thì có một tờ biên nhận")

	print("\n=== NGON GO: MỤC ĐƠN ĐÃ ĐẶT THEO ĐƠN TỪ LÚC BẤM TỚI LÚC VÀO TÚI ===")
	an.money = 500
	Game.phase = Game.Phase.PLANNING
	var track := TurnIntent.wait_turn()
	track.orders.append({"kind": Game.ORDER_BUY, "id": goods_id, "qty": 1})
	Game.execute_round({"p1": track.to_dict()})
	var flying := Game.deliveries_for("p1")
	print("  vừa chốt lượt: %d đơn đang trên đường, còn %d lượt nữa"
		% [flying.size(), int(flying[0]["turns_left"]) if not flying.is_empty() else -1])
	assert(flying.size() == 1 and int(flying[0]["turns_left"]) == 2,
		"Đặt xong thì đơn nằm ở mục Đơn đã đặt, còn hai lượt nữa mới tới")
	Game.begin_next_round()
	flying = Game.deliveries_for("p1")
	print("  một lượt sau: còn %d lượt nữa" % int(flying[0]["turns_left"]))
	assert(int(flying[0]["turns_left"]) == 1, "Đếm ngược phải tụt dần theo từng lượt")
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": TurnIntent.wait_turn().to_dict()})
	Game.begin_next_round()
	print("  hai lượt sau: %d đơn đang bay, biên nhận mới nhất ghi lượt %d (nay là lượt %d)"
		% [Game.deliveries_for("p1").size(), int(an.receipts[0]["round"]), Game.round_number])
	assert(Game.deliveries_for("p1").is_empty(), "Tới nơi rồi thì rời khỏi danh sách đang bay")
	assert(int(an.receipts[0]["round"]) == Game.round_number,
		"Biên nhận phải nhớ đúng lượt hàng về, để lời báo 'vừa giao' chỉ sống một lượt")
	var arrived_round := Game.round_number
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": TurnIntent.wait_turn().to_dict()})
	Game.begin_next_round()
	print("  sang lượt %d: biên nhận vẫn còn nhưng lời báo 'vừa giao' hết hiệu lực"
		% Game.round_number)
	assert(int(an.receipts[0]["round"]) == arrived_round
			and Game.round_number != arrived_round,
		"Sang lượt sau thì lời báo tắt, còn tờ biên nhận thì ở lại")

	print("\n=== NGON GO: MÓN CỦA QUÁN ĐI QUA TAY NHÂN VIÊN QUÁN ===")
	Game.start_game([{"id": "p1", "name": "An"}, {"id": "p2", "name": "Bình"}], 20260826, 15)
	var buyer: Player = Game.players["p2"]
	buyer.money = 500
	_teleport("p1", Game.board.coord_of_building(RestaurantEvent.BUILDING_ID))
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": TurnIntent.interact(RestaurantEvent.ACT_APPLY).to_dict()})
	Game.begin_next_round()

	var dish_id: String = Game.shop_menu()[0]
	var shop_id := PhoneData.shop_goods_id(dish_id)
	Game.phase = Game.Phase.PLANNING
	var buy := TurnIntent.wait_turn()
	buy.orders.append({"kind": Game.ORDER_BUY, "id": shop_id, "qty": 1})
	Game.execute_round({"p2": buy.to_dict()})
	Game.begin_next_round()

	var queue := Game.restaurant_order_queue("p1")
	print("  Bình đặt %s -> máy của quán có %d đơn, người đặt: %s" % [
		RestaurantEvent.dish_name(dish_id), queue.size(),
		queue[0].get("customer", "") if not queue.is_empty() else ""])
	assert(queue.size() == 1, "Đơn của người chơi phải lên máy đặt món của quán")
	assert(queue[0].get("buyer", "") == "p2", "Đơn phải nhớ ai là người đặt")

	print("\n=== NGON GO: NHÂN VIÊN GỬI NHẦM MÓN THÌ HỘP ĐƠN GHI ĐÚNG THỨ ĐÃ GỬI ===")
	var wrong_dish: String = RestaurantEvent.pick_dishes([dish_id], 1, _seeded(4))[0]
	Game.apply_shift("p1", {
		"takes": {queue[0]["id"]: RestaurantEvent.TAKE_CONFIRM},
		"served": {queue[0]["id"]: wrong_dish},
		"cook_scores": [100, 100, 100, 100],
		"overtime": false,
		"menu": [],
	})
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": TurnIntent.wait_turn().to_dict()})
	Game.begin_next_round()
	var receipt: Dictionary = buyer.receipts[0]
	print("  Bình đặt %s nhưng nhận %s" % [
		RestaurantEvent.dish_name(receipt["ordered"]),
		RestaurantEvent.dish_name(receipt["sent"])])
	assert(receipt["sent"] == wrong_dish and receipt["ordered"] == dish_id)

	print("\n=== COS: NGƯỜI MUA NHIỄM TRẢ ĐÚNG CON SỐ MÌNH ĐỌC ĐƯỢC ===")
	# Đây là chỗ COS đẻ ra mâu thuẫn giữa hai người chơi thật. Người mua đọc một
	# cái giá đã bị bẻ trên Ngon Go, trả đúng con số ấy — ví họ tụt đúng bằng thứ
	# hiện trên màn hình, máy của họ không hề tự mâu thuẫn với chính nó. Nhưng
	# `dress_order()` còn có một lớp bẻ THỨ HAI, độc lập với lớp trên: máy khách
	# có thể khiến chính SỐ TIỀN GHI TRONG ĐƠN lệch khỏi số tiền vừa trả, dù màn
	# hình Ngon Go lúc bấm đặt hoàn toàn sạch. Hai lớp không ăn theo nhau.
	Cos.infect(buyer, Game.round_number)
	var menu_bent := 0
	var menu_clean := 0
	var register_off := 0
	for i in 20:
		buyer.money = 2000
		var before_pay := buyer.money
		Game.phase = Game.Phase.PLANNING
		var menu_goods := PhoneData.shop_goods_id(Game.shop_menu()[0])
		var listed := int(PhoneData.goods(menu_goods).get("price", 0))
		# Con số người mua nhìn thấy lúc bấm đặt. Giai đoạn Thực thi dựng lại được
		# đúng nó vì phép bốc là tất định — đó là chỗ giữ cho ván không lệch máy.
		var shown := Cos.price_seen(buyer, Cos.goods_key(menu_goods), listed)
		if shown == listed:
			menu_clean += 1
		else:
			menu_bent += 1
		var again := TurnIntent.wait_turn()
		again.orders.append({"kind": Game.ORDER_BUY, "id": menu_goods, "qty": 1})
		var placed_ok := Game.execute_round({"p2": again.to_dict()})
		for result: Dictionary in placed_ok:
			if result.get("kind", "") == "phone" and not result.get("ok", true):
				print("  đơn không lọt: %s" % result.get("text", ""))
		assert(before_pay - buyer.money == shown,
			"Ví phải tụt đúng bằng con số hiện trên máy người mua, dù đơn tới quầy "
			+ "có ghi lệch đi thêm hay không")
		Game.begin_next_round()
		for entry: Dictionary in Game.restaurant_orders:
			if String(entry.get("buyer", "")) != "p2":
				continue
			# Giá niêm yết trong đơn KHÔNG bao giờ bị đụng tới, dù người mua đã đọc
			# ra con số nào: dữ liệu gốc của ván được bảo toàn.
			assert(int(entry.get("official", 0)) == listed,
				"Giá niêm yết của quán không được suy suyển vì COS")
			if RestaurantEvent.really_off(entry):
				register_off += 1
		Game.apply_shift("p1", {"takes": {}, "served": {}, "cook_scores": [],
			"overtime": false, "menu": []})
		Game.phase = Game.Phase.PLANNING
		Game.execute_round({"p1": TurnIntent.wait_turn().to_dict()})
	print("  %d/20 lượt Ngon Go bị bẻ giá, %d/20 đơn tới quầy lệch giá niêm yết"
		% [menu_bent, register_off])
	assert(menu_bent > 0 and menu_clean > 0,
		"Lớp bẻ giá Ngon Go chỉ chặn một phần, không phải mọi lần")
	assert(register_off > 0,
		"Lớp bẻ số tiền ghi trong đơn phải tự nó ra tay được, độc lập với Ngon Go")
	Cos.cleanse(buyer)

	print("\n=== NGON GO: THỰC ĐƠN CHIA THEO CÔNG TRÌNH BÁN HÀNG ===")
	var sections := PhoneData.sections()
	for section: Dictionary in sections:
		print("  %s — %d món%s" % [section["name"], (section["items"] as Array).size(),
			"" if section["ready"] else " (sắp có)"])
	assert(sections.size() == 4, "Bốn công trình bán đồ ăn thức uống")
	assert(sections[0]["id"] == RestaurantEvent.BUILDING_ID and sections[0]["ready"],
		"Quán ăn đứng đầu")
	assert(sections[1]["id"] == FastfoodEvent.BUILDING_ID and sections[1]["ready"],
		"Nhà hàng Thức ăn nhanh đứng thứ hai và cũng đã dựng xong")
	# Cả bốn ô giờ đều có quầy thật, và thực đơn của mỗi ô đọc thẳng từ tệp dữ
	# liệu của chính nó — không chỗ nào chép tay lại giá nữa.
	for section: Dictionary in sections:
		assert(section["ready"], "%s phải đã dựng xong" % section["name"])
	var tea_menu: Array = sections[2]["items"]
	var cafe_menu: Array = sections[3]["items"]
	assert(sections[2]["id"] == TeaStallEvent.BUILDING_ID
		and tea_menu.size() == TeaStallEvent.drinks().size(),
		"Quán nước bày đủ %d món của mình" % TeaStallEvent.drinks().size())
	assert(sections[3]["id"] == CafeEvent.BUILDING_ID
		and cafe_menu.size() == CafeEvent.drinks().size(),
		"Quán cà phê bày đủ %d món của mình" % CafeEvent.drinks().size())
	# Giá trên app phải đúng bằng giá chính thức của quán, không được lệch.
	for item: Dictionary in tea_menu + cafe_menu:
		var listed := PhoneData.goods(item["id"])
		assert(not listed.is_empty(), "Không tra ngược được mã hàng %s" % item["id"])
		assert(int(listed["price"]) == int(item["price"]), "%s lệch giá" % item["name"])
	assert(PhoneData.place_of(tea_menu[0]["id"]) == TeaStallEvent.BUILDING_ID)
	assert(PhoneData.place_of(cafe_menu[0]["id"]) == CafeEvent.BUILDING_ID)
	print("  quán nước %d món · cà phê %d món, giá khớp bảng chính thức"
		% [tea_menu.size(), cafe_menu.size()])
	for section: Dictionary in sections:
		assert(not (section["items"] as Array).is_empty(), "Mục nào cũng phải có thực đơn")
	var placed := 0
	for section: Dictionary in sections:
		for dish: Dictionary in section["items"]:
			assert(PhoneData.place_of(dish["id"]) == section["id"],
				"Món nào cũng phải tra ngược ra đúng công trình của nó")
			placed += 1
	assert(placed == PhoneData.listing().size(), "Không món nào lọt ra ngoài mục nào")

	print("\n=== NGON GO: KHÔNG AI ĐẶT THÌ MÁY TỰ DỰNG KHÁCH CHO QUÁN ===")
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": TurnIntent.wait_turn().to_dict()})
	Game.begin_next_round()
	var npc := Game.restaurant_orders
	print("  lượt trước không ai đặt -> quán vẫn có %d đơn của khách máy" % npc.size())
	assert(not npc.is_empty(), "Không có đơn của người chơi thì máy phải dựng khách")
	assert(npc.size() <= Game.shop_order_cap(), "Máy cũng không dựng quá số đơn cho phép")
	for entry: Dictionary in npc:
		assert(entry.get("buyer", "") == "", "Khách của máy thì không có người mua thật")

	print("\n=== NGON GO: QUÁN CHỈ ÔM %d ĐƠN MỖI LƯỢT, CHẬM TAY LÀ KHÔNG LỌT ==="
		% Game.shop_order_cap())
	buyer.money = 2000
	var many := TurnIntent.wait_turn()
	for i in Game.shop_order_cap() + 2:
		many.orders.append({"kind": Game.ORDER_BUY, "id": shop_id, "qty": 1})
	var purse_before := buyer.money
	Game.phase = Game.Phase.PLANNING
	var out := Game.execute_round({"p2": many.to_dict()})
	var turned_away := 0
	for result: Dictionary in out:
		if result.get("kind", "") == "phone" and not result.get("ok", true):
			turned_away += 1
	# Chốt số tiền đã tiêu ngay lúc này, TRƯỚC khi sang lượt: `begin_next_round()`
	# dưới đây chỉ để đơn của Bình vào hàng đợi cho phép kiểm, nhưng nó cũng có
	# thể phát trợ cấp thất nghiệp đúng lượt này — lẫn khoản ấy vào đây thì phép
	# so bên dưới không còn đo đúng tiền mua hàng nữa.
	var spent := purse_before - buyer.money
	Game.begin_next_round()
	print("  bấm %d đơn -> %d đơn bị trả về, quán nhận %d đơn, ví trừ %d $" % [
		Game.shop_order_cap() + 2, turned_away, Game.restaurant_orders.size(), spent])
	assert(Game.restaurant_orders.size() == Game.shop_order_cap(),
		"Quán nhận đúng %d đơn rồi thôi" % Game.shop_order_cap())
	assert(turned_away == 2, "Hai đơn chậm chân phải bị trả về")
	assert(spent == RestaurantEvent.dish_price(dish_id) * Game.shop_order_cap(),
		"Đơn không lọt vào bếp thì cũng không bị trừ tiền")



## Ô bệnh viện: bốn tình huống không lọc, nằm viện khoá lượt, xuất viện trả tiền.
func _check_hospital() -> void:
	print("\n=== TRẠNG THÁI BẤT LỢI: HAI MƯƠI THỨ, BỐN MỨC ĐỘ ===")
	Game.start_game([{"id": "p1", "name": "An"}], 20260910, 15)
	var an: Player = Game.players["p1"]
	var benh_vien := Game.board.coord_of_building(HospitalEvent.BUILDING_ID)
	_teleport("p1", benh_vien)
	assert(Statuses.all().size() == 20, "Danh sách có đúng 20 trạng thái")
	for probe: Array in [["tray_xuoc", 1, 20], ["sot", 2, 40],
			["gay_tay", 3, 60], ["gay_chan", 4, 80]]:
		print("  %s — %d lượt, %d $" % [Statuses.name_of(probe[0]),
			Statuses.turns_of(probe[0]), Statuses.fee_of(probe[0])])
		assert(Statuses.turns_of(probe[0]) == int(probe[1]))
		assert(Statuses.fee_of(probe[0]) == int(probe[2]))

	print("\n=== CHỮA TRỊ: THỜI GIAN KHÔNG CỘNG DỒN, PHÍ THÌ CỘNG ===")
	var pair := ["bam_tim", "gay_tay"]
	print("  %s -> %d lượt, %d $" % [Statuses.names(pair),
		Statuses.treat_turns(pair), Statuses.treat_fee(pair)])
	assert(Statuses.treat_turns(pair) == 3,
		"Bầm tím (1) + Gãy tay (3) là 3 lượt, không phải 4")
	assert(Statuses.treat_fee(pair) == 80, "Phí thì cộng: 20 + 60")

	print("\n=== BỆNH VIỆN: BỐN TÌNH HUỐNG KHÔNG CÓ BỘ LỌC, GẶP LẠI LÀ CHUYỆN THƯỜNG ===")
	assert(HospitalEvent.data().get("situations", []).size() == 4)
	var landed := {}
	for i in 40:
		var id: String = HospitalEvent.situation(
			Game.event_rng(Game.HOSPITAL_PURPOSE, "p1")).get("id", "")
		landed[id] = int(landed.get(id, 0)) + 1
		Game.phase = Game.Phase.PLANNING
		Game.execute_round({"p1": TurnIntent.interact(HospitalEvent.ACT_LEAVE).to_dict()})
		Game.begin_next_round()
	print("  ghé 40 lần: %s" % [landed])
	assert(landed.size() == 4, "Cả bốn tình huống đều phải xuất hiện")
	var repeated := false
	for id: String in landed:
		if int(landed[id]) > 10:
			repeated = true
	assert(repeated, "Không có bộ lọc thì phải có cái gặp nhiều hơn hẳn cái khác")
	assert(an.seen.get("hospital_situations", []).is_empty(),
		"Bệnh viện không ghi nhớ tình huống nào cả")

	print("\n=== BỆNH VIỆN: NGƯỜI KHOẺ THÌ KHÔNG CÓ GÌ ĐỂ CHỮA ===")
	assert(not HospitalEvent.needs_care(an))
	var healthy := HospitalEvent.page(HospitalEvent.PAGE_SITUATION, an,
		Game.event_rng(Game.HOSPITAL_PURPOSE, "p1"))
	print("  người khoẻ thấy %d lựa chọn" % (healthy["choices"] as Array).size())
	assert((healthy["choices"] as Array).size() == 1, "Chỉ còn mỗi lối rời đi")
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": TurnIntent.interact(HospitalEvent.ACT_TREAT).to_dict()})
	assert(not an.is_busy(), "Không có bệnh thì không nhập viện được")

	print("\n=== BỆNH VIỆN: NHẬP VIỆN KHOÁ LƯỢT, XUẤT VIỆN MỚI TRẢ TIỀN ===")
	Game.begin_next_round()
	an.money = 500
	an.add_status("bam_tim")
	an.add_status("gay_tay")
	var purse := an.money
	var fee := HospitalEvent.treat_fee(an)
	var turns := HospitalEvent.treat_turns(an)
	print("  mang %s -> %d lượt, phí %d $" % [Statuses.names(an.statuses), turns, fee])
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": TurnIntent.interact(HospitalEvent.ACT_TREAT).to_dict()})
	print("  nhập viện: khoá %d lượt, ví vẫn %d $" % [an.busy_left, an.money])
	assert(an.busy_left == turns and an.busy_kind == Player.BUSY_TREATMENT)
	assert(an.money == purse, "Phí thu lúc xuất viện chứ không thu trước")
	assert(not Game.check_legality("p1",
		TurnIntent.move_along([an.coord + Vector2i(1, 0)]))["ok"],
		"Đang nằm viện thì không đi đâu được")

	var discharged := {}
	for i in turns:
		Game.begin_next_round()
		Game.phase = Game.Phase.PLANNING
		for result: Dictionary in Game.execute_round({"p1": TurnIntent.wait_turn().to_dict()}):
			if result.get("kind", "") == "hospital" and result.get("done", false):
				discharged = result
	print("  %s: ví %d -> %d $, còn mang %d trạng thái"
		% [discharged.get("title", ""), purse, an.money, an.statuses.size()])
	assert(not an.is_busy(), "Hết số lượt là ra viện")
	assert(an.statuses.is_empty(), "Ra viện thì sạch mọi trạng thái bất lợi")
	assert(an.money == purse - fee, "Xuất viện mới trừ phí, và trừ đúng tổng phí")

	print("\n=== BỆNH VIỆN: KHÔNG ĐỦ TIỀN THÌ VẪN ĐƯỢC RA, TRẢ BAO NHIÊU HAY BẤY NHIÊU ===")
	Game.begin_next_round()
	an.add_status("tray_xuoc")
	an.money = 5
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": TurnIntent.interact(HospitalEvent.ACT_TREAT).to_dict()})
	Game.begin_next_round()
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": TurnIntent.wait_turn().to_dict()})
	print("  phí 20 $ mà ví có 5 $ -> còn %d $, còn mang %d trạng thái"
		% [an.money, an.statuses.size()])
	assert(an.money == 0 and an.statuses.is_empty() and not an.is_busy(),
		"Thiếu tiền thì trả hết chỗ đang có, không ai bị giữ lại trong bệnh viện")

	print("\n=== ĐIỂM MẠNG: BẢNG TRẠNG THÁI ĐỦ HẠN VÀ MỨC MẤT ===")
	# Nghiêm trọng tới đâu thì hạn ngắn tới đó, và mất càng nhiều điểm mạng.
	for id: String in ["tray_xuoc", "hoang_so", "gay_xuong_suon", "viem_phoi"]:
		print("  %s (%s): hạn %d lượt, mất %d♥" % [Statuses.name_of(id),
			Statuses.level_of(id), Statuses.grace_of(id), Statuses.hearts_of(id)])
	for item: Dictionary in Statuses.all():
		var id: String = item["id"]
		assert(Statuses.grace_of(id) > 0, "%s chưa có hạn trước khi mất điểm mạng" % id)
		assert(Statuses.damage_of(id) > 0, "%s chưa có mức mất điểm mạng" % id)
		assert(Statuses.damage_of(id) % Player.HEART == 0,
			"%s mất điểm mạng theo mức không chia được cho một trái tim — hệ tim nguyên không còn phần lẻ" % id)
		# Chữa càng lâu thì hạn càng ngắn: chính chỗ này làm nên sức ép của bảng.
		assert(Statuses.grace_of(id) == 5 - Statuses.turns_of(id),
			"%s lệch khỏi nếp 'càng nặng càng ít thời gian'" % id)

	print("\n=== ĐIỂM MẠNG: BA TRÁI TIM VƠI THEO TỪNG PHẦN TƯ ===")
	Game.start_game([{"id": "p1", "name": "An"}], 20260913, 15)
	var tim: Player = Game.players["p1"]
	print("  vào ván: %d điểm = %d♥" % [tim.life, tim.hearts_left()])
	assert(tim.life == Player.LIFE_MAX and tim.hearts_left() == Player.HEARTS)
	tim.lose_life(25)
	print("  mất 25%%♥ -> %d điểm, %d♥, trái tim thứ ba đầy %.2f"
		% [tim.life, tim.hearts_left(), tim.heart_fill(2)])
	assert(tim.hearts_left() == 3, "Trái tim sứt mẻ vẫn là một trái tim")
	assert(is_equal_approx(tim.heart_fill(2), 0.75) and is_equal_approx(tim.heart_fill(1), 1.0))
	tim.lose_life(75)
	print("  mất thêm 75%%♥ -> %d điểm, %d♥" % [tim.life, tim.hearts_left()])
	assert(tim.hearts_left() == 2 and is_equal_approx(tim.heart_fill(2), 0.0))
	print("  lãnh 500 khi chỉ còn %d -> mất %d, còn %d, chết=%s"
		% [tim.life, tim.lose_life(500), tim.life, tim.is_dead()])
	assert(tim.life == 0 and tim.is_dead(), "Không có chuyện nợ điểm mạng")
	assert(not tim.has_method("heal_life"),
		"Điểm mạng đã mất thì không hồi lại được — không được có đường nào cộng nó lên")
	tim.life = Player.LIFE_MAX

	print("\n=== ĐIỂM MẠNG: HẾT HẠN THÌ MẤT TIM, MÀ TRẠNG THÁI VẪN CÒN ĐÓ ===")
	# Đứng ở trường, tức là ở xa Bệnh viện: tới được Bệnh viện thì đồng hồ đứng
	# lại, mà phần này đang kiểm tra cái đồng hồ ấy chạy.
	var truong := Game.board.coord_of_building(SchoolEvent.BUILDING_ID)
	_teleport("p1", truong)
	tim.add_status("viem_phoi")
	print("  nhận Viêm phổi: còn %d lượt để điều trị" % tim.status_left("viem_phoi"))
	assert(tim.status_left("viem_phoi") == 1, "Đồng hồ chạy ngay từ lượt nhận")
	_pass_turn()
	print("  qua một lượt không chữa: %d điểm = %d♥, còn mang %d trạng thái"
		% [tim.life, tim.hearts_left(), tim.statuses.size()])
	assert(tim.life == Player.LIFE_MAX - 2 * Player.HEART, "Rất nặng thì mất trọn hai trái tim")
	assert(tim.has_status("viem_phoi"),
		"Mất tim rồi bệnh vẫn còn — chịu mất tim cho rẻ là đường cụt")
	assert(not String(Game.life_notices.get("p1", "")).is_empty(),
		"Mất điểm mạng thì phải có câu nói rõ vì cái gì")
	print("  lời báo: %s" % Game.life_notices["p1"])
	assert(tim.status_left("viem_phoi") == 1, "Lấy điểm mạng xong thì đồng hồ lên dây lại")
	# Hồi đầy tim trước khi thử lượt thứ hai: 2♥ mỗi lần đòi thì hai lượt liên tiếp
	# đủ giết luôn người chơi duy nhất của ván này, mà phần này chỉ đang kiểm tra
	# đồng hồ có đòi tiếp hay không — chuyện bị loại đã có bài test riêng bên dưới.
	tim.life = Player.LIFE_MAX
	_pass_turn()
	print("  bỏ mặc thêm một lượt nữa -> %d điểm = %d♥" % [tim.life, tim.hearts_left()])
	assert(tim.life == Player.LIFE_MAX - 2 * Player.HEART, "Bỏ mặc thì nó đòi tiếp, không phải chỉ đòi đúng một lần")

	print("\n=== ĐIỂM MẠNG: NẰM VIỆN THÌ ĐỒNG HỒ ĐỨNG LẠI ===")
	# Viêm phổi chữa 4 lượt mà hạn chỉ 1 lượt: đồng hồ không dừng thì không ca nào
	# chữa kịp chính nó.
	tim.life = Player.LIFE_MAX
	_teleport("p1", Game.board.coord_of_building(HospitalEvent.BUILDING_ID))
	tim.money = 500
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": TurnIntent.interact(HospitalEvent.ACT_TREAT).to_dict()})
	var stay := tim.busy_left
	assert(tim.busy_kind == Player.BUSY_TREATMENT and stay == Statuses.turns_of("viem_phoi"))
	for i in stay:
		Game.begin_next_round()
		Game.phase = Game.Phase.PLANNING
		Game.execute_round({"p1": TurnIntent.wait_turn().to_dict()})
	print("  nằm đủ %d lượt: %d điểm = %d♥, còn mang %d trạng thái"
		% [stay, tim.life, tim.hearts_left(), tim.statuses.size()])
	assert(tim.life == Player.LIFE_MAX, "Nằm viện thì bệnh không ăn thêm điểm mạng nào")
	assert(tim.statuses.is_empty() and tim.status_clock.is_empty(),
		"Ra viện thì dọn cả trạng thái lẫn đồng hồ của nó")

	print("\n=== ĐIỂM MẠNG: TỚI ĐƯỢC BỆNH VIỆN LÀ ĐỒNG HỒ ĐỨNG LẠI ===")
	# Cái hạn là hạn ĐỂ TỚI ĐƯỢC Bệnh viện, nên đứng ở ô ấy là đủ, chưa cần kịp
	# làm thủ tục nhập viện.
	tim.add_status("viem_phoi")
	assert(Game.reached_hospital(tim), "Đang đứng ngay tại ô Bệnh viện")
	_pass_turn()
	print("  đứng ở ô Bệnh viện mà chưa nhập viện: %d điểm = %d♥, hạn vẫn %d lượt"
		% [tim.life, tim.hearts_left(), tim.status_left("viem_phoi")])
	assert(tim.life == Player.LIFE_MAX, "Tới được nơi rồi thì không mất tim nữa")
	assert(tim.status_left("viem_phoi") == 1, "Đồng hồ đứng lại chứ không nhích xuống")

	print("\n=== GỌI CẤP CỨU: BẤM Ở LƯỢT N THÌ LƯỢT N+1 KHÔNG MẤT TIM ===")
	# Người ở xa, mang bệnh rất nặng, hạn chỉ còn một lượt: đi bộ thì không kịp,
	# nên nút cấp cứu chính là đường sống duy nhất.
	_teleport("p1", truong)
	tim.life = Player.LIFE_MAX
	var sos_now := TurnIntent.wait_turn()
	sos_now.orders.append({"kind": Game.ORDER_SOS, "id": ""})
	Game.phase = Game.Phase.PLANNING
	assert(Game.validate("p1", sos_now)["ok"], "Có bệnh trong người thì gọi được xe")
	Game.execute_round({"p1": sos_now.to_dict()})
	Game.begin_next_round()
	print("  bấm cấp cứu ở trường -> tỉnh dậy ở %s, %d điểm = %d♥"
		% [tim.coord, tim.life, tim.hearts_left()])
	assert(tim.coord == Game.board.coord_of_building(HospitalEvent.BUILDING_ID))
	assert(tim.life == Player.LIFE_MAX,
		"Gọi cấp cứu kịp thì không mất trái tim nào cho quãng nằm trên cáng")
	assert(tim.has_status("viem_phoi"), "Xe chở tới nơi thôi, chưa ai chữa gì cả")

	print("\n=== ĐIỂM MẠNG: ĐÓI VÀ KHÁT CÙNG CHẠM ĐỈNH THÌ MẤT TRỌN 1♥ ===")
	# Đói khát thì đứng ở đâu cũng chết như nhau — ô Bệnh viện không che được cái
	# này, nó chỉ che cái đồng hồ của trạng thái bất lợi.
	tim.remove_status("viem_phoi")
	tim.hunger = tim.vital_limit
	tim.thirst = tim.vital_limit
	print("  đói %d, khát %d -> kiệt sức=%s" % [tim.hunger, tim.thirst, tim.is_exhausted()])
	_pass_turn()
	print("  khép lượt: %d điểm = %d♥ | %s"
		% [tim.life, tim.hearts_left(), Game.life_notices.get("p1", "")])
	assert(tim.life == Player.LIFE_MAX - Player.HEART)
	# Trả giá xong thì hai thanh về 0: mất một trái tim là đủ đắt, không để người
	# chơi nằm mãi ở đỉnh rồi mất tim đều đặn từng lượt cho tới lúc bị loại.
	print("  sau khi mất tim: đói %d, khát %d" % [tim.hunger, tim.thirst])
	assert(tim.hunger == 0 and tim.thirst == 0, "Mất tim xong thì đói khát về lại 0")
	_pass_turn()
	assert(tim.life == Player.LIFE_MAX - Player.HEART,
		"Hai thanh đã về 0 thì lượt sau không mất thêm tim nào")

	print("\n=== ĐIỂM MẠNG: NHIỀU NGUỒN TỔN THẤT TRONG MỘT LƯỢT THÌ CỘNG DỒN ===")
	_teleport("p1", truong)
	tim.life = Player.LIFE_MAX
	tim.add_status("bam_tim")       # nhẹ: hạn 4 lượt, 1♥
	tim.add_status("gay_xuong_suon")  # nặng: hạn 2 lượt, 1♥
	tim.status_clock["bam_tim"] = 1
	tim.status_clock["gay_xuong_suon"] = 1
	_pass_turn()
	print("  hai vết cùng tới hạn -> %d điểm = %d♥ | %s"
		% [tim.life, tim.hearts_left(), Game.life_notices.get("p1", "")])
	assert(tim.life == Player.LIFE_MAX - 2 * Player.HEART, "1♥ + 1♥ phải trừ đủ cả hai")

	print("\n=== ĐIỂM MẠNG: BẢNG CẢNH BÁO NÓI ĐỦ MỨC ĐỘ, HẠN VÀ HẬU QUẢ ===")
	var alerts: Array = Game.observe("p1")["self"]["status_alerts"]
	for alert: Dictionary in alerts:
		print("  [%s] %s (%s) — %s"
			% [alert["color"], alert["name"], alert["level"], alert["text"]])
	assert(alerts.size() == 2)
	assert(String(alerts[0]["id"]) == "gay_xuong_suon",
		"Hạn ngắn hơn (Nặng, 2 lượt) phải đứng trước Nhẹ (4 lượt)")
	for alert: Dictionary in alerts:
		assert(String(alert["text"]).contains("%d lượt" % int(alert["left"])),
			"Lời cảnh báo phải nói rõ còn mấy lượt")
		assert(String(alert["text"]).contains("%d♥" % int(alert["hearts"])),
			"Lời cảnh báo phải nói rõ mất bao nhiêu điểm mạng")
		assert(alert["color"] != Statuses.UNKNOWN_LEVEL_COLOR,
			"Mức độ %s chưa có màu trong bảng" % alert["level"])
	assert(HospitalEvent.chart(tim).contains("♥"),
		"Bệnh án ở Bệnh viện phải nói luôn cái hạn, để còn cân nhắc 'chữa hay để sau'")

	print("\n=== BỊ LOẠI: MẤT TRÁI TIM CUỐI CÙNG LÀ RỜI VÁN ===")
	Game.start_game([{"id": "p1", "name": "An"}, {"id": "p2", "name": "Bình"}], 20260914, 15)
	var thua: Player = Game.players["p1"]
	var con_lai: Player = Game.players["p2"]
	_teleport("p1", Game.board.coord_of_building(SchoolEvent.BUILDING_ID))
	# Cho đi làm và cho dính bệnh, để xem lúc bị loại thì thế giới có buông ra hết
	# những gì nó đang giữ của người này không.
	thua.job = "teacher"
	thua.job_level = 1
	thua.salary = 100
	thua.add_status("gay_chan")
	thua.life = Player.HEART
	var here := thua.coord
	_pass_turn()
	print("  %d điểm = %d♥, còn trong ván=%s, nghề=%s, mang %d trạng thái"
		% [thua.life, thua.hearts_left(), thua.is_playing(), thua.job, thua.statuses.size()])
	assert(thua.is_dead() and thua.life == 0)
	assert(thua.job == Player.NO_JOB and not thua.is_busy() and thua.statuses.is_empty(),
		"Bị loại thì thế giới buông hết: nghề, việc đang dở lẫn bệnh trong người")
	assert(not Game.board.tile_at(here).occupants.has("p1"),
		"Quân cờ của người bị loại được nhấc khỏi bàn")
	assert(Game.round_notices.has("p1"), "Bị loại thì phải có một tấm báo chặn màn hình")
	print("  lời báo: %s" % Game.round_notices["p1"]["title"])

	print("\n=== BỊ LOẠI: KHÔNG CÒN NƯỚC ĐI NÀO, VÀ CẢ BÀN THÔI CHỜ ===")
	Game.phase = Game.Phase.PLANNING
	var buoc := Game.validate("p1", TurnIntent.move_along([thua.coord + Vector2i(1, 0)]))
	print("  đòi đi một ô -> %s | %s" % [buoc["ok"], buoc["reason"]])
	assert(not buoc["ok"])
	assert(Game.available_actions("p1").is_empty(),
		"Đang đứng trên ô Trường học nhưng không còn hành động nào mở ra")
	assert(Game.observe("p1")["self"]["out"], "observe() phải nói thẳng là đã bị loại")
	print("  còn %d/%d người trong ván, chốt lượt còn chờ %d người"
		% [Game.living().size(), Game.player_order.size(), Game.pending_count()])
	assert(Game.living() == ["p2"] and Game.pending_count() == 1,
		"Không ai phải chờ người đã bị loại chốt lượt")
	Game.record_intent("p2", TurnIntent.wait_turn())
	assert(Game.everyone_confirmed(), "Người còn lại chốt xong là lượt khép được")
	assert(not Game.is_over(), "Vẫn còn người chơi thì ván chưa xong")

	print("\n=== BỊ LOẠI: LƯƠNG, TRỢ CẤP VÀ THƯ ĐỀU THÔI TÌM TỚI ===")
	var vi := thua.money
	var thu := thua.mail.size()
	con_lai.money = 0
	for i in Player.SUBSIDY_EVERY + 1:
		_pass_turn()
	print("  qua %d lượt: người bị loại %d $ và %d thư (không đổi), người còn lại %d $"
		% [Player.SUBSIDY_EVERY + 1, thua.money, thua.mail.size(), con_lai.money])
	assert(thua.money == vi and thua.mail.size() == thu,
		"Người đã rời ván không nhận thêm đồng nào, cũng không nhận thêm bức thư nào")
	assert(con_lai.money > 0, "Người còn trong ván vẫn nhận trợ cấp như thường")
	assert(thua.life == 0, "Đã chạm đáy rồi thì không trừ thêm được nữa")

	print("\n=== BỊ LOẠI: HẾT NGƯỜI THÌ VÁN DỪNG HẲN ===")
	con_lai.life = 0
	Game._eliminate("p2")
	print("  còn %d người -> ván xong=%s" % [Game.living().size(), Game.is_over()])
	assert(Game.is_over(), "Không còn ai thì ván phải tự nhận là đã kết thúc")

	print("\n=== GỌI CẤP CỨU: CHỈ BẤM ĐƯỢC KHI TRONG NGƯỜI CÓ BỆNH ===")
	Game.start_game([{"id": "p1", "name": "An"}], 20260911, 15)
	var benh: Player = Game.players["p1"]
	var far := Game.board.coord_of_building(SchoolEvent.BUILDING_ID)
	_teleport("p1", far)
	Game.begin_next_round()
	Game.phase = Game.Phase.PLANNING
	var sos := TurnIntent.wait_turn()
	sos.orders.append({"kind": Game.ORDER_SOS, "id": ""})
	var blocked := Game.validate("p1", sos)
	print("  người khoẻ bấm cấp cứu -> %s | %s" % [blocked["ok"], blocked["reason"]])
	assert(not blocked["ok"], "Người khoẻ thì nút cấp cứu không sáng")

	benh.add_status("sot_xuat_huyet")
	assert(Game.validate("p1", sos)["ok"], "Có bệnh thì gọi được xe")
	var walk := TurnIntent.move_along([benh.coord + Vector2i(1, 0)])
	walk.orders.append({"kind": Game.ORDER_SOS, "id": ""})
	print("  vừa gọi xe vừa đòi đi bộ -> %s" % Game.validate("p1", walk)["ok"])
	assert(not Game.validate("p1", walk)["ok"], "Gọi xe rồi thì ngồi yên chờ")

	print("\n=== GỌI CẤP CỨU: TỈNH DẬY Ở BỆNH VIỆN, KHÔNG TỐN SỨC KHÔNG TỐN TIỀN ===")
	var hospital := Game.board.coord_of_building(HospitalEvent.BUILDING_ID)
	var hunger := benh.hunger
	var wallet := benh.money
	var carried := false
	for result: Dictionary in Game.execute_round({"p1": sos.to_dict()}):
		if result.get("kind", "") == "sos":
			carried = true
	print("  từ %s tới %s: đói %d -> %d, ví %d -> %d $" % [
		far, benh.coord, hunger, benh.hunger, wallet, benh.money])
	assert(carried and benh.coord == hospital, "Xe chở thẳng vào bệnh viện")
	assert(benh.hunger == hunger and benh.money == wallet,
		"Nằm trên cáng thì không tốn sức cũng không tốn tiền xe")
	assert(benh.has_discovered(hospital), "Tới nơi rồi thì ô ấy được mở ra")


## Ô quán nước vỉa hè: năm tình huống, hợp đồng mười lượt, quầy pha chế.
func _check_tea_stall() -> void:
	print("\n=== QUÁN NƯỚC: NĂM TÌNH HUỐNG, MƯỜI BA ĐỒ UỐNG ===")
	Game.start_game([{"id": "p1", "name": "An"}], 20260921, 15)
	var an: Player = Game.players["p1"]
	_teleport("p1", Game.board.coord_of_building(TeaStallEvent.BUILDING_ID))
	assert(TeaStallEvent.data().get("situations", []).size() == 5,
		"Tài liệu thiết kế nêu đúng 5 tình huống")
	assert(TeaStallEvent.drinks().size() == 13, "Bảng đồ uống có đúng 13 món")

	# Công thức hai chặng chép từ TEA_STALL.txt: nguyên liệu vào ô thao tác ra
	# thành phẩm, thành phẩm mới ráp vào ly. Soi cả hai chặng.
	var shelf: Array = []
	for entry: Dictionary in TeaStallEvent.ingredients():
		shelf.append(entry.get("id", ""))

	# Chặng 1: mỗi thành phẩm phải dựng lại được từ chính công thức của nó, và hai
	# thành phẩm cùng một ô không được đòi cùng một chỗ nguyên liệu.
	var by_station: Dictionary = {}
	for entry: Dictionary in TeaStallEvent.products():
		var made_id: String = entry.get("id", "")
		var station: String = entry.get("station", "")
		var needs: Array = entry.get("needs", [])
		assert(not TeaStallEvent.station_name(station).is_empty(),
			"%s gọi ô thao tác %s không có thật" % [made_id, station])
		assert(not needs.is_empty(), "%s chưa có công thức" % made_id)
		for item: String in needs:
			assert(shelf.has(item), "Thành phẩm %s gọi nguyên liệu %s không có trên kệ"
				% [made_id, item])
		assert(TeaStallEvent.made_from(station, needs) == made_id,
			"%s không dựng lại được từ công thức của chính nó" % made_id)
		var key := "%s:%s" % [station, "|".join(PackedStringArray(needs.duplicate()))]
		assert(not by_station.has(key), "%s trùng công thức với %s"
			% [made_id, by_station.get(key, "")])
		by_station[key] = made_id

	# Chặng 2: mỗi ly phải dựng lại được từ chính chỗ của nó, và không ly nào
	# trùng chỗ với ly khác — trùng thì ráp xong không biết mình vừa làm ra món gì.
	var by_cup: Dictionary = {}
	for entry: Dictionary in TeaStallEvent.drinks():
		var drink_id: String = entry.get("id", "")
		var cup: Array = TeaStallEvent.drink_cup(drink_id)
		assert(not cup.is_empty(), "%s chưa có công thức ly" % drink_id)
		for item: String in cup:
			assert(shelf.has(item) or not TeaStallEvent.product(item).is_empty(),
				"Ly %s gọi %s không phải nguyên liệu lẫn thành phẩm" % [drink_id, item])
		assert(TeaStallEvent.cup_of(cup) == drink_id,
			"%s không dựng lại được từ chính chỗ trong ly của nó" % drink_id)
		var cup_key := "|".join(PackedStringArray(cup.duplicate()))
		assert(not by_cup.has(cup_key), "%s trùng ly với %s"
			% [drink_id, by_cup.get(cup_key, "")])
		by_cup[cup_key] = drink_id
		# Mọi nguyên liệu sống của món, kể cả thứ nằm sâu trong thành phẩm, phải có
		# trên kệ — không thì người chơi không tài nào lấy ra được.
		for item: String in TeaStallEvent.raw_needs(drink_id):
			assert(shelf.has(item), "%s cần %s mà kệ không có" % [drink_id, item])
		assert(not TeaStallEvent.recipe_lines(drink_id).is_empty(),
			"%s phải có công thức viết ra được cho người chơi đọc" % drink_id)
	print("  %d nguyên liệu, %d thành phẩm, %d món, không món nào trùng công thức"
		% [shelf.size(), TeaStallEvent.products().size(), TeaStallEvent.drinks().size()])

	# Đúng ba dòng của Trà tắc như tài liệu thiết kế viết ra.
	print("  công thức Trà tắc:")
	for line: String in TeaStallEvent.recipe_lines("tra_tac"):
		print("    %s" % line)
	assert(TeaStallEvent.recipe_lines("tra_tac").size() == 3,
		"Trà tắc phải ra hai bước máy cộng một bước ráp ly")

	# Ghé tới khi gặp bảng tuyển dụng, rồi nhận việc.
	var visits := 0
	while visits < 12:
		visits += 1
		var picked := TeaStallEvent.situation(an, Game.event_rng(Game.TEA_STALL_PURPOSE, "p1"))
		var recruit := SituationFilter.is_recruit(picked)
		Game.phase = Game.Phase.PLANNING
		Game.execute_round({"p1": TurnIntent.interact(TeaStallEvent.ACT_LEAVE).to_dict()})
		Game.begin_next_round()
		if recruit:
			break
	print("  ghé %d lần thì gặp bảng tuyển dụng" % visits)
	assert(visits <= 5, "Năm tình huống thì chậm nhất năm lần ghé là phải gặp")

	print("\n=== QUÁN NƯỚC: NHẬN VIỆC LÀ ĐỨNG LẠI 10 LƯỢT, LƯƠNG 75 $ MỖI LƯỢT ===")
	var purse := an.money
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": TurnIntent.interact(TeaStallEvent.ACT_APPLY).to_dict()})
	print("  nghề=%s lương=%d khoá=%d lượt" % [an.job, an.salary, an.busy_left])
	assert(TeaStallEvent.is_staff(an), "Quán thiếu người thì ghi tên là nhận")
	assert(an.busy_left == 10, "Hợp đồng đúng mười lượt")
	assert(an.salary == TeaStallEvent.salary(), "Lương đúng bằng mức khai trong tệp dữ liệu")

	# Đang trong hợp đồng thì không rời ô được, trừ đúng việc đứng quầy.
	Game.phase = Game.Phase.PLANNING
	var away := Game.board.coord_of_building(SchoolEvent.BUILDING_ID)
	var blocked := Game.validate("p1", TurnIntent.move_along([away]))
	print("  thử đi khỏi quán -> %s | %s" % [blocked["ok"], blocked["reason"]])
	assert(not blocked["ok"], "Đang phụ quán thì không rời ô được")
	assert(Game.validate("p1", TurnIntent.interact(TeaStallEvent.ACT_SHIFT))["ok"],
		"Việc đứng quầy thì vẫn phải bấm được")

	print("\n=== QUÁN NƯỚC: ĐI TRỌN MƯỜI LƯỢT, NHẬN ĐỦ 750 $ ===")
	var shifts := 0
	var perfect := 0
	var busiest := 0
	# Cộng dồn đúng số tiền mỗi lượt SẼ được trả, đọc ngay trước khi lượt khép lại:
	# lương nền đổi giữa chừng khi ở lại, và còn cộng thêm phần trăm doanh thu.
	var owed := 0
	# Mấy phép soát ở trên đã kéo ván về Giai đoạn Suy nghĩ, mà `begin_next_round()`
	# chỉ chạy khi ván đang thực thi — không trả lại thì lượt đầu của vòng lặp trôi
	# qua mà không ai được trả lương.
	Game.phase = Game.Phase.EXECUTING
	while TeaStallEvent.is_staff(an) and not TeaStallEvent.offer_open(an) and shifts < 12:
		owed += Game.wage_of(an)
		Game.begin_next_round()
		shifts += 1
		# Pha đúng mọi đơn của lượt: bản báo cáo mà màn hình quầy sẽ gửi về.
		var queue: Array = Game.tea_stall_order_queue("p1")
		busiest = maxi(busiest, queue.size())
		var done: Dictionary = {}
		for order: Dictionary in queue:
			done[order.get("id", "")] = order.get("drink", "")
			perfect += 1
		Game.phase = Game.Phase.PLANNING
		Game.apply_shift("p1", {"served": done, "left": 0})
		Game.execute_round({"p1": TurnIntent.wait_turn().to_dict()})
	print("  %d lượt đứng quầy, pha %d ly, lượt đông nhất %d đơn, uy tín %d/%d"
		% [shifts, perfect, busiest, an.career, TeaStallEvent.career_max()])
	assert(busiest > 5, "Quầy không có trần: có lượt phải ôm hơn năm đơn")
	assert(shifts == 10, "Lượt thứ mười là lượt cuối của hợp đồng")

	print("\n=== QUÁN NƯỚC: GIỮ UY TÍN ĐẦY VẠCH THÌ ĐƯỢC MỜI Ở LẠI ===")
	assert(TeaStallEvent.offer_open(an),
		"Đi trọn hợp đồng mà uy tín vẫn đầy vạch thì chủ quán phải mở lời")
	# Nhận lời: hợp đồng dài thêm, lương nền cao hơn.
	Game.apply_extend("p1", true)
	print("  nhận lời -> còn %d lượt nữa, lương %d $" % [an.busy_left, an.salary])
	assert(an.busy_left == TeaStallEvent.extension_turns(), "Ở lại thêm đúng %d lượt"
		% TeaStallEvent.extension_turns())
	assert(an.salary == TeaStallEvent.salary_extended(), "Ở lại thì lương nền tăng")
	assert(TeaStallEvent.wage(an) > TeaStallEvent.salary_extended(),
		"Ở lại rồi thì lương phải cộng thêm phần trăm doanh thu lượt trước")
	print("  lương nền %d $ + %d%% doanh thu lượt trước = %d $ cho lượt tới"
		% [an.salary, TeaStallEvent.revenue_percent(), TeaStallEvent.wage(an)])
	assert(not TeaStallEvent.may_extend(an), "Đã ở lại rồi thì không mời lần nữa")

	# Đi nốt chặng gia hạn rồi mới tháo tạp dề.
	Game.phase = Game.Phase.EXECUTING
	while TeaStallEvent.is_staff(an) and shifts < 20:
		owed += Game.wage_of(an)
		Game.begin_next_round()
		shifts += 1
		var done: Dictionary = {}
		for order: Dictionary in Game.tea_stall_order_queue("p1"):
			done[order.get("id", "")] = order.get("drink", "")
		Game.phase = Game.Phase.PLANNING
		Game.apply_shift("p1", {"served": done, "left": 0})
		Game.execute_round({"p1": TurnIntent.wait_turn().to_dict()})
	print("  đi trọn %d lượt (10 + %d gia hạn), ví %d -> %d $"
		% [shifts, TeaStallEvent.extension_turns(), purse, an.money])
	assert(shifts == 10 + TeaStallEvent.extension_turns(),
		"Chặng gia hạn khép lại đúng sau %d lượt nữa" % TeaStallEvent.extension_turns())
	assert(not TeaStallEvent.is_staff(an), "Hết chặng gia hạn là được tự do")
	assert(an.has_flag(TeaStallEvent.FORMER_FLAG), "Làm ở đây rồi thì quán không tuyển lại")
	assert(an.money - purse == owed, "Phải trả đủ %d $, thực nhận %d"
		% [owed, an.money - purse])
	assert(owed > 10 * TeaStallEvent.salary()
		+ TeaStallEvent.extension_turns() * TeaStallEvent.salary_extended(),
		"Chặng gia hạn phải nhiều hơn lương nền vì có thêm phần trăm doanh thu")
	assert(not Game.validate("p1", TurnIntent.interact(TeaStallEvent.ACT_APPLY))["ok"],
		"Đã làm ở quán rồi thì không đăng ký lại được")

	print("\n=== QUÁN NƯỚC: BỎ KHÁCH THÌ TỤT UY TÍN, CẠN UY TÍN LÀ NGHỈ ===")
	Game.start_game([{"id": "p1", "name": "Bình"}], 20260922, 15)
	var lazy: Player = Game.players["p1"]
	_teleport("p1", Game.board.coord_of_building(TeaStallEvent.BUILDING_ID))
	lazy.job = TeaStallEvent.JOB
	lazy.job_level = 1
	lazy.salary = TeaStallEvent.salary()
	lazy.career = TeaStallEvent.career_max()
	lazy.start_busy(Player.BUSY_WORK, TeaStallEvent.lock_turns())
	lazy.work_state = {
		TeaStallEvent.KEY_SHIFT: TeaStallEvent.training_turns(),
		TeaStallEvent.KEY_CONTRACT: TeaStallEvent.lock_turns(),
	}
	# Lượt nào cũng bỏ mặc khách: điểm tụt dần rồi chủ quán cho nghỉ.
	var track: Array = []
	var rounds := 0
	while TeaStallEvent.is_staff(lazy) and rounds < 12:
		rounds += 1
		var told := TeaStallEvent.resolve_shift(lazy, [
			{"id": "a", "drink": "tra_da"}, {"id": "b", "drink": "nuoc_mia"}],
			{"served": {}, "left": 2})
		track.append(int(told.get("career", 0)))
		if told.get("fired", false):
			print("  lượt %d: %s" % [rounds, TeaStallEvent.say("fired_title")])
	print("  uy tín nghề qua từng lượt: %s" % [track])
	assert(not TeaStallEvent.is_staff(lazy), "Cạn uy tín nghề thì phải bị cho nghỉ")
	assert(lazy.has_flag(TeaStallEvent.FORMER_FLAG), "Bị cho nghỉ rồi thì quán khoá cửa")
	# Bỏ hai khách mỗi lượt: −2 của bậc điểm rồi −1 của phần bỏ dở, tức −3 một lượt.
	assert(track[0] == TeaStallEvent.career_max() - 3,
		"Bỏ mặc cả lượt thì mất 2 điểm của bậc điểm cộng 1 điểm của phần bỏ dở")

	print("\n=== QUÁN NƯỚC: UY TÍN TỤT TỚI MỨC CẢNH BÁO THÌ LƯƠNG CẮT NỬA ===")
	var thin: Player = Player.create("t", "Thợ", TeaStallEvent.JOB, Vector2i.ZERO)
	thin.salary = TeaStallEvent.salary()
	thin.career = TeaStallEvent.career_max()
	var full := TeaStallEvent.salary()
	assert(TeaStallEvent.wage(thin) == full, "Uy tín cao thì lĩnh đủ lương nền")
	thin.career = 2
	assert(TeaStallEvent.wage(thin) == int(round(float(full) * 0.5)),
		"Chạm mức cảnh báo thì còn một nửa, %d" % TeaStallEvent.wage(thin))
	print("  uy tín 6/6 -> %d $ · uy tín 2/6 -> %d $" % [full, TeaStallEvent.wage(thin)])


## Ô quán cà phê: năm tình huống, mười ba món pha qua hai chặng.
func _check_cafe() -> void:
	print("\n=== QUÁN CÀ PHÊ: NĂM TÌNH HUỐNG, MƯỜI BA MÓN, SÁU THÀNH PHẨM ===")
	Game.start_game([{"id": "p1", "name": "An"}], 20261101, 15)
	var an: Player = Game.players["p1"]
	_teleport("p1", Game.board.coord_of_building(CafeEvent.BUILDING_ID))
	assert(CafeEvent.data().get("situations", []).size() == 5,
		"Tài liệu thiết kế nêu đúng 5 tình huống")
	assert(CafeEvent.drinks().size() == 13, "Bảng đồ uống có đúng 13 món")
	assert(CafeEvent.ingredients().size() == 14, "Kệ có đúng 14 nguyên liệu")

	# Mọi thành phẩm phải dựng lại được từ chính công thức của nó, và không hai
	# thành phẩm nào trùng nhau ở cùng một máy.
	var shelf: Array = []
	for entry: Dictionary in CafeEvent.ingredients():
		shelf.append(entry.get("id", ""))
	var seen_steps: Dictionary = {}
	for entry: Dictionary in CafeEvent.products():
		var made_id: String = entry.get("id", "")
		var needs: Array = entry.get("needs", [])
		for item: String in needs:
			assert(shelf.has(item), "Thành phẩm %s gọi nguyên liệu %s không có trên kệ"
				% [made_id, item])
		assert(CafeEvent.made_from(entry.get("station", ""), needs) == made_id,
			"%s không dựng lại được từ công thức của chính nó" % made_id)
		var key := "%s:%s" % [entry.get("station", ""),
			"|".join(PackedStringArray(needs.duplicate()))]
		assert(not seen_steps.has(key), "%s trùng công thức với %s"
			% [made_id, seen_steps.get(key, "")])
		seen_steps[key] = made_id

	# Mọi ly phải ráp lại được từ chính công thức của nó, và không hai ly nào
	# trùng nhau — nếu trùng thì ráp xong không biết mình vừa làm ra món gì.
	var seen_cups: Dictionary = {}
	for entry: Dictionary in CafeEvent.drinks():
		var drink_id: String = entry.get("id", "")
		var cup: Array = entry.get("cup", [])
		assert(not cup.is_empty(), "%s chưa có công thức ráp cốc" % drink_id)
		for item: String in cup:
			assert(shelf.has(item) or not CafeEvent.product(item).is_empty(),
				"Cốc %s gọi %s không phải nguyên liệu cũng chẳng phải thành phẩm"
					% [drink_id, item])
		assert(CafeEvent.cup_of(cup) == drink_id,
			"%s không ráp lại được từ công thức của chính nó" % drink_id)
		var key := "|".join(PackedStringArray(cup.duplicate()))
		assert(not seen_cups.has(key), "%s trùng công thức cốc với %s"
			% [drink_id, seen_cups.get(key, "")])
		seen_cups[key] = drink_id
	print("  %d nguyên liệu, %d thành phẩm, %d món — không cái nào trùng công thức"
		% [shelf.size(), CafeEvent.products().size(), CafeEvent.drinks().size()])

	var visits := 0
	while visits < 12:
		visits += 1
		var picked := CafeEvent.situation(an, Game.event_rng(Game.CAFE_PURPOSE, "p1"))
		var recruit := SituationFilter.is_recruit(picked)
		Game.phase = Game.Phase.PLANNING
		Game.execute_round({"p1": TurnIntent.interact(CafeEvent.ACT_LEAVE).to_dict()})
		Game.begin_next_round()
		if recruit:
			break
	print("  ghé %d lần thì gặp bảng tuyển dụng" % visits)
	assert(visits <= 5, "Năm tình huống thì chậm nhất năm lần ghé là phải gặp")

	print("\n=== QUÁN CÀ PHÊ: KÝ LÀ ĐỨNG QUẦY 10 LƯỢT, CẠN UY TÍN LÀ NGHỈ ===")
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": TurnIntent.interact(CafeEvent.ACT_APPLY).to_dict()})
	print("  nghề=%s lương=%d khoá=%d lượt uy tín=%d/%d"
		% [an.job, an.salary, an.busy_left, an.career, CafeEvent.career_max()])
	assert(CafeEvent.is_staff(an), "Quán thiếu người thì ký là nhận")
	assert(an.busy_left == CafeEvent.lock_turns(), "Hợp đồng đúng mười lượt")

	Game.phase = Game.Phase.PLANNING
	var away := Game.board.coord_of_building(SchoolEvent.BUILDING_ID)
	var blocked := Game.validate("p1", TurnIntent.move_along([away]))
	print("  thử đi khỏi quán -> %s | %s" % [blocked["ok"], blocked["reason"]])
	assert(not blocked["ok"], "Đang đứng quầy thì không rời ô được")
	assert(Game.validate("p1", TurnIntent.interact(CafeEvent.ACT_SHIFT))["ok"],
		"Việc đứng quầy thì vẫn phải bấm được")

	# Cạn uy tín nghề là nghỉ ngay, y như Quán ăn.
	var lazy: Player = Player.create("z", "Lười", CafeEvent.JOB, Vector2i.ZERO)
	lazy.salary = CafeEvent.salary()
	lazy.career = 2
	lazy.start_busy(Player.BUSY_WORK, CafeEvent.lock_turns())
	lazy.work_state = {CafeEvent.KEY_SHIFT: 5, CafeEvent.KEY_CONTRACT: 10}
	assert(CafeEvent.wage(lazy) == 43, "Uy tín chạm mức cảnh báo thì lương cắt nửa, %d"
		% CafeEvent.wage(lazy))
	var told := CafeEvent.resolve_shift(lazy, [{"id": "a", "drink": "latte"}],
		{"served": {}, "bar_scores": [0, 0, 0, 0], "left": 1})
	print("  bỏ mặc khách một lượt: uy tín %d, bị đuổi %s"
		% [lazy.career, told.get("fired", false)])
	assert(told.get("fired", false), "Uy tín cạn là quán cho nghỉ")
	assert(lazy.has_flag(CafeEvent.FORMER_FLAG), "Bị cho nghỉ rồi thì quán khoá cửa")


## Quầy cà phê: nguyên liệu → máy → thành phẩm → cốc → thẻ đơn.
func _check_cafe_bench() -> void:
	print("\n=== QUẦY CÀ PHÊ: HAI CHẶNG VÀ THANH CANH CHỈNH ===")
	Game.start_game([{"id": "p1", "name": "An"}], 20261102, 15)
	var an: Player = Game.players["p1"]
	an.job = CafeEvent.JOB
	an.job_level = 1
	an.work_state = {CafeEvent.KEY_SHIFT: 4, CafeEvent.KEY_CONTRACT: 10}

	var bench := CafeWork.new()
	add_child(bench)
	var orders: Array = [
		{"id": "c1", "drink": "cappuccino", "customer": "Khách bàn cửa sổ",
			"color": CafeEvent.index_color(0), "price": 24},
		{"id": "c2", "drink": "tra_hoa_cuc", "customer": "Cô gái đọc sách",
			"color": CafeEvent.index_color(1), "price": 22},
	]
	bench.begin(an, orders)
	await get_tree().process_frame

	# Chọn đơn Cappuccino: kệ phải sáng đúng những nguyên liệu NẰM SÂU trong hai
	# thành phẩm của nó — cà phê, nước, sữa tươi — chứ không phải tên thành phẩm.
	bench._on_order_chosen("c1")
	await get_tree().process_frame
	var glowing: Array = []
	for child in bench._pantry_box.get_children():
		var chip := child as CafeWork.ItemChip
		if chip != null and chip.wanted:
			glowing.append(chip.item_id)
	glowing.sort()
	var want := CafeEvent.raw_needs("cappuccino")
	want.sort()
	print("  chọn Cappuccino -> nguyên liệu sáng: %s" % [glowing])
	assert(glowing == want, "Kệ phải sáng đúng nguyên liệu gốc của đơn đang làm")
	assert(glowing.has("ca_phe") and glowing.has("nuoc") and glowing.has("sua_tuoi"),
		"Cappuccino cần cà phê, nước và sữa tươi")

	# Chặng một: cà phê + nước vào máy PHA, canh thanh chỉnh rồi mới ra espresso.
	bench._on_station_drop("brew", "ca_phe")
	bench._on_station_drop("brew", "nuoc")
	await get_tree().process_frame
	var brew: CafeWork.StationBox = _cafe_station(bench, "brew")
	assert(brew.armed, "Đủ nguyên liệu thì máy phải sẵn sàng chạy")
	assert(bench.made.get("brew", "") == "", "Chưa canh thanh chỉnh thì chưa có thành phẩm")
	bench._on_bar_scored("brew", CafeEvent.bar_score(0.0))
	assert(bench.made.get("brew", "") == "espresso", "Canh xong mới ra espresso")
	assert(bench.bar_scores.size() == 1 and bench.bar_scores[0] == 100,
		"Canh đúng tâm phải được điểm cao nhất")

	bench._on_station_drop("whisk", "sua_tuoi")
	bench._on_bar_scored("whisk", CafeEvent.bar_score(0.5))
	assert(bench.made.get("whisk", "") == "sua_danh", "Sữa tươi qua máy ĐÁNH ra sữa bọt")

	# Chặng hai: thành phẩm kéo THẲNG từ máy xuống cốc, không qua khay nào cả.
	assert(bench._cup_box._can_drop_data(Vector2.ZERO, {"cafe_made": "brew"}),
		"Cốc phải nhận được thành phẩm kéo thẳng từ máy")
	bench._on_cup_drop("brew", true)
	await get_tree().process_frame
	assert(not bench.made.has("brew"), "Kéo xuống cốc rồi thì máy PHA trống ra")
	# Espresso một mình đã là một ly hoàn chỉnh, nhưng cốc không được khoá lại vì
	# nó cũng là nửa đường của Cappuccino.
	assert(CafeEvent.cup_of(bench.cup) == "espresso_cup",
		"Espresso một mình đã khớp một món")
	assert(bench._cup_box._can_drop_data(Vector2.ZERO, {"cafe_made": "whisk"}),
		"Cốc đã khớp một món vẫn phải nhận thêm được, không thì hết ráp Cappuccino")
	bench._on_cup_drop("whisk", true)
	await get_tree().process_frame
	print("  espresso + sữa bọt -> %s" % CafeEvent.cup_of(bench.cup))
	assert(CafeEvent.cup_of(bench.cup) == "cappuccino", "Ráp đủ hai thứ là ra Cappuccino")
	assert(bench.made.is_empty(), "Ráp vào cốc rồi thì không máy nào còn giữ thành phẩm")

	# Nhấn chuột trái lên cốc KHÔNG được đổ cốc: đó chính là động tác bắt đầu kéo.
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = Vector2(10.0, 10.0)
	bench._cup_box._gui_input(press)
	assert(not bench.cup.is_empty(), "Nhấn chuột trái lên cốc không được đổ cốc")

	# Giao nhầm thẻ thì quán không nhận.
	bench._on_order_given("c2", "cappuccino")
	assert(bench.served.is_empty(), "Giao nhầm thẻ thì đơn không được tính")
	bench._on_order_given("c1", "cappuccino")
	print("  giao đúng thẻ -> %s, còn %d khách chờ"
		% [bench.served, bench.pending_orders()])
	assert(bench.served.get("c1", "") == "cappuccino", "Giao đúng thẻ thì đơn xong")
	assert(bench.cup.is_empty(), "Giao xong thì cốc trống")

	var told := bench.report()
	assert(int(told["left"]) == 1, "Bản báo cáo phải nói còn một đơn bỏ dở")
	assert((told["bar_scores"] as Array).size() == 2, "Hai lần canh phải vào bản báo cáo")
	bench.queue_free()


func _cafe_station(bench: CafeWork, station_id: String) -> CafeWork.StationBox:
	for child in bench._station_row.get_children():
		var station := child as CafeWork.StationBox
		if station != null and station.station_id == station_id:
			return station
	return null


## Quầy pha chế: viền sáng theo màu đơn, nút KHUẤY, và giao đúng thẻ đơn.
func _check_tea_stall_bench() -> void:
	print("\n=== QUẦY PHA CHẾ: MÀU ĐƠN CHẠY XUỐNG KỆ NGUYÊN LIỆU ===")
	Game.start_game([{"id": "p1", "name": "An"}], 20260923, 15)
	var an: Player = Game.players["p1"]
	an.job = TeaStallEvent.JOB
	an.job_level = 1
	an.work_state = {TeaStallEvent.KEY_SHIFT: 4, TeaStallEvent.KEY_CONTRACT: 10}

	var bench := TeaStallWork.new()
	add_child(bench)
	# Hai đơn cùng cần Đá: một cái phải mang hai chấm màu.
	var orders: Array = [
		{"id": "o1", "drink": "ca_phe_sua_da", "customer": "Chú Bảy",
			"color": TeaStallEvent.index_color(0), "price": 21},
		{"id": "o2", "drink": "tra_da", "customer": "Cô Tư",
			"color": TeaStallEvent.index_color(1), "price": 11},
	]
	bench.begin(an, orders)
	await get_tree().process_frame

	# Chưa chọn đơn nào: nguyên liệu có chấm màu nhưng chưa cái nào phát sáng.
	var chips := _bench_chips(bench)
	assert(not chips.is_empty(), "Kệ nguyên liệu phải có thẻ")
	for chip: TeaStallWork.ItemChip in chips.values():
		assert(chip.live.is_empty(), "Chưa chọn đơn thì chưa nguyên liệu nào sáng")
	assert(chips["da"].marks.size() == 2, "Đá được cả hai đơn cần nên mang hai chấm")
	assert(chips["tra"].marks.size() == 1, "Lá trà chỉ một đơn cần")
	assert(chips["bo"].marks.is_empty(), "Bơ không đơn nào cần")

	# Chọn đơn màu đỏ: đúng những nguyên liệu của nó phát sáng, không cái nào khác.
	bench._on_order_chosen("o1")
	await get_tree().process_frame
	var red: String = TeaStallEvent.index_color(0)
	var glowing := _bench_glowing(bench)
	var want := TeaStallEvent.raw_needs("ca_phe_sua_da")
	want.sort()
	print("  chọn đơn %s (%s) -> nguyên liệu sáng: %s" % ["Cà phê sữa đá", red, glowing])
	assert(glowing == want, "Đúng nguyên liệu của đơn đang làm mới được sáng")
	chips = _bench_chips(bench)
	assert(chips["da"].marks.size() == 2, "Đá vẫn giữ cả hai chấm của hai đơn")
	assert(chips["da"].live == red, "Nguyên liệu đang sáng phải mang đúng màu của đơn")

	# Quầy không có trần đơn mà chỉ có năm màu, nên hàng đợi dài là có hai đơn
	# trùng màu. Viền sáng phải bắt theo ĐƠN, không phải theo màu — không thì
	# nguyên liệu của cái đơn trùng màu kia cũng sáng lên oan.
	var twins: Array = orders.duplicate()
	twins.append({"id": "o3", "drink": "nuoc_mia", "customer": "Chú Bảy",
		"color": TeaStallEvent.index_color(0), "price": 13})
	bench.begin(an, twins)
	bench._on_order_chosen("o1")
	await get_tree().process_frame
	glowing = _bench_glowing(bench)
	print("  hai đơn cùng màu đỏ, chọn đơn cà phê -> nguyên liệu sáng: %s" % [glowing])
	assert(glowing == want, "Đơn trùng màu không được kéo nguyên liệu của nó sáng theo")
	assert(_bench_chips(bench)["mia"].marks.has(red),
		"Mía vẫn phải có chấm đỏ của đơn kia, chỉ là không sáng viền")

	print("\n=== QUẦY PHA CHẾ: NHẤN CHUỘT TRÁI LÊN THÀNH PHẨM KHÔNG ĐƯỢC LÀM NÓ BAY MẤT ===")
	# Cà phê đen = Cà phê + Nước lọc, chạy ở ô PHA.
	for item: String in TeaStallEvent.product("ca_phe_den").get("needs", []):
		bench._on_station_drop("brew", item)
	assert(bench.made.get("brew", "") == "ca_phe_den",
		"Đủ công thức thì ô PHA ra thành phẩm ngay")
	await get_tree().process_frame
	var brew_box := _bench_station(bench, "brew")
	assert(brew_box != null and not brew_box.product.is_empty(), "Ô PHA phải đang giữ thành phẩm")

	# Đây chính là lỗi cũ: nhấn giữ chuột trái là động tác BẮT ĐẦU KÉO, mà ô thao
	# tác lại coi nó là lệnh đổ bỏ nên thành phẩm bốc hơi ngay lúc chạm vào.
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = Vector2(10.0, 10.0)
	brew_box._gui_input(press)
	assert(bench.made.get("brew", "") == "ca_phe_den",
		"Nhấn chuột trái lên ô thao tác KHÔNG được đổ bỏ thành phẩm")
	# Và chỗ nhận nó phải mở sẵn: kéo được ra thì cũng phải thả được xuống ly.
	# Soát bằng `_can_drop_data` chứ không gọi `_get_drag_data`, vì hàm ấy đòi phải
	# đang có một cú kéo thật đang chạy mới dựng được ảnh xem trước.
	print("  nhấn trái xong vẫn còn thành phẩm: %s" % bench.made.get("brew", ""))
	assert(bench._cup_slot._can_drop_data(Vector2.ZERO, {"tea_made": "brew"}),
		"Ly phải nhận được thành phẩm kéo thẳng từ ô thao tác")

	# Chuột phải mới là lệnh đổ bỏ.
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	right.position = Vector2(10.0, 10.0)
	brew_box._gui_input(right)
	assert(not bench.made.has("brew"), "Chuột phải mới đổ bỏ ô thao tác")

	print("\n=== QUẦY PHA CHẾ: HAI CHẶNG — MÁY RA THÀNH PHẨM, LY RÁP THÀNH MÓN ===")
	for item: String in TeaStallEvent.product("ca_phe_den").get("needs", []):
		bench._on_station_drop("brew", item)
	# Chặng 2: thành phẩm kéo thẳng xuống ly, rồi thêm nguyên liệu sống.
	bench._on_cup_drop("brew", true)
	assert(bench.cup == ["ca_phe_den"] and not bench.made.has("brew"),
		"Kéo thành phẩm xuống ly thì máy trống ra")
	assert(TeaStallEvent.cup_of(bench.cup).is_empty(),
		"Mới có cà phê đen thì chưa thành món nào")
	bench._on_cup_drop("sua_dac", false)
	bench._on_cup_drop("da", false)
	await get_tree().process_frame
	print("  trong ly: %s -> %s" % [bench.cup, TeaStallEvent.cup_of(bench.cup)])
	assert(TeaStallEvent.cup_of(bench.cup) == "ca_phe_sua_da",
		"Đủ chỗ trong ly là thành Cà phê sữa đá")
	assert(bench._cup_slot.drink == "ca_phe_sua_da", "Khu LY phải biết mình đang giữ món gì")

	# Ly đã thành món thì nhấn chuột trái cũng không làm đổ đi.
	bench._cup_slot._gui_input(press)
	assert(not bench.cup.is_empty(), "Nhấn chuột trái lên ly KHÔNG được đổ ly")

	print("\n=== QUẦY PHA CHẾ: GIAO ĐÚNG THẺ ĐƠN ===")
	# Giao nhầm thẻ đơn thì quán không nhận, ly vẫn nằm trên tay.
	bench._on_order_given("o2", "ca_phe_sua_da")
	assert(bench.served.is_empty(), "Giao nhầm thẻ thì đơn không được tính")
	assert(TeaStallEvent.cup_of(bench.cup) == "ca_phe_sua_da",
		"Giao nhầm thì ly vẫn còn trên tay")

	bench._on_order_given("o1", "ca_phe_sua_da")
	print("  giao đúng thẻ -> đã phục vụ %s, còn %d khách chờ"
		% [bench.served, bench.pending_orders()])
	assert(bench.served.get("o1", "") == "ca_phe_sua_da", "Giao đúng thẻ thì đơn xong")
	assert(bench.cup.is_empty(), "Giao xong thì ly rời tay")
	assert(bench.pending_orders() == 2, "Ba đơn giao xong một thì còn hai khách chờ")
	assert(int(bench.report()["left"]) == 2, "Bản báo cáo phải nói còn hai đơn bỏ dở")

	bench.queue_free()


## Một ô thao tác của màn quầy quán nước, tra theo mã ô.
func _bench_station(bench: TeaStallWork, station_id: String) -> TeaStallWork.StationBox:
	for child in bench._station_row.get_children():
		var box := child as TeaStallWork.StationBox
		if box != null and box.station_id == station_id:
			return box
	return null


## Những nguyên liệu đang sáng viền trên kệ, xếp theo thứ tự chữ cái.
func _bench_glowing(bench: TeaStallWork) -> Array:
	var out: Array = []
	for item_id: String in _bench_chips(bench):
		var chip: TeaStallWork.ItemChip = _bench_chips(bench)[item_id]
		if chip.wanted and not chip.live.is_empty():
			out.append(item_id)
	out.sort()
	return out


## Kệ nguyên liệu của màn quầy, tra theo mã nguyên liệu.
func _bench_chips(bench: TeaStallWork) -> Dictionary:
	var out: Dictionary = {}
	for child in bench._pantry_box.get_children():
		var chip := child as TeaStallWork.ItemChip
		if chip != null:
			out[chip.item_id] = chip
	return out


## Ô nhà hàng thức ăn nhanh: hàng đợi không trần, đóng gói bằng vòng tròn.
func _check_fastfood() -> void:
	print("\n=== FAST FOOD: NĂM TÌNH HUỐNG BỐC THEO VÒNG, HAI MƯƠI MÓN CỐ ĐỊNH ===")
	Game.start_game([{"id": "p1", "name": "An"}, {"id": "p2", "name": "Bình"}], 20260901, 15)
	var an: Player = Game.players["p1"]
	var buyer: Player = Game.players["p2"]
	_teleport("p1", Game.board.coord_of_building(FastfoodEvent.BUILDING_ID))
	Game.shift_resolved.connect(_on_shift_for_test)
	assert(FastfoodEvent.data().get("situations", []).size() == 5)
	assert(FastfoodEvent.dishes().size() == 20, "Cẩm nang fast food có đúng 20 món")

	var landed := {}
	for i in 20:
		var id: String = FastfoodEvent.situation(an,
			Game.event_rng(Game.FASTFOOD_PURPOSE, "p1")).get("id", "")
		landed[id] = int(landed.get(id, 0)) + 1
		Game.phase = Game.Phase.PLANNING
		Game.execute_round({"p1": TurnIntent.interact(FastfoodEvent.ACT_LEAVE).to_dict()})
		Game.begin_next_round()
	print("  ghé 20 lần: %s" % [landed])
	# Không còn chia đều tăm tắp như bản trước: gặp bảng tuyển dụng là chu kỳ khép
	# lại ngay, nên nó ra dày hơn bốn tình huống kia. Cái phải giữ là cả năm đều
	# còn quay lại, và bảng tuyển dụng không chiếm quá nửa số lần ghé.
	assert(landed.size() == 5, "Cả năm tình huống đều phải còn quay lại")
	assert(int(landed.get("tuyen_dung", 0)) < 10,
		"Bảng tuyển dụng không được chiếm quá nửa số lần ghé")

	print("\n=== FAST FOOD: ĐĂNG KÝ, KHOÁ 10 LƯỢT, UY TÍN NGHỀ BẮT ĐẦU 3/6 ===")
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": TurnIntent.interact(FastfoodEvent.ACT_APPLY).to_dict()})
	print("  nghề=%s lương=%d khoá=%d lượt uy tín nghề=%d/%d"
		% [an.job, an.salary, an.busy_left, an.career, FastfoodEvent.career_max()])
	assert(an.job == FastfoodEvent.JOB and an.busy_left == FastfoodEvent.lock_turns())
	assert(an.career == 3, "Thiết kế ghi rõ: vào nghề với 3/6 điểm")
	assert(Game.has_work_screen(an), "Nghề này chạy bằng màn hình làm việc riêng")

	print("\n=== ĐÓNG GÓI: VÒNG CÀNG SÁT TÂM CÀNG NHIỀU ĐIỂM ===")
	print("  tâm %d · sát tâm %d · giữa %d · vành ngoài %d" % [
		FastfoodEvent.pack_score(0.02), FastfoodEvent.pack_score(0.18),
		FastfoodEvent.pack_score(0.35), FastfoodEvent.pack_score(0.95)])
	assert(FastfoodEvent.pack_score(0.02) == 100)
	assert(FastfoodEvent.pack_score(0.02) > FastfoodEvent.pack_score(0.18))
	assert(FastfoodEvent.pack_score(0.18) > FastfoodEvent.pack_score(0.35))
	assert(FastfoodEvent.pack_score(0.35) > FastfoodEvent.pack_score(0.95))
	for probe: Array in [[380, 1], [250, 0], [150, -1], [40, -2]]:
		assert(int(FastfoodEvent.score_band(int(probe[0]))["career"]) == int(probe[1]),
			"Bậc điểm đóng gói không khớp bảng của thiết kế")

	print("\n=== FAST FOOD: LƯỢT TẬP SỰ ĐẦU CHỈ ĐỨNG XEM ===")
	Game.begin_next_round()
	assert(FastfoodEvent.is_watching(an), "Lượt tập sự 1 là lượt đứng xem")
	var before := an.career
	_fast_shift("p1", 0, false)
	print("  %s -> uy tín nghề %d (trước %d)"
		% [_last_shift.get("title", ""), an.career, before])
	assert(an.career == before, "Lượt đứng xem thì không chấm điểm, không phạt")
	Game.begin_next_round()
	assert(FastfoodEvent.is_training(an) and not FastfoodEvent.is_watching(an),
		"Lượt tập sự 2 mới tự tay làm")
	_fast_shift("p1", 400, true)
	Game.begin_next_round()
	print("  xong tập sự: %s" % _last_shift.get("title", ""))
	assert(not FastfoodEvent.is_training(an), "Qua hai lượt là hết tập sự")

	print("\n=== FAST FOOD: HÀNG ĐỢI KHÔNG CÓ TRẦN ===")
	buyer.money = 4000
	var wallet := buyer.money
	Game.phase = Game.Phase.PLANNING
	var spree := TurnIntent.wait_turn()
	for entry: Dictionary in FastfoodEvent.dishes().slice(0, 5):
		spree.orders.append({"kind": Game.ORDER_BUY,
			"id": PhoneData.fast_goods_id(entry["id"]), "qty": 1})
	Game.execute_round({"p2": spree.to_dict()})
	Game.begin_next_round()
	var queue := Game.fastfood_order_queue("p1")
	var items := 0
	for order: Dictionary in queue:
		items += (order["items"] as Array).size()
		assert((order["items"] as Array).size() <= FastfoodEvent.items_max(),
			"Một đơn Fast Food nhiều nhất %d món" % FastfoodEvent.items_max())
	print("  Bình bấm 5 món -> %d đơn, tổng %d món (Quán ăn thì trần là %d đơn)"
		% [queue.size(), items, Game.shop_order_cap()])
	assert(items == 5, "Không món nào bị trả về: Fast Food không có trần đơn")
	assert(queue.size() > Game.shop_order_cap() - 1,
		"Năm món chia thành nhiều đơn hơn trần của Quán ăn")

	print("\n=== FAST FOOD: GIAO ĐÚNG ĐƠN THÌ KHÁCH NHẬN ĐÚNG MÓN ===")
	_fast_shift("p1", 400, true)
	print("  giao hết %d đơn -> %s" % [queue.size(), _last_shift.get("text", "")])
	Game.begin_next_round()
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": TurnIntent.wait_turn().to_dict()})
	Game.begin_next_round()
	print("  hai lượt sau: Bình có %d món trong túi, %d biên nhận"
		% [buyer.item_count(), buyer.receipts.size()])
	assert(buyer.item_count() >= 5, "Đơn giao đúng thì hàng vào túi khách")
	var billed := 0
	for receipt: Dictionary in buyer.receipts:
		billed += int(receipt.get("paid", 0))
	print("  tổng tiền trên biên nhận: %d $ (ví mở màn %d $)" % [billed, wallet])
	assert(billed > 0, "Biên nhận phải ghi lại số tiền khách đã trả cho chỗ hàng ấy")
	for receipt: Dictionary in buyer.receipts:
		assert(receipt.get("sent", "") == receipt.get("ordered", ""),
			"Giao đúng thẻ thì khách nhận đúng món mình đặt")

	print("\n=== FAST FOOD: QUÁ GIỜ LÀM BÙ THÌ HỆ THỐNG GỬI HỘ VÀ PHẠT 1 ĐIỂM ===")
	Game.phase = Game.Phase.PLANNING
	var again := TurnIntent.wait_turn()
	again.orders.append({"kind": Game.ORDER_BUY,
		"id": PhoneData.fast_goods_id(FastfoodEvent.dishes()[0]["id"]), "qty": 1})
	Game.execute_round({"p2": again.to_dict()})
	Game.begin_next_round()
	var career := an.career
	var waiting := Game.fastfood_order_queue("p1").size()
	Game.phase = Game.Phase.PLANNING
	var out := Game.execute_round({"p1": TurnIntent.wait_turn().to_dict()})
	var got_overtime := false
	for result: Dictionary in out:
		if result.get("kind", "") == "eatery" and result.get("overtime", false):
			got_overtime = true
	assert(got_overtime and Game.execution_seconds >= FastfoodEvent.overtime_seconds(),
		"Ca chưa xong thì phải được làm bù %d giây" % int(FastfoodEvent.overtime_seconds()))
	Game.begin_next_round()
	print("  bỏ %d đơn quá giờ: uy tín nghề %d -> %d" % [waiting, career, an.career])
	assert(an.career == career - int(FastfoodEvent.work()["overtime_penalty"]),
		"Quá giờ mà còn đơn thì bị phạt đúng một điểm")

	print("\n=== FAST FOOD: LÀM BÉT THÌ CHẠM 0 LÀ BỊ SA THẢI VĨNH VIỄN ===")
	var shifts := 0
	while an.is_busy() and shifts < FastfoodEvent.lock_turns():
		Game.begin_next_round()
		_fast_shift("p1", 0, true)
		shifts += 1
		if _last_shift.get("fired", false):
			break
	print("  bét %d ca: %s" % [shifts, _last_shift.get("title", "")])
	assert(_last_shift.get("fired", false), "Uy tín nghề chạm 0 là bị đuổi")
	assert(not an.has_job() and not an.is_busy())
	assert(an.has_flag(FastfoodEvent.FORMER_FLAG) and not FastfoodEvent.can_apply(an),
		"Bị đuổi rồi thì nghề này khoá vĩnh viễn")

	print("\n=== FAST FOOD: GIỮ 6/6 TỚI HẾT HỢP ĐỒNG THÌ ĐƯỢC MỜI Ở LẠI ===")
	Game.start_game([{"id": "p1", "name": "An"}], 20260902, 15)
	var gioi: Player = Game.players["p1"]
	_teleport("p1", Game.board.coord_of_building(FastfoodEvent.BUILDING_ID))
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": TurnIntent.interact(FastfoodEvent.ACT_APPLY).to_dict()})
	_last_shift = {}
	while gioi.is_busy():
		Game.begin_next_round()
		_fast_shift("p1", 400, true)
	print("  đi trọn %d ca: uy tín nghề %d/%d · được mời ở lại: %s" % [
		FastfoodEvent.contract_turns(gioi), gioi.career, FastfoodEvent.career_max(),
		_last_shift.get("offer", false)])
	assert(_last_shift.get("offer", false), "Giữ đỉnh suốt hợp đồng thì phải được mời")
	var base := gioi.salary
	Game.apply_extend("p1", true)
	print("  nhận lời: lương %d -> %d $, khoá thêm %d lượt"
		% [base, gioi.salary, gioi.busy_left])
	assert(gioi.salary == int(FastfoodEvent.work()["salary_extended"]),
		"Ở lại thì lương nền lên 90 $")
	assert(gioi.busy_left == FastfoodEvent.extension_turns())

	print("\n=== FAST FOOD: SAU KHI Ở LẠI CÒN ĂN 30% DOANH THU LƯỢT TRƯỚC ===")
	gioi.work_state[FastfoodEvent.KEY_REVENUE] = 100
	var share := int(round(100.0 * float(FastfoodEvent.work()["revenue_share"])))
	print("  doanh thu lượt trước 100 $ -> lương lượt này %d $ (nền %d + thưởng %d)"
		% [Game.wage_of(gioi), gioi.salary, share])
	assert(FastfoodEvent.revenue_bonus(gioi) == share)
	assert(Game.wage_of(gioi) == gioi.salary + share,
		"Thu nhập = lương nền + 30%% doanh thu đơn hàng lượt trước")
	Game.shift_resolved.disconnect(_on_shift_for_test)

	print("\n=== FAST FOOD: ĐƠN ĐÃ XONG THÌ VIỀN THÔI MÀU ===")
	var counter := FastfoodWork.new()
	add_child(counter)
	var tickets: Array = [
		{"id": "f1", "customer": "Khách một", "items": ["hamburger"],
			"color": FastfoodEvent.index_color(0), "total": 35, "paid": 35},
		{"id": "f2", "customer": "Khách hai", "items": ["ga_ran"],
			"color": FastfoodEvent.index_color(1), "total": 33, "paid": 33},
		{"id": "f3", "customer": "Khách ba", "items": ["pizza"],
			"color": FastfoodEvent.index_color(2), "total": 37, "paid": 37},
	]
	counter.begin(gioi, tickets)
	var open_line := _fast_border(counter, tickets[0])
	assert(open_line == Color(String(tickets[0]["color"])),
		"Đơn còn phải làm thì viền mang đúng màu của đơn")
	# Đơn giao xong thì thôi màu — không nút báo lỗi nào ở đây nữa để huỷ đơn.
	counter.served["f2"] = ["ga_ran"]
	var handed := _fast_border(counter, tickets[1])
	print("  viền đơn còn chờ %s -> đã giao %s"
		% [open_line.to_html(false), handed.to_html(false)])
	assert(handed == FastfoodWork.PANEL_LINE,
		"Đơn đã giao thì viền phải về màu trung tính")
	counter.queue_free()


## Màu viền của một thẻ đơn trên màn hình Fast Food, dựng lại đúng như lúc vẽ.
func _fast_border(counter: FastfoodWork, order: Dictionary) -> Color:
	var card := counter._order_card(order)
	var style := card.get_theme_stylebox("panel") as StyleBoxFlat
	card.queue_free()
	return style.border_color if style != null else Color.BLACK


## Làm trọn một ca Fast Food: nhận mọi đơn, gói đúng món, giao đúng thẻ.
##
## Đây đúng bản báo cáo mà màn hình làm việc gửi lên, nên chỗ này chạy đúng cái
## đường mà ván thật chạy.
func _fast_shift(player_id: String, per_pack: int, work: bool) -> void:
	var queue := Game.fastfood_order_queue(player_id)
	var takes := {}
	var served := {}
	var packs: Array = []
	var revenue := 0
	for order: Dictionary in queue:
		revenue += int(order.get("paid", 0))
		if not work:
			continue
		var id: String = order["id"]
		takes[id] = FastfoodEvent.TAKE_SERVE
		served[id] = (order["items"] as Array).duplicate()
		for i in FastfoodEvent.pack_rounds():
			packs.append(int(round(float(per_pack) / float(FastfoodEvent.pack_rounds()))))
	Game.apply_shift(player_id, {
		"takes": takes,
		"served": served,
		"pack_scores": packs,
		"left": 0,
		"revenue": revenue,
	})
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({player_id: TurnIntent.wait_turn().to_dict()})


## Kết quả ca vừa được chấm gần nhất, hứng qua tín hiệu như bàn đấu vẫn làm.
var _last_shift: Dictionary = {}


func _on_shift_for_test(_player_id: String, result: Dictionary) -> void:
	_last_shift = result


## Làm trọn một ca: xử lý đơn cho đúng, nấu với `total` điểm bếp rồi gửi món.
##
## Đây đúng là bản báo cáo mà màn hình làm việc gửi lên khi người chơi bấm xong,
## nên chỗ này chạy đúng cái đường mà ván thật chạy.
func _serve(player_id: String, total: int, menu_task: Array = []) -> void:
	var queue := Game.restaurant_order_queue(player_id)
	var takes := {}
	var served := {}
	var hits: Array = []
	for order: Dictionary in queue:
		var id: String = order.get("id", "")
		takes[id] = RestaurantEvent.TAKE_CONFIRM
		# Nấu đúng món ĐANG GHI TRÊN ĐƠN — đúng thứ người đứng quầy đọc được, dù
		# COS có nướng lệch hay không; ta kiểm luật chảo/bếp ở đây, không kiểm
		# chuyện bị COS đánh lừa.
		served[id] = order.get("dish", "")
		for i in RestaurantEvent.cook_rounds():
			hits.append(int(round(float(total) / float(RestaurantEvent.cook_rounds()))))
	var plain: Array = []
	for id: String in menu_task:
		plain.append(id)
	Game.apply_shift(player_id, {
		"takes": takes,
		"served": served,
		"cook_scores": hits,
		"overtime": false,
		"menu": plain,
	})
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({player_id: TurnIntent.wait_turn().to_dict()})



## Bộ lọc tình huống dùng chung: năm ô cùng một luật, soi từng luật một.
func _check_situation_filter() -> void:
	print("\n=== BỘ LỌC TÌNH HUỐNG: NĂM Ô DÙNG CHUNG MỘT LUẬT ===")
	Game.start_game([{"id": "p1", "name": "An"}, {"id": "p2", "name": "Bình"}], 20260910)
	var an: Player = Game.players["p1"]
	var binh: Player = Game.players["p2"]

	# Chậm nhất tới lần ghé thứ N là gặp bảng tuyển dụng, N = số tình huống đang
	# mở. Rổ chỉ gạt đi những cái ĐÃ gặp nên bảng ấy không bao giờ bị đá ra.
	for probe: Array in [
			["tòa soạn", NewsroomEvent.SEEN_SITUATIONS,
				Callable(NewsroomEvent, "filter"), Callable(NewsroomEvent, "resolve_leave")],
			["quán ăn", RestaurantEvent.SEEN_SITUATIONS,
				Callable(RestaurantEvent, "filter"), Callable(RestaurantEvent, "resolve_leave")],
			["fast food", FastfoodEvent.SEEN_SITUATIONS,
				Callable(FastfoodEvent, "filter"), Callable(FastfoodEvent, "resolve_leave")],
			["trường học", SchoolEvent.SEEN_SITUATIONS,
				Callable(SchoolEvent, "filter"), Callable(SchoolEvent, "resolve_leave")],
			["quán nước", TeaStallEvent.SEEN_SITUATIONS,
				Callable(TeaStallEvent, "filter"), Callable(TeaStallEvent, "resolve_leave")],
			["quán cà phê", CafeEvent.SEEN_SITUATIONS,
				Callable(CafeEvent, "filter"), Callable(CafeEvent, "resolve_leave")]]:
		var label: String = probe[0]
		var key: String = probe[1]
		var make: Callable = probe[2]
		var leave: Callable = probe[3]
		var worst := 0
		for run in 40:
			var guest := Player.create("g", "Khách", Player.NO_JOB, Vector2i.ZERO)
			var rule: SituationFilter.Rule = make.call(guest)
			var open := SituationFilter.open_list(rule, guest).size()
			var visits := 0
			var met := false
			for i in open + 2:
				visits += 1
				var rng := _seeded(run * 100 + i)
				var picked: Dictionary = SituationFilter.pick(make.call(guest), guest, rng)
				leave.call(guest, _seeded(run * 100 + i))
				if SituationFilter.is_recruit(picked):
					met = true
					break
			assert(met, "%s: ghé %d lần vẫn chưa gặp bảng tuyển dụng" % [label, visits])
			# Gặp tuyển dụng là chu kỳ khép lại: danh sách phải sạch ngay.
			assert((guest.seen.get(key, []) as Array).is_empty(),
				"%s: gặp tuyển dụng rồi mà danh sách chưa nạp lại" % label)
			worst = maxi(worst, visits)
		print("  %s: chậm nhất %d lần ghé là gặp bảng tuyển dụng, gặp xong nạp lại ngay"
			% [label, worst])

	# Rời việc thì danh sách nạp lại, và bộ lọc chạy tiếp cho chu kỳ mới.
	for probe: Array in [
			["quán ăn", RestaurantEvent.SEEN_SITUATIONS, Callable(RestaurantEvent, "end_job")],
			["fast food", FastfoodEvent.SEEN_SITUATIONS, Callable(FastfoodEvent, "end_job")],
			["trường học", SchoolEvent.SEEN_SITUATIONS, Callable(SchoolEvent, "retire")],
			["trường học (bị đuổi)", SchoolEvent.SEEN_SITUATIONS,
				Callable(SchoolEvent, "fire")],
			["quán nước", TeaStallEvent.SEEN_SITUATIONS, Callable(TeaStallEvent, "end_job")],
			["quán cà phê", CafeEvent.SEEN_SITUATIONS, Callable(CafeEvent, "end_job")]]:
		var worker := Player.create("w", "Thợ", Player.NO_JOB, Vector2i.ZERO)
		worker.mark_seen(probe[1], "gio_hoc")
		worker.mark_seen(probe[1], "khach_dong")
		(probe[2] as Callable).call(worker)
		assert((worker.seen.get(probe[1], []) as Array).is_empty(),
			"%s: rời việc rồi mà danh sách chưa nạp lại" % probe[0])
	print("  rời việc ở sáu lối (quán ăn, fast food, nghỉ hưu, bị đuổi, quán nước, cà phê): nạp lại hết")

	# Cấp nghề 2 thì ô thôi lọc: ghé bao nhiêu lần cũng không nhớ gì nữa.
	var boss := Player.create("b", "Chủ nhiệm", SchoolEvent.JOB, Vector2i.ZERO)
	boss.job_level = 2
	for i in 12:
		SchoolEvent.resolve_leave(boss, _seeded(200 + i))
	assert((boss.seen.get(SchoolEvent.SEEN_SITUATIONS, []) as Array).is_empty(),
		"Cấp nghề 2 thì công trình phải thôi lọc")
	print("  cấp nghề 2: ghé 12 lần, bộ lọc không ghi gì — ô đã thôi lọc")

	# Cờ dữ liệu tắt hẳn bộ lọc: mọi tình huống bốc đều tay, không nhớ gì.
	var off := SituationFilter.rule("thu_tat", NewsroomEvent.data().get("situations", []),
		{SituationFilter.RECRUIT: true}, "", false)
	var guest2 := Player.create("g2", "Khách", Player.NO_JOB, Vector2i.ZERO)
	for i in 20:
		SituationFilter.note(off, guest2, SituationFilter.pick(off, guest2, _seeded(300 + i)))
	assert(not guest2.seen.has("thu_tat"), "Ô khai không dùng bộ lọc thì phải bỏ qua hoàn toàn")
	print("  cờ \"filter\": false: bốc đều tay, không nhớ gì")

	# Mỗi ô một danh sách, mỗi người một danh sách.
	for i in 3:
		NewsroomEvent.resolve_leave(an, _seeded(400 + i))
	assert(an.seen.has(NewsroomEvent.SEEN_SITUATIONS))
	assert(not an.seen.has(RestaurantEvent.SEEN_SITUATIONS),
		"Ghé tòa soạn không được đụng tới danh sách của quán ăn")
	# `seen` còn giữ mấy thứ khác ngoài tình huống — thư của hộp thư chẳng hạn —
	# nên chỉ soi đúng khoá của công trình.
	assert(not binh.seen.has(NewsroomEvent.SEEN_SITUATIONS),
		"An ghé tòa soạn không được đụng tới danh sách của Bình")
	print("  riêng từng ô, riêng từng người: An %s · Bình %s"
		% [an.seen.keys(), binh.seen.keys()])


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
		# Bảng tuyển dụng khép chu kỳ lại: từ lượt sau cả danh sách mở ra lần nữa
		# nên gặp lại cái cũ là đúng luật, không phải lỗi.
		if SituationFilter.is_recruit(picked):
			seen.clear()
		Game.phase = Game.Phase.PLANNING
		Game.execute_round({"p1": TurnIntent.interact(NewsroomEvent.ACT_LEAVE).to_dict()})
		Game.begin_next_round()
	assert(NewsroomEvent.data().get("situations", []).size() == 5,
		"Tài liệu thiết kế nêu đúng 5 tình huống")

	print("\n=== TÒA SOẠN: GHÉ MÃI THÌ DANH SÁCH NẠP LẠI, KHÔNG KẸT Ở BẢNG TUYỂN DỤNG ===")
	# Bảng tuyển dụng không rụng đi như mấy tình huống kia, nên nếu thiếu chỗ nạp
	# lại thì nó dần thành thứ DUY NHẤT còn sót trong rổ — ghé lần nào cũng gặp nó,
	# và cả ô nhìn ra như chạy theo một thứ tự dựng sẵn.
	var landed := {}
	var runs := 30
	for i in runs:
		var id: String = NewsroomEvent.situation(an,
			Game.event_rng(Game.NEWSROOM_PURPOSE, "p1")).get("id", "")
		landed[id] = int(landed.get(id, 0)) + 1
		Game.phase = Game.Phase.PLANNING
		Game.execute_round({"p1": TurnIntent.interact(NewsroomEvent.ACT_LEAVE).to_dict()})
		Game.begin_next_round()
	print("  ghé %d lần: %s" % [runs, landed])
	assert(landed.size() == 5, "Ghé đủ nhiều thì cả năm tình huống đều phải gặp lại")
	assert(int(landed.get("tuyen_dung", 0)) < runs / 2,
		"Bảng tuyển dụng không được chiếm quá nửa số lần ghé")
	for entry: Dictionary in NewsroomEvent.data().get("situations", []):
		assert(int(landed.get(entry["id"], 0)) > 0,
			"Tình huống %s phải còn quay lại chứ không mất hẳn" % entry["id"])

	print("\n=== TÒA SOẠN: BẢNG TUYỂN DỤNG CHỈ HIỆN VỚI NGƯỜI CÒN XIN VIỆC ĐƯỢC ===")
	var notice := {}
	for entry: Dictionary in NewsroomEvent.data().get("situations", []):
		if entry.get("recruit", false):
			notice = entry
	assert(not notice.is_empty(), "Phải có một tình huống là bảng tuyển dụng")
	var notice_id: String = notice.get("id", "")
	print("  chưa nghề: %s · đã có nghề: %s · từng làm rồi: %s" % [
		NewsroomEvent.can_apply(an),
		SituationFilter.is_open(NewsroomEvent.filter(binh), binh, notice_id),
		NewsroomEvent.can_apply(an)])
	assert(SituationFilter.is_open(NewsroomEvent.filter(an), an, notice_id),
		"Người chưa có việc phải thấy bảng tuyển dụng")
	binh.job = "teacher"
	assert(not SituationFilter.is_open(NewsroomEvent.filter(binh), binh, notice_id),
		"Người đang có việc thì thôi mời")
	binh.job = Player.NO_JOB
	binh.add_flag(NewsroomEvent.FORMER_FLAG)
	assert(not SituationFilter.is_open(NewsroomEvent.filter(binh), binh, notice_id),
		"Người từng làm nghề này rồi cũng thôi")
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
	# Bài phải kèm toạ độ thì mới bấm được — người bấm phải tự tới ô ấy rồi mới
	# biết bài đúng hay sai. Lấy đúng ô An đang đứng cho chắc là An đã khám phá.
	var hidden := TurnIntent.wait_turn()
	hidden.orders.append({"kind": Game.ORDER_POST, "post": Game.POST_LOG,
		"text": "Tôi nghe nói cầu Trà sắp đóng.", "where": true,
		"x": an.coord.x, "y": an.coord.y, "anon": true})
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

	print("\n=== BUBBLE: KHÔNG AI BẤM ĐƯỢC VÀO BÀI CỦA CHÍNH MÌNH ===")
	# Kể cả bài ẩn danh: bảng tin không biết ai viết, nhưng người viết thì tự nhớ.
	assert(binh.authored.has(secret["id"]), "Người viết phải tự nhớ bài của mình")
	assert(secret.get("author_id", "") == "", "Mà bảng tin thì vẫn không biết ai viết")
	an.discover(binh.coord)
	binh.discover(binh.coord)
	var selfie := Game.may_vote(binh, secret)
	print("  Bình bấm vào bài ẩn danh của chính mình -> %s | %s"
		% [selfie["ok"], selfie["reason"]])
	assert(not selfie["ok"], "Bài ẩn danh của chính mình cũng không bấm được")
	var cheat := TurnIntent.wait_turn()
	cheat.orders.append({"kind": Game.ORDER_LIKE, "id": secret["id"]})
	Game.phase = Game.Phase.PLANNING
	assert(not Game.validate("p2", cheat)["ok"],
		"Soát lượt cũng phải chặn, không chỉ giấu nút trên màn hình")

	print("\n=== BUBBLE: NHÀ TRUYỀN THÔNG KHÔNG ĐĂNG ẨN DANH ĐƯỢC ===")
	assert(NewsroomEvent.is_communicator(an), "An đang làm nhà truyền thông")
	var sneak := TurnIntent.wait_turn()
	sneak.orders.append({"kind": Game.ORDER_POST, "post": Game.POST_TILE,
		"x": an.coord.x, "y": an.coord.y, "anon": true})
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": sneak.to_dict()})
	var signed: Dictionary = Game.feed[0]
	print("  An bấm 'ẩn danh' -> bài ghi tên %s, author_id=%s"
		% [signed["author"], signed["author_id"]])
	assert(not signed.get("anonymous", true), "Nhà truyền thông thì bài luôn ký tên")
	assert(signed.get("author_id", "") == "p1", "Và luôn tìm được về người đăng")

	print("\n=== TÒA SOẠN: NHÀ TRUYỀN THÔNG QUAY LẠI THÌ CHỈ CÒN HAI LỐI ===")
	_teleport("p1", newsroom)
	# Người của tòa soạn quay về đây thì trang tình huống chỉ mở đúng hai nút.
	var page := NewsroomEvent.page(NewsroomEvent.PAGE_SITUATION, an,
		Game.event_rng(Game.NEWSROOM_PURPOSE, "p1"))
	var picks: Array = []
	for choice: Dictionary in page["choices"]:
		picks.append(choice["id"])
	var labels: Array = []
	for choice: Dictionary in page["choices"]:
		labels.append(choice["label"])
	print("  nhà truyền thông vào tòa soạn -> %s" % [labels])
	assert(picks.size() == 2, "Đang làm nghề thì chỉ còn hai lối")
	assert(picks[0] == NewsroomEvent.PICK_QUIT and picks[1] == NewsroomEvent.PICK_LEAVE,
		"Đúng hai lối ấy, theo đúng thứ tự")
	assert(labels[0] == "Xin thôi việc"
		and labels[1] == "Rời đi và tiếp tục làm việc",
		"Hai nút phải mang đúng chữ mà thiết kế đặt")
	# Người chưa từng làm ở đây thì không có gì để nghỉ.
	Game.phase = Game.Phase.PLANNING
	_teleport("p2", newsroom)
	assert(not Game.validate("p2", TurnIntent.interact(NewsroomEvent.ACT_QUIT))["ok"],
		"Người ngoài không xin thôi việc ở tòa soạn được")

	print("\n=== TÒA SOẠN: CHƯA ĐỦ %d LƯỢT THÌ TÒA SOẠN CHƯA CHO NGHỈ ===" \
		% NewsroomEvent.quit_after())
	# Thâm niên đếm bằng `Player.job_turns`, cộng một ở chỗ khép lượt cho mọi người
	# đang có nghề. Đặt thẳng con số để khỏi phải quay đủ mấy lượt.
	an.job_turns = NewsroomEvent.quit_after() - 1
	print("  làm %d/%d lượt -> xin nghỉ được: %s, còn thiếu %d lượt" % [
		NewsroomEvent.served_turns(an), NewsroomEvent.quit_after(),
		NewsroomEvent.may_quit(an), NewsroomEvent.quit_countdown(an)])
	assert(not NewsroomEvent.may_quit(an), "Thiếu một lượt là chưa cho nghỉ")
	assert(NewsroomEvent.quit_countdown(an) == 1)
	# Nút vẫn hiện, nhưng bấm vào thì trang xác nhận đổi thành lời từ chối.
	var early := NewsroomEvent.page(NewsroomEvent.PAGE_QUIT_CONFIRM, an, _seeded(1))
	print("  bấm [Xin thôi việc] -> %s" % early["title"])
	assert((early["choices"] as Array).size() == 1
		and (early["choices"] as Array)[0]["id"] == NewsroomEvent.PICK_NO,
		"Chưa đủ thâm niên thì trang ấy chỉ còn một lối quay lại")
	# Và luật phải tự đứng được ở Giai đoạn Thực thi, không chỉ nằm trên màn hình.
	Game.phase = Game.Phase.PLANNING
	var results2 := Game.execute_round({
		"p1": TurnIntent.interact(NewsroomEvent.ACT_QUIT).to_dict()})
	for result: Dictionary in results2:
		if result.get("action", "") == NewsroomEvent.ACT_QUIT:
			print("  ép gửi quyết định thôi việc -> %s | %s"
				% [result["success"], result["text"]])
			assert(not result["success"], "Chưa đủ thâm niên thì Thực thi cũng phải chặn")
	assert(NewsroomEvent.is_communicator(an), "Bị chặn thì vẫn còn nguyên cái nghề")

	print("\n=== TÒA SOẠN: NGHỈ VIỆC LÀ MẤT NGHỀ, MẤT KĨ NĂNG, VÀ KHÔNG QUAY LẠI ĐƯỢC ===")
	# Thêm một lượt nữa là đủ kì cam kết.
	an.job_turns = NewsroomEvent.quit_after()
	assert(NewsroomEvent.may_quit(an), "Đủ %d lượt thì xin nghỉ được" % NewsroomEvent.quit_after())
	Game.phase = Game.Phase.PLANNING
	assert(Game.validate("p1", TurnIntent.interact(NewsroomEvent.ACT_QUIT))["ok"],
		"Nhà truyền thông đủ thâm niên đứng ở tòa soạn thì xin thôi việc được")
	Game.execute_round({"p1": TurnIntent.interact(NewsroomEvent.ACT_QUIT).to_dict()})
	print("  sau khi nghỉ: nghề=%s lương=%d kĩ năng=%s nghề cũ=%s"
		% [an.job, an.salary, an.passives, an.former_job])
	assert(not an.has_job() and an.job == Player.NO_JOB, "Nghỉ rồi thì thôi làm nhà truyền thông")
	assert(not an.has_passive(Player.INFORMED), "Kĩ năng Người thạo tin đi theo nghề")
	assert(an.salary == 0 and an.former_job == NewsroomEvent.JOB)
	assert(not NewsroomEvent.is_public_job(an), "Nghỉ rồi thì nghề lại là chuyện riêng")
	assert(an.has_flag(NewsroomEvent.FORMER_FLAG) and not NewsroomEvent.can_apply(an),
		"Tòa soạn không nhận lại người đã trả thẻ")
	# Và cả bàn thôi nhìn thấy nghề của An.
	_teleport("p2", an.coord)
	var after: Array = Game.observe("p2")["people"]
	assert(not after.is_empty() and String((after[0] as Dictionary)["job_name"]).is_empty(),
		"Nghỉ rồi thì Bình không còn đọc được nghề của An")

	print("\n=== BUBBLE: ĐỘ TIN CẬY GHÌ LẠI LÚC ĐĂNG, VỀ SAU KHÔNG ĐỔI ===")
	Game.start_game([{"id": "p1", "name": "An"}, {"id": "p2", "name": "Bình"}], 20261210)
	var reader: Player = Game.players["p1"]
	var writer: Player = Game.players["p2"]
	writer.reputation = 70
	var here := writer.coord
	reader.discover(here)
	var told2 := TurnIntent.wait_turn()
	told2.orders.append({"kind": Game.ORDER_POST, "post": Game.POST_TILE,
		"x": here.x, "y": here.y, "anon": false})
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p2": told2.to_dict()})
	var article: Dictionary = Game.feed[0]
	print("  Bình uy tín 70 đăng bài -> độ tin cậy %d" % int(article["credibility"]))
	assert(int(article["credibility"]) == 70, "Bài phải mang đúng uy tín lúc đăng")
	writer.reputation = 40
	assert(int(article["credibility"]) == 70,
		"Uy tín tụt về sau thì bài cũ vẫn giữ nguyên độ tin cậy")
	print("  uy tín Bình tụt còn 40 -> bài cũ vẫn ghi %d" % int(article["credibility"]))

	print("\n=== BUBBLE: LIKE/DISLIKE CHỈ MỞ KHI ĐÃ TỚI Ô GHI TRONG BÀI ===")
	# Chưa tới ô ấy thì cả hai nút đều khoá.
	var stranger: Player = Player.create("p9", "Lạ", Player.NO_JOB, Vector2i(9, 9))
	var shut := Game.may_vote(stranger, article)
	print("  người chưa tới ô đó -> %s | %s" % [shut["ok"], shut["reason"]])
	assert(not shut["ok"], "Chưa khám phá ô trong bài thì chưa bấm được")
	stranger.discover(here)
	assert(Game.may_vote(stranger, article)["ok"], "Tới rồi thì mở nút")
	# Bài không kèm toạ độ thì chẳng có ô nào để đòi người đọc phải tới: cứ bấm.
	var placeless := {"id": "x", "author_id": "p2", "coord": null,
		"likes": [], "dislikes": []}
	var open_post := Game.may_vote(stranger, placeless)
	print("  bài không kèm toạ độ -> %s | %s" % [open_post["ok"], open_post["reason"]])
	assert(open_post["ok"], "Bài không kèm toạ độ thì vẫn bấm được")
	# Nhưng bài của chính mình và bài đã bấm rồi thì vẫn khoá như thường.
	assert(not Game.may_vote(stranger,
		{"id": "x", "author_id": "p9", "coord": null, "likes": [], "dislikes": []})["ok"],
		"Bài không toạ độ của chính mình thì vẫn thôi")
	assert(not Game.may_vote(stranger,
		{"id": "x", "author_id": "p2", "coord": null, "likes": ["p9"], "dislikes": []})["ok"],
		"Bấm rồi thì không bấm lại")
	# Bài của chính mình thì không bấm.
	assert(not Game.may_vote(writer, article)["ok"], "Bài của chính mình thì thôi")

	var lifted := writer.reputation
	var cheer := TurnIntent.wait_turn()
	cheer.orders.append({"kind": Game.ORDER_LIKE, "id": article["id"]})
	Game.phase = Game.Phase.PLANNING
	assert(Game.validate("p1", cheer)["ok"], "An đã tới ô ấy nên bấm được")
	Game.execute_round({"p1": cheer.to_dict()})
	print("  An tán thành: uy tín Bình %d -> %d, bài có %d tán thành"
		% [lifted, writer.reputation, (article["likes"] as Array).size()])
	assert(writer.reputation == lifted + Game.LIKE_WEIGHT, "Tán thành cộng %d uy tín"
		% Game.LIKE_WEIGHT)
	assert((article["likes"] as Array).has("p1"))

	print("\n=== BUBBLE: MỘT BÀI CHỈ BẤM ĐÚNG MỘT TRONG HAI NÚT ===")
	Game.phase = Game.Phase.PLANNING
	var flip := TurnIntent.wait_turn()
	flip.orders.append({"kind": Game.ORDER_DISLIKE, "id": article["id"]})
	var refused := Game.validate("p1", flip)
	print("  tán thành rồi lại phản đối -> %s | %s" % [refused["ok"], refused["reason"]])
	assert(not refused["ok"], "Đã tán thành thì không phản đối bài ấy nữa")
	var twice := TurnIntent.wait_turn()
	twice.orders.append({"kind": Game.ORDER_LIKE, "id": article["id"]})
	assert(not Game.validate("p1", twice)["ok"], "Cũng không tán thành lần thứ hai")
	# Bấm cả hai trong CÙNG một lượt cũng không xong.
	var both := TurnIntent.wait_turn()
	both.orders.append({"kind": Game.ORDER_LIKE, "id": article["id"]})
	both.orders.append({"kind": Game.ORDER_DISLIKE, "id": article["id"]})
	assert(not Game.validate("p2", both)["ok"], "Bấm cả hai nút trong một lượt thì hỏng")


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
func _check_rent_house() -> void:
	print("\n=== NHÀ TRỌ: NĂM TÌNH HUỐNG, GẶP RỒI THÌ THÔI ===")
	Game.start_game([{"id": "p1", "name": "An"}, {"id": "p2", "name": "Bình"}], 20260901, 15)
	var an: Player = Game.players["p1"]
	var binh: Player = Game.players["p2"]
	var nha_tro := Game.board.coord_of_building(RentHouseEvent.BUILDING_ID)
	_teleport("p1", nha_tro)
	assert(RentHouseEvent.data().get("situations", []).size() == 5,
		"Nhà trọ có 5 tình huống đời thường")

	var seen := {}
	for i in 5:
		var picked := RentHouseEvent.situation(an, Game.event_rng(Game.RENT_PURPOSE, "p1"))
		print("  lượt %d gặp: %s" % [Game.round_number, picked["title"]])
		assert(not seen.has(picked["id"]), "Tình huống %s hiện lại lần nữa" % picked["id"])
		seen[picked["id"]] = true
		Game.phase = Game.Phase.PLANNING
		Game.execute_round({"p1": TurnIntent.interact(RentHouseEvent.ACT_LEAVE).to_dict()})
		Game.begin_next_round()

	print("\n=== NHÀ TRỌ: NÚT THUÊ PHÒNG LUÔN MỞ, GẶP TÌNH HUỐNG NÀO CŨNG VẬY ===")
	for entry: Dictionary in RentHouseEvent.data().get("situations", []):
		assert(String(entry.get("needs", "")).is_empty(),
			"Tình huống %s không được khoá nút thuê phòng" % entry.get("id", ""))
	var terms := RentHouseEvent.page(RentHouseEvent.PAGE_SITUATION, an,
		Game.event_rng(Game.RENT_PURPOSE, "p1"))
	var offered: Array = []
	for choice: Dictionary in terms["choices"]:
		offered.append(choice["id"])
	print("  tình huống nào cũng dẫn tới: %s" % str(offered))
	assert(offered.has(RentHouseEvent.PICK_TERMS), "Chưa thuê thì phải có nút thuê phòng")

	print("\n=== NHÀ TRỌ: TIỀN THUÊ = SỐ LƯỢT × GIÁ MỘT LƯỢT ===")
	for turns: int in RentHouseEvent.options():
		print("  %d lượt -> %d $" % [turns, RentHouseEvent.bill(turns)])
		assert(RentHouseEvent.bill(turns) == turns * RentHouseEvent.fee_per_turn())
	assert(RentHouseEvent.fee_per_turn() == 5, "Thiết kế ghi 5 $ một lượt trú")

	print("\n=== NHÀ TRỌ: TRẢ TIỀN LÀ VÀO PHÒNG, VÀ BIẾN MẤT KHỎI BÀN Ô ===")
	an.money = 100
	_teleport("p2", nha_tro)
	var purse := an.money
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": TurnIntent.interact(RentHouseEvent.ACT_RENT, 3).to_dict()})
	print("  thuê 3 lượt: trừ %d $ (còn %d $), còn %d lượt thuê"
		% [purse - an.money, an.money, RentHouseEvent.turns_left(an)])
	assert(an.money == purse - RentHouseEvent.bill(3), "Tiền thuê trừ ngay khi xác nhận")
	assert(RentHouseEvent.is_sheltered(an), "Trả tiền xong là đang trú trong phòng")
	assert(not Game.board.tile_at(nha_tro).occupants.has("p1"),
		"Người đang trú phải được nhấc khỏi bàn ô")
	# Bình đứng ngay tại sân nhà trọ mà vẫn không thấy An.
	var binh_sees: Array = Game.observe("p2")["people"]
	print("  Bình đứng cùng ô, nhìn thấy %d người" % binh_sees.size())
	assert(binh_sees.is_empty(), "Người ngoài không được thấy người đang trú")
	# Còn An thì vẫn thấy Bình bước vào — đúng ví dụ trong tài liệu thiết kế.
	var an_sees: Array = Game.observe("p1")["people"]
	assert(an_sees.size() == 1 and an_sees[0]["id"] == "p2",
		"Người đang trú vẫn nhìn thấy người chưa thuê phòng ở ngoài sân")

	print("\n=== NHÀ TRỌ: HAI NGƯỜI CÙNG TRÚ THÌ KHÔNG THẤY NHAU ===")
	binh.money = 100
	Game.begin_next_round()
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p2": TurnIntent.interact(RentHouseEvent.ACT_RENT, 2).to_dict()})
	assert(RentHouseEvent.is_sheltered(binh), "Bình cũng vào được phòng của mình")
	print("  An thấy %d người, Bình thấy %d người"
		% [(Game.observe("p1")["people"] as Array).size(),
			(Game.observe("p2")["people"] as Array).size()])
	assert((Game.observe("p1")["people"] as Array).is_empty()
		and (Game.observe("p2")["people"] as Array).is_empty(),
		"Mỗi người trú có một trạng thái riêng, không ai thấy ai")

	print("\n=== NHÀ TRỌ: CỬA SỔ NHÌN RA 5×5, NHƯNG LÀ NHÌN NHỜ ===")
	var area := RentHouseEvent.vision_tiles(Game.board, nha_tro)
	print("  vùng nhìn: %d ô (cạnh %d)" % [area.size(), RentHouseEvent.vision()])
	assert(area.size() == 25, "Vùng quan sát phải là hình vuông 25 ô")
	assert(area.has(nha_tro), "Nhà trọ nằm ở ô trung tâm của vùng")
	# Một ô trong vùng mà An đã tự đặt chân tới từ trước: chỗ này là của An.
	var mine := Game.board.wrapped(nha_tro + Vector2i(1, 0))
	an.discover(mine)
	var borrowed := 0
	for at: Vector2i in area:
		if an.glimpsed.has(at):
			borrowed += 1
	print("  An nhìn nhờ %d ô, tự đi tới %d ô trong vùng"
		% [borrowed, area.size() - borrowed])
	assert(borrowed > 0, "Người đang trú phải nhìn thấy vùng quanh nhà")
	assert(not an.glimpsed.has(mine) and an.has_discovered(mine),
		"Ô đã tự đặt chân tới không nằm trong chỗ nhìn nhờ")
	for at: Vector2i in area:
		assert(an.has_discovered(at), "Cả vùng 5×5 phải hiện ra trên bản đồ của An")

	# Bàn ô đọc vùng ấy từ `observe()` chứ không đọc thẳng bản đồ, nên soát luôn
	# cả đường dữ liệu đi từ đó sang chỗ vẽ.
	var view := BoardView.new()
	add_child(view)
	view.setup(Game.board, an)
	view.watch_area = Game.observe("p1")["watch_area"]
	print("  bàn ô nhận %d ô để vẽ viền vùng quan sát" % view.watch_area.size())
	assert(view.watch_area.size() == 25, "Bàn ô phải nhận đủ vùng 5×5")
	for at: Vector2i in area:
		assert(view.is_revealed(at), "Bàn ô phải mở cả những ô mới chỉ nhìn nhờ")

	print("\n=== NHÀ TRỌ: ĐI VẮNG THÌ MẤT QUYỀN TRÚ, VỀ THÌ KHÔNG TRẢ TIỀN LẠI ===")
	# Hợp đồng cũ đang chạy dở, thuê lại một hợp đồng đủ dài cho phần này.
	RentHouseEvent.expire(an)
	_teleport("p1", nha_tro)
	an.money = 200
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": TurnIntent.interact(RentHouseEvent.ACT_RENT, 5).to_dict()})
	var kept := an.money
	var away := Game.board.wrapped(nha_tro + Vector2i(1, 0))
	Game.begin_next_round()
	# Đọc số lượt còn lại SAU khi lượt đã khép: đồng hồ hợp đồng chạy ở đó, nên
	# lấy mốc trước đó thì phép so bên dưới đo nhầm sang chính nhịp đếm ấy.
	var left_before := RentHouseEvent.turns_left(an)
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": TurnIntent.move_along([away]).to_dict()})
	print("  bước ra ô %s: đang trú=%s, hợp đồng còn %d lượt"
		% [away, RentHouseEvent.is_sheltered(an), RentHouseEvent.turns_left(an)])
	assert(not RentHouseEvent.is_sheltered(an), "Rời ô là ra khỏi phòng")
	assert(RentHouseEvent.has_contract(an), "Hợp đồng vẫn còn hiệu lực khi đi vắng")
	assert(Game.board.tile_at(away).occupants.has("p1"),
		"Ra khỏi phòng rồi thì lại đứng trên bàn ô như mọi người")
	assert(RentHouseEvent.turns_left(an) == left_before,
		"Đồng hồ hợp đồng chỉ chạy ở chỗ khép lượt")

	Game.begin_next_round()
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": TurnIntent.move_along([nha_tro]).to_dict()})
	Game.begin_next_round()
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": TurnIntent.interact(RentHouseEvent.ACT_STAY).to_dict()})
	print("  về phòng: ví %d -> %d $, đang trú=%s"
		% [kept, an.money, RentHouseEvent.is_sheltered(an)])
	assert(an.money == kept, "Quay lại phòng đang thuê thì không mất thêm đồng nào")
	assert(RentHouseEvent.is_sheltered(an), "Vào lại được phòng của mình")

	print("\n=== NHÀ TRỌ: TRÚ THÌ KHÔNG ĐÓI KHÁT THÊM, VÀ ĐIỆN THOẠI ĐƯỢC SẠC ===")
	an.set_thirst(30)
	an.set_hunger(40)
	an.phone.battery = 50
	var hunger := an.hunger
	var thirst := an.thirst
	Game.begin_next_round()
	print("  đói %d -> %d, khát %d -> %d, pin 50 -> %d%%"
		% [hunger, an.hunger, thirst, an.thirst, an.phone.battery])
	assert(an.hunger == hunger and an.thirst == thirst,
		"Ở trong phòng thì hai thanh đứng yên")
	assert(an.phone.battery == 50 + RentHouseEvent.battery_gain(),
		"Một lượt trú sạc thêm %d%% chứ không hao" % RentHouseEvent.battery_gain())

	print("\n=== NHÀ TRỌ: HẾT LƯỢT THUÊ THÌ VÙNG NHÌN NHỜ TỐI TRỞ LẠI ===")
	var glimpses := an.glimpsed.size()
	var owned := an.discovered.size()
	# Cho hợp đồng chạy tới hết.
	while RentHouseEvent.has_contract(an):
		Game.phase = Game.Phase.PLANNING
		Game.execute_round({"p1": TurnIntent.wait_turn().to_dict()})
		Game.begin_next_round()
	print("  hết hợp đồng: %d ô nhìn nhờ tối lại, %d ô của mình còn nguyên"
		% [glimpses, an.discovered.size()])
	assert(glimpses > 0, "Trước khi hết hạn phải đang có chỗ nhìn nhờ")
	assert(an.glimpsed.is_empty(), "Hết lượt thuê là trả lại toàn bộ chỗ nhìn nhờ")
	assert(an.discovered.size() == owned,
		"Ô đã tự đặt chân tới thì hết hợp đồng vẫn giữ nguyên")
	assert(not RentHouseEvent.is_sheltered(an) and not RentHouseEvent.has_contract(an))
	assert(Game.board.tile_at(an.coord).occupants.has("p1"),
		"Hết hạn thì quân cờ được đặt lại lên bàn ô")
	assert(Game.round_notices.has("p1"), "Hết hợp đồng phải có lời báo đầu lượt")
	view.watch_area = Game.observe("p1")["watch_area"]
	assert(view.watch_area.is_empty(), "Hết hợp đồng thì bàn ô thôi vẽ vùng quan sát")
	for at: Vector2i in area:
		if not an.discovered.has(at):
			assert(not view.is_revealed(at), "Ô nhìn nhờ phải tối lại trên bàn ô")
	view.queue_free()

	print("\n=== NHÀ TRỌ: KHÔNG ĐỦ TIỀN THÌ KHÔNG VÀO SỔ ===")
	an.money = RentHouseEvent.bill(5) - 1
	var short := an.money
	Game.phase = Game.Phase.PLANNING
	var results := Game.execute_round({
		"p1": TurnIntent.interact(RentHouseEvent.ACT_RENT, 5).to_dict()})
	for result: Dictionary in results:
		if result.get("kind", "") == "rent":
			print("  %s" % result["text"])
			assert(not result["success"], "Thiếu tiền thì hợp đồng không được lập")
	assert(an.money == short and not RentHouseEvent.has_contract(an),
		"Thuê hụt thì không trừ đồng nào")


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
	print("  sau lượt đặt: ví %d $, trong túi %d món" % [an.money, an.item_count()])
	assert(an.money == wallet - int(goods["price"]), "Tiền hàng phải trừ đúng giá")
	assert(an.item_count() == 0, "Đặt xong hàng chưa về ngay, còn phải chạy hai lượt")
	# Hai lượt sau shipper mới tới nơi.
	for i in 2:
		Game.begin_next_round()
		Game.phase = Game.Phase.PLANNING
		Game.execute_round({"p1": TurnIntent.wait_turn().to_dict()})
	Game.begin_next_round()
	print("  hai lượt sau: trong túi %d món" % an.item_count())
	assert(an.item_count() == 1, "Hai lượt sau thì hàng phải nằm trong túi")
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
	assert(an.item_count() == 0,
		"Bị từ chối thì không món nào bị lấy đi — mà lúc này túi vốn đã rỗng, "
		+ "vì món vừa đặt còn đang trên đường")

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

	print("\n=== HÀNG TRÁI TIM: VƠI THEO CÙNG MỘT NHỊP ===")
	an.lose_life(50)
	bars.refresh()
	assert(is_equal_approx(bars._shown_life, float(Player.LIFE_MAX)),
		"Trái tim cũng không được vơi cái rụp")
	for i in 40:
		bars._process(0.05)
	print("  mất 50%%♥: hàng tim dừng ở %.1f, đúng mức thật %d"
		% [bars._shown_life, an.life])
	assert(is_equal_approx(bars._shown_life, float(an.life)))
	bars.queue_free()

	print("\n=== TRÁI TIM VẼ RA MỘT HÌNH KHÉP KÍN ===")
	var heart := Glyph.heart_points()
	print("  %d điểm, điểm đầu %.2v" % [heart.size(), heart[0]])
	assert(heart.size() == Glyph.HEART_STEPS)
	for point: Vector2 in heart:
		assert(point.x >= 0.0 and point.x <= 1.0 and point.y >= 0.0 and point.y <= 1.0,
			"Hình trái tim phải nằm gọn trong ô vuông đơn vị, lỡ ra là méo khung")

	# Trái tim vơi dở được vẽ bằng cách cắt chính hình ấy theo chiều ngang, nên
	# phép cắt phải ra được hình — cắt hụt thì trên màn hình trái tim biến mất.
	var shape: PackedVector2Array = []
	for point: Vector2 in heart:
		shape.append(point * 100.0)
	for fill: float in [0.25, 0.5, 0.75]:
		var pieces := Geometry2D.intersect_polygons(shape, PackedVector2Array([
			Vector2.ZERO, Vector2(100.0 * fill, 0.0),
			Vector2(100.0 * fill, 100.0), Vector2(0.0, 100.0)]))
		var area := 0.0
		for piece: PackedVector2Array in pieces:
			area += absf(_polygon_area(piece))
		print("  cắt còn %d%%: %d mảnh, %.0f%% diện tích trái tim"
			% [int(fill * 100.0), pieces.size(), area / absf(_polygon_area(shape)) * 100.0])
		assert(not pieces.is_empty() and area > 0.0,
			"Cắt trái tim còn %.2f mà không ra hình nào" % fill)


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


## COS: toạ độ trong bài đăng, hai đường lây, và đường gỡ ở Trung tâm An toàn Mạng.
##
## Phần tiền của COS đã được soi ở màn quán ăn và ở ứng dụng Ngon Go; chỗ này lo
## nốt những mảnh còn lại.
func _check_cos() -> void:
	Game.start_game([{"id": "p1", "name": "An"}, {"id": "p2", "name": "Bình"}], 20260811, 15)
	var an: Player = Game.players["p1"]
	var binh: Player = Game.players["p2"]
	Readout.clear()

	print("\n=== COS: HAI NGƯỜI ĐỌC MỘT BÀI, RA HAI TOẠ ĐỘ ===")
	# An đăng một bài kể về ô mình đang đứng. Dữ liệu gốc của bài là toạ độ thật,
	# và nó không bao giờ đổi — kể cả khi máy Bình đọc ra một ô khác.
	var here := an.coord
	var tell := TurnIntent.wait_turn()
	tell.orders.append({"kind": Game.ORDER_POST, "id": "", "post": Game.POST_TILE,
		"x": here.x, "y": here.y, "anon": false})
	Game.execute_round({"p1": tell.to_dict()})
	assert(not Game.feed.is_empty(), "Bài phải lên bảng tin")
	var post: Dictionary = Game.feed[0]
	assert(post["coord"] == here, "Dữ liệu gốc của bài phải là toạ độ thật")

	Cos.infect(binh, Game.round_number)
	# Đi qua nhiều lượt để chắc chắn gặp cả lần bị chặn lẫn lần không.
	var was_round := Game.round_number
	var binh_reads := {}
	var an_reads := {}
	for r in 20:
		Game.round_number = was_round + r
		binh_reads[Cos.coord_seen(binh, Cos.post_key(post["id"]), post["coord"])] = true
		an_reads[Cos.coord_seen(an, Cos.post_key(post["id"]), post["coord"])] = true
	Game.round_number = was_round
	print("  bài %s ở %s: máy An đọc ra %d ô, máy Bình đọc ra %d ô"
		% [post["id"], here, an_reads.size(), binh_reads.size()])
	assert(an_reads.size() == 1 and an_reads.has(here),
		"Máy sạch thì lượt nào cũng đọc ra đúng toạ độ thật")
	assert(binh_reads.size() > 1, "Máy nhiễm phải có lượt đọc ra ô khác")
	assert(binh_reads.has(here), "Và cũng phải có lượt COS không chặn, đọc ra ô thật")
	for at: Vector2i in binh_reads:
		assert(Game.board.in_bounds(at), "Toạ độ giả vẫn phải là một ô có thật")
	assert(post["coord"] == here, "Đọc bao nhiêu lần thì dữ liệu gốc vẫn nguyên")

	print("\n=== COS: BẤM NHẦM ĐƯỜNG DẪN TRONG THƯ ===")
	# Đường dẫn độc hay sạch bốc theo MÃ THƯ, không theo người đọc: hai người chơi
	# so thư với nhau là ra, và đó là chỗ bấu víu duy nhất khi chưa đi soi.
	assert(Cos.link_is_hostile("thu_x") == Cos.link_is_hostile("thu_x"),
		"Cùng một lá thư thì lần nào hỏi cũng ra một câu trả lời")
	var hostile_id := ""
	var safe_id := ""
	for i in 40:
		var probe := "thu%d" % i
		if Cos.link_is_hostile(probe):
			hostile_id = probe
		else:
			safe_id = probe
	assert(not hostile_id.is_empty() and not safe_id.is_empty(),
		"Phải có cả thư độc lẫn thư sạch, không thì bấm link chẳng còn là lựa chọn")

	Cos.cleanse(an)
	an.mail.append({"id": hostile_id, "subject": "Thư độc", "link": "a.b/c",
		"link_opened": false, "link_checked": false, "state": Inbox.STATE_NEW,
		"kind": Inbox.KIND_SYSTEM, "reward": {}, "goal": {}})
	assert(not Cos.infected(an), "Trước khi bấm thì máy còn sạch")
	var click := TurnIntent.wait_turn()
	click.orders.append({"kind": Game.ORDER_LINK, "id": hostile_id})
	Game.phase = Game.Phase.PLANNING
	var opened := Game.execute_round({"p1": click.to_dict()})
	var told := ""
	for result: Dictionary in opened:
		if result.get("order", "") == Game.ORDER_LINK:
			told = result.get("text", "")
	print("  bấm xong máy báo: \"%s\"" % told)
	assert(Cos.infected(an), "Bấm phải đường dẫn độc thì dính COS")
	assert(not told.is_empty() and not told.contains("COS"),
		"Lời báo không được hé ra một chữ nào về COS")
	assert(not Game.observe("p1").has("cos"),
		"Bảng thông tin không được lộ tình trạng nhiễm")
	var twice := TurnIntent.wait_turn()
	twice.orders.append({"kind": Game.ORDER_LINK, "id": hostile_id})
	assert(not Game.check_orders(an, twice)["ok"], "Một đường dẫn chỉ mở được một lần")

	print("\n=== COS: TỰ ĐI TÌM MÁY MỚI MỖI LƯỢT ===")
	# Đường lây không cần ai ra tay. Bốc theo hạt giống ván nên mọi máy gieo trúng
	# đúng những người ấy, và người vừa dính không nhận được lời báo nào.
	Game.start_game([{"id": "p1", "name": "An"}, {"id": "p2", "name": "Bình"}], 20260812, 15)
	Cos.seeding_on = true
	var caught_at := 0
	for r in 200:
		Game.phase = Game.Phase.PLANNING
		Game.execute_round({})
		Game.begin_next_round()
		if Cos.infected(Game.players["p1"]):
			caught_at = Game.round_number
			break
	Cos.seeding_on = false
	print("  gieo %.0f %%/lượt -> An dính COS ở lượt %d"
		% [Cos.SEED_CHANCE * 100.0, caught_at])
	assert(caught_at > 0, "Chạy đủ lâu thì COS phải tự gieo trúng ai đó")
	assert(not Game.observe("p1").has("cos") and not Game.observe("p1").has("cos_since"),
		"Bảng thông tin không được lộ tình trạng nhiễm")
	# Gieo lại từ đầu với cùng hạt giống phải trúng đúng lượt ấy — nếu không thì
	# hai máy trong một ván sẽ nhiễm lệch nhau và lockstep vỡ.
	Game.start_game([{"id": "p1", "name": "An"}, {"id": "p2", "name": "Bình"}], 20260812, 15)
	Cos.seeding_on = true
	var replay_at := 0
	for r in 200:
		Game.phase = Game.Phase.PLANNING
		Game.execute_round({})
		Game.begin_next_round()
		if Cos.infected(Game.players["p1"]):
			replay_at = Game.round_number
			break
	Cos.seeding_on = false
	print("  dựng lại cùng hạt giống -> dính ở lượt %d" % replay_at)
	assert(replay_at == caught_at, "Cùng hạt giống thì mọi máy phải gieo trúng cùng một lượt")

	var an2: Player = Game.players["p1"]
	print("\n=== COS: TRUNG TÂM AN TOÀN MẠNG NÓI THẬT, VÀ GỠ ĐƯỢC ===")
	an = an2
	an.money = 1000
	# Chưa đi rà thì phòng kỹ thuật không nhận máy — cái nút gỡ mà tự sáng lên là
	# nó tố cáo máy đang nhiễm, mà người bị nhiễm thì không được báo gì cả.
	assert(not CyberEvent.has_report(an), "Chưa rà thì chưa có phiếu")
	var locked := CyberEvent.resolve_clean(an)
	assert(not locked["ok"] and Cos.infected(an), "Chưa có phiếu thì chưa gỡ được")
	var found := CyberEvent.resolve_check(an, Game.round_number)
	print("  rà máy nhiễm -> tìm thấy=%s, phiếu=%s"
		% [found["found"], CyberEvent.has_report(an)])
	assert(found["found"] and CyberEvent.has_report(an),
		"Máy nhiễm thì trung tâm phải nói thật là có")
	var purse := an.money
	var cleaned := CyberEvent.resolve_clean(an)
	print("  gỡ COS -> %s, ví %d -> %d $" % [cleaned["ok"], purse, an.money])
	assert(cleaned["ok"] and not Cos.infected(an), "Gỡ xong thì máy phải sạch")
	assert(an.money == purse - CyberEvent.clean_fee(), "Gỡ xong thì trừ đúng phí")
	assert(not CyberEvent.has_report(an),
		"Phiếu phải hết giá trị cùng lúc với con COS nó nói về")
	# Và máy sạch thì trung tâm cũng nói thật đúng như vậy.
	var clean_check := CyberEvent.resolve_check(an, Game.round_number)
	assert(not clean_check["found"], "Máy sạch thì trung tâm phải nói là sạch")
	assert(not CyberEvent.has_report(an), "Rà máy sạch thì không sinh ra phiếu nào")
	Readout.clear()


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

	print("\n=== BUBBLE: MỖI LƯỢT TỐI ĐA %d BÀI ===" % Game.POST_LIMIT)
	# Đủ hạn thì thôi, và bài kể về một Ô với bài chép từ nhật ký đếm chung một sổ:
	# không ai lấp kín bảng tin của cả bàn trong đúng một lượt được.
	Game.phase = Game.Phase.PLANNING
	var spam := TurnIntent.wait_turn()
	for i in Game.POST_LIMIT:
		spam.orders.append({"kind": Game.ORDER_POST, "post": Game.POST_TILE,
			"x": here.x, "y": here.y, "anon": false})
	assert(Game.validate("p1", spam)["ok"], "Đăng đúng hạn thì phải qua")
	spam.orders.append({"kind": Game.ORDER_POST, "post": Game.POST_LOG,
		"text": "Bài thứ ba.", "where": false, "anon": false})
	var over := Game.validate("p1", spam)
	print("  đăng %d bài trong một lượt -> %s | %s"
		% [spam.orders.size(), over["ok"], over["reason"]])
	assert(not over["ok"], "Quá hạn thì phải bị chặn ngay lúc bấm")
	var was := Game.feed.size()
	Game.execute_round({"p1": spam.to_dict()})
	print("  bảng tin: %d bài -> %d bài" % [was, Game.feed.size()])
	assert(Game.feed.size() == was, "Đơn quá hạn thì không bài nào lọt lên bảng tin")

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
	print("  điều kiện: %s · thưởng %s · %s" % [Inbox.goal_text(an, quest),
		Inbox.reward_text(an, quest), Inbox.deadline_text(an, quest, Game.round_number)])
	assert(not Inbox.goal_text(an, quest).is_empty(), "Nhiệm vụ nào cũng phải nói rõ điều kiện")
	assert(not Inbox.reward_text(an, quest).is_empty(), "Nhiệm vụ nào cũng phải có phần thưởng")

	print("\n=== BẢNG NHIỆM VỤ: VIỆC GỬI QUA HỘP THƯ THÌ CHỈ HỘP THƯ MỚI TRẢ LỜI ĐƯỢC ===")
	# Bỏ cơ chế xác nhận trùng: việc do một lá thư nhờ tới (nguồn NPC) không được
	# nhận/bỏ qua qua nút của bảng nữa, dù bảng vẫn phải hiện thẻ của nó ngay từ
	# lúc thư tới — thẻ đã có sẵn từ Missions.create() ở _post_mission().
	var npc_job := Inbox.mission_of(an, quest)
	assert(npc_job != null and npc_job.source == Mission.SRC_NPC,
		"Việc do thư nhờ tới phải mang nguồn NPC")
	assert(Missions.all(an).has(npc_job), "Thư vừa tới thì thẻ việc phải có ngay trên bảng")
	var blocked := Game.check_mission_act(an, npc_job.id, Game.MISSION_ACCEPT)
	print("  bấm Nhận trên bảng cho việc gửi qua thư -> %s | %s" % [blocked["ok"], blocked["reason"]])
	assert(not blocked["ok"], "Bảng không được nhận hộ việc mà hộp thư đang giữ")
	var npc_buttons := MissionBoard.new()._buttons(npc_job)
	print("  nút bảng hiện cho việc này: %s" % [npc_buttons.map(func(b: Button) -> String: return b.text)])
	assert(npc_buttons.size() == 2 and npc_buttons[0].disabled,
		"Bảng phải thay Nhận/Bỏ qua bằng một dòng chỉ để đọc, chỉ chừa lại nút chia sẻ")
	assert(npc_buttons[0].text.contains("hộp thư"), "Dòng thay thế phải nói rõ đi trả lời ở đâu")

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
	print("  sau lượt: %s · %s" % [quest["state"], Inbox.deadline_text(an, quest, Game.round_number)])
	assert(quest["state"] == Inbox.STATE_ACCEPTED, "Cuối lượt thư mới thật sự được trả lời")
	assert(Inbox.active_quests(an).size() == 1, "Việc đã nhận phải nằm trong danh sách đang làm")
	assert(npc_job.status == Mission.Status.ACTIVE,
		"Nhận qua hộp thư thì đúng cái thẻ đang nằm trên bảng phải chuyển sang đang làm")
	var active_buttons := MissionBoard.new()._buttons(npc_job)
	assert(active_buttons.size() == 1 and active_buttons[0].text == tr("Chia sẻ lên BUBBLE"),
		"Việc đang làm thì bảng chỉ còn nút chia sẻ, không còn gì để trả lời")

	print("\n=== INBOX: LÀM XONG MỚI CÓ THƯỞNG, VÀ PHẢI TỰ ĐI NHẬN ===")
	# Ép cho việc xong ngay, dù đó là việc gì: điều kiện của từng kiểu nhiệm vụ đã
	# được luật riêng của nó lo, ở đây chỉ soát khâu trả công.
	var job := Inbox.mission_of(an, quest)
	Missions.set_progress(an, job.id, job.target)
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


## Ba nhiệm vụ mẫu, mỗi cái soi một góc khác của bảng: một việc đếm nhiều lần có
## cả thưởng lẫn phạt, một việc chỉ làm một lần, và một việc trả công bằng hai
## thứ cùng lúc.
##
## Chúng được dựng ở đây chứ không nằm trong tệp dữ liệu của ván: đây là việc để
## soi hệ thống, không phải nội dung để chơi.
func _mock_missions() -> Array[Dictionary]:
	return [
		{
			"title": "Hoàn thành đơn hàng",
			"description": "Hoàn thành 3 đơn hàng trước khi hết thời hạn.",
			"source": Mission.SRC_JOB, "source_id": "restaurant_staff",
			"kind": Mission.KIND_JOB, "event": Missions.EV_ORDER,
			"target": 3, "duration": 5,
			"reward": {"money": 200}, "penalty": {"money": 100},
		},
		{
			"title": "Đăng tin nóng",
			"description": "Đăng một bản tin về sự kiện vừa xảy ra.",
			"source": Mission.SRC_JOB, "source_id": "newsroom",
			"kind": Mission.KIND_ACTION, "event": Missions.EV_POST,
			"target": 1, "duration": 4,
			"reward": {"money": 150},
		},
		{
			"title": "Giúp đỡ người gặp nạn",
			"description": "Thực hiện hành động giúp đỡ người gặp nạn.",
			"source": Mission.SRC_EVENT, "source_id": "accident",
			"kind": Mission.KIND_ACTION, "event": Missions.EV_ACTION, "tag": "help_victim",
			"target": 1, "duration": 3,
			"reward": {"money": 100, "reputation": 5},
		},
	]


## Tiền tự vào ví khi một lượt vừa mở: trợ cấp của người chưa có việc, hoặc
## lương của người đang đi làm. Gọi ngay sau `_idle_round()` để trừ khoản này ra
## khi soi xem hình phạt đã lấy đi bao nhiêu.
func _income_at(actor: Player) -> int:
	if actor.has_job():
		return Game.wage_of(actor)
	return Player.SUBSIDY if Game.is_subsidy_round(Game.round_number) else 0


## Chạy hết một lượt mà không ai làm gì, để đồng hồ của bảng nhiệm vụ nhích một
## nấc.
func _idle_round(ids: Array) -> void:
	var intents := {}
	for id: String in ids:
		intents[id] = TurnIntent.wait_turn().to_dict()
	Game.phase = Game.Phase.PLANNING
	Game.execute_round(intents)
	Game.begin_next_round()


## Gom mọi dòng chữ đang hiện trên một tấm bảng lại thành một chuỗi, để soi xem
## giao diện có đang kể đúng trạng thái ván không.
func _board_text(node: Node) -> String:
	var parts: PackedStringArray = []
	if node is Label:
		parts.append((node as Label).text)
	elif node is Button:
		parts.append((node as Button).text)
	for child in node.get_children():
		parts.append(_board_text(child))
	return " | ".join(parts)


func _check_missions() -> void:
	print("\n=== BẢNG NHIỆM VỤ: GIAO VIỆC, NHẬN VIỆC, VÀ MỖI NGƯỜI MỘT BẢNG ===")
	Game.start_game([{"id": "p1", "name": "An"}, {"id": "p2", "name": "Bình"}], 20260901, 15)
	var an: Player = Game.players["p1"]
	var binh: Player = Game.players["p2"]
	var mocks := _mock_missions()

	assert(Missions.all(an).is_empty(), "Đầu ván bảng nhiệm vụ phải trống")

	# 1 & 2: tạo được nhiệm vụ, và nhiệm vụ biết nó của ai.
	var orders := Game.give_mission("p1", mocks[0])
	assert(orders != null, "Không tạo nổi nhiệm vụ mẫu")
	print("  giao cho An: %s (%s · %s)" % [orders.title, Missions.goal_text(orders),
		Missions.status_text(orders)])
	assert(orders.player_id == "p1", "Nhiệm vụ phải nhớ nó thuộc về ai")
	assert(orders.status == Mission.Status.AVAILABLE, "Việc mới giao thì còn chờ được nhận")
	assert(Missions.all(binh).is_empty(), "Việc của An không được nằm trên bảng của Bình")

	# Mã trùng thì không được đặt lên bảng lần nữa. Lời cảnh báo ngay dưới đây là
	# cố ý: đây chính là chỗ đang soi.
	print("  (thử đặt một việc trùng mã — lời cảnh báo dưới đây là cố ý)")
	var twin := mocks[0].duplicate(true)
	twin["id"] = orders.id
	assert(Game.give_mission("p1", twin) == null, "Hai nhiệm vụ không được trùng mã")
	assert(Missions.all(an).size() == 1, "Nhiệm vụ trùng mã vẫn lọt lên bảng")

	# 3: nhận việc, và đồng hồ chỉ chạy từ lúc nhận.
	var taken := Game.round_number
	assert(Missions.accept(an, orders.id, taken)["ok"])
	print("  nhận ở lượt %d, hạn %d lượt -> lượt cuối còn làm được là %d"
		% [taken, orders.duration, orders.deadline_turn])
	assert(orders.status == Mission.Status.ACTIVE)
	assert(orders.deadline_turn == taken + orders.duration - 1,
		"Nhận ở lượt %d với hạn %d lượt thì lượt cuối phải là %d"
		% [taken, orders.duration, taken + orders.duration - 1])
	assert(orders.remaining_turns(taken) == orders.duration,
		"Ngay lượt nhận thì còn nguyên %d lượt" % orders.duration)
	assert(not Missions.accept(an, orders.id, taken)["ok"], "Không nhận được hai lần")

	print("\n=== BẢNG NHIỆM VỤ: TIẾN ĐỘ CHỈ NHÍCH TỚI ĐÍCH RỒI DỪNG ===")
	# 4 & 5: tiến độ nhích từng nấc và không bao giờ vượt đích.
	Missions.record(an, Missions.EV_ORDER, 1)
	print("  gửi 1 đơn -> %s" % Missions.progress_text(orders))
	assert(orders.progress == 1)
	# Việc không cùng tên thì bảng đứng yên.
	Missions.record(an, Missions.EV_POST, 5)
	assert(orders.progress == 1, "Chuyện khác không được làm nhích việc này")
	Missions.record(an, Missions.EV_ORDER, 99)
	print("  gửi thêm 99 đơn -> %s" % Missions.progress_text(orders))
	assert(orders.progress == orders.target, "Tiến độ vượt quá đích")

	# 6 & 7: đủ đích thì xong, và xong rồi thì thôi không xong lần nữa.
	var finished := Missions.settle(an)
	print("  chốt cuối lượt -> %s" % Missions.status_text(orders))
	assert(finished.size() == 1 and finished[0] == orders)
	assert(orders.status == Mission.Status.COMPLETED)
	assert(Missions.settle(an).is_empty(), "Một việc không được xong tới hai lần")

	# 8: thưởng chỉ trao đúng một lần.
	var purse := an.money
	var paid := Missions.claim(an, orders.id)
	print("  lấy thưởng: ví %d -> %d $ (%s)" % [purse, an.money, paid["text"]])
	assert(paid["ok"] and orders.status == Mission.Status.CLAIMED)
	assert(an.money == purse + int((orders.reward as Dictionary)["money"]),
		"Tiền công phải vào ví đúng bằng phần thưởng đã hứa")
	var again := Missions.claim(an, orders.id)
	print("  lấy thưởng lần nữa -> %s | %s" % [again["ok"], again["reason"]])
	assert(not again["ok"] and an.money == purse + 200, "Thưởng bị trao hai lần")
	# Việc đã lấy thưởng thì không hỏng được nữa.
	assert(not Missions.fail(an, orders.id)["ok"], "Việc đã xong mà vẫn hỏng được")

	print("\n=== BẢNG NHIỆM VỤ: HẠN ĐẾM THEO LƯỢT, HẾT HẠN LÀ HỎNG ===")
	# 9, 10, 11, 12: hạn đếm ngược đúng, hết hạn thì hỏng, và chỉ phạt một lần.
	Game.start_game([{"id": "p1", "name": "An"}], 20260902, 15)
	an = Game.players["p1"]
	var start := Game.round_number
	var late := Game.give_mission("p1", mocks[0])
	Missions.accept(an, late.id, start)
	var seen: Array = []
	for i in late.duration:
		seen.append(late.remaining_turns(Game.round_number))
		assert(late.status == Mission.Status.ACTIVE,
			"Lượt %d vẫn còn trong hạn mà việc đã hỏng" % Game.round_number)
		_idle_round(["p1"])
	print("  nhận ở lượt %d, số lượt còn lại qua từng lượt: %s" % [start, seen])
	assert(seen == [5, 4, 3, 2, 1], "Đồng hồ đếm ngược sai nhịp")
	print("  qua lượt %d -> %s · %s" % [Game.round_number, Missions.status_text(late),
		Missions.deadline_text(late, Game.round_number)])
	assert(late.status == Mission.Status.FAILED, "Quá hạn mà việc vẫn còn sống")
	assert(late.remaining_turns(Game.round_number) == 0, "Số lượt còn lại không được âm")
	# Chơi thêm mấy lượt nữa: con số vẫn là 0 chứ không tụt xuống dưới.
	for i in 3:
		_idle_round(["p1"])
	assert(late.remaining_turns(Game.round_number) == 0, "Số lượt còn lại không được âm")

	var wallet := an.money
	var fined := Missions.fail(an, late.id)
	print("  phạt lần nữa -> %s | %s (ví vẫn %d $)" % [fined["ok"], fined["reason"], an.money])
	assert(not fined["ok"] and an.money == wallet, "Hình phạt bị giáng xuống hai lần")

	print("\n=== BẢNG NHIỆM VỤ: THƯỞNG VÀ PHẠT NHIỀU THỨ CÙNG LÚC ===")
	# 16, 17, 18: việc không có hình phạt vẫn hỏng bình thường; thưởng và phạt
	# đều nhận được nhiều thứ một lúc.
	Game.start_game([{"id": "p1", "name": "An"}], 20260903, 15)
	an = Game.players["p1"]
	var plain := Game.give_mission("p1", mocks[1])
	Missions.accept(an, plain.id, Game.round_number)
	var before := an.money
	var income := 0
	for i in plain.duration:
		_idle_round(["p1"])
		income += _income_at(an)
	print("  việc không phạt gì: %s, ví %d -> %d $ (thu nhập trong quãng đó %d $)"
		% [Missions.status_text(plain), before, an.money, income])
	assert(plain.status == Mission.Status.FAILED, "Việc không có hình phạt vẫn phải hỏng được")
	assert(Missions.penalty_text(plain).is_empty(), "Việc mẫu này lẽ ra không phạt gì")
	assert(an.money == before + income, "Việc không định nghĩa hình phạt mà vẫn bị trừ tiền")

	var rich := Game.give_mission("p1", {
		"title": "Việc trả công hậu hĩnh",
		"kind": Mission.KIND_ACTION, "event": Missions.EV_ACTION, "tag": "help_victim",
		"reward": {"money": 100, "reputation": 5, "item": {"id": "medal", "name": "Kỷ niệm chương"}},
		"penalty": {"money": 50, "reputation": 3, "status": "mệt mỏi"},
	})
	Missions.accept(an, rich.id, Game.round_number)
	print("  thưởng: %s · phạt: %s"
		% [Missions.reward_text(rich), Missions.penalty_text(rich)])
	var cash := an.money
	var fame := an.reputation
	Missions.record(an, Missions.EV_ACTION, 1, "help_victim")
	Missions.settle(an)
	Missions.claim(an, rich.id)
	print("  nhận thưởng: ví %d -> %d $, uy tín %d -> %d, túi có %d món"
		% [cash, an.money, fame, an.reputation, an.item_count()])
	assert(an.money == cash + 100 and an.reputation == fame + 5)
	assert(not an.find_item("medal").is_empty(), "Vật phẩm thưởng không vào túi")

	var punished := Game.give_mission("p1", {
		"title": "Việc phạt nặng", "kind": Mission.KIND_COUNT, "event": Missions.EV_WALK,
		"target": 9, "duration": 1,
		"penalty": {"money": 50, "reputation": 3, "status": "mệt mỏi"},
	})
	Missions.accept(an, punished.id, Game.round_number)
	cash = an.money
	fame = an.reputation
	_idle_round(["p1"])
	var earned := _income_at(an)
	print("  quá hạn: ví %d -> %d $ (thu nhập %d $), uy tín %d -> %d, đang mang %s"
		% [cash, an.money, earned, fame, an.reputation, an.statuses])
	assert(punished.status == Mission.Status.FAILED)
	assert(an.money == cash + earned - 50 and an.reputation == fame - 3)
	assert(an.has_status("mệt mỏi"), "Hình phạt trạng thái không được ghi vào nhân vật")

	print("\n=== BẢNG NHIỆM VỤ: BỎ VIỆC THÌ NÓ RỜI KHỎI BẢNG ===")
	# 19: việc đã gỡ thì không còn nằm trong danh sách nào nữa.
	var dropped := Game.give_mission("p1", mocks[2])
	Missions.accept(an, dropped.id, Game.round_number)
	assert(Missions.find(an, dropped.id) != null)
	assert(Missions.remove(an, dropped.id), "Không gỡ được việc khỏi bảng")
	print("  gỡ xong: còn %d việc đang làm, tìm lại thì %s"
		% [Missions.active(an).size(), Missions.find(an, dropped.id)])
	assert(Missions.find(an, dropped.id) == null)
	for mission: Mission in Missions.active(an):
		assert(mission.id != dropped.id, "Việc đã gỡ vẫn còn trong danh sách đang làm")
	assert(not Missions.remove(an, "khong-co-that"), "Gỡ một việc không có thật phải trả về false")

	print("\n=== BẢNG NHIỆM VỤ: HAI NGƯỜI HAI BẢNG, KHÔNG AI LÀM HỘ AI ===")
	# 14 & 15: mỗi người một bảng, và việc của người này không nhích cho người kia.
	Game.start_game([{"id": "p1", "name": "An"}, {"id": "p2", "name": "Bình"}], 20260904, 15)
	an = Game.players["p1"]
	binh = Game.players["p2"]
	var an_job := Game.give_mission("p1", mocks[1])
	var binh_job := Game.give_mission("p2", mocks[1])
	Missions.accept(an, an_job.id, Game.round_number)
	Missions.accept(binh, binh_job.id, Game.round_number)
	assert(an_job.id != binh_job.id, "Hai người phải có hai mã nhiệm vụ khác nhau")
	assert(an_job.player_id == "p1" and binh_job.player_id == "p2")

	# An đăng một bài; chỉ bảng của An được nhích.
	var tell := TurnIntent.wait_turn()
	tell.orders.append({"kind": Game.ORDER_POST, "post": Game.POST_LOG,
		"text": "Vừa có chuyện xảy ra ở góc phố.", "where": false, "anon": false})
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({"p1": tell.to_dict(), "p2": TurnIntent.wait_turn().to_dict()})
	print("  An đăng bài -> An %s · %s, Bình %s · %s" % [
		Missions.progress_text(an_job), Missions.status_text(an_job),
		Missions.progress_text(binh_job), Missions.status_text(binh_job)])
	assert(an_job.status == Mission.Status.COMPLETED, "Việc của An phải xong")
	assert(binh_job.progress == 0 and binh_job.status == Mission.Status.ACTIVE,
		"Việc của An làm nhích luôn cả việc của Bình")

	print("\n=== BẢNG NHIỆM VỤ: CẤT ĐI RỒI DỰNG LẠI VẪN Y NGUYÊN ===")
	# 13: ván này chưa có chỗ lưu, nhưng bảng đã sẵn sàng cho ngày có — cất thành
	# dữ liệu thuần rồi dựng lại thì tiến độ, hạn và cả cái chốt chống trao thưởng
	# hai lần đều phải trở về nguyên vẹn.
	Missions.claim(an, an_job.id)
	var kept := Game.mission_snapshot(an)
	var restored: Array[Mission] = []
	for row: Dictionary in kept:
		restored.append(Mission.from_dict(row))
	an.missions = restored
	var back := Missions.find(an, an_job.id)
	print("  dựng lại %d việc: %s · %s · %s" % [restored.size(), back.title,
		Missions.status_text(back), Missions.progress_text(back)])
	assert(back != null and back.status == Mission.Status.CLAIMED)
	assert(back.progress == an_job.progress and back.deadline_turn == an_job.deadline_turn)
	assert(back.rewarded, "Dựng lại mà quên mất là đã trả công rồi")
	var kitty := an.money
	assert(not Missions.claim(an, back.id)["ok"], "Dựng lại xong lại lấy thưởng được lần nữa")
	assert(an.money == kitty, "Dựng lại xong thưởng bị trao thêm một lần")

	print("\n=== BẢNG NHIỆM VỤ: NHẬN VIỆC CŨNG PHẢI CHỜ TỚI CUỐI LƯỢT ===")
	Game.start_game([{"id": "p1", "name": "An"}], 20260905, 15)
	an = Game.players["p1"]
	var offer := Game.give_mission("p1", mocks[2])
	Game.phase = Game.Phase.PLANNING
	var take := TurnIntent.wait_turn()
	take.orders.append({"kind": Game.ORDER_MISSION, "id": offer.id,
		"act": Game.MISSION_ACCEPT})
	assert(Game.validate("p1", take)["ok"])
	assert(offer.status == Mission.Status.AVAILABLE, "Bấm nhận đã đổi trạng thái ngay")
	# Nhận rồi lại bỏ trong cùng một lượt thì hai câu trả lời chọi nhau.
	var clash := TurnIntent.wait_turn()
	clash.orders.append({"kind": Game.ORDER_MISSION, "id": offer.id, "act": Game.MISSION_ACCEPT})
	clash.orders.append({"kind": Game.ORDER_MISSION, "id": offer.id, "act": Game.MISSION_ABANDON})
	var refused := Game.validate("p1", clash)
	print("  vừa nhận vừa bỏ một việc -> %s | %s" % [refused["ok"], refused["reason"]])
	assert(not refused["ok"])
	# Đòi thưởng khi việc còn dở cũng không được.
	var early := TurnIntent.wait_turn()
	early.orders.append({"kind": Game.ORDER_MISSION, "id": offer.id, "act": Game.MISSION_CLAIM})
	var too_soon := Game.validate("p1", early)
	print("  đòi thưởng khi việc còn chưa nhận -> %s | %s"
		% [too_soon["ok"], too_soon["reason"]])
	assert(not too_soon["ok"])
	# Việc không có thật thì cũng không làm ván sập.
	var ghost := TurnIntent.wait_turn()
	ghost.orders.append({"kind": Game.ORDER_MISSION, "id": "khong-co-that",
		"act": Game.MISSION_ACCEPT})
	assert(not Game.validate("p1", ghost)["ok"], "Việc không có thật mà vẫn nhận được")

	Game.execute_round({"p1": take.to_dict()})
	print("  sau lượt: %s · %s" % [Missions.status_text(offer),
		Missions.deadline_text(offer, Game.round_number)])
	assert(offer.status == Mission.Status.ACTIVE, "Cuối lượt việc mới thật sự được nhận")

	print("\n=== BẢNG NHIỆM VỤ: MÀN HÌNH PHẢI THEO KỊP TRẠNG THÁI VÁN ===")
	# 20: tiến độ đổi thì chữ trên bảng đổi theo ngay, không chờ mở lại mới thấy.
	Game.start_game([{"id": "p1", "name": "An"}], 20260906, 15)
	an = Game.players["p1"]
	var watched := Game.give_mission("p1", mocks[0])
	Missions.accept(an, watched.id, Game.round_number)
	assert(Missions.unread_count(an) == 1, "Việc vừa giao phải được đếm là chưa đọc")

	var screen := Control.new()
	add_child(screen)
	screen.size = Vector2(1600.0, 900.0)
	var board := MissionBoard.new()
	screen.add_child(board)
	board.setup(an)
	board.show_board()
	await get_tree().process_frame
	var shown := _board_text(board)
	print("  bảng đang hiện: %s" % watched.title)
	assert(shown.contains(watched.title), "Bảng không hiện việc đang làm")
	assert(shown.contains("MỚI"), "Ô việc chưa đọc phải có dấu MỚI")
	assert(not watched.seen, "Chỉ mở danh sách không được tự coi mọi việc là đã đọc")
	assert(shown.contains("0/3"), "Bảng không hiện tiến độ 0/3")
	assert(shown.contains("Còn 5 lượt"), "Bảng không hiện số lượt còn lại")

	Missions.record(an, Missions.EV_ORDER, 2)
	board.refresh()
	await get_tree().process_frame
	shown = _board_text(board)
	print("  sau khi gửi 2 đơn, bảng hiện tiến độ mới")
	assert(shown.contains("2/3"), "Tiến độ đổi mà bảng vẫn kể chuyện cũ")

	# Bộ lọc: việc đang làm thì nằm ở mục đang làm, chưa nằm ở mục hoàn thành.
	board.filter = MissionBoard.FILTER_DONE
	board.refresh()
	await get_tree().process_frame
	assert(not _board_text(board).contains(watched.title),
		"Việc còn dở mà đã lọt vào mục hoàn thành")
	board.filter = MissionBoard.FILTER_ACTIVE
	board.refresh()
	await get_tree().process_frame
	assert(_board_text(board).contains(watched.title), "Việc đang làm biến mất khỏi mục đang làm")

	# Trang chi tiết phải nói đủ điều kiện, thưởng và phạt.
	board.open_id = watched.id
	board.refresh()
	await get_tree().process_frame
	var detail := _board_text(board)
	assert(watched.seen and Missions.unread_count(an) == 0,
		"Mở chi tiết phải đánh dấu đúng nhiệm vụ là đã đọc")
	print("  trang chi tiết nói đủ: điều kiện, thưởng, phạt, nguồn")
	assert(detail.contains(watched.description), "Chi tiết thiếu lời mô tả")
	assert(detail.contains(Missions.goal_text(watched)), "Chi tiết thiếu điều kiện hoàn thành")
	assert(detail.contains("+200 $"), "Chi tiết thiếu phần thưởng")
	assert(detail.contains("-100 $") or detail.contains("−100 $"),
		"Chi tiết thiếu hình phạt")
	assert(detail.contains(Missions.source_text(watched)), "Chi tiết thiếu nguồn giao việc")
	screen.queue_free()


func _teleport(player_id: String, to: Vector2i) -> void:
	var actor: Player = Game.players[player_id]
	Game.board.tile_at(actor.coord).remove_occupant(player_id)
	actor.coord = to
	actor.discover(to)
	Game.board.tile_at(to).add_occupant(player_id)


## Diện tích có dấu của một đa giác, để đo xem phép cắt hình trái tim còn lại
## bao nhiêu phần.
func _polygon_area(points: PackedVector2Array) -> float:
	var total := 0.0
	for i in points.size():
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		total += a.x * b.y - b.x * a.y
	return total * 0.5


## Cho một lượt trôi qua với mọi người đứng yên, rồi mở lượt mới. Dùng khi phần
## đang kiểm tra chỉ quan tâm tới chuyện xảy ra ở chỗ khép lượt.
func _pass_turn() -> void:
	Game.phase = Game.Phase.PLANNING
	Game.execute_round({})
	Game.begin_next_round()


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
