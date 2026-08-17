class_name CafeEvent
extends RefCounted

## Sự kiện của ô Quán Cà phê và luật của nghề Nhân viên pha chế.
##
## Phần trước cửa cùng khuôn với mấy ô có nghề khác: lời dẫn, một tình huống bốc
## qua `SituationFilter`, rồi bảng tuyển dụng. Phần nghề chép đúng cách tính điểm
## và uy tín của Quán ăn, như tài liệu thiết kế dặn: học việc hai lượt, hợp đồng
## mười lượt, cạn uy tín là nghỉ, giữ được tay nghề tới cuối thì được mời ở lại.
##
## Chỗ khác hẳn ba nghề kia nằm ở cái quầy: một ly cà phê đi qua HAI CHẶNG chứ
## không phải một. Nguyên liệu vào máy (PHA, ĐÁNH, Ủ) ra THÀNH PHẨM — espresso,
## sữa bọt, trà đã ủ — rồi thành phẩm mới ráp vào cốc, có món còn ráp thêm
## nguyên liệu sống. Mỗi lần chạy máy là một lần canh thanh chỉnh, và điểm canh
## ấy dồn lại thành uy tín nghề của cả lượt.

const DATA_PATH := "res://data/cafe.json"

## Công trình mà sự kiện này gắn vào.
const BUILDING_ID := "cafe"

## Nghề mở ra từ đây.
const JOB := "cafe_staff"

## Cờ đánh dấu đã làm ở đây rồi. Quán không tuyển lại lần nữa.
const FORMER_FLAG := "cafe_former"

const SEEN_SITUATIONS := "cafe_situations"

## Hành động kết thúc lượt, phải khớp với id trong buildings.json.
const ACT_LEAVE := "cafe_leave"
const ACT_APPLY := "cafe_apply"
const ACT_SHIFT := "cafe_shift"

## Trang cửa sổ của phần trước cửa.
const PAGE_INTRO := "cafe_intro"
const PAGE_SITUATION := "cafe_situation"
const PAGE_JOB := "cafe_job"
const PAGE_APPLY_CONFIRM := "cafe_apply_confirm"
const PAGE_EXTEND := "cafe_extend"

## Mã lựa chọn của người chơi trong cửa sổ.
const PICK_ENTER := "cafe_enter"
const PICK_IGNORE := "cafe_ignore"
const PICK_LEAVE := "cafe_leave_pick"
const PICK_JOB := "cafe_job_pick"
const PICK_APPLY := "cafe_apply_pick"
const PICK_YES := "cafe_yes"
const PICK_NO := "cafe_no"

## Khoá của trạng thái công việc, cất trong `Player.work_state`.
const KEY_SHIFT := "shift"
const KEY_CONTRACT := "contract"
const KEY_SERVED := "served"
const KEY_EARNED := "earned"
const KEY_PEAKED := "peaked"
const KEY_PERFECT := "perfect"
const KEY_EXTENDED := "extended"
const KEY_OFFER := "offer"

static var _data: Dictionary


static func data() -> Dictionary:
	if _data.is_empty():
		var text := FileAccess.get_file_as_string(DATA_PATH)
		if text.is_empty():
			push_error("Không đọc được %s (mã lỗi %d)" % [DATA_PATH, FileAccess.get_open_error()])
			return {}
		var parsed: Variant = JSON.parse_string(text)
		if typeof(parsed) != TYPE_DICTIONARY:
			push_error("Nội dung %s không phải một đối tượng JSON hợp lệ" % DATA_PATH)
			return {}
		_data = parsed
	return _data


static func recruit() -> Dictionary:
	return data().get("recruit", {})


static func work() -> Dictionary:
	return data().get("work", {})


static func say(key: String) -> String:
	return I18n.text(work().get(key, ""))


static func zone_title(key: String) -> String:
	return I18n.text((work().get("zones", {}) as Dictionary).get(key, key))


