extends Node

## Kiểm thử tính năng Quầy sổ số:
## - 50 mã số ngẫu nhiên
## - 3 lượt miễn phí, vé mua thêm 150 $
## - Chỉ được tham gia duy nhất 1 lần trong cả ván
## - Cơ cấu giải thưởng:
##   + 1 Giải Độc Đắc: 999 $
##   + 2 Giải Nhất: 666 $
##   + 3 Giải Nhì: 333 $
##   + 4 Giải Ba: 1 $ + 1 ly Trà đá
## - Kết quả gửi vào FLOW sau 4 lượt, bấm nhận thưởng cộng tiền và thêm Trà đá vào túi đồ.
## - Ghi vào lịch sử hoạt động để đăng bài lên BUBBLE.

var _failed := false

const LotteryStall = preload("res://scripts/modules/lottery_stall.gd")


func _ready() -> void:
	_test_session_generation()
	_test_cost_calculation()
	_test_free_tickets_and_purchase()
	_test_only_one_participation()
	_test_delayed_delivery_and_claim()
	_test_window_dragging()
	if _failed:
		push_error("❌ Một số bài test Quầy sổ số đã thất bại!")
		get_tree().quit(1)
	else:
		print("LOTTERY_STALL_TESTS_OK")
		get_tree().quit(0)


