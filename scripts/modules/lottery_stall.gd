class_name LotteryStall
extends RefCounted

## Quản lý sự kiện và cơ chế "Quầy sổ số":
## - Không ép người chơi dừng lại khi đi ngang qua.
## - Khi dừng lại hoặc vào ô sẽ xuất hiện cửa sổ với 50 mã số ngẫu nhiên (5 hàng x 10 cột).
## - Mỗi người chơi CHỈ ĐƯỢC THAM GIA DUY NHẤT 1 LẦN trong suốt ván chơi.
## - 3 lượt đầu tiên miễn phí cho mỗi người chơi; mỗi vé mua thêm giá 150 $.
## - Cơ cấu giải thưởng trong 50 mã số:
##   + 1 Giải Độc Đắc: 999 $
##   + 2 Giải Nhất: 666 $ mỗi giải
##   + 3 Giải Nhì: 333 $ mỗi giải
##   + 4 Giải Ba: 1 $ kèm 1 ly Trà đá mỗi giải (gửi vào túi đồ khi nhận)
##   + 40 mã số không trúng thưởng
## - Sau 4 lượt kể từ khi mua, hệ thống gửi thư thông báo kết quả vào FLOW (kèm nút Nhận thưởng).
## - Hoạt động được ghi vào Lịch sử hoạt động để người chơi có thể đăng lên BUBBLE.

const SCENERY_ID := "lottery_stall"
const TICKET_PRICE := 150
const FREE_TICKETS_TOTAL := 3
const DELAY_ROUNDS := 4
const TOTAL_NUMBERS := 50
const ROWS := 5
const COLS := 10

const FLAG_FREE_USED_PREFIX := "cos_lottery_free_used_"
const FLAG_LOTTERY_DONE := "lottery_participated"

const PRIZE_JACKPOT := 999
const PRIZE_FIRST := 666
const PRIZE_SECOND := 333
const PRIZE_THIRD_MONEY := 1


## Kiểm tra ô có phải Quầy sổ số không
static func is_lottery_tile(tile: Tile) -> bool:
	if tile == null:
		return false
	return tile.scenery_id == SCENERY_ID or tile.display_name == "Quầy sổ số"


## Tìm ô Quầy sổ số trên bàn cờ
static func find_tile(board: Board) -> Tile:
	if board == null:
		return null
	for t: Tile in board.tiles:
		if is_lottery_tile(t):
			return t
	return null


## Lấy toạ độ ô Quầy sổ số trên bàn cờ
static func get_stall_coord(board: Board) -> Vector2i:
	if board == null:
		return Vector2i(-1, -1)
	var t := find_tile(board)
	if t != null:
		return t.coord
	return Vector2i(-1, -1)


## Lấy nội dung chia sẻ bài đăng về Quầy sổ số
static func get_share_text(board: Board = null, fallback_coord: Vector2i = Vector2i(-1, -1)) -> String:
	var coord := fallback_coord
	if coord.x < 0 and board != null:
		coord = get_stall_coord(board)
	var coord_text := "[tọa độ]"
	if coord.x >= 0:
		coord_text = Board.coord_label(coord)
	return "Tại ô %s đang có sự kiện Quầy sổ số với 3 lượt quay miễn phí. Giải thưởng có giá trị từ 12$ đến 999$, tùy theo kết quả. Nếu bạn muốn thử vận may, hãy đến ô %s để tham gia. Ba lượt đầu tiên hoàn toàn miễn phí, vì vậy đừng bỏ lỡ cơ hội nhận được phần thưởng hấp dẫn này." % [coord_text, coord_text]


## Kiểm tra người chơi đã từng tham gia Quầy sổ số chưa (chỉ được tham gia 1 lần)
static func has_participated(actor: Player) -> bool:
	if actor == null:
		return false
	return actor.has_flag(FLAG_LOTTERY_DONE)