# --- Kệ, máy, thành phẩm và mười ba món -------------------------------------

static func ingredients() -> Array:
	return data().get("ingredients", [])


static func stations() -> Array:
	return data().get("stations", [])


static func station_name(station_id: String) -> String:
	for entry: Dictionary in stations():
		if entry.get("id", "") == station_id:
			return I18n.text(entry.get("name", station_id))
	return station_id


## Thành phẩm trung gian: espresso, sữa bọt, trà đã ủ…
static func products() -> Array:
	return data().get("products", [])


static func product(product_id: String) -> Dictionary:
	for entry: Dictionary in products():
		if entry.get("id", "") == product_id:
			return entry
	return {}


static func drinks() -> Array:
	return data().get("drinks", [])


static func drink(drink_id: String) -> Dictionary:
	for entry: Dictionary in drinks():
		if entry.get("id", "") == drink_id:
			return entry
	return {}


static func drink_name(drink_id: String) -> String:
	return I18n.text(drink(drink_id).get("name", drink_id))


static func drink_price(drink_id: String) -> int:
	return int(drink(drink_id).get("price", 0))


## Những thứ phải có mặt trong cốc để ra món này: thành phẩm lẫn nguyên liệu sống.
static func drink_cup(drink_id: String) -> Array:
	return (drink(drink_id).get("cup", []) as Array).duplicate()


## Tên hiện trên màn hình của một thứ, dù nó là nguyên liệu hay thành phẩm.
static func item_name(item_id: String) -> String:
	for entry: Dictionary in ingredients():
		if entry.get("id", "") == item_id:
			return I18n.text(entry.get("name", item_id))
	var made := product(item_id)
	return I18n.text(made.get("name", item_id)) if not made.is_empty() else item_id


## Thành phẩm duy nhất làm được từ đúng chỗ nguyên liệu này ở máy này. Rỗng nếu
## chưa khớp công thức nào.
static func made_from(station: String, put: Array) -> String:
	for entry: Dictionary in products():
		if entry.get("station", "") != station:
			continue
		if _same_bag(entry.get("needs", []), put):
			return entry.get("id", "")
	return ""


## Ly duy nhất ráp được từ đúng chỗ này trong cốc. Rỗng nếu chưa thành ly nào.
static func cup_of(put: Array) -> String:
	for entry: Dictionary in drinks():
		if _same_bag(entry.get("cup", []), put):
			return entry.get("id", "")
	return ""


static func _same_bag(want: Array, put: Array) -> bool:
	if want.size() != put.size():
		return false
	var left: Array = want.duplicate()
	for id: String in put:
		var at := left.find(id)
		if at < 0:
			return false
		left.remove_at(at)
	return true


