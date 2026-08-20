extends Node

## Kiểm thử tính năng Ô sự kiện đặc biệt: Khóa học kỹ năng miễn phí:
## 1. Sinh ô đặc biệt trên bàn cờ (1 ô Khóa học kỹ năng miễn phí, phân biệt với các ô khác).
## 2. Tiêu chuẩn hóa ô sự kiện đặc biệt (không lộ biểu tượng khi đi ngang qua, phát hiện khi bước vào).
## 3. Quy tắc tham gia: mỗi người chơi chỉ được tham gia 1 lần duy nhất.
## 4. Cơ chế trừ dần kỹ năng: người chơi chọn kỹ năng thì loại bớt khỏi danh sách.
## 5. Khi hết 3 kỹ năng: ô sự kiện tự động biến mất và chuyển thành ô trống.
## 6. Kỹ năng Võ thuật: đăng ký passive, kiểm tra hỗ trợ chống cướp (+20 Uy tín).
## 7. Kỹ năng Tinh mắt: quan sát tạm thời 3×3 quanh người chơi, không tính khám phá, di chuyển cùng nhân vật, rời phạm vi thì tối trở lại.
## 8. Kỹ năng Sơ cứu nhanh: được lưu vào nhân vật nhưng chỉ chữa cấp 1–3 khi
##    người chơi chọn phương án Sơ cứu nhanh trên thẻ biến cố.
## 9. Giao diện cửa sổ FreeSkillCourseWindow.

var _failed := false

const FreeSkillCourse = preload("res://scripts/modules/free_skill_course.gd")
const FreeSkillCourseWindow = preload("res://scripts/free_skill_course_window.gd")
const LimitedReward = preload("res://scripts/modules/limited_reward.gd")
const LotteryStall = preload("res://scripts/modules/lottery_stall.gd")


func _ready() -> void:
	_test_board_generation()
	_test_special_event_standardization()
	_test_participation_and_skill_deduction()
	_test_auto_removal_when_depleted()
	_test_martial_arts_mechanics()
	_test_keen_eye_vision_mechanics()
	_test_first_aid_healing_mechanics()
	_test_window_ui_lifecycle()
	_test_special_event_glow_assignment()

	if _failed:
		push_error("❌ Một số bài test Khóa học kỹ năng miễn phí đã thất bại!")
		get_tree().quit(1)
	else:
		print("FREE_SKILL_COURSE_TESTS_OK")
		get_tree().quit(0)


