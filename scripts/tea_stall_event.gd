class_name TeaStallEvent
extends RefCounted

## Sự kiện của ô Quán nước Vỉa hè và luật của nghề Nhân viên quán nước.
##
## Phần trước cửa cùng khuôn với mấy ô có nghề khác: lời dẫn, một tình huống bốc
## qua `SituationFilter`, rồi bảng tuyển dụng. Phần nghề thì nhẹ hơn hẳn Quán ăn
## và Fast Food, đúng như tài liệu thiết kế mô tả:
##
##   * Hợp đồng mười lượt. Ai giữ uy tín nghề đầy vạch tới lượt cuối thì chủ quán
##     mời ở lại thêm một chặng, lương cao hơn — y như Quán ăn và Fast Food.
##   * Lương tính cả hai lượt học việc, nên giữ được tay nghề thì đi trọn hợp
##     đồng là nhận đủ. Uy tín nghề tụt xuống mức cảnh báo thì lương cắt một nửa,
##     cạn sạch thì chủ quán cho nghỉ ngay giữa hợp đồng.
##   * KHÔNG có trần số đơn: khách kéo tới bao nhiêu thì quầy ôm bấy nhiêu, và
##     hết giờ mà còn khách chưa có nước thì mất uy tín nghề.
##
## Việc của một lượt là pha đồ uống theo đơn, và một ly đi qua HAI CHẶNG đúng như
## danh sách công thức trong TEA_STALL.txt: nguyên liệu sống vào ô thao tác (PHA,
## VẮT, XAY, ÉP) ra THÀNH PHẨM — trà đã pha, nước cốt chanh, nước mía — rồi thành
## phẩm mới ráp vào ly, có món còn ráp thêm nguyên liệu sống như đá và đường.
##
## Ví dụ Trà tắc: Lá trà + Nước → PHA → Trà đã pha; Tắc → VẮT → Nước cốt tắc; rồi
## Trà đã pha + Nước cốt tắc + Đường mới thành ly.
##
## Lớp này giữ LUẬT của việc ấy; màn hình nằm ở `TeaStallWork`.

const DATA_PATH := "res://data/tea_stall.json"

## Công trình mà sự kiện này gắn vào.
const BUILDING_ID := "tea_stall"

## Nghề mở ra từ đây.
const JOB := "tea_stall_staff"

## Cờ đánh dấu đã làm ở đây rồi. Đi hết hợp đồng là mang cờ này, và quán không
## tuyển lại lần nữa.
const FORMER_FLAG := "tea_stall_former"

const SEEN_SITUATIONS := "tea_stall_situations"

## Hành động kết thúc lượt, phải khớp với id trong buildings.json.
const ACT_LEAVE := "tea_leave"
const ACT_APPLY := "tea_apply"
const ACT_SHIFT := "tea_shift"

## Trang cửa sổ của phần trước cửa.
const PAGE_INTRO := "tea_intro"
const PAGE_SITUATION := "tea_situation"
const PAGE_JOB := "tea_job"
const PAGE_APPLY_CONFIRM := "tea_apply_confirm"
const PAGE_EXTEND := "tea_extend"

## Mã lựa chọn của người chơi trong cửa sổ.
const PICK_ENTER := "tea_enter"
const PICK_IGNORE := "tea_ignore"
const PICK_LEAVE := "tea_leave_pick"
const PICK_JOB := "tea_job_pick"
const PICK_APPLY := "tea_apply_pick"
const PICK_YES := "tea_yes"
const PICK_NO := "tea_no"

## Khoá của trạng thái công việc, cất trong `Player.work_state`.
const KEY_SHIFT := "shift"
const KEY_CONTRACT := "contract"
const KEY_SERVED := "served"
const KEY_EARNED := "earned"
const KEY_PEAKED := "peaked"       ## đã từng chạm đỉnh uy tín nghề chưa
const KEY_PERFECT := "perfect"     ## chạm đỉnh rồi có giữ nguyên tới giờ không
const KEY_EXTENDED := "extended"   ## đã nhận lời mời ở lại chưa
const KEY_OFFER := "offer"         ## lời mời ở lại đang chờ trả lời

## Doanh thu của lượt vừa rồi, để lượt sau trả phần trăm cho người đã ở lại.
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


