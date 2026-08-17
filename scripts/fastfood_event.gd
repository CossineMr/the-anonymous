class_name FastfoodEvent
extends RefCounted

## Sự kiện của ô Nhà hàng Thức ăn nhanh và luật của nghề Nhân viên Fast Food.
##
## Cùng khuôn với ô Quán ăn ở phần trước cửa — lời dẫn, một tình huống bốc mỗi
## lượt theo vòng, rồi bảng tuyển dụng — và cũng có một màn hình làm việc riêng
## thay chỗ bàn ô. Nhưng nghề thì khác hẳn Quán ăn ở ba chỗ:
##
##   * KHÔNG có trần số đơn. Lượt trước bao nhiêu người đặt thì lượt này bấy
##     nhiêu đơn nằm chờ, và tất cả đều là trách nhiệm của nhân viên.
##   * KHÔNG phải đổi menu. Danh sách hai mươi món đứng yên suốt ca.
##   * Đóng gói bằng VÒNG TRÒN THU NHỎ chứ không phải thanh gia tốc: vòng co dần
##     vào tâm, càng sát tâm càng nhiều điểm, nhưng chạm tâm là bung lại từ đầu.
##
## Lớp này giữ toàn bộ LUẬT và không đụng tới giao diện. Cũng như bên Quán ăn,
## kết quả một ca không dựng lại được từ hạt giống — nó nằm ở tay người chơi —
## nên máy của người làm gói thành bản báo cáo rồi phát cho cả bàn.

const DATA_PATH := "res://data/fastfood.json"

## Công trình mà sự kiện này gắn vào.
const BUILDING_ID := "restaurant2"

## Nghề mở ra từ đây.
const JOB := "fastfood_staff"

## Cờ đánh dấu đã làm ở đây rồi. Bị đuổi hay đi hết hợp đồng thì cũng mang cờ
## này, và cửa hàng không nhận lại.
const FORMER_FLAG := "fastfood_former"

const SEEN_SITUATIONS := "fastfood_situations"

## Hành động kết thúc lượt, phải khớp với id trong buildings.json.
const ACT_LEAVE := "fast_leave"
const ACT_APPLY := "fast_apply"
const ACT_SHIFT := "fast_shift"

## Trang cửa sổ của phần trước cửa.
const PAGE_INTRO := "fast_intro"
const PAGE_SITUATION := "fast_situation"
const PAGE_JOB := "fast_job"
const PAGE_APPLY_CONFIRM := "fast_apply_confirm"
const PAGE_EXTEND := "fast_extend"

## Mã lựa chọn của người chơi trong cửa sổ.
const PICK_ENTER := "fast_enter"
const PICK_IGNORE := "fast_ignore"
const PICK_LEAVE := "fast_leave_pick"
const PICK_JOB := "fast_job_pick"
const PICK_APPLY := "fast_apply_pick"
const PICK_YES := "fast_yes"
const PICK_NO := "fast_no"
const PICK_CLOSE := "fast_close"

## Cách người chơi xử lý một đơn. Chỉ còn một lối: nhận đơn rồi làm. Nút báo lỗi
## thanh toán đã bỏ.
const TAKE_NONE := ""
const TAKE_SERVE := "serve"

## Khoá của trạng thái công việc, cất trong `Player.work_state`.
const KEY_SHIFT := "shift"
const KEY_CONTRACT := "contract"
const KEY_SERVED := "served"
const KEY_PEAKED := "peaked"
const KEY_PERFECT := "perfect"
const KEY_EXTENDED := "extended"
const KEY_OFFER := "offer"

## Doanh thu đơn hàng của lượt vừa rồi, để lượt sau trả phần trăm cho người đã
## được giữ lại. Chỉ có nghĩa sau khi gia hạn.
const KEY_REVENUE := "revenue"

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


static func zone_title(key: String) -> String:
	return (work().get("zones", {}) as Dictionary).get(key, key)


static func say(key: String) -> String:
	return I18n.text(work().get(key, ""))


# --- Hai mươi món của cửa hàng ----------------------------------------------

static func dishes() -> Array:
	return data().get("dishes", [])