func _assert(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error("❌ KIỂM THỬ THẤT BẠI: %s" % message)


func _test_board_generation() -> void:
	var catalog := Catalog.new()
	var board := Board.new()
	board.generate(15, 12345, catalog)

	var course_count := 0
	var course_tile: Tile = null
	var lottery_count := 0
	var reward_count := 0

	for y in board.size:
		for x in board.size:
			var t := board.tile_at(Vector2i(x, y))
			if t != null:
				if FreeSkillCourse.is_course_tile(t):
					course_count += 1
					course_tile = t
				elif LotteryStall.is_lottery_tile(t):
					lottery_count += 1
				elif LimitedReward.is_limited_reward_tile(t):
					reward_count += 1

	_assert(course_count == 1, "Phải có DUY NHẤT 1 ô Khóa học kỹ năng miễn phí trên bàn cờ (thực tế: %d)" % course_count)
	_assert(course_tile != null, "Không tìm thấy ô Khóa học kỹ năng miễn phí")
	_assert(board.free_skill_course_coord == course_tile.coord, "Toạ độ free_skill_course_coord phải khớp với vị trí ô")
	_assert(lottery_count == 1, "Phải có đúng 1 ô Quầy sổ số")
	_assert(reward_count == 1, "Phải có đúng 1 ô Chương trình phần thưởng giới hạn")


func _test_special_event_standardization() -> void:
	var catalog := Catalog.new()
	var board := Board.new()
	board.generate(15, 67890, catalog)

	var tile := FreeSkillCourse.find_tile(board)
	_assert(tile != null, "Phải tìm được ô bằng FreeSkillCourse.find_tile()")
	_assert(FreeSkillCourse.is_course_tile(tile), "is_course_tile() phải trả về true")
	_assert(tile.events.is_empty(), "Ô sự kiện đặc biệt không được chứa sự kiện đường ngẫu nhiên")
	_assert(tile.road_event_configs.is_empty(), "Ô sự kiện đặc biệt không được chứa road_event_configs")
	_assert(tile.states.is_empty(), "Ô sự kiện đặc biệt không được chứa trạng thái bất lợi")

	# Kiểm tra sau khi RoadEventEngine.configure_board được gọi
	var road_events := RoadEventEngine.load_default()
	road_events.configure_board(board, 67890)

	_assert(tile.events.is_empty(), "Sau configure_board: ô Khóa học kỹ năng miễn phí không được có sự kiện")
	_assert(tile.road_event_configs.is_empty(), "Sau configure_board: ô Khóa học kỹ năng miễn phí không được có biến cố đường")
	_assert(tile.states.is_empty(), "Sau configure_board: ô Khóa học kỹ năng miễn phí không được có trạng thái")


func _test_participation_and_skill_deduction() -> void:
	var p1 := Player.create("p1", "Người 1", Player.NO_JOB, Vector2i(0, 0))
	var p2 := Player.create("p2", "Người 2", Player.NO_JOB, Vector2i(1, 1))
	var p3 := Player.create("p3", "Người 3", Player.NO_JOB, Vector2i(2, 2))
	var p4 := Player.create("p4", "Người 4", Player.NO_JOB, Vector2i(3, 3))
	var players := {"p1": p1, "p2": p2, "p3": p3, "p4": p4}

	# Ban đầu có đủ 3 kỹ năng
	_assert(FreeSkillCourse.skills_left(players) == 3, "Ban đầu phải còn đủ 3 kỹ năng")
	_assert(FreeSkillCourse.participant_count(players) == 0, "Ban đầu chưa ai tham gia")
	_assert(not FreeSkillCourse.has_participated(p1), "p1 chưa tham gia")

	# p1 chọn Võ thuật
	var res1 := FreeSkillCourse.choose_skill(p1, players, "martial_arts", 1, "01/01", "10:00")
	_assert(res1.get("ok", false), "p1 chọn kỹ năng phải thành công")
	_assert(FreeSkillCourse.has_participated(p1), "p1 phải có cờ đã tham gia")
	_assert(FreeSkillCourse.chosen_skill_id(p1) == "martial_arts", "Kỹ năng của p1 phải là martial_arts")
	_assert(p1.has_passive(Player.MARTIAL_ARTS), "p1 phải nhận được passive MARTIAL_ARTS")
	_assert(FreeSkillCourse.skills_left(players) == 2, "Sau khi p1 chọn, chỉ còn 2 kỹ năng")
	_assert(FreeSkillCourse.is_skill_taken(players, "martial_arts"), "martial_arts đã bị chọn")

	# p1 cố gắng tham gia lần 2 -> phải bị từ chối
	var res1_dup := FreeSkillCourse.choose_skill(p1, players, "keen_eye", 2)
	_assert(not res1_dup.get("ok", true), "p1 không được phép tham gia lần 2")

	# p2 cố gắng chọn lại martial_arts -> phải bị từ chối
	var res2_conflict := FreeSkillCourse.choose_skill(p2, players, "martial_arts", 2)
	_assert(not res2_conflict.get("ok", true), "p2 không được chọn kỹ năng đã có người học")

	# p2 chọn Tinh mắt
	var res2 := FreeSkillCourse.choose_skill(p2, players, "keen_eye", 2, "01/01", "11:00")
	_assert(res2.get("ok", false), "p2 chọn Tinh mắt phải thành công")
	_assert(p2.has_passive(Player.KEEN_EYE), "p2 phải có passive KEEN_EYE")
	_assert(FreeSkillCourse.skills_left(players) == 1, "Sau khi p2 chọn, chỉ còn 1 kỹ năng")

	# Danh sách kỹ năng còn lại chỉ còn Sơ cứu nhanh
	var avail := FreeSkillCourse.available_skills(players)
	_assert(avail.size() == 1, "Chỉ còn 1 kỹ năng trong available_skills")
	_assert(avail[0].get("id", "") == "first_aid", "Kỹ năng còn lại duy nhất phải là first_aid")


func _test_auto_removal_when_depleted() -> void:
	var catalog := Catalog.new()
	var board := Board.new()
	board.generate(15, 11111, catalog)

	var p1 := Player.create("p1", "Người 1", Player.NO_JOB, Vector2i(0, 0))
	var p2 := Player.create("p2", "Người 2", Player.NO_JOB, Vector2i(1, 1))
	var p3 := Player.create("p3", "Người 3", Player.NO_JOB, Vector2i(2, 2))
	var p4 := Player.create("p4", "Người 4", Player.NO_JOB, Vector2i(3, 3))
	var players := {"p1": p1, "p2": p2, "p3": p3, "p4": p4}

	var course_coord := FreeSkillCourse.get_course_coord(board)
	_assert(course_coord.x >= 0, "Phải tìm thấy toạ độ ô trước khi chọn")

	# Lần lượt 3 người chọn hết 3 kỹ năng
	FreeSkillCourse.choose_skill(p1, players, "martial_arts", 1, "", "", board)
	FreeSkillCourse.choose_skill(p2, players, "keen_eye", 1, "", "", board)
	FreeSkillCourse.choose_skill(p3, players, "first_aid", 1, "", "", board)

	_assert(FreeSkillCourse.skills_left(players) == 0, "Hết sạch kỹ năng")

	# Kiểm tra ô đã bị biến thành ô trống EMPTY
	var tile_after := board.tile_at(course_coord)
	_assert(tile_after.kind == Tile.Kind.EMPTY, "Ô phải biến thành EMPTY sau khi hết kỹ năng")
	_assert(tile_after.scenery_id == Catalog.EMPTY_ID, "scenery_id phải đổi thành empty")
	_assert(not FreeSkillCourse.is_course_tile(tile_after), "Ô không còn là course tile nữa")

	# p4 cố gắng tham gia khi đã hết kỹ năng
	var res4 := FreeSkillCourse.choose_skill(p4, players, "first_aid", 2, "", "", board)
	_assert(not res4.get("ok", true), "p4 không thể tham gia khi chương trình đã hết kỹ năng")


func _test_martial_arts_mechanics() -> void:
	var p := Player.create("ma_player", "Võ Sĩ", Player.NO_JOB, Vector2i(0, 0))
	_assert(not FreeSkillCourse.has_martial_arts(p), "Ban đầu chưa có Võ thuật")

	p.add_passive(Player.MARTIAL_ARTS)
	_assert(FreeSkillCourse.has_martial_arts(p), "Sau khi thêm passive phải có Võ thuật")
	_assert(FreeSkillCourse.MARTIAL_ARTS_REPUTATION == 20, "Phần thưởng Uy tín công dân phải là 20")

	# Kiểm tra tích hợp RoadEventEngine khi người chơi có Võ thuật đối mặt sự kiện cướp
	var engine := RoadEventEngine.load_default()
	var board := Board.new()
	board.generate(15, 33333, Catalog.new())

	# Giả lập sự kiện cướp mugged
	p.reputation = 50
	p.pending_road_event = {
		"event_id": "robbery",
		"case_id": "mugged",
		"status": RoadEventEngine.STATUS_WAITING,
		"applied_statuses": [],
	}
	var res := engine.resolve_action(p, "road_event::chase", board, [], 1, 33333)
	_assert(res.get("ok", false), "Hành động chase phải thành công")
	_assert(not engine.has_effect(p, "stun", 1), "Người có Võ thuật không bao giờ bị choáng khi đuổi cướp")
	_assert(p.reputation >= 70, "Phải được cộng thêm ít nhất +20 Uy tín công dân (thực tế: %d)" % p.reputation)


func _test_keen_eye_vision_mechanics() -> void:
	var catalog := Catalog.new()
	var board := Board.new()
	board.generate(15, 22222, catalog)

	var p := Player.create("eye_player", "Mắt Sáng", Player.NO_JOB, Vector2i(5, 5))
	_assert(not FreeSkillCourse.has_keen_eye(p), "Ban đầu chưa có Tinh mắt")

	# Ban đầu chỉ có ô (5,5) là discovered
	_assert(p.discovered.has(Vector2i(5, 5)), "Ô (5,5) đã discovered")
	_assert(p.glimpsed.is_empty(), "Ban đầu glimpsed phải rỗng")

	p.add_passive(Player.KEEN_EYE)
	_assert(FreeSkillCourse.has_keen_eye(p), "Đã có Tinh mắt")

	# Kích hoạt tầm nhìn tại (5, 5) -> 3×3 xung quanh (8 ô xung quanh)
	var new_glimpses := FreeSkillCourse.refresh_keen_eye_glimpses(p, board)
	_assert(new_glimpses == 8, "Tại (5,5) chưa khám phá xung quanh thì phải glimpse đúng 8 ô (thực tế: %d)" % new_glimpses)

	# Kiểm tra 8 ô xung quanh nằm trong glimpsed nhưng KHÔNG nằm trong discovered
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var c := Vector2i(5 + dx, 5 + dy)
			if dx == 0 and dy == 0:
				_assert(p.discovered.has(c), "Ô đứng (5,5) phải nằm trong discovered")
			else:
				_assert(p.glimpsed.has(c), "Ô (%d,%d) phải nằm trong glimpsed" % [c.x, c.y])
				_assert(not p.discovered.has(c), "Ô (%d,%d) KHÔNG được nằm trong discovered" % [c.x, c.y])

	# Người chơi di chuyển sang ô (6, 5)
	p.coord = Vector2i(6, 5)
	p.discover(Vector2i(6, 5))  # Khám phá ô mới bước vào

	# Cập nhật tầm nhìn tại vị trí mới (6, 5)
	FreeSkillCourse.refresh_keen_eye_glimpses(p, board)

	# Các ô cột x=4: (4,4), (4,5), (4,6) bây giờ nằm ngoài 3×3 của (6,5) -> phải TỐI LẠI (không còn trong glimpsed)
	_assert(not p.glimpsed.has(Vector2i(4, 4)), "Ô (4,4) rời phạm vi phải tối lại (bị xoá khỏi glimpsed)")
	_assert(not p.glimpsed.has(Vector2i(4, 5)), "Ô (4,5) rời phạm vi phải tối lại (bị xoá khỏi glimpsed)")
	_assert(not p.glimpsed.has(Vector2i(4, 6)), "Ô (4,6) rời phạm vi phải tối lại (bị xoá khỏi glimpsed)")

	# Các ô cột x=7: (7,4), (7,5), (7,6) bây giờ mới vào phạm vi 3×3 quanh (6,5) -> phải nằm trong glimpsed
	_assert(p.glimpsed.has(Vector2i(7, 4)), "Ô mới (7,4) phải được glimpse")
	_assert(p.glimpsed.has(Vector2i(7, 5)), "Ô mới (7,5) phải được glimpse")
	_assert(p.glimpsed.has(Vector2i(7, 6)), "Ô mới (7,6) phải được glimpse")

	# Nếu 1 ô vốn đã được khám phá thực sự trước đó (ví dụ 4,5 được discover), rời phạm vi không được làm tối
	p.discovered[Vector2i(4, 5)] = true
	p.coord = Vector2i(7, 5)
	p.discover(Vector2i(7, 5))
	FreeSkillCourse.refresh_keen_eye_glimpses(p, board)
	_assert(p.has_discovered(Vector2i(4, 5)), "Ô đã khám phá thực sự vẫn phải sáng")

	# Kiểm tra refresh_keen_eye_glimpses với tham số at_coord (dùng cho hoạt ảnh bước đi)
	FreeSkillCourse.refresh_keen_eye_glimpses(p, board, Vector2i(9, 5))
	_assert(p.glimpsed.has(Vector2i(10, 5)), "Tọa độ theo at_coord (10,5) phải nằm trong glimpsed")
	_assert(not p.glimpsed.has(Vector2i(6, 5)), "Tọa độ ngoài 3x3 quanh at_coord (6,5) phải tối lại")

	# Kiểm tra choose_skill tự động kích hoạt Tinh mắt ngay khi học
	var p_learner := Player.create("learner", "Người Học", Player.NO_JOB, Vector2i(2, 2))
	var learner_dict := {"learner": p_learner}
	var choose_res := FreeSkillCourse.choose_skill(p_learner, learner_dict, "keen_eye", 1, "01/01", "12:00", board)
	_assert(choose_res.get("ok", false), "choose_skill keen_eye phải thành công")
	_assert(p_learner.glimpsed.has(Vector2i(3, 2)), "Ô (3,2) phải sáng ngay lập tức sau khi choose_skill")
	_assert(p_learner.glimpsed.has(Vector2i(1, 1)), "Ô (1,1) phải sáng ngay lập tức sau khi choose_skill")

	# Kiểm tra FreeSkillCourse.vision_tiles trả về đúng 9 ô trong 3×3
	var vtiles := FreeSkillCourse.vision_tiles(board, Vector2i(2, 2))
	_assert(vtiles.size() == 9, "vision_tiles 3×3 phải có đúng 9 ô (thực tế: %d)" % vtiles.size())
	_assert(vtiles.has(Vector2i(2, 2)), "vision_tiles phải chứa ô tâm (2,2)")
	_assert(vtiles.has(Vector2i(1, 1)), "vision_tiles phải chứa ô góc (1,1)")
	_assert(vtiles.has(Vector2i(3, 3)), "vision_tiles phải chứa ô góc (3,3)")

	# Kiểm tra BoardView khi chạy hoạt ảnh di chuyển: KHÔNG được mở sớm 3×3 quanh điểm đến
	var bv := BoardView.new()
	add_child(bv)
	bv.board = board
	bv.viewer = p_learner  # đang ở (2,2), có Tinh mắt
	var walk_path := [Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2), Vector2i(6, 2)]
	bv.play_walk(Vector2i(2, 2), walk_path)
	_assert(bv.is_walking(), "BoardView phải ở trạng thái walking")
	# Ô (2,2) và 3×3 quanh (2,2) như (1,1) phải sáng
	_assert(bv.is_revealed(Vector2i(1, 1)), "Ô (1,1) quanh điểm xuất phát (2,2) phải sáng")
	# Ô (7,2) hoặc (6,3) nằm ở 3×3 quanh điểm đến (6,2) và chưa khám phá -> KHÔNG ĐƯỢC sáng sớm!
	_assert(not bv.is_revealed(Vector2i(7, 2)), "Ô (7,2) quanh điểm đến (6,2) KHÔNG ĐƯỢC sáng sớm khi mới bắt đầu đi")
	_assert(not bv.is_revealed(Vector2i(6, 3)), "Ô (6,3) quanh điểm đến (6,2) KHÔNG ĐƯỢC sáng sớm khi mới bắt đầu đi")
	bv.queue_free()


