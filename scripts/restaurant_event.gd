class_name RestaurantEvent
extends RefCounted

## Sự kiện của ô Quán ăn và luật của nghề Nhân viên quán ăn.
##
## Phần trước cửa cùng khuôn với Trường học và Tòa soạn: lời dẫn, một tình huống
## bốc mỗi lượt, rồi bảng tuyển dụng. Phần sau thì khác hẳn mọi ô khác — người đã
## vào làm không còn chơi trên bàn ô nữa. Mỗi lượt của họ là một CA LÀM diễn ra
## trên một màn hình riêng (`RestaurantWork`) chia làm năm khu: kho nguyên liệu,
## menu, bếp, đơn của khách, thành phẩm.
##
## Lớp này giữ toàn bộ LUẬT và không đụng tới giao diện:
##
##   * đơn hàng của ca, gồm ba lớp giá mà COS có thể bẻ cong;
##   * công thức nào cần nguyên liệu nào, và bếp chấm điểm ra sao;
##   * uy tín nghề lên xuống thế nào, khi nào mất việc, khi nào được mời ở lại.
##
## Đơn hàng bốc từ hạt giống ván nên mọi máy dựng ra cùng một đơn. Riêng KẾT QUẢ
## của ca thì không bốc được: nó phụ thuộc vào tay người chơi trên thanh gia tốc.
## Vì vậy kết quả ca được máy của chính người làm tính ra rồi phát cho cả bàn
## (`Lobby.send_shift`), chứ không dựng lại từ hạt giống như những việc khác.

const DATA_PATH := "res://data/restaurant.json"
const COOKBOOK_PATH := "res://data/cookbook.json"

## Công trình mà sự kiện này gắn vào.
const BUILDING_ID := "restaurant1"

## Nghề mở ra từ đây.
const JOB := "eatery_staff"

## Cờ đánh dấu đã làm ở quán rồi. Người mang cờ này không thấy bảng tuyển dụng
## nữa, dù ra đi hết hợp đồng hay bị đuổi giữa chừng.
const FORMER_FLAG := "eatery_former"

## Danh sách nội dung có nhớ: đã trải qua thì lần sau không gặp lại.
const SEEN_SITUATIONS := "restaurant_situations"

## Hành động kết thúc lượt, phải khớp với id trong buildings.json.
const ACT_LEAVE := "eatery_leave"
const ACT_APPLY := "eatery_apply"
const ACT_SHIFT := "eatery_shift"

## Trang cửa sổ của phần trước cửa. Giao diện chỉ hiểu bấy nhiêu tên này.
const PAGE_INTRO := "eatery_intro"
const PAGE_SITUATION := "eatery_situation"
const PAGE_JOB := "eatery_job"
const PAGE_APPLY_CONFIRM := "eatery_apply_confirm"
const PAGE_EXTEND := "eatery_extend"

## Mã lựa chọn của người chơi trong cửa sổ.
const PICK_ENTER := "eatery_enter"
const PICK_IGNORE := "eatery_ignore"
const PICK_LEAVE := "eatery_leave_pick"
const PICK_JOB := "eatery_job_pick"
const PICK_APPLY := "eatery_apply_pick"
const PICK_YES := "eatery_yes"
const PICK_NO := "eatery_no"
const PICK_CLOSE := "eatery_close"

## Ba trạng thái của một ca, theo đúng thứ tự người chơi đi qua.
const PHASE_ORDER := "order"     ## đơn vừa vào máy, chờ nhận hoặc báo sai tiền
const PHASE_PREP := "prep"       ## đang lấy nguyên liệu thả vào bếp
const PHASE_COOK := "cook"       ## đủ nguyên liệu, đang canh lửa
const PHASE_PLATE := "plate"     ## món đã ra lò, chờ gửi khách
const PHASE_DONE := "done"       ## ca đã khép lại

## COS bẻ cong thứ gì trên màn hình của phía nào.
const COS_NONE := ""
const COS_CUSTOMER := "customer"  ## khách nhìn thấy giá sai nên trả sai
const COS_STAFF := "staff"        ## chính người chơi nhìn thấy giá sai
const COS_DISH := "dish"          ## tên món trên đơn của người chơi bị đổi