static func say(key: String) -> String:
	return I18n.text(work().get(key, ""))


static func zone_title(key: String) -> String:
	return I18n.text((work().get("zones", {}) as Dictionary).get(key, key))


# --- Mười ba đồ uống của quán -----------------------------------------------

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


## Những thứ phải có mặt trong ly để ra món này: thành phẩm lẫn nguyên liệu sống.
static func drink_cup(drink_id: String) -> Array:
	return (drink(drink_id).get("cup", []) as Array).duplicate()


static func stations() -> Array:
	return data().get("stations", [])


static func station_name(station_id: String) -> String:
	for entry: Dictionary in stations():
		if entry.get("id", "") == station_id:
			return I18n.text(entry.get("name", station_id))
	return station_id


static func ingredients() -> Array:
	return data().get("ingredients", [])


static func ingredient_name(item_id: String) -> String:
	for entry: Dictionary in ingredients():
		if entry.get("id", "") == item_id:
			return I18n.text(entry.get("name", item_id))
	return item_id


## Thành phẩm trung gian: trà đã pha, nước cốt chanh, nước mía đã ép…
static func products() -> Array:
	return data().get("products", [])


static func product(product_id: String) -> Dictionary:
	for entry: Dictionary in products():
		if entry.get("id", "") == product_id:
			return entry
	return {}


## Tên hiện trên màn hình của một thứ, dù nó là nguyên liệu sống hay thành phẩm.
static func item_name(item_id: String) -> String:
	for entry: Dictionary in ingredients():
		if entry.get("id", "") == item_id:
			return I18n.text(entry.get("name", item_id))
	var made := product(item_id)
	return I18n.text(made.get("name", item_id)) if not made.is_empty() else item_id


## Thành phẩm duy nhất làm được từ đúng chỗ nguyên liệu này ở ô thao tác này.
## Rỗng nếu chưa khớp công thức nào — bỏ thiếu, bỏ thừa, hoặc bỏ nhầm ô.
static func made_from(station: String, put: Array) -> String:
	for entry: Dictionary in products():
		if entry.get("station", "") != station:
			continue
		if _same_bag(entry.get("needs", []), put):
			return entry.get("id", "")
	return ""


## Ly duy nhất ráp được từ đúng chỗ này trong ly. Rỗng nếu chưa thành ly nào.
static func cup_of(put: Array) -> String:
	for entry: Dictionary in drinks():
		if _same_bag(entry.get("cup", []), put):
			return entry.get("id", "")
	return ""