static func dish(dish_id: String) -> Dictionary:
	for entry: Dictionary in dishes():
		if entry.get("id", "") == dish_id:
			return entry
	return {}


static func dish_name(dish_id: String) -> String:
	return I18n.text(dish(dish_id).get("name", dish_id))


static func dish_price(dish_id: String) -> int:
	return int(dish(dish_id).get("price", 0))


static func has_dish(dish_id: String) -> bool:
	return not dish(dish_id).is_empty()


## Bốc `count` món khác nhau trong hai mươi món.
static func pick_dishes(avoid: Array, count: int, rng: RandomNumberGenerator) -> Array:
	var bag: Array = []
	for entry: Dictionary in dishes():
		if not avoid.has(entry.get("id", "")):
			bag.append(entry.get("id", ""))
	for i in range(bag.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var keep: Variant = bag[i]
		bag[i] = bag[j]
		bag[j] = keep
	return bag.slice(0, mini(count, bag.size()))


# --- Tình huống trước cửa ---------------------------------------------------

## Bộ lọc tình huống của cửa hàng. Xem `SituationFilter`.
static func filter(actor: Player) -> SituationFilter.Rule:
	return SituationFilter.rule(SEEN_SITUATIONS, data().get("situations", []),
		{SituationFilter.RECRUIT: can_apply(actor)}, JOB, data().get("filter", true))


## Tình huống của lượt này khi người chơi bước vào cửa hàng.
static func situation(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	return SituationFilter.pick(filter(actor), actor, rng)


static func can_apply(actor: Player) -> bool:
	return not actor.has_job() and not actor.has_flag(FORMER_FLAG)


# --- Trạng thái công việc ---------------------------------------------------

static func is_staff(actor: Player) -> bool:
	return actor != null and actor.job == JOB


static func work_state(actor: Player) -> Dictionary:
	return actor.work_state if actor != null else {}


static func training_turns() -> int:
	return int(work().get("training_turns", 2))


static func lock_turns() -> int:
	return int(work().get("lock_turns", 10))


static func extension_turns() -> int:
	return int(work().get("extension_turns", 5))


static func career_max() -> int:
	return int(work().get("career_max", 6))


static func overtime_seconds() -> float:
	return float(work().get("overtime_seconds", 20.0))


static func pack_rounds() -> int:
	return int(work().get("pack_rounds", 4))


static func items_max() -> int:
	return int(work().get("order_items_max", 2))


## Năm màu khung đơn. Hàng đợi không có trần nên màu xoay vòng khi quá năm đơn.
static func order_colors() -> Array:
	return work().get("order_colors", [])


static func index_color(index: int) -> String:
	var list := order_colors()
	if list.is_empty():
		return "#f2c531"
	return String(list[index % list.size()])


static func shift_index(actor: Player) -> int:
	return int(work_state(actor).get(KEY_SHIFT, 0))


static func is_training(actor: Player) -> bool:
	return shift_index(actor) < training_turns()


## Lượt tập sự đầu chỉ đứng xem, không phải tự tay làm gì.
static func is_watching(actor: Player) -> bool:
	return shift_index(actor) == 0


## Lời dẫn của lượt tập sự đang tới, rỗng nếu đã qua thời tập sự.
static func training_page(actor: Player) -> Dictionary:
	var lessons: Array = work().get("training", [])
	if not is_training(actor) or lessons.is_empty():
		return {}
	return lessons[clampi(shift_index(actor), 0, lessons.size() - 1)]


static func contract_turns(actor: Player) -> int:
	return int(work_state(actor).get(KEY_CONTRACT, lock_turns()))


## Lương thực nhận một lượt.
##
## Uy tín nghề rơi xuống mức cảnh báo thì cắt một nửa. Người đã được giữ lại thì
## lương nền cao hơn, và còn được hưởng phần trăm doanh thu đơn hàng của lượt
## trước — đó là chỗ nhu cầu Fast Food của cả bàn chảy thẳng vào ví người làm.
static func wage(actor: Player) -> int:
	if not is_staff(actor):
		return actor.salary
	var pay := actor.salary + revenue_bonus(actor)
	if actor.career <= int(work().get("wage_cut_at", 2)):
		return int(round(float(pay) * float(work().get("wage_cut_ratio", 0.5))))
	return pay


## Phần trăm doanh thu đơn hàng lượt trước, chỉ trả cho người đã nhận lời ở lại.
static func revenue_bonus(actor: Player) -> int:
	if not work_state(actor).get(KEY_EXTENDED, false):
		return 0
	return int(round(float(work_state(actor).get(KEY_REVENUE, 0))
		* float(work().get("revenue_share", 0.3))))


static func may_extend(actor: Player) -> bool:
	return is_staff(actor) and not work_state(actor).get(KEY_EXTENDED, false) \
		and work_state(actor).get(KEY_PERFECT, false) \
		and actor.career >= career_max()


static func offer_open(actor: Player) -> bool:
	return is_staff(actor) and work_state(actor).get(KEY_OFFER, false)


# --- Đơn hàng ---------------------------------------------------------------

## Khách của máy cho một lượt, khi lượt trước không ai đặt Fast Food.
##
## Đơn ảo có cấu trúc y hệt đơn thật, nên nhìn vào hàng đợi thì không phân biệt
## được — người chơi lúc nào cũng có việc mà làm.
static func npc_orders(rng: RandomNumberGenerator) -> Array:
	var count := rng.randi_range(int(work().get("npc_orders_min", 1)),
		int(work().get("npc_orders_max", 3)))
	var out: Array = []
	for i in count:
		var many := 2 if rng.randf() < 0.45 else 1
		out.append({"items": pick_dishes([], mini(many, items_max()), rng), "buyer": ""})
	return out


## Khoác lên một đơn trần đủ tên khách và số tiền.
##
## `total` giữ nguyên tổng tiền của đơn gốc. Nhờ vậy nếu COS đổi món thì nó không
## kéo theo đổi luôn một loại thông tin thứ hai là giá. `items` hoặc `paid` có thể
## sẵn vào qua hai lớp độc lập, giống hệt cách `RestaurantEvent.dress_order()` làm:
##
##   lớp khách mua — nếu người đặt là một người chơi và máy HỌ đang nhiễm;
##   lớp người đứng quầy — nếu máy `actor` (người đang đọc đơn này) đang nhiễm.
##
## Nhân viên đóng gói đúng những món ghi trên đơn là đóng "đúng" theo mọi nghĩa
## quầy có thể biết; chỉ khách hàng thật (theo dõi riêng trong hồ sơ giao hàng)
## mới phát hiện ra đó không phải phần mình đặt.
static func dress_order(actor: Player, raw: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var real_items: Array = raw.get("items", [])
	var buyer_id: String = raw.get("buyer", "")
	var order_id: String = raw.get("id", "")
	var buyer: Player = Game.players.get(buyer_id, null) if not buyer_id.is_empty() else null
	var pool := dish_ids()
	var real_total := 0
	for id: String in real_items:
		real_total += dish_price(id)

	var shown_items: Array = real_items.duplicate()
	var total := real_total
	var real_paid := int(raw.get("paid", real_total))
	var shown_paid := real_paid

	# Đơn do hệ thống tự tạo (không có người mua là người chơi thực) KHÔNG bị COS can thiệp
	if buyer != null:
		var mutation_field := Cos.ORDER_FIELD_PRICE \
			if int(raw.get("paid", real_total)) != real_total \
			else Cos.order_mutation_field(order_id)

		shown_items.clear()
		for i in real_items.size():
			var shown: String = String(real_items[i])
			if mutation_field == Cos.ORDER_FIELD_ITEM:
				shown = Cos.order_dish_seen(buyer,
					Cos.order_field_key("%s:%d" % [order_id, i], "mua", "mon"), shown, pool)
			if actor != null and mutation_field == Cos.ORDER_FIELD_ITEM:
				shown = Cos.order_dish_seen(actor,
					Cos.order_field_key("%s:%d" % [order_id, i], "quay", "mon"), shown, pool)
			shown_items.append(shown)

		if mutation_field == Cos.ORDER_FIELD_PRICE:
			shown_paid = Cos.order_paid_seen(buyer,
				Cos.order_field_key(order_id, "mua", "tien"), shown_paid)
		if actor != null and mutation_field == Cos.ORDER_FIELD_PRICE:
			shown_paid = Cos.order_paid_seen(actor,
				Cos.order_field_key(order_id, "quay", "tien"), shown_paid)
		var cos_touched := Cos.infected(buyer) or (actor != null and Cos.infected(actor))
		if cos_touched and mutation_field == Cos.ORDER_FIELD_PRICE and shown_paid == real_total:
			shown_paid = real_total + 1
		elif cos_touched and mutation_field == Cos.ORDER_FIELD_ITEM:
			for i in shown_items.size():
				shown_items[i] = Cos.ensure_different_order_item(shown_items[i], real_items[i], pool,
					"%s:%d" % [order_id, i])

	var who: String = raw.get("customer", "")
	if who.is_empty():
		if not buyer_id.is_empty() and Game.players.has(buyer_id):
			who = Game.players[buyer_id].display_name
		else:
			var names: Array = work().get("customers", [])
			who = names[rng.randi_range(0, names.size() - 1)] if not names.is_empty() \
				else "Khách"

	return {
		"id": order_id,
		"items": shown_items,
		"buyer": buyer_id,
		"customer": who,
		"total": total,
		"paid": maxi(shown_paid, 0),
		"_cos_original_items": real_items.duplicate(),
		"_cos_original_paid": real_total,
		"take": TAKE_NONE,
		"served": [],
	}


## Mọi mã món của cửa hàng, dùng làm nguồn thay thế khi COS đổi món trên một đơn.
static func dish_ids() -> Array:
	var out: Array = []
	for entry: Dictionary in dishes():
		out.append(entry.get("id", ""))
	return out


## Gói hàng người chơi vừa đóng có khớp đơn không: đúng món, đúng số lượng.
static func bag_matches(order: Dictionary, bag: Array) -> bool:
	var want: Array = (order.get("items", []) as Array).duplicate()
	if want.size() != bag.size():
		return false
	for id: String in bag:
		var at := want.find(id)
		if at < 0:
			return false
		want.remove_at(at)
	return true


## Tiền vào cửa hàng có khớp giá niêm yết của đơn không, NHƯ ĐƠN ĐANG GHI. Thuần
## hiển thị — không còn gắn với hành động nào của người chơi, xem `really_off()`
## bên `RestaurantEvent` về cùng một lý do.
static func really_off(order: Dictionary) -> bool:
	return int(order.get("total", 0)) != int(order.get("paid", 0))


# --- Đóng gói: vòng tròn thu nhỏ --------------------------------------------

## Vòng co vào tâm nhanh chừng nào ở lần đóng thứ `round_index`, tính bằng phần
## bán kính mỗi giây.
static func pack_speed(round_index: int) -> float:
	var speeds: Array = work().get("pack_speeds", [0.5])
	return float(speeds[clampi(round_index, 0, speeds.size() - 1)])


## Điểm của một lần căn vòng: `radius` là bán kính còn lại, 1.0 là vành ngoài,
## 0.0 là tâm. Càng sát tâm càng nhiều điểm.
static func pack_score(radius: float) -> int:
	for band: Dictionary in work().get("pack_bands", []):
		if radius <= float(band.get("radius", 1.0)):
			return int(band.get("points", 0))
	return 0


## Bậc điểm của cả bốn lần đóng gói.
static func score_band(total: int) -> Dictionary:
	for band: Dictionary in work().get("score_bands", []):
		if total >= int(band.get("min", 0)):
			return band
	return {"career": 0, "text": ""}


# --- Giai đoạn Thực thi -----------------------------------------------------

static func resolve_leave(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	var rule := filter(actor)
	SituationFilter.note(rule, actor, SituationFilter.pick(rule, actor, rng))
	return {"text": "Bạn rời khỏi cửa hàng."}


## Đăng ký làm việc. Không có vòng xét duyệt nào: cửa hàng đang thiếu người.
static func resolve_apply(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	var rule := filter(actor)
	SituationFilter.note(rule, actor, SituationFilter.pick(rule, actor, rng))

	actor.job = JOB
	actor.job_level = 1
	actor.job_turns = 0
	actor.salary = int(work().get("salary", 70))
	actor.career = int(work().get("career_start", 3))
	actor.start_busy(Player.BUSY_WORK, lock_turns())
	actor.work_state = {
		KEY_SHIFT: 0,
		KEY_CONTRACT: lock_turns(),
		KEY_SERVED: 0,
		KEY_PEAKED: false,
		KEY_PERFECT: true,
		KEY_EXTENDED: false,
		KEY_OFFER: false,
		KEY_REVENUE: 0,
	}
	return {"ok": true, "text": recruit().get("hired", "")}


## Khép lại một ca và ghi kết quả vào nhân vật.
##
## `report` gồm:
##   served      — id đơn -> mảng id món đã bỏ vào gói gửi đi
##   pack_scores — điểm của từng lần căn vòng trong cả ca
##   left        — còn mấy đơn chưa xử lý lúc hết giờ làm bù
##   revenue     — tổng giá trị đơn hàng của lượt, để tính thưởng doanh thu
static func resolve_shift(actor: Player, orders: Array, report: Dictionary) -> Dictionary:
	var state: Dictionary = actor.work_state
	if state.is_empty():
		return {"ok": true, "text": ""}

	var lines: PackedStringArray = []
	var delta := 0
	var touched := false

	# Lượt tập sự đầu chỉ đứng xem: không chấm, không phạt.
	var lesson := training_page(actor)
	if not lesson.is_empty() and lesson.get("watch", false):
		state[KEY_SHIFT] = int(state.get(KEY_SHIFT, 0)) + 1
		state[KEY_REVENUE] = int(report.get("revenue", 0))
		actor.work_state = state
		actor.spend_busy_turn()
		return {
			"ok": true,
			"title": lesson.get("title", ""),
			"text": lesson.get("closing", ""),
			"career": actor.career,
		}

	var served: Dictionary = report.get("served", {})
	var sent := 0
	var mistaken := 0
	for order: Dictionary in orders:
		var id: String = order.get("id", "")
		var bag: Array = served.get(id, [])
		if bag.is_empty():
			continue
		touched = true
		order["served"] = bag
		sent += 1
		if bag_matches(order, bag):
			state[KEY_SERVED] = int(state.get(KEY_SERVED, 0)) + 1
		else:
			mistaken += 1
	if sent > 0:
		lines.append("Đã giao %d đơn." % sent)
	if mistaken > 0:
		lines.append("Có %d gói bạn giao không đúng món khách đặt." % mistaken)

	var hits: Array = report.get("pack_scores", [])
	if not hits.is_empty():
		touched = true
		var total := 0
		for value: int in hits:
			total += int(value)
		# Đóng nhiều gói thì quy về thang bốn lần căn cho công bằng.
		var scaled := int(round(float(total) * float(pack_rounds()) / float(hits.size())))
		var band := score_band(scaled)
		delta += int(band.get("career", 0))
		lines.append("Đóng gói: %d điểm qua %d lần căn vòng. %s" % [
			total, hits.size(), band.get("text", "")])

	var left := int(report.get("left", 0))
	if left > 0:
		touched = true
		var fine := int(work().get("overtime_penalty", 1))
		delta -= fine
		lines.append(say("overtime_failed") % [left, fine])

	if not touched:
		lines.append(say("idle_shift"))

	actor.career = clampi(actor.career + delta, 0, career_max())
	if actor.career >= career_max():
		state[KEY_PEAKED] = true
	elif state.get(KEY_PEAKED, false):
		state[KEY_PERFECT] = false
	state[KEY_SHIFT] = int(state.get(KEY_SHIFT, 0)) + 1
	state[KEY_REVENUE] = int(report.get("revenue", 0))
	actor.work_state = state

	var outcome := {
		"ok": true,
		"title": say("wrap_title"),
		"text": "\n".join(lines),
		"career": actor.career,
		"career_delta": delta,
	}

	# Cạn sạch uy tín nghề là đi ngay. Khác Quán ăn: ở đây chạm 0 đã là mất việc.
	if actor.career <= 0:
		outcome["title"] = say("fired_title")
		outcome["text"] = "%s\n\n%s" % [outcome["text"], say("fired")]
		outcome["fired"] = true
		actor.change_reputation(-int(work().get("fired_reputation", 12)))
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
		outcome["text"] = "%s\n\n%s" % [outcome["text"], say("finished")]
		outcome["done"] = true
		end_job(actor)
	elif int(state[KEY_SHIFT]) == training_turns():
		var told: Dictionary = work().get("training_done", {})
		outcome["title"] = told.get("title", "")
		outcome["text"] = "%s\n\n%s" % [outcome["text"],
			String(told.get("text", "")) % [int(overtime_seconds()),
				int(work().get("overtime_penalty", 1))]]
		outcome["training_done"] = true
	return outcome


## Trả lời lời mời ở lại thêm một chặng.
static func resolve_extend(actor: Player, accept: bool) -> Dictionary:
	if not offer_open(actor):
		return {"ok": true, "text": ""}
	if not accept:
		var farewell := {
			"ok": true,
			"title": say("finished_title"),
			"text": say("finished"),
			"done": true,
		}
		end_job(actor)
		return farewell
	var state: Dictionary = actor.work_state
	state[KEY_CONTRACT] = int(state.get(KEY_CONTRACT, lock_turns())) + extension_turns()
	state[KEY_EXTENDED] = true
	state[KEY_OFFER] = false
	actor.work_state = state
	actor.salary = int(work().get("salary_extended", 90))
	actor.start_busy(Player.BUSY_WORK, extension_turns())
	return {
		"ok": true,
		"title": say("extend_title"),
		"text": String(say("extended")) % extension_turns(),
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
	# Rời cửa hàng là mở ra một chu kỳ mới: chỗ này thôi là nơi làm việc và trở
	# lại thành một cái quán để ghé, nên danh sách tình huống nạp lại từ đầu.
	SituationFilter.reset(actor, SEEN_SITUATIONS)


# --- Trang cửa sổ của phần trước cửa ----------------------------------------

static func opening_page(_actor: Player) -> String:
	return PAGE_INTRO


static func page(page_id: String, actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	match page_id:
		PAGE_INTRO:
			return {
				"title": "Nhà hàng Thức ăn nhanh",
				"body": data().get("intro", ""),
				"choices": [
					{"id": PICK_ENTER, "label": "Vào tìm hiểu"},
					{"id": PICK_IGNORE, "label": "Không quan tâm"},
				],
			}

		PAGE_SITUATION:
			var picked := situation(actor, rng)
			var choices: Array = []
			if picked.get("recruit", false):
				choices.append({"id": PICK_JOB, "label": "Tìm hiểu công việc"})
			choices.append({"id": PICK_LEAVE, "label": "Rời đi"})
			return {
				"title": picked.get("title", "Nhà hàng Thức ăn nhanh"),
				"body": picked.get("text", ""),
				"choices": choices,
			}

		PAGE_JOB:
			return {
				"title": recruit().get("title", "Tuyển nhân viên"),
				"body": recruit().get("notice", ""),
				"typing": true,
				"choices": [
					{"id": PICK_APPLY, "label": "ĐĂNG KÝ"},
					{"id": PICK_LEAVE, "label": "BỎ QUA"},
				],
			}

		PAGE_APPLY_CONFIRM:
			return {
				"title": "Xác nhận đăng ký",
				"body": String(recruit().get("confirm", "")) % [
					lock_turns(), int(work().get("salary", 70)),
					int(work().get("career_start", 3)), career_max()],
				"choices": [
					{"id": PICK_YES, "label": "Xác nhận"},
					{"id": PICK_NO, "label": "Hủy bỏ"},
				],
			}

		PAGE_EXTEND:
			return {
				"title": say("extend_title"),
				"body": String(say("extend_text")) % [
					extension_turns(), int(work().get("salary_extended", 90)),
					int(round(float(work().get("revenue_share", 0.3)) * 100.0))],
				"typing": true,
				"choices": [
					{"id": PICK_YES, "label": say("extend_yes")},
					{"id": PICK_NO, "label": say("extend_no")},
				],
			}

	return {}