## Báo lỗi đơn hàng mà quán gửi đúng thì chính người báo mất chừng này uy tín
## công dân — không ai bấm bừa được.
const FALSE_REPORT_REPUTATION := 5

## Cách người chơi xử lý đơn.
const TAKE_NONE := ""
const TAKE_CONFIRM := "confirm"
const TAKE_REPORT := "report"

## Khoá của trạng thái công việc, cất trong `Player.work_state`.
const KEY_SHIFT := "shift"         ## đã làm xong bao nhiêu ca
const KEY_CONTRACT := "contract"   ## hợp đồng dài bao nhiêu ca
const KEY_SERVED := "served"       ## số đơn giao trót lọt
const KEY_PEAKED := "peaked"       ## đã từng chạm đỉnh uy tín nghề chưa
const KEY_PERFECT := "perfect"     ## chạm đỉnh rồi có giữ nguyên tới giờ không
const KEY_EXTENDED := "extended"   ## đã nhận lời mời ở lại chưa
const KEY_OFFER := "offer"         ## lời mời ở lại đang chờ trả lời

## Doanh thu của ca vừa rồi, để lượt sau trả phần trăm cho người đã nhận lời ở
## lại. Chỉ có nghĩa sau khi gia hạn.
const KEY_REVENUE := "revenue"

static var _data: Dictionary
static var _cookbook: Dictionary
static var _ingredients: Dictionary


static func data() -> Dictionary:
	if _data.is_empty():
		_data = _read(DATA_PATH)
	return _data


static func cookbook() -> Dictionary:
	if _cookbook.is_empty():
		_cookbook = _read(COOKBOOK_PATH)
	return _cookbook