func _test_first_aid_healing_mechanics() -> void:
	var p := Player.create("medic", "Bác Sĩ Tự Chữa", Player.NO_JOB, Vector2i(0, 0))
	_assert(not FreeSkillCourse.has_first_aid(p), "Ban đầu chưa có Sơ cứu nhanh")

	p.add_passive(Player.FIRST_AID)
	_assert(FreeSkillCourse.has_first_aid(p), "Đã có Sơ cứu nhanh")

	# Kiểm tra các cấp độ trạng thái theo Statuses
	# Cấp 1 (Nhẹ): tray_xuoc
	# Cấp 2 (Trung bình): sot
	# Cấp 3 (Nặng): gay_tay
	# Cấp 4 (Rất nặng): gay_chan, viem_phoi, xuat_huyet, sot_xuat_huyet
	_assert(FreeSkillCourse.can_first_aid_cure("tray_xuoc"), "Sơ cứu nhanh phải chữa được Trầy xước (cấp 1 - Nhẹ)")
	_assert(FreeSkillCourse.can_first_aid_cure("sot"), "Sơ cứu nhanh phải chữa được Sốt (cấp 2 - Trung bình)")
	_assert(FreeSkillCourse.can_first_aid_cure("gay_tay"), "Sơ cứu nhanh phải chữa được Gãy tay (cấp 3 - Nặng)")
	_assert(not FreeSkillCourse.can_first_aid_cure("gay_chan"), "Sơ cứu nhanh KHÔNG ĐƯỢC chữa Gãy chân (cấp 4 - Rất nặng)")
	_assert(not FreeSkillCourse.can_first_aid_cure("viem_phoi"), "Sơ cứu nhanh KHÔNG ĐƯỢC chữa Viêm phổi (cấp 4 - Rất nặng)")
	_assert(not FreeSkillCourse.can_first_aid_cure("cap_do_tuong_lai"), "Cấp độ lạ không được tự động coi là có thể sơ cứu")

	# Có kỹ năng không đồng nghĩa miễn nhiễm: trạng thái vẫn phải được nhận trước,
	# để thẻ biến cố có thể đưa Sơ cứu nhanh ra làm một lựa chọn chính thức.
	for status_id: String in ["tray_xuoc", "sot", "gay_tay", "gay_chan"]:
		p.add_status(status_id)
	_assert(p.has_status("sot"), "Người có Sơ cứu nhanh vẫn phải nhận trạng thái cấp 2")
	_assert(p.has_status("gay_tay"), "Người có Sơ cứu nhanh vẫn phải nhận trạng thái cấp 3")

	# Chỉ chữa các trạng thái được thẻ biến cố hiện tại truyền vào. gay_tay là
	# trạng thái cũ nên không được chữa ké; gay_chan cấp 4 cũng không được chữa.
	var cured := FreeSkillCourse.apply_first_aid(p, ["tray_xuoc", "sot", "gay_chan"])
	_assert(cured.has("tray_xuoc"), "Phải chữa được tray_xuoc")
	_assert(cured.has("sot"), "Phải chữa được sot")
	_assert(not cured.has("gay_tay"), "Không được chữa trạng thái cũ ngoài thẻ biến cố")
	_assert(not cured.has("gay_chan"), "KHÔNG ĐƯỢC chữa gay_chan")

	_assert(p.has_status("gay_tay") and p.has_status("gay_chan"), "Trạng thái cũ và cấp 4 phải còn nguyên")
	_assert(not p.status_clock.has("tray_xuoc"), "status_clock đã xoá tray_xuoc")
	_assert(p.status_clock.has("gay_chan"), "status_clock vẫn giữ gay_chan")

	# Học kỹ năng chỉ lưu passive, không tự chữa trạng thái có từ trước khi học.
	var p_injured := Player.create("injured", "Bệnh Nhân", Player.NO_JOB, Vector2i(0, 0))
	p_injured.add_status("tray_xuoc")
	p_injured.add_status("gay_chan")
	var choose_res := FreeSkillCourse.choose_skill(p_injured, {"injured": p_injured}, "first_aid", 1, "01/01", "12:00")
	_assert(choose_res.get("ok", false), "choose_skill first_aid phải thành công")
	_assert(p_injured.has_passive(Player.FIRST_AID), "Kỹ năng Sơ cứu nhanh phải được lưu vào nhân vật")
	_assert(p_injured.has_status("tray_xuoc"), "Học Sơ cứu nhanh không được tự chữa trạng thái cũ")
	_assert(p_injured.has_status("gay_chan"), "Trạng thái cấp 4 gay_chan vẫn còn")