## Công thức một món viết thành mấy dòng cho người chơi đọc, đúng thứ tự phải
## làm: mấy bước chạy ô thao tác trước, rồi tới bước ráp ly.
##
## Ví dụ Trà tắc ra ba dòng:
##   Lá trà + Nước lọc → PHA → Trà đã pha
##   Tắc → VẮT → Nước cốt tắc
##   Trà đã pha + Nước cốt tắc + Đường → LY
static func recipe_lines(drink_id: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var cup := drink_cup(drink_id)
	if cup.is_empty():
		return out
	# Mỗi thành phẩm có mặt trong ly kéo theo đúng một bước chạy ô thao tác.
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
	out.append("%s → LY" % " + ".join(into))
	return out


## Mọi nguyên liệu SỐNG cần cho một món, kể cả thứ nằm sâu trong thành phẩm. Kệ
## dùng danh sách này để biết chấm màu nào sáng cho đơn nào.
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


## Chỗ nguyên liệu đang có đã đủ một công thức nào ở ô này chưa, hay còn thiếu.
## Dùng để màn hình biết lúc nào bật nút lấy thành phẩm.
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


# --- Tình huống trước cửa ---------------------------------------------------

## Bộ lọc tình huống của quán nước. Xem `SituationFilter`.
static func filter(actor: Player) -> SituationFilter.Rule:
	return SituationFilter.rule(SEEN_SITUATIONS, data().get("situations", []),
		{SituationFilter.RECRUIT: can_apply(actor)}, JOB, data().get("filter", true))


static func situation(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	return SituationFilter.pick(filter(actor), actor, rng)


## Người này còn xin việc ở quán được không. Đúng bằng điều kiện của hành động
## ACT_APPLY khai trong buildings.json.
static func can_apply(actor: Player) -> bool:
	return not actor.has_job() and not actor.has_flag(FORMER_FLAG)


# --- Trạng thái công việc ---------------------------------------------------

static func is_staff(actor: Player) -> bool:
	return actor != null and actor.job == JOB


static func work_state(actor: Player) -> Dictionary:
	return actor.work_state if actor != null else {}


static func salary() -> int:
	return int(work().get("salary", 75))


static func lock_turns() -> int:
	return int(work().get("lock_turns", 10))


static func training_turns() -> int:
	return int(work().get("training_turns", 2))


static func extension_turns() -> int:
	return int(work().get("extension_turns", 5))


static func salary_extended() -> int:
	return int(work().get("salary_extended", 95))


static func career_max() -> int:
	return int(work().get("career_max", 6))


## Số màu khung đơn. Không phải trần số đơn — quầy không có trần — mà chỉ là số
## màu có để xoay vòng khi hàng đợi dài hơn năm.
static func color_count() -> int:
	return maxi(order_colors().size(), 1)


static func overtime_seconds() -> float:
	return float(work().get("overtime_seconds", 20.0))


## Năm màu của năm khung đơn, chép từ tài liệu thiết kế.
static func order_colors() -> Array:
	return work().get("order_colors", [])


static func order_color(index: int) -> Color:
	var list := order_colors()
	if list.is_empty():
		return Color("#e0b84f")
	return Color(String(list[index % list.size()]))


## Lượt thứ mấy của hợp đồng, đếm từ 0.
static func shift_index(actor: Player) -> int:
	return int(work_state(actor).get(KEY_SHIFT, 0))


static func is_training(actor: Player) -> bool:
	return shift_index(actor) < training_turns()


## Lượt học việc đầu chỉ đứng nhìn, không phải tự tay pha gì.
static func is_watching(actor: Player) -> bool:
	return shift_index(actor) == 0


## Lời dẫn của lượt học việc đang tới, rỗng nếu đã qua thời học việc.
static func training_page(actor: Player) -> Dictionary:
	var lessons: Array = work().get("training", [])
	if not is_training(actor) or lessons.is_empty():
		return {}
	return lessons[clampi(shift_index(actor), 0, lessons.size() - 1)]


static func contract_turns(actor: Player) -> int:
	return int(work_state(actor).get(KEY_CONTRACT, lock_turns()))


## Lương một lượt, tính cả hai lượt học việc. Uy tín nghề rơi xuống mức cảnh báo
## thì cắt một nửa. Đọc `actor.salary` chứ không đọc thẳng con số trong tệp dữ
## liệu, vì người đã nhận lời ở lại thì lương nền đã cao hơn.
static func wage(actor: Player) -> int:
	if actor == null:
		return 0
	if not is_staff(actor):
		return actor.salary
	var pay := actor.salary + revenue_bonus(actor)
	if actor.career <= int(work().get("wage_cut_at", 2)):
		return int(round(float(pay) * float(work().get("wage_cut_ratio", 0.5))))
	return pay


## Phần trăm doanh thu lượt trước, chỉ trả cho người đã nhận lời ở lại.
static func revenue_bonus(actor: Player) -> int:
	if not work_state(actor).get(KEY_EXTENDED, false):
		return 0
	return int(round(float(work_state(actor).get(KEY_REVENUE, 0))
		* float(work().get("revenue_share", 0.4))))


## Người này có đủ điều kiện nhận lời mời ở lại không: uy tín nghề đầy vạch và
## chưa lần nào tụt khỏi đỉnh kể từ lúc chạm tới.
static func may_extend(actor: Player) -> bool:
	return is_staff(actor) and not work_state(actor).get(KEY_EXTENDED, false) \
		and work_state(actor).get(KEY_PERFECT, false) \
		and actor.career >= career_max()


static func offer_open(actor: Player) -> bool:
	return is_staff(actor) and work_state(actor).get(KEY_OFFER, false)


## Trả lời lời mời ở lại. Không trả lời gì thì coi như từ chối.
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
		"text": String(say("extended")) % [extension_turns(), salary_extended(),
			revenue_percent()],
	}


## Phần trăm doanh thu viết ra cho người chơi đọc.
static func revenue_percent() -> int:
	return int(round(float(work().get("revenue_share", 0.4)) * 100.0))


## Bao nhiêu đơn quán ôm trong một lượt.
##
## Không có trần: con số này chỉ là khoảng bốc, và nó nở ra theo từng lượt của
## hợp đồng — người mới vào đứng quầy giờ vắng, càng về sau khách càng đông.
static func order_count(actor: Player, rng: RandomNumberGenerator) -> int:
	if is_training(actor):
		return int(work().get("training_orders", 2))
	var grown := int(floor(float(shift_index(actor) - training_turns())
		* float(work().get("orders_growth", 0.5))))
	return rng.randi_range(int(work().get("npc_orders_min", 2)),
		int(work().get("npc_orders_max", 5))) + maxi(grown, 0)


## Khách vãng lai của quán cho một lượt, khi lượt trước không người chơi nào
## đặt đồ uống của quán — xem `dress_order()` cho đơn thật đi qua Ngon Go. Khách
## vãng lai không phải người chơi khác nên không có máy nào để COS nướng sai
## lệch vào TÊN món — món trên đơn luôn là món khách vãng lai thật sự gọi,
## không thì cái ly đúng công thức mà quán vẫn không nhận cho qua.
##
## `price` là giá niêm yết, dùng để tính doanh thu — không bao giờ bị đụng tới.
## `paid` là số tiền NHƯ THẺ ĐƠN GHI: nếu máy `actor` (người đang đứng quầy) đang
## nhiễm COS, con số này có thể lệch khỏi `price`, thuần làm cảnh — không đơn nào
## bị huỷ hay bị từ chối vì nó, vì quầy này không có nút báo lỗi.
static func npc_orders(actor: Player, rng: RandomNumberGenerator) -> Array:
	var pool := drinks()
	if pool.is_empty():
		return []
	var names: Array = work().get("customers", [])
	var out: Array = []
	for i in order_count(actor, rng):
		var entry: Dictionary = pool[rng.randi_range(0, pool.size() - 1)]
		var original_drink: String = entry.get("id", "")
		var order_id := "tea%d" % i
		var price := int(entry.get("price", 0))
		var paid := price
		if actor != null:
			if Cos.order_mutation_field(order_id) == Cos.ORDER_FIELD_PRICE:
				paid = Cos.order_paid_seen(actor,
					Cos.order_field_key(order_id, "quay", "tien"), paid)
			else:
				var ids: Array = []
				for drink: Dictionary in pool:
					ids.append(drink.get("id", ""))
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


## Mã màu chữ của khung đơn thứ `index`, để gửi qua mạng cho gọn.
static func index_color(index: int) -> String:
	var list := order_colors()
	if list.is_empty():
		return "#e0b84f"
	return String(list[index % list.size()])


## Ly này có đúng là món của đơn ấy không.
static func cup_matches(order: Dictionary, drink_id: String) -> bool:
	return order.get("drink", "") == drink_id


## Khoác lên một đơn trần (chỉ có món, số lượng, người mua) đủ tên khách và
## tiền, đúng cách `RestaurantEvent.dress_order()` làm cho quán ăn — quán nước
## nay cũng nhận đơn thật từ Ngon Go, không chỉ khách vãng lai. Một người chơi
## gọi tới hai món khác nhau thì mỗi món dựng một đơn riêng qua hàm này, nên
## quầy thấy hai thẻ đơn tách biệt dù cùng một khách.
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
	var mutation_field := Cos.ORDER_FIELD_PRICE if shown_paid != official * qty \
		else Cos.order_mutation_field(order_id)
	var pool: Array = []
	for entry: Dictionary in drinks():
		pool.append(entry.get("id", ""))
	var buyer: Player = Game.players.get(buyer_id, null) if not buyer_id.is_empty() else null
	if buyer != null and mutation_field == Cos.ORDER_FIELD_PRICE:
		shown_paid = Cos.order_paid_seen(buyer, Cos.order_field_key(order_id, "mua", "tien"),
			shown_paid)
	elif buyer != null:
		shown_drink = Cos.order_dish_seen(buyer, Cos.order_field_key(order_id, "mua", "mon"),
			shown_drink, pool)
	if actor != null and mutation_field == Cos.ORDER_FIELD_PRICE:
		shown_paid = Cos.order_paid_seen(actor, Cos.order_field_key(order_id, "quay", "tien"),
			shown_paid)
	elif actor != null:
		shown_drink = Cos.order_dish_seen(actor, Cos.order_field_key(order_id, "quay", "mon"),
			shown_drink, pool)
	var cos_touched := (buyer != null and Cos.infected(buyer)) \
		or (actor != null and Cos.infected(actor))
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


# --- Giai đoạn Thực thi -----------------------------------------------------

static func resolve_leave(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	var rule := filter(actor)
	SituationFilter.note(rule, actor, SituationFilter.pick(rule, actor, rng))
	return {"text": "Bạn rời khỏi quán nước."}


## Nhận việc. Không có vòng xét duyệt nào: quán đang thiếu người phụ.
static func resolve_apply(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	var rule := filter(actor)
	SituationFilter.note(rule, actor, SituationFilter.pick(rule, actor, rng))

	actor.job = JOB
	actor.job_level = 1
	actor.job_turns = 0
	actor.salary = salary()
	actor.career = int(work().get("career_start", 3))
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


## Khép lại một lượt đứng quầy và ghi kết quả vào nhân vật.
##
## `report` gồm:
##   served — id đơn -> mã đồ uống đã mang tới thẻ đơn ấy
##   left   — còn mấy khách chưa có nước lúc hết giờ làm bù
static func resolve_shift(actor: Player, orders: Array, report: Dictionary) -> Dictionary:
	var state: Dictionary = actor.work_state
	if state.is_empty():
		return {"ok": true, "text": ""}

	# Lượt học việc đầu chỉ đứng nhìn: không chấm, không phạt.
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
	var takings := 0
	for order: Dictionary in orders:
		var cup: String = served.get(order.get("id", ""), "")
		if cup.is_empty():
			continue
		order["served"] = cup
		if cup_matches(order, cup):
			right += 1
			# Doanh thu chỉ tính ly giao trót lọt: khách bỏ đi hay ly đưa nhầm bàn
			# thì quán không thu được đồng nào.
			takings += int(order.get("price", 0))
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
	if right == 0 and wrong == 0 and left == 0:
		lines.append(say("idle_shift"))

	# Chấm theo phần đơn làm trọn: hôm đông khách mà làm hết cũng bằng điểm với
	# hôm vắng mà làm hết, vì lượng khách không phải lỗi của người đứng quầy.
	var asked := maxi(orders.size(), 1)
	var score := int(round(100.0 * float(right) / float(asked)))
	var band := score_band(score)
	if not String(band.get("text", "")).is_empty():
		lines.append(band["text"])

	# Còn khách chưa có nước lúc hết cả giờ làm bù thì mất thêm một điểm nữa,
	# ngoài phần điểm đã tụt vì làm không trọn.
	var delta := int(band.get("career", 0)) - (fine if left > 0 else 0)

	state[KEY_SERVED] = int(state.get(KEY_SERVED, 0)) + right
	actor.career = clampi(actor.career + delta, 0, career_max())
	# Chạm đỉnh uy tín rồi mà sau đó tụt xuống thì mất luôn quyền được mời ở lại:
	# chủ quán giữ người làm đều tay, không giữ người có lúc hay lúc dở.
	if actor.career >= career_max():
		state[KEY_PEAKED] = true
	elif state.get(KEY_PEAKED, false):
		state[KEY_PERFECT] = false
	state[KEY_SHIFT] = int(state.get(KEY_SHIFT, 0)) + 1
	# Doanh thu phải ghi TRƯỚC khi tính lương: `pay_wages()` của lượt sau trả theo
	# doanh thu của chính lượt này.
	state[KEY_REVENUE] = takings
	actor.work_state = state
	# Ghi đúng số tiền lượt này SẼ được trả: `pay_wages()` của lượt sau đọc uy tín
	# nghề và doanh thu vừa cập nhật xong, nên tính ngay tại đây là ra cùng con số.
	state[KEY_EARNED] = int(state.get(KEY_EARNED, 0)) + wage(actor)
	actor.work_state = state

	var outcome := {
		"ok": true,
		"title": say("wrap_title"),
		"text": "\n".join(lines),
		"career": actor.career,
		"career_delta": delta,
	}

	# Cạn sạch uy tín nghề là nghỉ ngay giữa hợp đồng, không chờ hết mười lượt.
	if actor.career <= 0:
		outcome["title"] = say("fired_title")
		outcome["text"] = "%s\n\n%s" % [outcome["text"], say("fired")]
		outcome["fired"] = true
		actor.change_reputation(-int(work().get("fired_reputation", 10)))
		end_job(actor)
		return outcome

	actor.spend_busy_turn()
	if int(state[KEY_SHIFT]) >= contract_turns(actor):
		# Giữ được tay nghề tới lượt cuối thì chủ quán mở lời trước khi bạn kịp
		# tháo tạp dề.
		if may_extend(actor):
			state[KEY_OFFER] = true
			actor.work_state = state
			outcome["offer"] = true
			outcome["title"] = say("extend_title")
			return outcome
		var earned := int(state.get(KEY_EARNED, 0))
		outcome["title"] = say("finished_title")
		outcome["text"] = "%s\n\n%s" % [outcome["text"], String(say("finished")) % earned]
		outcome["done"] = true
		end_job(actor)
	elif int(state[KEY_SHIFT]) == training_turns():
		var told: Dictionary = work().get("training_done", {})
		outcome["title"] = told.get("title", "")
		outcome["text"] = "%s\n\n%s" % [outcome["text"],
			String(told.get("text", ""))
				% [int(overtime_seconds()), int(work().get("overtime_penalty", 1))]]
		outcome["training_done"] = true
	return outcome


## Bậc điểm của cả lượt, tính trên phần trăm đơn làm trọn.
static func score_band(score: int) -> Dictionary:
	for band: Dictionary in work().get("score_bands", []):
		if score >= int(band.get("min", 0)):
			return band
	return {"career": 0, "text": ""}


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
	# Rời quán là quán mở ra một chu kỳ mới cho những lần ghé sau.
	SituationFilter.reset(actor, SEEN_SITUATIONS)


# --- Trang cửa sổ của phần trước cửa ----------------------------------------

static func opening_page(_actor: Player) -> String:
	return PAGE_INTRO


static func page(page_id: String, actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	match page_id:
		PAGE_INTRO:
			return {
				"title": "Quán nước Vỉa hè",
				"body": data().get("intro", ""),
				"choices": [
					{"id": PICK_ENTER, "label": "Ghé vào"},
					{"id": PICK_IGNORE, "label": "Đi tiếp"},
				],
			}

		PAGE_SITUATION:
			var picked := situation(actor, rng)
			# Bảng tuyển dụng là một tình huống như mọi tình huống khác, chỉ khác ở
			# chỗ nó mở thêm một lối đi ngoài lối rời đi.
			var choices: Array = []
			if picked.get("recruit", false):
				choices.append({"id": PICK_JOB, "label": "Đọc bảng tuyển dụng"})
			choices.append({"id": PICK_LEAVE, "label": "Rời đi"})
			return {
				"title": picked.get("title", "Quán nước Vỉa hè"),
				"body": picked.get("text", ""),
				"choices": choices,
			}

		PAGE_JOB:
			return {
				"title": recruit().get("title", ""),
				"body": recruit().get("notice", ""),
				"choices": [
					{"id": PICK_APPLY, "label": "Đăng ký nhận việc"},
					{"id": PICK_LEAVE, "label": "Rời đi"},
				],
			}

		PAGE_APPLY_CONFIRM:
			return {
				"title": "Xác nhận nhận việc",
				"body": String(recruit().get("confirm", ""))
					% [lock_turns(), salary(), salary() * lock_turns()],
				"choices": [
					{"id": PICK_YES, "label": "Nhận việc"},
					{"id": PICK_NO, "label": "Để nghĩ thêm"},
				],
			}

		PAGE_EXTEND:
			return {
				"title": say("extend_title"),
				"body": String(say("extend_text")) % [extension_turns(), salary_extended(),
					revenue_percent()],
				"choices": [
					{"id": PICK_YES, "label": say("extend_yes")},
					{"id": PICK_NO, "label": say("extend_no")},
				],
			}

	return {}