static func _read(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("Không đọc được %s (mã lỗi %d)" % [path, FileAccess.get_open_error()])
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Nội dung %s không phải một đối tượng JSON hợp lệ" % path)
		return {}
	return parsed


static func recruit() -> Dictionary:
	return data().get("recruit", {})


static func work() -> Dictionary:
	return data().get("work", {})


static func zone_title(key: String) -> String:
	return (work().get("zones", {}) as Dictionary).get(key, key)


static func say(key: String) -> String:
	return work().get(key, "")


# --- Bể món ăn và cẩm nang --------------------------------------------------

static func dishes() -> Array:
	return data().get("dishes", [])


static func dish(dish_id: String) -> Dictionary:
	for entry: Dictionary in dishes():
		if entry.get("id", "") == dish_id:
			return entry
	return {}


static func dish_name(dish_id: String) -> String:
	return dish(dish_id).get("name", dish_id)


## Giá chính thức trong bảng giá gốc của quán.
static func dish_price(dish_id: String) -> int:
	return int(dish(dish_id).get("price", 0))


## Các nhóm nguyên liệu, đúng thứ tự bày trên kệ kho ở khu 1.
static func groups() -> Array:
	return cookbook().get("groups", [])


## Bảng tra một nguyên liệu theo id, dựng một lần từ các nhóm.
static func ingredients() -> Dictionary:
	if _ingredients.is_empty():
		for group: Dictionary in groups():
			for item: Dictionary in group.get("items", []):
				_ingredients[item.get("id", "")] = item
	return _ingredients


static func ingredient_name(ingredient_id: String) -> String:
	return (ingredients().get(ingredient_id, {}) as Dictionary).get("name", ingredient_id)


## Công thức của một món, đã gộp nguyên liệu chính và gia vị thành một danh sách
## theo đúng thứ tự cẩm nang in ra.
static func recipe(dish_id: String) -> Array:
	var entry: Dictionary = (cookbook().get("recipes", {}) as Dictionary).get(dish_id, {})
	var out: Array = []
	out.append_array(entry.get("main", []))
	out.append_array(entry.get("spice", []))
	return out


static func recipe_main(dish_id: String) -> Array:
	return ((cookbook().get("recipes", {}) as Dictionary).get(dish_id, {}) as Dictionary) \
		.get("main", [])


# --- Bốc tình huống trước cửa -----------------------------------------------

## Bộ lọc tình huống của quán ăn. Xem `SituationFilter`.
static func filter(actor: Player) -> SituationFilter.Rule:
	return SituationFilter.rule(SEEN_SITUATIONS, data().get("situations", []),
		{SituationFilter.RECRUIT: can_apply(actor)}, JOB, data().get("filter", true))


## Tình huống của lượt này khi người chơi bước vào quán.
static func situation(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	return SituationFilter.pick(filter(actor), actor, rng)


## Người này còn nộp được hồ sơ vào quán không.
static func can_apply(actor: Player) -> bool:
	return not actor.has_job() and not actor.has_flag(FORMER_FLAG)


static func _shuffled(list: Array, rng: RandomNumberGenerator) -> Array:
	var out := list.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var keep: Variant = out[i]
		out[i] = out[j]
		out[j] = keep
	return out


## Bốc `count` món khác nhau trong bể 25 món, bỏ qua những id nằm trong `avoid`.
static func pick_dishes(avoid: Array, count: int, rng: RandomNumberGenerator) -> Array:
	var bag: Array = []
	for entry: Dictionary in dishes():
		if not avoid.has(entry.get("id", "")):
			bag.append(entry.get("id", ""))
	bag = _shuffled(bag, rng)
	return bag.slice(0, mini(count, bag.size()))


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


static func menu_size() -> int:
	return int(work().get("menu_size", 5))


static func menu_every() -> int:
	return maxi(int(work().get("menu_every", 2)), 1)


static func career_max() -> int:
	return int(work().get("career_max", 6))


## Đáy của thang uy tín nghề. Chạm đáy là mất việc, nên thang không đi xuống dưới
## số này bao giờ.
static func career_floor() -> int:
	return int(work().get("career_floor", 0))


static func overtime_seconds() -> float:
	return float(work().get("overtime_seconds", 20.0))


static func cook_rounds() -> int:
	return int(work().get("cook_rounds", 4))


## Ca thứ mấy đang tới, đếm từ 0.
static func shift_index(actor: Player) -> int:
	return int(work_state(actor).get(KEY_SHIFT, 0))


## Hai ca đầu là thử việc: đơn sạch sẽ, COS chưa ra mặt.
static func is_training(actor: Player) -> bool:
	return shift_index(actor) < training_turns()


## Ca làm thật thứ mấy, đếm từ 1. Trong hai lượt thử việc thì trả về 0.
static func work_shift_number(actor: Player) -> int:
	return maxi(shift_index(actor) - training_turns() + 1, 0)


## Ca này có nhiệm vụ cập nhật menu không.
##
## Lượt làm thật đầu tiên dùng menu quán sắp sẵn; tới lượt thứ ba mới phải tự
## dựng menu, rồi cứ hai lượt một lần. Menu dựng ở lượt 3 công khai từ lượt 4.
static func menu_due(actor: Player) -> bool:
	var w := work_shift_number(actor)
	return w >= 3 and (w - 3) % menu_every() == 0


## Menu quán đang treo. Đây là của QUÁN chứ không của người làm thuê — quán vẫn
## đổi menu và vẫn bán hàng cả những lượt chưa ai vào làm.
static func menu() -> Array:
	return Game.shop_menu()


## Giá chính thức của một món trên menu quán. Đây là con số thật, không phải con
## số hiển thị: cái COS bẻ cong chỉ là chữ trên màn hình của một phía.
static func official_price(dish_id: String) -> int:
	return Game.shop_price(dish_id)


## Lương thực nhận mỗi lượt. Uy tín nghề rơi xuống mức cảnh báo thì cắt một nửa.
##
## Người đã nhận lời ở lại còn được hưởng phần trăm doanh thu của ca trước — đó
## là chỗ đồng tiền của khách chảy thẳng vào ví người đứng bếp.
static func wage(actor: Player) -> int:
	if not is_staff(actor):
		return actor.salary
	var pay := actor.salary + revenue_bonus(actor)
	if actor.career <= int(work().get("wage_cut_at", 2)):
		return int(round(float(pay) * float(work().get("wage_cut_ratio", 0.5))))
	return pay


## Phần trăm doanh thu ca trước, chỉ trả cho người đã nhận lời ở lại.
static func revenue_bonus(actor: Player) -> int:
	if not work_state(actor).get(KEY_EXTENDED, false):
		return 0
	return int(round(float(work_state(actor).get(KEY_REVENUE, 0))
		* float(work().get("revenue_share", 0.3))))


## Hợp đồng dài bao nhiêu ca, kể cả phần đã gia hạn.
static func contract_turns(actor: Player) -> int:
	return int(work_state(actor).get(KEY_CONTRACT, lock_turns()))


## Đây có phải ca cuối của hợp đồng không.
static func is_last_shift(actor: Player) -> bool:
	return shift_index(actor) + 1 >= contract_turns(actor)


## Người này có được mời ở lại thêm không: giữ uy tín đỉnh suốt hợp đồng, và chưa
## từng được gia hạn lần nào.
static func may_extend(actor: Player) -> bool:
	return is_staff(actor) and not work_state(actor).get(KEY_EXTENDED, false) \
		and work_state(actor).get(KEY_PERFECT, false) \
		and actor.career >= career_max()


# --- Đơn hàng của ca --------------------------------------------------------

## Khách của máy cho một lượt, khi lượt trước không người chơi nào đặt món.
##
## Quán vẫn phải có việc mà làm, nên máy dựng một tới ba người khách. Bốc từ hạt
## giống ván nên mọi máy dựng ra đúng bấy nhiêu đơn, đúng bấy nhiêu món.
static func npc_orders(actor: Player, rng: RandomNumberGenerator) -> Array:
	var board: Array = menu()
	if board.is_empty():
		board = pick_dishes([], menu_size(), rng)
	# Thử việc thì một đơn thôi cho quen tay; làm thật rồi mới đông khách.
	var count := 1 if actor != null and is_training(actor) \
		else rng.randi_range(1, int(work().get("orders_max", 3)))
	var out: Array = []
	for i in count:
		out.append({
			"dish": board[rng.randi_range(0, board.size() - 1)],
			"qty": 2 if rng.randf() < 0.3 else 1,
			"buyer": "",
		})
	return out


## Khoác lên một đơn trần (chỉ có món, số lượng, người mua) đủ ba lớp giá và phần
## COS có thể đã bẻ cong.
##
## Ba lớp giá theo đúng thiết kế:
##
##   official — giá quán thật sự đăng, không ai bẻ cong được;
##   staff    — con số hiện trên đơn của người chơi;
##   customer — con số khách nhìn thấy, cũng chính là số tiền khách trả.
##
## Bình thường cả ba bằng nhau. COS chỉ đụng vào MỘT phía: đụng phía khách thì
## tiền vào quán lệch thật; đụng phía nhân viên thì tiền vào quán đúng, chỉ có
## màn hình của người chơi là nói dối. Người chơi nhìn thấy chênh lệch giống hệt
## nhau trong cả hai trường hợp — chỗ phân biệt duy nhất là tấm menu ở khu 2, vì
## COS không đụng tới nó.
##
## Kiểu thứ ba nguy hiểm hơn cả: COS đổi luôn TÊN MÓN trên đơn. Người chơi nấu
## đúng thứ mình đọc được, gửi đi, và khách nhận về một món mình không hề đặt.
static func dress_order(actor: Player, raw: Dictionary,
		rng: RandomNumberGenerator) -> Dictionary:
	var picked: String = raw.get("dish", "")
	var qty := maxi(int(raw.get("qty", 1)), 1)
	var customers: Array = work().get("customers", [])
	var who: String = raw.get("customer", "")
	if who.is_empty():
		var buyer: String = raw.get("buyer", "")
		if not buyer.is_empty() and Game.players.has(buyer):
			who = Game.players[buyer].display_name
		elif not customers.is_empty():
			who = customers[rng.randi_range(0, customers.size() - 1)]
		else:
			who = "Khách"

	var official := official_price(picked)
	var touched := COS_NONE
	var gap := 0
	var shown := picked
	# Ba chỗ COS không ra tay:
	#
	#   * hai lượt thử việc — để người chơi biết "bình thường" trông ra sao đã;
	#   * những lượt quán không có ai làm — không có màn hình nhân viên nào để bẻ;
	#   * và ĐƠN CỦA NGƯỜI CHƠI KHÁC.
	#
	# Chỗ thứ ba là chủ ý. COS chặn luồng tin giữa hai người rồi bẻ cong nó, nên
	# thả nó vào một giao dịch giữa hai người chơi thật là gieo nghi ngờ giữa hai
	# người mà không ai trong cuộc biết vì sao. Cơ chế ấy đáng để làm cho tử tế
	# chứ không nên để nó lẫn vào đây; tạm thời COS chỉ đụng tới khách của máy.
	if actor != null and not is_training(actor) \
			and String(raw.get("buyer", "")).is_empty() \
			and rng.randf() < float(work().get("cos_chance", 0.35)):
		var roll := rng.randf()
		if roll < float(work().get("cos_dish_share", 0.2)):
			touched = COS_DISH
			shown = pick_dishes([picked], 1, rng)[0]
		elif roll < float(work().get("cos_dish_share", 0.2)) \
				+ float(work().get("cos_staff_share", 0.3)):
			touched = COS_STAFF
		else:
			touched = COS_CUSTOMER
		if touched != COS_DISH:
			var gaps: Array = work().get("cos_gaps", [-5, 5])
			gap = int(gaps[rng.randi_range(0, gaps.size() - 1)])

	var staff_price := official + (gap if touched == COS_STAFF else 0)
	var customer_price := official + (gap if touched == COS_CUSTOMER else 0)
	return {
		"id": raw.get("id", ""),
		"dish": picked,
		"shown_dish": shown,
		"qty": qty,
		"buyer": raw.get("buyer", ""),
		"customer": who,
		"cos": touched,
		"official": official,
		"staff_price": maxi(staff_price, 1),
		"customer_price": maxi(customer_price, 1),
		"paid": maxi(customer_price, 1) * qty,
		# Nhân viên đã xử lý đơn này chưa, và đã bỏ món gì vào hộp.
		"take": TAKE_NONE,
		"served": "",
	}


## Món mà mớ nguyên liệu trong chảo làm ra, rỗng nếu không khớp công thức nào.
##
## Phải khớp KHÍT: thừa một thứ hay thiếu một thứ đều không ra món nào cả. Nhờ
## vậy cái chảo tự nó là bài kiểm tra cẩm nang, không cần ai chấm.
static func dish_for_ingredients(basket: Array) -> String:
	for entry: Dictionary in dishes():
		var id: String = entry.get("id", "")
		var need := recipe(id)
		if need.size() != basket.size():
			continue
		var same := true
		for item: String in need:
			if not basket.has(item):
				same = false
				break
		if same:
			return id
	return ""


## Con số chênh lệch mà người chơi nhìn thấy trên đơn: có hay không.
static func looks_off(order: Dictionary) -> bool:
	return int(order.get("staff_price", 0)) * int(order.get("qty", 1)) \
		!= int(order.get("paid", 0))


## Tiền vào quán có thật sự lệch so với giá chính thức không. Đây mới là sự thật,
## và người chơi thì không được thấy nó.
static func really_off(order: Dictionary) -> bool:
	return int(order.get("official", 0)) * int(order.get("qty", 1)) \
		!= int(order.get("paid", 0))


## Cách xử lý đơn này có đúng không, và kèm theo lời giải thích.
static func judge_take(order: Dictionary, take: String) -> Dictionary:
	var wrong := really_off(order)
	if take == TAKE_REPORT:
		return {
			"right": wrong,
			"career": 1 if wrong else -1,
			"text": say("report_right") if wrong else say("report_wrong"),
		}
	return {
		"right": not wrong,
		"career": 0 if not wrong else -1,
		"text": say("confirm_right") if not wrong else say("confirm_missed"),
	}


# --- Bếp --------------------------------------------------------------------

## Vạch chạy nhanh chừng nào ở lần canh thứ `round_index`, tính bằng phần chiều
## dài thanh mỗi giây.
static func cook_speed(round_index: int) -> float:
	var speeds: Array = work().get("cook_speeds", [1.0])
	return float(speeds[clampi(round_index, 0, speeds.size() - 1)])


## Điểm của một lần canh vạch: `offset` là khoảng cách từ vạch tới tâm vùng đích,
## tính theo phần chiều dài thanh.
static func cook_score(offset: float) -> int:
	var points: Array = work().get("cook_points", [100, 75, 45, 5])
	if offset <= float(work().get("cook_core", 0.045)):
		return int(points[0])
	if offset <= float(work().get("cook_good", 0.1)):
		return int(points[1])
	if offset <= float(work().get("cook_near", 0.175)):
		return int(points[2])
	return int(points[3])


## Bậc điểm của cả bốn lần canh: được hay mất mấy điểm uy tín nghề.
static func cook_band(total: int) -> Dictionary:
	for band: Dictionary in work().get("cook_bands", []):
		if total >= int(band.get("min", 0)):
			return band
	return {"career": 0, "text": ""}


# --- Giai đoạn Thực thi -----------------------------------------------------

static func resolve_leave(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	var rule := filter(actor)
	SituationFilter.note(rule, actor, SituationFilter.pick(rule, actor, rng))
	return {"text": "Bạn rời khỏi quán ăn."}


## Đăng kí làm việc tại quán. Quán đang thiếu người nên ghi tên là nhận; cái phải
## trả nằm ở chỗ khác — mười lượt không đi đâu được.
static func resolve_apply(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	var rule := filter(actor)
	SituationFilter.note(rule, actor, SituationFilter.pick(rule, actor, rng))

	actor.job = JOB
	actor.job_level = 1
	actor.job_turns = 0
	actor.salary = int(work().get("salary", 70))
	actor.career = int(work().get("career_start", 4))
	actor.start_busy(Player.BUSY_WORK, lock_turns())

	# Menu thì quán đã treo sẵn từ trước, người mới vào không phải dựng lại.
	actor.work_state = {
		KEY_SHIFT: 0,
		KEY_CONTRACT: lock_turns(),
		KEY_SERVED: 0,
		KEY_PEAKED: false,
		KEY_PERFECT: true,
		KEY_EXTENDED: false,
	}
	return {"ok": true, "text": recruit().get("hired", "")}


## Khép lại một ca làm và ghi kết quả vào nhân vật.
##
## `report` là thứ máy của người làm gửi tới, gồm:
##   takes       — id đơn -> TAKE_CONFIRM / TAKE_REPORT
##   served      — id đơn -> id món đã bỏ vào hộp gửi đi
##   cook_scores — điểm của từng lần canh lửa trong cả ca
##   overtime    — có đơn nào bỏ dở tới lúc hết giờ không
##   menu        — menu mới người chơi vừa đăng, rỗng nếu lượt này không đổi menu
##
## Hàm này chạy trên MỌI máy với cùng một `report` nên ai cũng ghi ra một trạng
## thái như nhau. `orders` là hàng đơn của lượt, cũng giống nhau trên mọi máy.
static func resolve_shift(actor: Player, orders: Array,
		report: Dictionary) -> Dictionary:
	var state: Dictionary = actor.work_state
	if state.is_empty():
		return {"ok": true, "text": ""}

	var lines: PackedStringArray = []
	var delta := 0
	var touched := false

	# Cách xử lý từng đơn: nhận hay báo sai tiền.
	var takes: Dictionary = report.get("takes", {})
	var served: Dictionary = report.get("served", {})
	var sent := 0
	var mistaken := 0
	var takings := 0
	# Mỗi cách xử lý đơn có lời riêng của nó — xác nhận đúng, xác nhận cho lọt,
	# báo đúng, báo nhầm. Gom theo lời chứ không gom theo đúng/sai, nếu không thì
	# một đơn xác nhận đúng lại bị kể thành "bạn báo sai thanh toán".
	var verdicts: Dictionary = {}
	var spoken: Array[String] = []
	for order: Dictionary in orders:
		var id: String = order.get("id", "")
		var take: String = takes.get(id, TAKE_NONE)
		if take != TAKE_NONE:
			touched = true
			var verdict := judge_take(order, take)
			delta += int(verdict["career"])
			var told: String = verdict["text"]
			if not verdicts.has(told):
				spoken.append(told)
			verdicts[told] = int(verdicts.get(told, 0)) + 1
			# Báo sai thanh toán là huỷ đơn: quán không nấu món cho một đơn mà
			# tiền vào không khớp. Khách được hoàn tiền và nhận thông báo.
			if take == TAKE_REPORT:
				order["cancelled"] = true
				continue
		var box: String = served.get(id, "")
		if box.is_empty():
			continue
		touched = true
		# Đơn nào cũng phải ghi lại mình đã nhận món gì: người mua sẽ đối chiếu.
		order["served"] = box
		sent += 1
		if box == order.get("dish", ""):
			state[KEY_SERVED] = int(state.get(KEY_SERVED, 0)) + 1
			# Doanh thu chỉ tính những đơn giao trót lọt: hộp gửi nhầm hay đơn bị
			# huỷ thì quán không thu được đồng nào.
			takings += int(order.get("paid", 0))
		else:
			mistaken += 1
	if sent > 0:
		lines.append("Đã gửi %d đơn." % sent)
	for told: String in spoken:
		var times := int(verdicts[told])
		lines.append(told if times <= 1 else "%s (×%d)" % [told, times])
	if mistaken > 0:
		lines.append("Có %d hộp bạn gửi không đúng món khách đặt." % mistaken)

	# Bếp: cả ca cộng lại rồi mới xếp bậc, chứ không chấm từng nồi một.
	var hits: Array = report.get("cook_scores", [])
	var total := -1
	if not hits.is_empty():
		touched = true
		total = 0
		for value: int in hits:
			total += int(value)
		# Nấu nhiều nồi thì quy về thang bốn lần canh cho công bằng.
		var scaled := int(round(float(total) * float(cook_rounds()) / float(hits.size())))
		var band := cook_band(scaled)
		delta += int(band.get("career", 0))
		lines.append("Bếp: %d điểm qua %d lần canh lửa. %s" % [
			total, hits.size(), band.get("text", "")])

	if report.get("overtime", false):
		touched = true
		var fine := int(work().get("overtime_penalty", 1))
		delta -= fine
		lines.append(say("overtime_failed") % fine)

	if not touched:
		lines.append(say("idle_shift"))

	# Menu mới chỉ thay bảng khi ca đã khép lại, nên khách vẫn thấy menu cũ suốt
	# lượt này và chỉ đọc menu mới từ lượt sau.
	var fresh: Array = report.get("menu", [])
	if not fresh.is_empty():
		Game.set_shop_menu(fresh)
		lines.append("Menu mới đã đăng lên Ngon Go, khách sẽ thấy từ lượt sau.")

	actor.career = clampi(actor.career + delta, career_floor(), career_max())
	# "Chạm đỉnh rồi giữ nguyên tới hết hợp đồng" — nên chỉ tính là mất chuỗi khi
	# đã từng lên tới đỉnh mà sau đó lại tụt xuống. Mấy ca đầu còn đang leo dần
	# thì không phải là tụt.
	if actor.career >= career_max():
		state[KEY_PEAKED] = true
	elif state.get(KEY_PEAKED, false):
		state[KEY_PERFECT] = false
	state[KEY_SHIFT] = int(state.get(KEY_SHIFT, 0)) + 1
	state[KEY_REVENUE] = takings
	actor.work_state = state

	var outcome := {
		"ok": true,
		"title": say("wrap_title"),
		"text": "\n".join(lines),
		"career": actor.career,
		"career_delta": delta,
		# Ca này gửi đi bao nhiêu đơn. Bảng nhiệm vụ đọc con số này để tính tiến độ
		# cho những việc đếm đơn hàng.
		"served": sent,
	}

	# Cạn uy tín nghề là đi ngay, không chờ hết hợp đồng. Chạm 0 đã là mất việc,
	# giống Fast Food và Quán nước — trước đây ô này còn cho tụt xuống dưới 0 nên
	# thực tế chẳng bao giờ đuổi ai.
	if actor.career <= 0:
		outcome["title"] = say("fired_title")
		outcome["text"] = "%s\n\n%s" % [outcome["text"], say("fired")]
		outcome["fired"] = true
		actor.change_reputation(-int(work().get("fired_reputation", 15)))
		end_job(actor)
		return outcome

	actor.spend_busy_turn()
	if int(state[KEY_SHIFT]) >= contract_turns(actor):
		# Tay nghề cao suốt hợp đồng thì chủ quán còn muốn giữ lại; nếu không thì
		# đây là ca cuối.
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
	return outcome


## Lời mời ở lại có đang chờ người này trả lời không.
static func offer_open(actor: Player) -> bool:
	return is_staff(actor) and work_state(actor).get(KEY_OFFER, false)


## Nhận lời mời ở lại thêm một chặng nữa. Không trả lời gì thì coi như từ chối:
## lượt sau mở ra là chủ quán đã hiểu.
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
	actor.salary = int(work().get("salary_extended", 105))
	actor.start_busy(Player.BUSY_WORK, extension_turns())
	return {
		"ok": true,
		"title": say("extend_title"),
		"text": String(say("extended")) % [extension_turns(), actor.salary,
			int(round(float(work().get("revenue_share", 0.3)) * 100.0))],
	}


## Khép lại chặng đường ở quán: hết hợp đồng hay bị đuổi thì cũng thế.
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
	# Rời quán là quán mở ra một chu kỳ mới: chỗ này thôi là nơi làm việc và trở
	# lại thành một cái quán để ghé, nên danh sách tình huống nạp lại từ đầu.
	SituationFilter.reset(actor, SEEN_SITUATIONS)


# --- Trang cửa sổ của phần trước cửa ----------------------------------------

static func opening_page(_actor: Player) -> String:
	return PAGE_INTRO


static func page(page_id: String, actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	match page_id:
		PAGE_INTRO:
			return {
				"title": "Quán ăn",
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
				"title": picked.get("title", "Quán ăn"),
				"body": picked.get("text", ""),
				"choices": choices,
			}

		PAGE_JOB:
			return {
				"title": recruit().get("title", "Tìm hiểu công việc"),
				"body": String(recruit().get("notice", "")) % [
					lock_turns(), training_turns(), lock_turns() - training_turns()],
				"typing": true,
				"choices": [
					{"id": PICK_APPLY, "label": "ĐĂNG KÝ"},
					{"id": PICK_LEAVE, "label": "ĐỂ SAU"},
				],
			}

		PAGE_APPLY_CONFIRM:
			return {
				"title": "Xác nhận đăng kí làm việc",
				"body": String(recruit().get("confirm", "")) % [
					lock_turns(), int(work().get("salary", 70))],
				"choices": [
					{"id": PICK_YES, "label": "Xác nhận"},
					{"id": PICK_NO, "label": "Hủy bỏ"},
				],
			}

		PAGE_EXTEND:
			return {
				"title": say("extend_title"),
				"body": String(say("extend_text")) % [
					extension_turns(), int(work().get("salary_extended", 105)),
					int(round(float(work().get("revenue_share", 0.3)) * 100.0))],
				"typing": true,
				"choices": [
					{"id": PICK_YES, "label": say("extend_yes")},
					{"id": PICK_NO, "label": say("extend_no")},
				],
			}

	return {}