func _test_window_ui_lifecycle() -> void:
	var win := FreeSkillCourseWindow.new()
	add_child(win)

	var p1 := Player.create("ui_p1", "Người UI", Player.NO_JOB, Vector2i(0, 0))
	var players := {"ui_p1": p1}

	win.queue_free()


func _test_special_event_glow_assignment() -> void:
	var catalog := Catalog.new()
	var board := Board.new()
	board.generate(15, 33333, catalog)

	var dummy_rect_of := func(coord: Vector2i) -> Rect2:
		return Rect2(float(coord.x) * 32.0, float(coord.y) * 32.0, 32.0, 32.0)

	# Tất cả hiệu ứng viền đặc biệt hiện đều là no-op.
	BoardDrawHelper.draw_free_skill_course_glow(null, board, dummy_rect_of)
	BoardDrawHelper.draw_underground_exchange_glow(null, board, dummy_rect_of)
	BoardDrawHelper.draw_supply_station_glow(null, board, dummy_rect_of)
	BoardDrawHelper.draw_limited_reward_glow(null, board, dummy_rect_of)
	_assert(BoardDrawHelper.underground_exchange_glow_coords(board).is_empty(),
		"Sàn Tín Nhiệm Ngầm không còn được dùng viền phát sáng")
	_assert(BoardDrawHelper.supply_station_glow_coords(board).is_empty(),
		"Trạm Tiếp Tế không còn được dùng viền phát sáng")
