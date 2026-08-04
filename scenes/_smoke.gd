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
	print("  vòng=%d giai đoạn=%d %s %s"
		% [snapshot["round"], snapshot["phase"], snapshot["time"], snapshot["weather"]])
	print("  người chơi=%d công trình=%d sự kiện=%d ô có người=%d hoà bình=%s" % [
		snapshot["players"].size(), snapshot["buildings"].size(),
		snapshot["events"].size(), snapshot["occupied_tiles"].size(), snapshot["peaceful"],
	])
	assert(snapshot["players"].size() == 4)
	assert(snapshot["buildings"].size() == 8)
	assert(snapshot["events"].is_empty(), "Đầu ván chưa được có sự kiện nào")

	print("\n=== BƯỚC 2 & 3: CHỈ THẤY Ô ĐANG ĐỨNG ===")
	print(Game.narrate("p1"))
	var view := Game.observe("p1")
	for forbidden: String in ["board", "tiles", "all_players", "map"]:
		assert(not view.has(forbidden), "observe() lộ dữ liệu %s" % forbidden)
	print("  An mới biết %d/%d ô" % [an.discovered.size(), Game.board.size * Game.board.size])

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
	assert(an.hunger == 2 and an.thirst == 2, "Mỗi ô đi qua phải tăng 1 điểm cho cả hai thanh")
	assert(Game.players["p3"].hunger == 0, "Chi đứng yên nên không tốn gì")
	var an_view: Dictionary = Game.observe("p1")["self"]
	assert(an_view["hunger"] == 2 and an_view["thirst"] == 2, "observe() phải nêu cả hai thanh")
	assert(an_view["vital_max"] == Player.VITAL_MAX)

	print("\n=== THANH ĐÓI KHÔNG XUỐNG DƯỚI MỨC KHÁT ===")
	an.relieve_hunger(2)
	print("  ăn no khi đang khát 2 -> đói %d, khát %d" % [an.hunger, an.thirst])
	assert(an.hunger == 2, "Chưa uống thì đói không hạ xuống dưới mức khát")
	an.relieve_thirst(1)
	print("  uống bớt 1 -> đói %d, khát %d" % [an.hunger, an.thirst])
	assert(an.thirst == 1 and an.hunger == 2, "Hạ khát không tự hạ đói")
	an.relieve_hunger(5)
	print("  ăn tiếp -> đói %d, khát %d" % [an.hunger, an.thirst])
	assert(an.hunger == 1, "Sàn mới của đói là mức khát vừa hạ")

	print("\n=== HAI THANH DỪNG Ở %d ĐIỂM ===" % Player.VITAL_MAX)
	an.add_travel_cost(50)
	print("  đi 50 ô -> đói %d, khát %d, kiệt sức=%s"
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

	Game.begin_next_round()
	print("\n=== SAU THỰC THI: LƯỢT MỚI ===")
	print("  vòng %d, %s, đã chốt %d người"
		% [Game.round_number, Game.world.time_text(), Game.confirmed.size()])
	assert(Game.round_number == 2)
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
		out.append("%s@%s/%s" % [id, Game.players[id].coord, Game.players[id].job])
	return out
