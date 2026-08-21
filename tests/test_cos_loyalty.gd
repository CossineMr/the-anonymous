extends Node

var _failed := false


func _ready() -> void:
	Cos.seeding_on = false
	_test_board_claim_delivers_and_completes_loyalty()
	_test_flow_claim_delivers_and_low_reputation_rule()
	if _failed:
		get_tree().quit(1)
	else:
		print("COS_LOYALTY_TESTS_OK")
		get_tree().quit(0)


func _assert(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error("FAIL: %s" % message)


func _test_board_claim_delivers_and_completes_loyalty() -> void:
	Game.start_game([
		{"id": "recruit", "name": "Ứng viên"},
		{"id": "other", "name": "Người khác"},
	], 24082026, 11)
	var actor: Player = Game.players["recruit"]
	var trap_mission := _seed_claimable_trap(actor, "trap_board")
	actor.add_flag(CosRecruitment.FLAG_LOYALTY_PENDING)
	actor.add_flag(CosRecruitment.FLAG_RECRUITING)

	var too_early := CosRecruitment.start_loyalty_mission(
		actor, Game.round_number, Game.world.date_text(), "08:00")
	_assert(too_early.is_empty(),
		"Không được giao nhiệm vụ 4 trước khi khoản 170$ thật sự được nhận")
	_assert(CosRecruitment.active_loyalty_mission(actor) == null,
		"Trước cú nhận 170$ không được có nhiệm vụ trung thành trên bảng")

	var money_before_trap := actor.money
	var claimed := Game._answer_mission(actor.id, {
		"id": trap_mission.id,
		"act": Game.MISSION_CLAIM,
	})
	_assert(claimed.get("ok", false), "Nhận 170$ từ Bảng nhiệm vụ phải thành công")
	_assert(actor.money == money_before_trap + CosRecruitment.TRAP_REWARD,
		"Cú nhận nhiệm vụ 3 phải cộng đúng 170$")

	var loyalty := CosRecruitment.active_loyalty_mission(actor)
	var letter := Inbox.find(actor, CosRecruitment.LOYALTY_LETTER_ID)
	_assert(loyalty != null and not letter.is_empty(),
		"Ngay sau khi nhận 170$ phải có cả thư FLOW và nhiệm vụ 4")
	_assert(letter.get("mission", "") == loyalty.id \
		and letter.get("state", "") == Inbox.STATE_ACCEPTED,
		"Thư và Bảng nhiệm vụ phải liên kết cùng một nhiệm vụ đang làm")
	_assert(loyalty.duration == 0 and loyalty.mandatory,
		"Kiểm tra lòng trung thành là nhiệm vụ bắt buộc và không có thời hạn")
	_assert(not actor.has_flag(CosRecruitment.FLAG_LOYALTY_PENDING) \
		and actor.has_flag(CosRecruitment.FLAG_LOYALTY_ACTIVE),
		"Sau khi giao phải đổi trạng thái từ chờ sang đang kiểm tra")

	var orders := [{
		"kind": Game.ORDER_MISSION,
		"id": loyalty.id,
		"act": Game.MISSION_LOYALTY,
	}]
	_assert(MatchDraftQueries.pending_missions(orders, actor).get(loyalty.id, "") \
		== Game.MISSION_LOYALTY,
		"Bảng nhiệm vụ phải nhận ra hành động trung thành đang chờ")
	_assert(MatchDraftQueries.pending_mail(orders, actor).get(letter.get("id", ""), "") \
		== Game.MISSION_LOYALTY,
		"FLOW phải khóa nút theo cùng hành động đã bấm ở Bảng nhiệm vụ")
	_assert(Game.check_mission_act(actor, loyalty.id, Game.MISSION_LOYALTY).get("ok", false),
		"Validator phải cho phép trao Uy tín khi nhiệm vụ 4 đang hoạt động")
	var board_ui := MissionBoard.new()
	board_ui.setup(actor)
	var board_buttons := board_ui._buttons(loyalty)
	_assert(not board_buttons.is_empty() \
		and String(board_buttons[0].text).contains("Trao 30 Uy tín"),
		"Bảng nhiệm vụ phải hiện nút trao số Uy tín thực tế")
	_free_buttons(board_buttons)
	board_ui.pending = MatchDraftQueries.pending_missions(orders, actor)
	board_buttons = board_ui._buttons(loyalty)
	_assert(not board_buttons.is_empty() and board_buttons[0].disabled \
		and String(board_buttons[0].text).contains("Đã xác nhận"),
		"Sau khi bấm ở một cửa sổ, nút Bảng nhiệm vụ phải chuyển sang trạng thái chờ")
	_free_buttons(board_buttons)
	board_ui.free()
	var flow_ui := PhoneSocial.new()
	flow_ui.setup(actor)
	var flow_buttons := flow_ui._letter_buttons(letter)
	_assert(not flow_buttons.is_empty() \
		and String(flow_buttons[0].text).contains("Trao 30 Uy tín"),
		"FLOW phải hiện cùng nút trao Uy tín của nhiệm vụ 4")
	_free_buttons(flow_buttons)
	flow_ui.pending = MatchDraftQueries.pending_mail(orders, actor)
	flow_buttons = flow_ui._letter_buttons(letter)
	_assert(not flow_buttons.is_empty() and flow_buttons[0].disabled \
		and String(flow_buttons[0].text).contains("Đã xác nhận"),
		"FLOW phải khóa nút ngay khi Bảng nhiệm vụ đã xếp cùng hành động")
	_free_buttons(flow_buttons)
	flow_ui.free()

	actor.reputation = 50
	var money_before_loyalty := actor.money
	var intent := TurnIntent.wait_turn()
	intent.orders.append({
		"kind": Game.ORDER_MISSION,
		"id": loyalty.id,
		"act": Game.MISSION_LOYALTY,
	})
	_assert(Game.check_orders(actor, intent).get("ok", false),
		"Lệnh nhiệm vụ 4 phải được validator của lượt chấp nhận")
	var results := Game.execute_round({
		actor.id: intent.to_dict(),
		"other": TurnIntent.wait_turn().to_dict(),
	})
	var completed: Dictionary = {}
	for result: Dictionary in results:
		if result.get("player", "") == actor.id \
				and result.get("loyalty_completed", false):
			completed = result
			break
	_assert(completed.get("ok", false) \
		and int(completed.get("reputation_transferred", -1)) == 30,
		"Người có từ 30 Uy tín trở lên phải trao đúng 30 điểm")
	_assert(actor.reputation == 20,
		"50 Uy tín sau kiểm tra phải còn đúng 20")
	_assert(actor.money == money_before_loyalty + CosRecruitment.LOYALTY_REWARD,
		"Hoàn thành nhiệm vụ 4 phải nhận ngay đúng 200$")
	_assert(loyalty.status == Mission.Status.CLAIMED and loyalty.rewarded \
		and letter.get("state", "") == Inbox.STATE_CLAIMED,
		"Nhiệm vụ và thư phải cùng khép lại, phần thưởng chỉ trao một lần")
	_assert(Cos.state_of(actor) == Cos.STATE_WHITE \
		and actor.has_flag(CosRecruitment.FLAG_BLACK_CONVERSION_PENDING),
		"Hoàn thành cuối lượt chỉ đánh dấu chờ, chưa được chuyển Đen ngay")
	_assert(not CosRecruitment.is_in_recruitment(actor),
		"Hoàn tất toàn bộ quy trình phải gỡ hạn chế tuyển dụng")
	_assert(not actor.history.is_empty() \
		and not actor.history[0].get("bubble_shareable", true),
		"Kết quả nhiệm vụ bí mật phải vào lịch sử nhưng không được đăng BUBBLE")

	var rep_after := actor.reputation
	var money_after := actor.money
	var repeated := Game._answer_mission(actor.id, {
		"id": loyalty.id,
		"act": Game.MISSION_LOYALTY,
	})
	_assert(not repeated.get("ok", true) and actor.reputation == rep_after \
		and actor.money == money_after,
		"Bấm lại từ cửa sổ khác không được trừ Uy tín hoặc nhận 200$ lần hai")

	Game.begin_next_round()
	_assert(Cos.state_of(actor) == Cos.STATE_BLACK,
		"Khi lượt kế tiếp mở ra ứng viên hoàn tất phải chuyển thành Đen")
	_assert(actor.money == money_after + 120,
		"Người vừa chuyển Đen phải bắt đầu nhận 120$/lượt từ lượt đó")
	_assert(not actor.has_flag(CosRecruitment.FLAG_BLACK_CONVERSION_PENDING),
		"Chuyển phe xong phải xóa chốt chờ để không xử lý lặp")
	_assert(String(Game.round_notices.get(actor.id, {}).get("title", "")).contains("gia nhập"),
		"Đầu lượt chuyển phe phải có cửa sổ thông báo cho người chơi")


func _test_flow_claim_delivers_and_low_reputation_rule() -> void:
	Game.start_game([
		{"id": "low", "name": "Uy tín thấp"},
		{"id": "other", "name": "Người khác"},
	], 25082026, 11)
	var actor: Player = Game.players["low"]
	var trap_mission := _seed_claimable_trap(actor, "trap_flow")
	actor.add_flag(CosRecruitment.FLAG_LOYALTY_PENDING)
	actor.add_flag(CosRecruitment.FLAG_RECRUITING)
	var trap_letter := Inbox.find(actor, trap_mission.source_id)

	var claimed := Game._reply_mail(actor.id, {
		"id": trap_letter.get("id", ""),
		"act": Inbox.ACT_CLAIM,
	})
	_assert(claimed.get("ok", false), "Nhận 170$ từ FLOW phải thành công")
	var loyalty := CosRecruitment.active_loyalty_mission(actor)
	_assert(loyalty != null,
		"Đường nhận thưởng trong FLOW cũng phải giao nhiệm vụ 4 như Bảng nhiệm vụ")
	_assert(actor.mail.filter(func(item: Dictionary) -> bool:
		return item.get("id", "") == CosRecruitment.LOYALTY_LETTER_ID).size() == 1,
		"Cả hai đường nhận thưởng chỉ được tạo một thư nhiệm vụ 4")

	actor.reputation = 17
	var completed := Game._answer_mission(actor.id, {
		"id": loyalty.id,
		"act": Game.MISSION_LOYALTY,
	})
	_assert(completed.get("ok", false) \
		and int(completed.get("reputation_transferred", -1)) == 17,
		"Người có dưới 30 Uy tín phải trao toàn bộ số đang có")
	_assert(actor.reputation == 0,
		"Trao toàn bộ Uy tín thấp không được làm điểm âm hoặc loại người chơi")


func _seed_claimable_trap(actor: Player, letter_id: String) -> Mission:
	var mission := Missions.create(actor, {
		"id": "cos_mission_%s" % letter_id,
		"title": "Thiết lập bẫy",
		"description": "Bẫy đã đặt; 170$ đã sẵn sàng.",
		"source": "cos_trap",
		"source_id": letter_id,
		"kind": Mission.KIND_COUNT,
		"event": "cos_trap_place",
		"target": 1,
		"duration": 2,
		"reward": {"money": CosRecruitment.TRAP_REWARD},
		"accepted": true,
	}, Game.round_number)
	Missions.record(actor, "cos_trap_place", 1)
	actor.receive_letter({
		"id": letter_id,
		"kind": Inbox.KIND_STORY,
		"from": "Tổ chức ẩn danh",
		"subject": "Nhiệm vụ 3: Thiết lập bẫy",
		"body": "Thử nghiệm",
		"state": Inbox.STATE_DONE,
		"round": Game.round_number,
		"date": Game.world.date_text(),
		"time": "08:00",
		"read": false,
		"mission": mission.id,
		"reward": {},
		"flag": CosRecruitment.FLAG_TRAP_DONE,
		"accept_label": "",
		"decline_label": "",
		"accept_text": "",
		"decline_text": "",
		"reply": "",
		"link": "",
		"link_opened": false,
		"link_checked": false,
		"link_hostile": false,
	})
	Inbox.sync(actor)
	return mission


func _free_buttons(buttons: Array[Button]) -> void:
	for button: Button in buttons:
		button.free()