## Lấy số lượt miễn phí đã dùng của người chơi
static func free_tickets_used(actor: Player) -> int:
	if actor == null:
		return 0
	for f: String in actor.flags:
		if f.begins_with(FLAG_FREE_USED_PREFIX):
			return int(f.trim_prefix(FLAG_FREE_USED_PREFIX))
	return 0


## Số lượt miễn phí còn lại
static func free_tickets_left(actor: Player) -> int:
	return maxi(0, FREE_TICKETS_TOTAL - free_tickets_used(actor))


## Thêm số vé miễn phí đã dùng
static func use_free_tickets(actor: Player, count: int) -> void:
	if actor == null or count <= 0:
		return
	var current := free_tickets_used(actor)
	var new_used := current + count
	for f: String in actor.flags.duplicate():
		if f.begins_with(FLAG_FREE_USED_PREFIX):
			actor.flags.erase(f)
	actor.flags.append("%s%d" % [FLAG_FREE_USED_PREFIX, new_used])


## Sinh danh sách 50 mã số ngẫu nhiên và giải thưởng của phiên này cho người chơi
static func generate_session(actor: Player, round_number: int, match_seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	var player_id := actor.id if actor != null else "guest"
	rng.seed = hash("%d:lottery-stall:%s:%d" % [match_seed, player_id, round_number])

	# Sinh 50 mã số phân biệt gồm 4 chữ số
	var pool_numbers: Array[int] = []
	for i in range(1000, 9999):
		pool_numbers.append(i)

	for i in range(pool_numbers.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := pool_numbers[i]
		pool_numbers[i] = pool_numbers[j]
		pool_numbers[j] = tmp

	var codes: Array[String] = []
	for i in 50:
		codes.append(str(pool_numbers[i]))

	# Bốc 10 chỉ số giải thưởng
	var indices: Array[int] = []
	for i in 50:
		indices.append(i)
	for i in range(indices.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := indices[i]
		indices[i] = indices[j]
		indices[j] = tmp

	var jackpot_code := codes[indices[0]]
	var first_codes: Array[String] = [codes[indices[1]], codes[indices[2]]]
	var second_codes: Array[String] = [codes[indices[3]], codes[indices[4]], codes[indices[5]]]
	var third_codes: Array[String] = [codes[indices[6]], codes[indices[7]], codes[indices[8]], codes[indices[9]]]

	return {
		"codes": codes,
		"jackpot": jackpot_code,
		"first": first_codes,
		"second": second_codes,
		"third": third_codes,
	}


## Tính tiền mua vé
static func calculate_cost(actor: Player, ticket_count: int) -> Dictionary:
	var free_left := free_tickets_left(actor)
	var free_taken := mini(ticket_count, free_left)
	var buy_taken := ticket_count - free_taken
	var cost := buy_taken * TICKET_PRICE
	return {
		"free_left": free_left,
		"free_taken": free_taken,
		"buy_taken": buy_taken,
		"cost": cost,
	}


## Người chơi xác nhận mua/chọn các mã số
static func confirm_selection(actor: Player, selected_codes: Array[String], session: Dictionary,
		round_number: int, match_seed: int, world_date: String) -> Dictionary:
	if actor == null or selected_codes.is_empty():
		return {"ok": false, "reason": "Chưa chọn mã số nào."}

	if has_participated(actor):
		return {"ok": false, "reason": "Bạn đã tham gia Quầy sổ số rồi (mỗi người chơi chỉ được tham gia duy nhất 1 lần)."}

	var cost_info := calculate_cost(actor, selected_codes.size())
	var cost: int = cost_info["cost"]
	if actor.money < cost:
		return {"ok": false, "reason": "Bạn không đủ tiền để mua thêm vé (cần %d $, hiện có %d $)." % [cost, actor.money]}

	# Trừ tiền
	if cost > 0:
		actor.money -= cost

	# Dùng vé miễn phí
	var free_taken: int = cost_info["free_taken"]
	if free_taken > 0:
		use_free_tickets(actor, free_taken)

	# Đánh dấu đã tham gia
	actor.add_flag(FLAG_LOTTERY_DONE)

	# Tính kết quả trúng thưởng
	var won_jackpot: Array[String] = []
	var won_first: Array[String] = []
	var won_second: Array[String] = []
	var won_third: Array[String] = []

	var jackpot_code: String = session.get("jackpot", "")
	var first_codes: Array = session.get("first", [])
	var second_codes: Array = session.get("second", [])
	var third_codes: Array = session.get("third", [])

	var total_money := 0
	var total_tea := 0

	for code: String in selected_codes:
		if code == jackpot_code:
			won_jackpot.append(code)
			total_money += PRIZE_JACKPOT
		elif first_codes.has(code):
			won_first.append(code)
			total_money += PRIZE_FIRST
		elif second_codes.has(code):
			won_second.append(code)
			total_money += PRIZE_SECOND
		elif third_codes.has(code):
			won_third.append(code)
			total_money += PRIZE_THIRD_MONEY
			total_tea += 1

	var target_round := round_number + DELAY_ROUNDS
	var order_data := {
		"order_id": "lottery_%s_%d_%d" % [actor.id, round_number, selected_codes.size()],
		"buy_round": round_number,
		"target_round": target_round,
		"buy_date": world_date,
		"selected_codes": selected_codes.duplicate(),
		"session": session.duplicate(true),
		"won_jackpot": won_jackpot,
		"won_first": won_first,
		"won_second": won_second,
		"won_third": won_third,
		"total_money": total_money,
		"total_tea": total_tea,
	}

	# Lưu vào danh sách chờ kết quả
	actor.flags.append("lottery_order::" + JSON.stringify(order_data))

	# Ghi vào Lịch sử hoạt động (để có thể chia sẻ/đăng lên BUBBLE)
	var coord_text := Board.coord_label(actor.coord)
	actor.remember({
		"id": "lottery_log_%s_%d" % [actor.id, round_number],
		"date": world_date,
		"time": "quay_so",
		"coord": actor.coord,
		"kind": "event",
		"text": "Tại ô %s đang có sự kiện Quầy sổ số với 3 lượt quay miễn phí. Giải thưởng có giá trị từ 12$ đến 999$, tùy theo kết quả. Nếu bạn muốn thử vận may, hãy đến ô %s để tham gia. Ba lượt đầu tiên hoàn toàn miễn phí, vì vậy đừng bỏ lỡ cơ hội nhận được phần thưởng hấp dẫn này." % [coord_text, coord_text],
	})

	return {
		"ok": true,
		"target_round": target_round,
		"delay": DELAY_ROUNDS,
		"selected_count": selected_codes.size(),
		"cost": cost,
		"text": "Bạn đã chọn thành công %d mã số.\n\nKết quả sẽ được gửi vào FLOW sau %d lượt nữa." % [selected_codes.size(), DELAY_ROUNDS],
	}


## Kiểm tra và phát thư kết quả khi đến lượt target_round
static func process_deliveries(actor: Player, current_round: int, world_date: String, time_text: String) -> Array[Dictionary]:
	if actor == null:
		return []
	var delivered: Array[Dictionary] = []
	for f: String in actor.flags.duplicate():
		if not f.begins_with("lottery_order::"):
			continue
		var json_str := f.trim_prefix("lottery_order::")
		var order_data: Variant = JSON.parse_string(json_str)
		if not order_data is Dictionary:
			continue
		var target_round: int = int((order_data as Dictionary).get("target_round", 0))
		if current_round >= target_round:
			actor.flags.erase(f)
			var letter := _build_result_letter(actor, order_data as Dictionary, current_round, world_date, time_text)
			actor.receive_letter(letter)
			delivered.append(letter)
	return delivered


## Xây dựng bức thư thông báo kết quả và nhận thưởng
static func _build_result_letter(actor: Player, order: Dictionary, current_round: int,
		world_date: String, time_text: String) -> Dictionary:
	var selected_codes: Array = order.get("selected_codes", [])
	var session: Dictionary = order.get("session", {})
	var won_jackpot: Array = order.get("won_jackpot", [])
	var won_first: Array = order.get("won_first", [])
	var won_second: Array = order.get("won_second", [])
	var won_third: Array = order.get("won_third", [])
	var total_money: int = int(order.get("total_money", 0))
	var total_tea: int = int(order.get("total_tea", 0))

	var body := "KẾT QUẢ QUAY THƯỞNG QUẦY SỔ SỐ MAY MẮN\n\n"
	body += "────────────────────\n"
	body += "Các mã số bạn đã chọn (%d mã):\n%s\n\n" % [selected_codes.size(), ", ".join(selected_codes)]
	body += "BẢNG KẾT QUẢ QUAY THƯỞNG:\n"
	body += "🌟 Giải Độc Đắc (999 $): %s\n" % session.get("jackpot", "")
	body += "🥇 Giải Nhất (666 $): %s\n" % ", ".join(session.get("first", []))
	body += "🥈 Giải Nhì (333 $): %s\n" % ", ".join(session.get("second", []))
	body += "🥉 Giải Ba (1 $ + 1 ly Trà đá): %s\n\n" % ", ".join(session.get("third", []))
	body += "────────────────────\n"

	var won_any := total_money > 0 or total_tea > 0
	if won_any:
		body += "🎉 CHÚC MỪNG BẠN ĐÃ TRÚNG THƯỞNG!\n"
		if not won_jackpot.is_empty():
			body += "• 1x Giải Độc Đắc: %s (+999 $)\n" % ", ".join(won_jackpot)
		if not won_first.is_empty():
			body += "• %dx Giải Nhất: %s (+%d $)\n" % [won_first.size(), ", ".join(won_first), won_first.size() * PRIZE_FIRST]
		if not won_second.is_empty():
			body += "• %dx Giải Nhì: %s (+%d $)\n" % [won_second.size(), ", ".join(won_second), won_second.size() * PRIZE_SECOND]
		if not won_third.is_empty():
			body += "• %dx Giải Ba: %s (+%d $ và %d ly Trà đá)\n" % [won_third.size(), ", ".join(won_third), won_third.size() * PRIZE_THIRD_MONEY, total_tea]
		body += "\nTổng phần thưởng: %d $" % total_money
		if total_tea > 0:
			body += " kèm %d ly Trà đá (sẽ được chuyển vào túi đồ)." % total_tea
		body += "\n\nHãy bấm [Nhận thưởng] bên dưới để nhận phần thưởng vào ví và túi đồ."
	else:
		body += "Rất tiếc, các mã số bạn chọn chưa trúng giải trong đợt này. Chúc bạn may mắn ở những lần thử vận may tiếp theo!"

	var reward: Dictionary = {}
	if total_money > 0:
		reward["money"] = total_money
	if total_tea > 0:
		reward["item"] = {
			"id": "tra_da",
			"name": "Trà đá",
			"count": total_tea,
			"hunger": 0,
			"thirst": 25,
		}

	var letter_id: String = order.get("order_id", "lottery_res_%d" % current_round)
	return {
		"id": letter_id,
		"kind": Inbox.KIND_STORY if won_any else Inbox.KIND_SYSTEM,
		"from": "Quầy sổ số",
		"subject": "Kết quả quay thưởng Quầy sổ số — Lượt %d" % current_round,
		"body": body,
		"state": Inbox.STATE_DONE if won_any else Inbox.STATE_CLAIMED,
		"round": current_round,
		"date": world_date,
		"time": time_text,
		"read": false,
		"mission": "",
		"reward": reward,
		"accept_label": "",
		"decline_label": "",
		"claim_label": "Nhận thưởng" if won_any else "",
		"reply": "Bạn đã nhận phần thưởng từ Quầy sổ số thành công!" if won_any else "",
		"link": "",
	}