func _assert(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error("❌ KIỂM THỬ THẤT BẠI: %s" % message)


func _test_session_generation() -> void:
	var actor := Player.create("player_lottery_1", "Người Thử Số", Player.NO_JOB, Vector2i(0, 0))
	var session := LotteryStall.generate_session(actor, 1, 12345)

	var codes: Array = session.get("codes", [])
	_assert(codes.size() == 50, "Phiên phải sinh ra đúng 50 mã số")

	# Kiểm tra tính duy nhất của 50 mã số
	var unique_set: Dictionary = {}
	for c: String in codes:
		_assert(not unique_set.has(c), "50 mã số không được trùng lặp: %s" % c)
		unique_set[c] = true

	# Kiểm tra cơ cấu giải thưởng
	var jackpot: String = session.get("jackpot", "")
	var first: Array = session.get("first", [])
	var second: Array = session.get("second", [])
	var third: Array = session.get("third", [])

	_assert(codes.has(jackpot), "Giải độc đắc phải nằm trong 50 mã số")
	_assert(first.size() == 2, "Phải có đúng 2 giải nhất")
	_assert(second.size() == 3, "Phải có đúng 3 giải nhì")
	_assert(third.size() == 4, "Phải có đúng 4 giải ba")

	# Tất cả các mã giải thưởng phải phân biệt nhau
	var prize_set: Dictionary = {}
	prize_set[jackpot] = true
	for c: String in first:
		_assert(not prize_set.has(c), "Mã giải nhất không được trùng giải khác: %s" % c)
		prize_set[c] = true
	for c: String in second:
		_assert(not prize_set.has(c), "Mã giải nhì không được trùng giải khác: %s" % c)
		prize_set[c] = true
	for c: String in third:
		_assert(not prize_set.has(c), "Mã giải ba không được trùng giải khác: %s" % c)
		prize_set[c] = true


func _test_cost_calculation() -> void:
	var actor := Player.create("player_lottery_2", "Người Mua Vé", Player.NO_JOB, Vector2i(0, 0))

	# Ban đầu có 3 vé miễn phí
	_assert(LotteryStall.free_tickets_left(actor) == 3, "Người chơi ban đầu phải có 3 vé miễn phí")

	# Chọn 2 vé -> Dùng 2 vé miễn phí, 0 $
	var cost_2 := LotteryStall.calculate_cost(actor, 2)
	_assert(cost_2["free_taken"] == 2, "Chọn 2 vé phải dùng 2 vé miễn phí")
	_assert(cost_2["buy_taken"] == 0, "Không phải mua thêm vé nào")
	_assert(cost_2["cost"] == 0, "Chi phí là 0 $")

	# Chọn 5 vé -> Dùng 3 vé miễn phí, mua thêm 2 vé (300 $)
	var cost_5 := LotteryStall.calculate_cost(actor, 5)
	_assert(cost_5["free_taken"] == 3, "Chọn 5 vé phải dùng hết 3 vé miễn phí")
	_assert(cost_5["buy_taken"] == 2, "Phải mua thêm 2 vé")
	_assert(cost_5["cost"] == 300, "Chi phí là 2 * 150 = 300 $")


func _test_free_tickets_and_purchase() -> void:
	var actor := Player.create("player_lottery_3", "Người Thử Mua", Player.NO_JOB, Vector2i(0, 0))
	actor.money = 500

	var session := LotteryStall.generate_session(actor, 1, 9999)
	var codes: Array = session.get("codes", [])

	# Mua 4 vé: 3 vé miễn phí + 1 vé mua (150 $)
	var chosen_codes: Array[String] = [codes[0], codes[1], codes[2], codes[3]]
	var buy_res := LotteryStall.confirm_selection(actor, chosen_codes, session, 1, 9999, "15/08")

	_assert(buy_res.get("ok", false), "Mua vé phải thành công")
	_assert(actor.money == 350, "Người chơi phải bị trừ 150 $ (500 - 150 = 350)")
	_assert(LotteryStall.free_tickets_left(actor) == 0, "Đã dùng hết 3 vé miễn phí")
	_assert(LotteryStall.free_tickets_used(actor) == 3, "Số vé miễn phí đã dùng là 3")
	_assert(LotteryStall.has_participated(actor), "Người chơi đã được đánh dấu là đã tham gia")
	_assert(actor.history.size() == 1, "Phải ghi nhận 1 mục vào lịch sử hoạt động")
	var log_entry: Dictionary = actor.history[0]
	_assert(log_entry.get("text", "").contains("Quầy sổ số"), "Lịch sử phải có nội dung Quầy sổ số")
	_assert(log_entry.get("text", "").contains("12$ đến 999$"), "Lịch sử phải có nội dung giải thưởng 12$ đến 999$")


func _test_only_one_participation() -> void:
	var actor := Player.create("player_lottery_once", "Người Thử 1 Lần", Player.NO_JOB, Vector2i(1, 2))
	actor.money = 500

	var session1 := LotteryStall.generate_session(actor, 1, 1111)
	var codes1: Array = session1.get("codes", [])
	var res1 := LotteryStall.confirm_selection(actor, [codes1[0]], session1, 1, 1111, "15/08")
	_assert(res1.get("ok", false), "Lần đầu tham gia phải thành công")
	_assert(LotteryStall.has_participated(actor), "Người chơi đã ở trạng thái đã tham gia")

	# Lần 2 cố tham gia tiếp -> Bị từ chối
	var session2 := LotteryStall.generate_session(actor, 2, 1111)
	var codes2: Array = session2.get("codes", [])
	var res2 := LotteryStall.confirm_selection(actor, [codes2[0]], session2, 2, 1111, "16/08")
	_assert(not res2.get("ok", false), "Lần 2 tham gia phải bị từ chối")


func _test_delayed_delivery_and_claim() -> void:
	var actor := Player.create("player_lottery_4", "Người Trúng Giải", Player.NO_JOB, Vector2i(0, 0))
	actor.money = 1000

	var round_num := 2
	var session := LotteryStall.generate_session(actor, round_num, 7777)

	# Chọn trúng Giải Độc Đắc (999 $) và 1 Giải Ba (1 $ + Trà đá)
	var jackpot_code: String = session["jackpot"]
	var third_code: String = session["third"][0]
	
	var winning_codes: Array = [jackpot_code]
	winning_codes.append_array(session["first"])
	winning_codes.append_array(session["second"])
	winning_codes.append_array(session["third"])

	var normal_code := ""
	for c: String in session["codes"]:
		if not winning_codes.has(c):
			normal_code = c
			break

	var selected_codes: Array[String] = [jackpot_code, third_code, normal_code]
	var confirm_res := LotteryStall.confirm_selection(actor, selected_codes, session, round_num, 7777, "16/08")
	_assert(confirm_res.get("ok", false), "Xác nhận chọn vé phải thành công")
	_assert(confirm_res["target_round"] == round_num + 4, "Lượt nhận kết quả phải là lượt 6 (2 + 4)")

	# Ở lượt 3, 4, 5 -> Chưa phát thư kết quả
	for r in range(3, 6):
		var early_mail := LotteryStall.process_deliveries(actor, r, "17/08", "08:00")
		_assert(early_mail.is_empty(), "Lượt %d chưa đến lượt 6 nên chưa được phát thư" % r)

	# Đến lượt 6 -> Phát thư kết quả vào Inbox
	var delivered := LotteryStall.process_deliveries(actor, 6, "20/08", "08:00")
	_assert(delivered.size() == 1, "Phải phát 1 bức thư kết quả ở lượt 6")
	_assert(actor.mail.size() == 1, "Hộp thư phải có 1 bức thư mới")

	var letter: Dictionary = actor.mail[0]
	_assert(letter.get("from", "") == "Quầy sổ số", "Thư phải gửi từ Quầy sổ số")
	_assert(letter.get("state", "") == Inbox.STATE_DONE, "Thư trúng thưởng phải ở trạng thái STATE_DONE để chờ claim")
	_assert(letter.get("claim_label", "") == "Nhận thưởng", "Thư phải có nút Nhận thưởng")

	var reward: Dictionary = letter.get("reward", {})
	_assert(reward.get("money", 0) == 999 + 1, "Tổng tiền trúng thưởng phải là 1000 $ (999 + 1)")
	var item_reward: Dictionary = reward.get("item", {})
	_assert(item_reward.get("id", "") == "tra_da", "Phải nhận được ly Trà đá")
	_assert(item_reward.get("count", 0) == 1, "Số lượng trà đá là 1")
	_assert(item_reward.get("thirst", 0) == 25, "Trà đá phải có tác dụng giải khát 25 như quán nước")

	# Bấm nhận thưởng trong Inbox
	var money_before := actor.money

	var claim_text := Inbox.answer(actor, letter.get("id", ""), Inbox.ACT_CLAIM, 6)
	_assert(not claim_text.is_empty(), "Nhận thưởng phải thành công")
	_assert(actor.money == money_before + 1000, "Tiền phải được cộng 1000 $ vào ví")

	var tra_da_item := actor.find_item("tra_da")
	_assert(not tra_da_item.is_empty(), "Trà đá phải được chuyển vào túi đồ")
	_assert(tra_da_item.get("count", 0) == 1, "Số lượng trà đá trong túi đồ là 1")
	_assert(actor.fresh_goods >= 1, "Huy hiệu đồ mới trong túi phải được cập nhật")
	_assert(letter.get("state", "") == Inbox.STATE_CLAIMED, "Trạng thái thư phải chuyển sang STATE_CLAIMED")


func _test_window_dragging() -> void:
	var actor := Player.create("player_lottery_ui", "Người Kéo Cửa Sổ", Player.NO_JOB, Vector2i(0, 0))
	var win := LotteryWindow.new()
	add_child(win)
	win.size = Vector2(1600.0, 900.0)
	win.open(actor, 1, 5555)

	_assert(win.visible, "LotteryWindow phải hiển thị khi open()")
	_assert(win._panel != null, "LotteryWindow phải có _panel")
	
	var initial_pos: Vector2 = win._panel.position
	_assert(initial_pos.x >= 0.0 and initial_pos.y >= 0.0, "Cửa sổ ban đầu phải nằm trong màn hình")

	# Bơm sự kiện kéo thanh tiêu đề
	var press_event := InputEventMouseButton.new()
	press_event.button_index = MOUSE_BUTTON_LEFT
	press_event.pressed = true
	win._on_header_input(press_event)
	_assert(win._dragging, "Sau khi nhấn chuột trái vào header, cờ _dragging phải bật")

	# Di chuyển chuột
	var motion_event := InputEventMouseMotion.new()
	motion_event.position = Vector2(200, 150)
	win._on_header_input(motion_event)
	_assert(win._moved, "Cửa sổ đã được đánh dấu là đã di chuyển (_moved = true)")

	# Bấm đúp để đưa về giữa
	var dbl_click := InputEventMouseButton.new()
	dbl_click.button_index = MOUSE_BUTTON_LEFT
	dbl_click.pressed = true
	dbl_click.double_click = true
	win._on_header_input(dbl_click)
	_assert(not win._moved, "Bấm đúp phải đưa _moved về false")
	_assert(win._panel.position.is_equal_approx(initial_pos), "Bấm đúp phải đưa cửa sổ về vị trí giữa ban đầu")

	win.close()
	_assert(not win.visible, "Cửa sổ phải ẩn khi close()")
	win.queue_free()