## Công thức một món viết thành mấy dòng cho người chơi đọc, đúng thứ tự phải
## làm: mấy bước chạy máy trước, rồi tới bước ráp cốc.
##
## Ví dụ Cappuccino ra ba dòng:
##   Cà phê + Nước → PHA → Espresso
##   Sữa tươi → ĐÁNH → Sữa bọt
##   Espresso + Sữa bọt → CỐC
static func recipe_lines(drink_id: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var cup := drink_cup(drink_id)
	if cup.is_empty():
		return out
	# Mỗi thành phẩm có mặt trong cốc kéo theo đúng một bước chạy máy.
	for item: String in cup:
		var made := product(item)
		if made.is_empty():
			continue
		var parts: PackedStringArray = []
		for raw: String in made.get("needs", []):
			parts.append(item_name(raw))
		out.append("%s → %s → %s" % [" + ".join(parts),
			station_name(made.get("station", "")), item_name(item)])
	var into: PackedStringArray = []
	for item: String in cup:
		into.append(item_name(item))
	out.append("%s → CỐC" % " + ".join(into))
	return out


## Mọi thứ cần cho một món, kể cả nguyên liệu nằm sâu trong thành phẩm. Kệ dùng
## danh sách này để biết chấm màu nào sáng cho đơn nào.
static func raw_needs(drink_id: String) -> Array:
	var out: Array = []
	for item: String in drink_cup(drink_id):
		var made := product(item)
		if made.is_empty():
			if not out.has(item):
				out.append(item)
			continue
		for raw: String in made.get("needs", []):
			if not out.has(raw):
				out.append(raw)
	return out


# --- Tình huống trước cửa ---------------------------------------------------

## Bộ lọc tình huống của quán cà phê. Xem `SituationFilter`.
static func filter(actor: Player) -> SituationFilter.Rule:
	return SituationFilter.rule(SEEN_SITUATIONS, data().get("situations", []),
		{SituationFilter.RECRUIT: can_apply(actor)}, JOB, data().get("filter", true))


static func situation(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	return SituationFilter.pick(filter(actor), actor, rng)


## Người này còn nộp hồ sơ vào quán được không. Đúng bằng điều kiện của hành động
## ACT_APPLY khai trong buildings.json.
static func can_apply(actor: Player) -> bool:
	return not actor.has_job() and not actor.has_flag(FORMER_FLAG)


# --- Trạng thái công việc ---------------------------------------------------

static func is_staff(actor: Player) -> bool:
	return actor != null and actor.job == JOB


static func work_state(actor: Player) -> Dictionary:
	return actor.work_state if actor != null else {}


static func salary() -> int:
	return int(work().get("salary", 85))


static func salary_extended() -> int:
	return int(work().get("salary_extended", 110))


static func lock_turns() -> int:
	return int(work().get("lock_turns", 10))


static func training_turns() -> int:
	return int(work().get("training_turns", 2))


static func extension_turns() -> int:
	return int(work().get("extension_turns", 5))


static func career_max() -> int:
	return int(work().get("career_max", 6))


static func bar_rounds() -> int:
	return int(work().get("bar_rounds", 4))


static func overtime_seconds() -> float:
	return float(work().get("overtime_seconds", 20.0))


static func order_colors() -> Array:
	return work().get("order_colors", [])


static func index_color(index: int) -> String:
	var list := order_colors()
	if list.is_empty():
		return "#b5744f"
	return String(list[index % list.size()])


static func shift_index(actor: Player) -> int:
	return int(work_state(actor).get(KEY_SHIFT, 0))


static func is_training(actor: Player) -> bool:
	return shift_index(actor) < training_turns()


static func is_watching(actor: Player) -> bool:
	return shift_index(actor) == 0


static func training_page(actor: Player) -> Dictionary:
	var lessons: Array = work().get("training", [])
	if not is_training(actor) or lessons.is_empty():
		return {}
	return lessons[clampi(shift_index(actor), 0, lessons.size() - 1)]


static func contract_turns(actor: Player) -> int:
	return int(work_state(actor).get(KEY_CONTRACT, lock_turns()))


## Lương một lượt. Uy tín nghề rơi xuống mức cảnh báo thì cắt một nửa.
static func wage(actor: Player) -> int:
	if actor == null:
		return 0
	if not is_staff(actor):
		return actor.salary
	if actor.career <= int(work().get("wage_cut_at", 2)):
		return int(round(float(actor.salary) * float(work().get("wage_cut_ratio", 0.5))))
	return actor.salary


static func may_extend(actor: Player) -> bool:
	return is_staff(actor) and not work_state(actor).get(KEY_EXTENDED, false) \
		and work_state(actor).get(KEY_PERFECT, false) \
		and actor.career >= career_max()


static func offer_open(actor: Player) -> bool:
	return is_staff(actor) and work_state(actor).get(KEY_OFFER, false)


# --- Thanh canh chỉnh -------------------------------------------------------

## Vạch chạy nhanh chừng nào ở lần canh thứ `round_index`.
static func bar_speed(round_index: int) -> float:
	var speeds: Array = work().get("bar_speeds", [1.0])
	return float(speeds[clampi(round_index, 0, speeds.size() - 1)])


## Điểm của một lần canh: `offset` là khoảng cách từ vạch tới tâm, tính theo phần
## chiều dài thanh. Càng sát tâm càng nhiều điểm.
static func bar_score(offset: float) -> int:
	var points: Array = work().get("bar_points", [100, 75, 45, 5])
	if offset <= float(work().get("bar_core", 0.045)):
		return int(points[0])
	if offset <= float(work().get("bar_good", 0.1)):
		return int(points[1])
	if offset <= float(work().get("bar_near", 0.175)):
		return int(points[2])
	return int(points[3])


## Bậc điểm của cả lượt canh chỉnh.
static func bar_band(total: int) -> Dictionary:
	for band: Dictionary in work().get("bar_bands", []):
		if total >= int(band.get("min", 0)):
			return band
	return {"career": 0, "text": ""}


# --- Đơn của khách ----------------------------------------------------------

static func order_count(actor: Player, rng: RandomNumberGenerator) -> int:
	if is_training(actor):
		return int(work().get("training_orders", 2))
	var grown := int(floor(float(shift_index(actor) - training_turns())
		* float(work().get("orders_growth", 0.5))))
	return rng.randi_range(int(work().get("npc_orders_min", 2)),
		int(work().get("npc_orders_max", 4))) + maxi(grown, 0)


## Khách vãng lai của máy, khi lượt trước không người chơi nào đặt đồ uống của
## quán — xem `dress_order()` cho đơn thật đi qua Ngon Go.
##
## `price` là giá niêm yết, dùng để tính doanh thu — không bao giờ bị đụng tới.
## `paid` là số tiền NHƯ THẺ ĐƠN GHI: nếu máy `actor` (người đang đứng quầy) đang
## nhiễm COS, con số này có thể lệch khỏi `price`, thuần làm cảnh. Món trên đơn
## thì luôn thật — khách vãng lai không phải người chơi nên không có máy nào để
## COS nướng sai TÊN món vào, xem chú thích tương ứng ở `TeaStallEvent.npc_orders()`.
static func npc_orders(actor: Player, rng: RandomNumberGenerator) -> Array:
	var pool := drinks()
	if pool.is_empty():
		return []
	var names: Array = work().get("customers", [])
	var out: Array = []
	for i in order_count(actor, rng):
		var entry: Dictionary = pool[rng.randi_range(0, pool.size() - 1)]
		var original_drink: String = entry.get("id", "")
		var order_id := "cafe%d" % i
		var price := int(entry.get("price", 0))
		var paid := price
		if actor != null:
			if Cos.order_mutation_field(order_id) == Cos.ORDER_FIELD_PRICE:
				paid = Cos.order_paid_seen(actor,
					Cos.order_field_key(order_id, "quay", "tien"), paid)
			else:
				var ids: Array = []
				for d: Dictionary in pool:
					ids.append(d.get("id", ""))
				entry = entry.duplicate()
				entry["id"] = Cos.order_dish_seen(actor,
					Cos.order_field_key(order_id, "quay", "mon"), original_drink, ids)
		out.append({
			"id": order_id,
			"drink": entry.get("id", ""),
			"customer": names[rng.randi_range(0, names.size() - 1)] if not names.is_empty()
				else "Khách",
			"color": index_color(i),
			"price": price,
			"paid": maxi(paid, 0),
			"_cos_original_item": original_drink,
			"_cos_original_paid": price,
			"served": "",
		})
	return out


## Khoác lên một đơn trần (chỉ có món, số lượng, người mua) đủ tên khách và
## tiền, đúng cách `RestaurantEvent.dress_order()` làm cho quán ăn — quầy cà
## phê nay cũng nhận đơn thật từ Ngon Go, mỗi đơn một món với số lượng tuỳ ý.
static func dress_order(actor: Player, raw: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var real_drink: String = raw.get("drink", "")
	var qty := maxi(int(raw.get("qty", 1)), 1)
	var buyer_id: String = raw.get("buyer", "")
	var names: Array = work().get("customers", [])
	var who: String = raw.get("customer", "")
	if who.is_empty():
		if not buyer_id.is_empty() and Game.players.has(buyer_id):
			who = Game.players[buyer_id].display_name
		elif not names.is_empty():
			who = names[rng.randi_range(0, names.size() - 1)]
		else:
			who = "Khách"

	var official := drink_price(real_drink)
	var order_id: String = raw.get("id", "")
	var shown_paid := int(raw.get("paid", official * qty))
	var shown_drink := real_drink
	var buyer: Player = Game.players.get(buyer_id, null) if not buyer_id.is_empty() else null
	# Đơn do hệ thống tự tạo (không có người mua là người chơi thực) KHÔNG bị COS can thiệp
	if buyer != null:
		var mutation_field := Cos.ORDER_FIELD_PRICE if shown_paid != official * qty \
			else Cos.order_mutation_field(order_id)
		var pool: Array = []
		for entry: Dictionary in drinks():
			pool.append(entry.get("id", ""))
		if mutation_field == Cos.ORDER_FIELD_PRICE:
			shown_paid = Cos.order_paid_seen(buyer, Cos.order_field_key(order_id, "mua", "tien"),
				shown_paid)
		else:
			shown_drink = Cos.order_dish_seen(buyer, Cos.order_field_key(order_id, "mua", "mon"),
				shown_drink, pool)
		if actor != null and mutation_field == Cos.ORDER_FIELD_PRICE:
			shown_paid = Cos.order_paid_seen(actor, Cos.order_field_key(order_id, "quay", "tien"),
				shown_paid)
		elif actor != null:
			shown_drink = Cos.order_dish_seen(actor, Cos.order_field_key(order_id, "quay", "mon"),
				shown_drink, pool)
		var cos_touched := Cos.infected(buyer) or (actor != null and Cos.infected(actor))
		if cos_touched and mutation_field == Cos.ORDER_FIELD_PRICE \
				and shown_paid == official * qty:
			shown_paid = official * qty + 1
		elif cos_touched and mutation_field == Cos.ORDER_FIELD_ITEM:
			shown_drink = Cos.ensure_different_order_item(shown_drink, real_drink, pool, order_id)
	return {
		"id": order_id,
		"drink": shown_drink,
		"qty": qty,
		"buyer": buyer_id,
		"customer": who,
		"price": official,
		"paid": maxi(shown_paid, 0),
		"_cos_original_item": real_drink,
		"_cos_original_paid": official * qty,
		"served": "",
	}


static func cup_matches(order: Dictionary, drink_id: String) -> bool:
	return order.get("drink", "") == drink_id


# --- Giai đoạn Thực thi -----------------------------------------------------

static func resolve_leave(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	var rule := filter(actor)
	SituationFilter.note(rule, actor, SituationFilter.pick(rule, actor, rng))
	return {"text": "Bạn rời khỏi quán cà phê."}


static func resolve_apply(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	var rule := filter(actor)
	SituationFilter.note(rule, actor, SituationFilter.pick(rule, actor, rng))

	actor.job = JOB
	actor.job_level = 1
	actor.job_turns = 0
	actor.salary = salary()
	actor.career = int(work().get("career_start", 4))
	actor.start_busy(Player.BUSY_WORK, lock_turns())
	actor.work_state = {
		KEY_SHIFT: 0,
		KEY_CONTRACT: lock_turns(),
		KEY_SERVED: 0,
		KEY_EARNED: 0,
		KEY_PEAKED: false,
		KEY_PERFECT: true,
		KEY_EXTENDED: false,
		KEY_OFFER: false,
	}
	return {"ok": true, "text": recruit().get("hired", "")}


## Khép lại một lượt đứng quầy.
##
## `report` gồm:
##   served     — id đơn -> mã đồ uống đã mang tới thẻ đơn ấy
##   bar_scores — điểm của từng lần canh thanh chỉnh trong cả lượt
##   left       — còn mấy khách chưa có đồ uống lúc hết giờ làm bù
static func resolve_shift(actor: Player, orders: Array, report: Dictionary) -> Dictionary:
	var state: Dictionary = actor.work_state
	if state.is_empty():
		return {"ok": true, "text": ""}

	var lesson := training_page(actor)
	if not lesson.is_empty() and lesson.get("watch", false):
		state[KEY_SHIFT] = int(state.get(KEY_SHIFT, 0)) + 1
		state[KEY_EARNED] = int(state.get(KEY_EARNED, 0)) + wage(actor)
		actor.work_state = state
		actor.spend_busy_turn()
		return {
			"ok": true,
			"title": lesson.get("title", ""),
			"text": lesson.get("closing", ""),
			"career": actor.career,
		}

	var lines: PackedStringArray = []
	var served: Dictionary = report.get("served", {})
	var right := 0
	var wrong := 0
	for order: Dictionary in orders:
		var cup: String = served.get(order.get("id", ""), "")
		if cup.is_empty():
			continue
		order["served"] = cup
		if cup_matches(order, cup):
			right += 1
		else:
			wrong += 1

	var fine := int(work().get("overtime_penalty", 1))
	if right > 0:
		lines.append(say("served_note") % right)
	if wrong > 0:
		lines.append(say("wrong_note") % wrong)
	var left := int(report.get("left", 0))
	if left > 0:
		lines.append(say("missed_note") % [left, fine])
	var delta := -(fine if left > 0 else 0)

	# Điểm canh thanh chỉnh của cả lượt, quy về thang bốn lần canh cho công bằng
	# giữa hôm đông khách và hôm vắng.
	var hits: Array = report.get("bar_scores", [])
	if hits.is_empty():
		if right == 0 and wrong == 0 and left == 0:
			lines.append(say("idle_shift"))
	else:
		var total := 0
		for value: int in hits:
			total += int(value)
		var scaled := int(round(float(total) * float(bar_rounds()) / float(hits.size())))
		var band := bar_band(scaled)
		delta += int(band.get("career", 0))
		lines.append(say("bar_note") % [total, hits.size(), band.get("text", "")])

	state[KEY_SERVED] = int(state.get(KEY_SERVED, 0)) + right
	actor.career = clampi(actor.career + delta,
		int(work().get("career_floor", 0)), career_max())
	if actor.career >= career_max():
		state[KEY_PEAKED] = true
	elif state.get(KEY_PEAKED, false):
		state[KEY_PERFECT] = false
	state[KEY_SHIFT] = int(state.get(KEY_SHIFT, 0)) + 1
	state[KEY_EARNED] = int(state.get(KEY_EARNED, 0)) + wage(actor)
	actor.work_state = state

	var outcome := {
		"ok": true,
		"title": say("wrap_title"),
		"text": "\n".join(lines),
		"career": actor.career,
		"career_delta": delta,
	}

	# Cạn uy tín nghề là nghỉ ngay, không chờ hết hợp đồng.
	if actor.career <= 0:
		outcome["title"] = say("fired_title")
		outcome["text"] = "%s\n\n%s" % [outcome["text"], say("fired")]
		outcome["fired"] = true
		actor.change_reputation(-int(work().get("fired_reputation", 15)))
		end_job(actor)
		return outcome

	actor.spend_busy_turn()
	if int(state[KEY_SHIFT]) >= contract_turns(actor):
		if may_extend(actor):
			state[KEY_OFFER] = true
			actor.work_state = state
			outcome["offer"] = true
			outcome["title"] = say("extend_title")
			return outcome
		outcome["title"] = say("finished_title")
		outcome["text"] = "%s\n\n%s" % [outcome["text"],
			String(say("finished")) % int(state.get(KEY_EARNED, 0))]
		outcome["done"] = true
		end_job(actor)
	elif int(state[KEY_SHIFT]) == training_turns():
		var told: Dictionary = work().get("training_done", {})
		outcome["title"] = told.get("title", "")
		outcome["text"] = "%s\n\n%s" % [outcome["text"],
			String(told.get("text", "")) % [int(overtime_seconds()), fine]]
		outcome["training_done"] = true
	return outcome


static func resolve_extend(actor: Player, accept: bool) -> Dictionary:
	if not offer_open(actor):
		return {"ok": true, "text": ""}
	if not accept:
		var farewell := {
			"ok": true,
			"title": say("finished_title"),
			"text": String(say("finished")) % int(work_state(actor).get(KEY_EARNED, 0)),
			"done": true,
		}
		end_job(actor)
		return farewell
	var state: Dictionary = actor.work_state
	state[KEY_CONTRACT] = int(state.get(KEY_CONTRACT, lock_turns())) + extension_turns()
	state[KEY_EXTENDED] = true
	state[KEY_OFFER] = false
	actor.work_state = state
	actor.salary = salary_extended()
	actor.start_busy(Player.BUSY_WORK, extension_turns())
	return {
		"ok": true,
		"title": say("extend_title"),
		"text": String(say("extended")) % [extension_turns(), salary_extended()],
	}


static func end_job(actor: Player) -> void:
	actor.job = Player.NO_JOB
	actor.former_job = JOB
	actor.job_level = 0
	actor.salary = 0
	actor.career = 0
	actor.job_turns = 0
	actor.busy_kind = ""
	actor.busy_left = 0
	actor.work_state = {}
	actor.add_flag(FORMER_FLAG)
	SituationFilter.reset(actor, SEEN_SITUATIONS)


# --- Trang cửa sổ của phần trước cửa ----------------------------------------

static func opening_page(_actor: Player) -> String:
	return PAGE_INTRO


static func page(page_id: String, actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	match page_id:
		PAGE_INTRO:
			return {
				"title": "Quán Cà phê",
				"body": data().get("intro", ""),
				"choices": [
					{"id": PICK_ENTER, "label": "Vào quán"},
					{"id": PICK_IGNORE, "label": "Đi tiếp"},
				],
			}

		PAGE_SITUATION:
			var picked := situation(actor, rng)
			var choices: Array = []
			if picked.get("recruit", false):
				choices.append({"id": PICK_JOB, "label": "Đọc bảng tuyển dụng"})
			choices.append({"id": PICK_LEAVE, "label": "Rời đi"})
			return {
				"title": picked.get("title", "Quán Cà phê"),
				"body": picked.get("text", ""),
				"choices": choices,
			}

		PAGE_JOB:
			return {
				"title": recruit().get("title", ""),
				"body": String(recruit().get("notice", "")) % [lock_turns(), salary()],
				"choices": [
					{"id": PICK_APPLY, "label": "Đăng ký ứng tuyển"},
					{"id": PICK_LEAVE, "label": "Rời đi"},
				],
			}

		PAGE_APPLY_CONFIRM:
			return {
				"title": "Xác nhận ứng tuyển",
				"body": String(recruit().get("confirm", "")) % [lock_turns(), salary(),
					int(work().get("career_start", 4)), career_max()],
				"choices": [
					{"id": PICK_YES, "label": "Ký hợp đồng"},
					{"id": PICK_NO, "label": "Để nghĩ thêm"},
				],
			}

		PAGE_EXTEND:
			return {
				"title": say("extend_title"),
				"body": String(say("extend_text")) % [extension_turns(), salary_extended()],
				"choices": [
					{"id": PICK_YES, "label": say("extend_yes")},
					{"id": PICK_NO, "label": say("extend_no")},
				],
			}

	return {}
