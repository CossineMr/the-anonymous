extends Node

## Kiểm thử tính năng Ô sự kiện đặc biệt: Chương trình phần thưởng giới hạn:
## 1. Sinh ô đặc biệt trên bản đồ (1 ô Quầy sổ số, 1 ô Chương trình phần thưởng giới hạn, 3 toạ độ huy hiệu).
## 2. Giới hạn tham gia tối đa 2 người chơi.
## 3. Tạo nhiệm vụ Thu thập huy hiệu khi tham gia.
## 4. Hiển thị và thu thập 3 huy hiệu tại 3 toạ độ ô trống.
## 5. Bỏ huy hiệu vào túi đồ.
## 6. Gửi thư chúc mừng kèm 500 $ vào FLOW khi đủ 3 huy hiệu.
## 7. Cả 2 người chơi tham gia đều có thể tự thu thập huy hiệu mà không chặn nhau.

var _failed := false

const LimitedReward = preload("res://scripts/modules/limited_reward.gd")
const LotteryStall = preload("res://scripts/modules/lottery_stall.gd")


func _ready() -> void:
	_test_board_generation()
	_test_participation_rules()
	_test_badge_collection_and_inventory()
	_test_completion_and_flow_letter()
	_test_multiplayer_collection()
	_test_pocket_badge_preview()
	_test_no_duplicate_rewards_mission_board_and_flow()
	_test_generic_quest_and_story_no_duplicate()

	if _failed:
		push_error("❌ Một số bài test Chương trình phần thưởng giới hạn đã thất bại!")
		get_tree().quit(1)
	else:
		print("LIMITED_REWARD_TESTS_OK")
		get_tree().quit(0)


