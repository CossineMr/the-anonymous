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
	var checked := 0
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
			else:
				assert(art_of.has(tile.description),
					"Lời dẫn của ô %s không thuộc bộ biến thể nào" % tile.coord)
				assert(art_of[tile.description] == tile.image_path,
					"Ô %s ghép lời dẫn với tấm tranh khác" % tile.coord)
			checked += 1
	print("  soi %d ô: ảnh nào lời dẫn nấy, %d công trình đủ tranh và biểu tượng"
		% [checked, Game.board.building_ids().size()])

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

	# Đưa Bình tới trạm điện để thử điều kiện nghề nghiệp.
	var power_coord := Game.board.coord_of_building("power_station")
	Game.board.tile_at(binh.coord).remove_occupant("p2")
	binh.coord = power_coord
	Game.board.tile_at(power_coord).add_occupant("p2")
	binh.job = "teacher"
	var wrong_job := Game.validate("p2", TurnIntent.interact("power_duty"))
	print("  giáo viên làm việc của điện lực -> %s | %s" % [wrong_job["ok"], wrong_job["reason"]])
	assert(not wrong_job["ok"])
	binh.job = "power_worker"
	var right_job := Game.validate("p2", TurnIntent.interact("power_duty"))
	print("  nhân viên điện lực làm việc đó -> %s" % right_job["ok"])
	assert(right_job["ok"])

	print("\n=== BƯỚC 5: CHỐT QUYẾT ĐỊNH KHÔNG ĐỔI THẾ GIỚI ===")
	var an_before := an.coord
	assert(Game.record_intent("p1",
		TurnIntent.move_along([Vector2i(1, 0), Vector2i(2, 0)]))["ok"])
	assert(Game.record_intent("p2", TurnIntent.interact("power_duty"))["ok"])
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
	assert(not an_view.has("job"), "Nghề nghiệp chưa được công bố ở giai đoạn này")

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