func _assert(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error("❌ KIỂM THỬ THẤT BẠI: %s" % message)


func _test_board_generation() -> void:
	var catalog := Catalog.new()
	var board := Board.new()
	board.generate(15, 12345, catalog)

	var lottery_count := 0
	var reward_count := 0

	for y in board.size:
		for x in board.size:
			var t := board.tile_at(Vector2i(x, y))
			if t != null:
				if t.scenery_id == LotteryStall.SCENERY_ID:
					lottery_count += 1
				elif t.scenery_id == LimitedReward.SCENERY_ID:
					reward_count += 1

	_assert(lottery_count == 1, "Bàn cờ phải có DUY NHẤT 1 ô Quầy sổ số (có %d)" % lottery_count)
	_assert(reward_count == 1, "Bàn cờ phải có DUY NHẤT 1 ô Chương trình phần thưởng giới hạn (có %d)" % reward_count)
	_assert(board.limited_reward_badge_coords.size() == 3, "Bàn cờ phải có đúng 3 toạ độ huy hiệu (có %d)" % board.limited_reward_badge_coords.size())

	# Kiểm tra 3 toạ độ phân biệt
	var c0: Vector2i = board.limited_reward_badge_coords[0]
	var c1: Vector2i = board.limited_reward_badge_coords[1]
	var c2: Vector2i = board.limited_reward_badge_coords[2]
	_assert(c0 != c1 and c0 != c2 and c1 != c2, "3 toạ độ huy hiệu phải phân biệt nhau")


func _test_participation_rules() -> void:
	var p1 := Player.create("p1", "Người 1", Player.NO_JOB, Vector2i(0, 0))
	var p2 := Player.create("p2", "Người 2", Player.NO_JOB, Vector2i(0, 0))
	var p3 := Player.create("p3", "Người 3", Player.NO_JOB, Vector2i(0, 0))
	var players := {"p1": p1, "p2": p2, "p3": p3}

	_assert(LimitedReward.slots_left(players) == 2, "Ban đầu phải còn 2 suất")

	# P1 tham gia
	var res1 := LimitedReward.join_program(p1, players, 1, "15/08", "08:00")
	_assert(res1.get("ok", false), "P1 phải tham gia thành công")
	_assert(LimitedReward.has_participated(p1), "P1 phải được đánh dấu đã tham gia")
	_assert(LimitedReward.slots_left(players) == 1, "Sau P1 còn 1 suất")

	# Kiểm tra nhiệm vụ của P1
	var m1 := Missions.find(p1, "%s:%s" % [LimitedReward.MISSION_ID_PREFIX, p1.id])
	_assert(m1 != null, "P1 phải nhận được nhiệm vụ Thu thập huy hiệu")
	_assert(m1.title == "Thu thập huy hiệu", "Tên nhiệm vụ phải đúng")

	# P1 không thể tham gia lần 2
	var res1_dup := LimitedReward.join_program(p1, players, 1, "15/08", "08:00")
	_assert(not res1_dup.get("ok", false), "P1 không được tham gia trùng lặp")

	# P2 tham gia
	var res2 := LimitedReward.join_program(p2, players, 1, "15/08", "08:00")
	_assert(res2.get("ok", false), "P2 phải tham gia thành công")
	_assert(LimitedReward.slots_left(players) == 0, "Sau P2 phải hết suất (0 suất)")

	# P3 tham gia -> Bị từ chối vì hết suất
	var res3 := LimitedReward.join_program(p3, players, 1, "15/08", "08:00")
	_assert(not res3.get("ok", false), "P3 phải bị từ chối do hết suất")
	_assert(not LimitedReward.has_participated(p3), "P3 không được tham gia")


func _test_badge_collection_and_inventory() -> void:
	var catalog := Catalog.new()
	var board := Board.new()
	board.generate(15, 9999, catalog)

	var p1 := Player.create("p1", "Người 1", Player.NO_JOB, Vector2i(0, 0))
	var players := {"p1": p1}
	LimitedReward.join_program(p1, players, 1, "15/08", "08:00")

	var coords := board.limited_reward_badge_coords
	var coord0: Vector2i = coords[0]

	_assert(LimitedReward.is_badge_available_for(p1, board, coord0), "Huy hiệu 0 phải có sẵn cho P1")

	# Thu thập huy hiệu 0
	var col_res := LimitedReward.collect_badge(p1, board, coord0, 1, "15/08", "08:30")
	_assert(col_res.get("ok", false), "Thu thập huy hiệu 0 phải thành công")
	_assert(LimitedReward.collected_count(p1) == 1, "P1 phải có 1 huy hiệu")
	_assert(not LimitedReward.is_badge_available_for(p1, board, coord0), "Huy hiệu 0 không còn khả dụng cho P1")

	# Kiểm tra túi đồ
	var badge0 := LimitedReward.get_badge(0)
	var in_bag := p1.find_item(badge0.get("id", ""))
	_assert(not in_bag.is_empty(), "Huy hiệu phải nằm trong túi đồ của P1")
	_assert(in_bag.get("name", "") == badge0.get("name", ""), "Tên vật phẩm trong túi phải khớp")

	# Thu thập lại huy hiệu 0 -> thất bại
	var col_dup := LimitedReward.collect_badge(p1, board, coord0, 1, "15/08", "08:35")
	_assert(not col_dup.get("ok", false), "Không thể thu thập lại huy hiệu đã nhặt")


func _test_completion_and_flow_letter() -> void:
	var catalog := Catalog.new()
	var board := Board.new()
	board.generate(15, 7777, catalog)

	var p1 := Player.create("p1", "Người 1", Player.NO_JOB, Vector2i(0, 0))
	var players := {"p1": p1}
	LimitedReward.join_program(p1, players, 1, "15/08", "08:00")

	var coords := board.limited_reward_badge_coords

	# Thu thập lần lượt 3 huy hiệu
	for i in 3:
		var c: Vector2i = coords[i]
		var res := LimitedReward.collect_badge(p1, board, c, 1 + i, "15/08", "09:00")
		_assert(res.get("ok", false), "Thu thập huy hiệu %d phải thành công" % i)

	_assert(LimitedReward.collected_count(p1) == 3, "P1 phải thu thập đủ 3 huy hiệu")

	# Kiểm tra nhiệm vụ đã hoàn thành
	var m1 := Missions.find(p1, "%s:%s" % [LimitedReward.MISSION_ID_PREFIX, p1.id])
	_assert(m1 != null and m1.status == Mission.Status.COMPLETED, "Nhiệm vụ phải ở trạng thái COMPLETED")

	# Kiểm tra thư trong hộp thư FLOW
	var found_letter := false
	var target_letter: Dictionary = {}
	for mail: Dictionary in p1.mail:
		if mail.get("from", "") == "Chương trình phần thưởng giới hạn":
			found_letter = true
			target_letter = mail
			break

	_assert(found_letter, "P1 phải nhận được thư chúc mừng từ Chương trình phần thưởng giới hạn")
	var reward: Dictionary = target_letter.get("reward", {})
	_assert(int(reward.get("money", 0)) == 500, "Phần thưởng trong thư phải là 500 $")
	_assert(Inbox.reward_text(p1, target_letter) == "+500 $", "Chữ hiển thị phần thưởng phải luôn là +500 $ kể cả khi nhiễm COS")

	# P1 nhận thưởng từ thư
	var wallet_before := p1.money
	Inbox.answer(p1, target_letter.get("id", ""), Inbox.ACT_CLAIM, 1)
	_assert(p1.money == wallet_before + 500, "Ví của P1 phải tăng thêm 500 $ sau khi nhận thưởng")


func _test_multiplayer_collection() -> void:
	var catalog := Catalog.new()
	var board := Board.new()
	board.generate(15, 8888, catalog)

	var p1 := Player.create("p1", "Người 1", Player.NO_JOB, Vector2i(0, 0))
	var p2 := Player.create("p2", "Người 2", Player.NO_JOB, Vector2i(0, 0))
	var players := {"p1": p1, "p2": p2}

	LimitedReward.join_program(p1, players, 1)
	LimitedReward.join_program(p2, players, 1)

	var coord0: Vector2i = board.limited_reward_badge_coords[0]

	# P1 nhặt huy hiệu 0
	LimitedReward.collect_badge(p1, board, coord0, 1)
	_assert(LimitedReward.collected_count(p1) == 1, "P1 có 1 huy hiệu")
	_assert(not LimitedReward.is_badge_available_for(p1, board, coord0), "P1 không còn nhặt được ô 0")

	# P2 vẫn có thể đến ô 0 nhặt huy hiệu của mình
	_assert(LimitedReward.is_badge_available_for(p2, board, coord0), "P2 vẫn có thể nhặt huy hiệu tại ô 0")
	var col2 := LimitedReward.collect_badge(p2, board, coord0, 1)
	_assert(col2.get("ok", false), "P2 nhặt thành công huy hiệu tại ô 0")
	_assert(LimitedReward.collected_count(p2) == 1, "P2 có 1 huy hiệu")


func _test_pocket_badge_preview() -> void:
	var p := Player.create("p_test", "Người thử nghiệm", Player.NO_JOB, Vector2i(0, 0))
	var badge_item := {
		"id": "badge_construction",
		"name": "Huy hiệu Công trình",
		"desc": "Huy hiệu không tên mang biểu tượng công trình.",
		"icon": "res://art/UTILITIES/symbolCONSTRUCTION.png",
		"consumable": false,
	}
	p.store_goods(badge_item, 1)

	var pocket := PocketWindow.new()
	pocket.setup(p)
	add_child(pocket)
	pocket.show_bag()

	_assert(pocket.is_open(), "Cửa sổ túi đồ phải đang mở")
	var preview_overlay: Control = pocket.get("_preview_overlay")
	_assert(preview_overlay != null and not preview_overlay.visible, "Overlay xem trước mặc định phải ẩn")

	# Gọi mở xem trước
	pocket._show_badge_preview(badge_item)
	_assert(preview_overlay.visible, "Overlay xem trước phải hiện khi bấm xem huy hiệu")
	var preview_icon: TextureRect = pocket.get("_preview_icon")
	_assert(preview_icon != null and preview_icon.texture != null, "TextureRect phải tải được icon của huy hiệu")

	# Ẩn xem trước khi bấm vào khoảng trống
	pocket._hide_badge_preview()
	_assert(not preview_overlay.visible, "Overlay xem trước phải ẩn khi đóng")

	pocket.close()
	pocket.queue_free()


func _test_no_duplicate_rewards_mission_board_and_flow() -> void:
	# Kịch bản A: Nhận thưởng trên Bảng nhiệm vụ trước -> Thư trong FLOW phải bị vô hiệu nút nhận
	var catalog := Catalog.new()
	var board_a := Board.new()
	board_a.generate(15, 1111, catalog)

	var p_a := Player.create("p_a", "Người chơi A", Player.NO_JOB, Vector2i(0, 0))
	var players_a := {"p_a": p_a}
	LimitedReward.join_program(p_a, players_a, 1)

	for i in 3:
		LimitedReward.collect_badge(p_a, board_a, board_a.limited_reward_badge_coords[i], 1 + i, "16/08", "10:00")

	var mission_a := Missions.find(p_a, "%s:%s" % [LimitedReward.MISSION_ID_PREFIX, p_a.id])
	_assert(mission_a != null and mission_a.status == Mission.Status.COMPLETED, "Nhiệm vụ A phải ở trạng thái COMPLETED")
	_assert(not mission_a.seen and Missions.unread_count(p_a) > 0, "Khi hoàn thành 3 huy hiệu, trạng thái đổi thì PHẢI CÓ số thông báo trên Bảng nhiệm vụ")

	var letter_a: Dictionary = {}
	for mail: Dictionary in p_a.mail:
		if mail.get("from", "") == "Chương trình phần thưởng giới hạn":
			letter_a = mail
			break
	_assert(not letter_a.is_empty(), "Thư A phải có trong hộp thư FLOW")
	_assert(letter_a.get("state", "") == Inbox.STATE_DONE, "Thư A ban đầu ở trạng thái STATE_DONE")

	# Kiểm tra nút ban đầu ở 2 nơi đều có nút nhận thưởng
	var mb := MissionBoard.new()
	mb.setup(p_a)
	var mb_buttons := mb._buttons(mission_a)
	_assert(not mb_buttons.is_empty() and not mb_buttons[0].disabled, "Bảng nhiệm vụ ban đầu có nút Nhận thưởng tương tác được")
	mb.free()

	var ps := PhoneSocial.new()
	ps.setup(p_a)
	var ps_buttons := ps._letter_buttons(letter_a)
	_assert(not ps_buttons.is_empty() and not ps_buttons[0].disabled, "FLOW ban đầu có nút Nhận thưởng tương tác được")
	ps.free()

	# Kiểm tra khi người chơi xếp lệnh nhận trên Bảng nhiệm vụ trong lượt (Planning Phase):
	var draft_orders_a := [{"kind": Game.ORDER_MISSION, "id": mission_a.id, "act": Game.MISSION_CLAIM}]
	var pending_mail_a := MatchDraftQueries.pending_mail(draft_orders_a, p_a)
	var ps_pending := PhoneSocial.new()
	ps_pending.setup(p_a)
	ps_pending.pending = pending_mail_a
	var ps_pending_btns := ps_pending._letter_buttons(letter_a)
	_assert(not ps_pending_btns.is_empty() and ps_pending_btns[0].disabled, "Khi Bảng nhiệm vụ đã xếp lệnh nhận thì nút trong FLOW phải bị disabled")
	_assert(ps_pending_btns[0].text.contains("Đang chờ nhận thưởng"), "Nút FLOW ghi Đang chờ nhận thưởng cuối lượt")
	ps_pending.free()

	# Nhận thưởng trên Bảng nhiệm vụ
	var wallet_a_before := p_a.money
	var claim_a_res := Missions.claim(p_a, mission_a.id)
	_assert(claim_a_res.get("ok", false), "Nhận thưởng trên Bảng nhiệm vụ thành công")
	_assert(p_a.money == wallet_a_before + 500, "Ví tăng đúng 500 $")
	_assert(mission_a.status == Mission.Status.CLAIMED, "Nhiệm vụ A chuyển sang CLAIMED")

	# Kiểm tra thư trong FLOW đã tự động đồng bộ sang STATE_CLAIMED
	_assert(letter_a.get("state", "") == Inbox.STATE_CLAIMED, "Thư A trong FLOW phải chuyển sang STATE_CLAIMED")

	# Kiểm tra nút ở cả 2 nơi đều bị vô hiệu hoá (disabled/mờ đi)
	var mb_after := MissionBoard.new()
	mb_after.setup(p_a)
	var mb_after_btns := mb_after._buttons(mission_a)
	_assert(not mb_after_btns.is_empty() and mb_after_btns[0].disabled, "Nút trong Bảng nhiệm vụ bị mờ/vô hiệu hoá sau khi nhận")
	_assert(mb_after_btns[0].text.contains("Đã nhận thưởng"), "Nút ghi Đã nhận thưởng")
	mb_after.free()

	var ps_after := PhoneSocial.new()
	ps_after.setup(p_a)
	var ps_after_btns := ps_after._letter_buttons(letter_a)
	_assert(not ps_after_btns.is_empty() and ps_after_btns[0].disabled, "Nút trong FLOW bị mờ/vô hiệu hoá sau khi nhận")
	_assert(ps_after_btns[0].text.contains("Đã nhận thưởng"), "Nút FLOW ghi Đã nhận thưởng")
	ps_after.free()

	# Thử nhận tiếp trong FLOW -> Bị từ chối và tiền KHÔNG tăng thêm
	var dup_flow_claim := Inbox.answer(p_a, letter_a.get("id", ""), Inbox.ACT_CLAIM, 1)
	_assert(dup_flow_claim.is_empty() or dup_flow_claim.contains("Đã xong") or dup_flow_claim.contains("đã nhận"), "Thử nhận trong FLOW lần 2 phải không trả thêm thưởng")
	_assert(p_a.money == wallet_a_before + 500, "Ví A TUYỆT ĐỐI không bị cộng tiền lần 2 (vẫn đúng 500 $)")


	# Kịch bản B: Nhận thưởng trong hộp thư FLOW trước -> Bảng nhiệm vụ phải bị vô hiệu nút nhận
	var board_b := Board.new()
	board_b.generate(15, 2222, catalog)

	var p_b := Player.create("p_b", "Người chơi B", Player.NO_JOB, Vector2i(0, 0))
	var players_b := {"p_b": p_b}
	LimitedReward.join_program(p_b, players_b, 1)

	for i in 3:
		LimitedReward.collect_badge(p_b, board_b, board_b.limited_reward_badge_coords[i], 1 + i, "16/08", "11:00")

	var mission_b := Missions.find(p_b, "%s:%s" % [LimitedReward.MISSION_ID_PREFIX, p_b.id])
	_assert(not mission_b.seen and Missions.unread_count(p_b) > 0, "Bảng nhiệm vụ B có thông báo khi đổi trạng thái")

	var letter_b: Dictionary = {}
	for mail: Dictionary in p_b.mail:
		if mail.get("from", "") == "Chương trình phần thưởng giới hạn":
			letter_b = mail
			break

	var wallet_b_before := p_b.money
	# Nhận thưởng trong hộp thư FLOW
	var flow_claim_b := Inbox.answer(p_b, letter_b.get("id", ""), Inbox.ACT_CLAIM, 1)
	_assert(p_b.money == wallet_b_before + 500, "Ví B tăng đúng 500 $ khi nhận qua FLOW")
	_assert(letter_b.get("state", "") == Inbox.STATE_CLAIMED, "Thư B chuyển sang STATE_CLAIMED")
	_assert(mission_b.status == Mission.Status.CLAIMED, "Nhiệm vụ B trên Bảng nhiệm vụ tự động chuyển sang CLAIMED")

	# Kiểm tra nút ở cả 2 nơi đều bị vô hiệu hoá (disabled)
	var mb_b := MissionBoard.new()
	mb_b.setup(p_b)
	var mb_b_btns := mb_b._buttons(mission_b)
	_assert(not mb_b_btns.is_empty() and mb_b_btns[0].disabled, "Nút Bảng nhiệm vụ B bị vô hiệu hoá sau khi nhận ở FLOW")
	mb_b.free()

	var ps_b := PhoneSocial.new()
	ps_b.setup(p_b)
	var ps_b_btns := ps_b._letter_buttons(letter_b)
	_assert(not ps_b_btns.is_empty() and ps_b_btns[0].disabled, "Nút FLOW B bị vô hiệu hoá sau khi nhận ở FLOW")
	ps_b.free()

	# Thử nhận tiếp trên Bảng nhiệm vụ -> Bị từ chối
	var dup_mission_claim := Missions.claim(p_b, mission_b.id)
	_assert(not dup_mission_claim.get("ok", false), "Bảng nhiệm vụ từ chối nhận thưởng lần 2")
	_assert(p_b.money == wallet_b_before + 500, "Ví B TUYỆT ĐỐI không bị cộng tiền lần 2 (vẫn đúng 500 $)")


func _test_generic_quest_and_story_no_duplicate() -> void:
	# Kiểm tra tổng quát: Bất kỳ nhiệm vụ nào trong game (NPC Quest, Story, Event...) có thư trong FLOW
	var player_gen := Player.create("p_gen", "Người chơi Test Tổng Quát", Player.NO_JOB, Vector2i(0, 0))

	# 1. Tạo nhiệm vụ mẫu (300 $)
	var quest_spec := {
		"id": "quest_generic_delivery_01",
		"title": "Giao bưu kiện gấp",
		"description": "Giao bưu kiện tới địa điểm yêu cầu.",
		"source": Mission.SRC_NPC,
		"source_id": "inbox",
		"kind": Mission.KIND_COUNT,
		"target": 1,
		"duration": 5,
		"reward": {"money": 300},
		"accepted": true,
	}
	var mission_gen := Missions.create(player_gen, quest_spec, 1)

	# 2. Tạo bức thư nhờ việc trong FLOW liên kết với nhiệm vụ trên
	var quest_letter := {
		"id": "letter_generic_delivery_01",
		"kind": Inbox.KIND_QUEST,
		"from": "Người thuê việc",
		"subject": "Nhờ giao bưu kiện gấp",
		"body": "Tôi cần giao món đồ này khẩn cấp.",
		"state": Inbox.STATE_ACCEPTED,
		"round": 1,
		"mission": "quest_generic_delivery_01",
		"reward": {"money": 300},
		"claim_label": "Nhận thưởng",
		"reply": "Cảm ơn bạn đã giao hàng thành công!",
	}
	player_gen.mail.append(quest_letter)

	# 3. Người chơi hoàn thành nhiệm vụ
	mission_gen.progress = 1
	mission_gen.status = Mission.Status.COMPLETED
	Inbox.sync(player_gen)
	_assert(quest_letter.get("state", "") == Inbox.STATE_DONE, "Thư phải ở trạng thái STATE_DONE khi nhiệm vụ COMPLETED")

	# 4. Nhận thưởng trên Bảng nhiệm vụ
	var initial_money := player_gen.money
	var claim_res := Missions.claim(player_gen, mission_gen.id)
	_assert(claim_res.get("ok", false), "Nhận thưởng trên Bảng nhiệm vụ thành công")
	_assert(player_gen.money == initial_money + 300, "Ví tăng đúng 300 $")
	_assert(quest_letter.get("state", "") == Inbox.STATE_CLAIMED, "Thư trong FLOW phải tự động đồng bộ sang STATE_CLAIMED")

	# 5. Thử nhận tiếp lần 2 trong FLOW -> Bị từ chối, không cộng tiền
	var flow_claim_dup := Inbox.answer(player_gen, quest_letter.get("id", ""), Inbox.ACT_CLAIM, 1)
	_assert(player_gen.money == initial_money + 300, "Ví TUYỆT ĐỐI không bị nhận trùng tiền (vẫn đúng 300 $)")
