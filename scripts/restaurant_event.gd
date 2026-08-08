class_name RestaurantEvent
extends RefCounted

## Sự kiện của ô Quán ăn: nội dung các lớp cửa sổ và luật xử lý đi kèm.
##
## Cùng khuôn với ô Trường học và ô Tòa soạn ở phần đầu — lời dẫn trước cửa, một
## tình huống bốc mỗi lượt, rồi tới bảng tuyển dụng — nhưng cái mở ra sau đó thì
## khác hẳn hai nơi kia: nghề Nhân viên quán ăn giữ chân người chơi tại quán đúng
## mười lượt, và mỗi lượt ấy là một CA LÀM có việc phải làm chứ không phải một
## buổi ngồi nghe.
##
## Một ca làm là một chuỗi bước nối nhau: cập nhật menu, tiếp nhận đơn, kiểm tra
## tiền khách trả, chọn nguyên liệu, đưa vào bếp, kiểm thành phẩm, gửi món, rồi
## lượt sau xác nhận khách đã nhận. Mỗi bước là một lựa chọn có đúng có sai, và
## toàn bộ chuỗi lựa chọn ấy đi thành MỘT quyết định của lượt (`TurnIntent.picks`)
## chứ không phải mỗi bước một lượt.
##
## Ca làm được dựng ra từ `plan()`. Giao diện gọi nó để biết hôm nay phải làm gì,
## Giai đoạn Thực thi gọi lại đúng nó để chấm — hai bên dựng từ cùng một hạt giống
## nên ra cùng một ca, không cần gửi nội dung ca qua mạng.
##
## Lớp này chỉ đọc dữ liệu và tính toán, không đụng tới giao diện.

const DATA_PATH := "res://data/restaurant.json"

## Cẩm nang nguyên liệu nấu ăn. Còn để trống thì bước Chuẩn bị nguyên liệu tự bỏ
## qua — xem `recipe()`.
const COOKBOOK_PATH := "res://data/cookbook.json"

## Công trình mà sự kiện này gắn vào.
const BUILDING_ID := "restaurant1"

## Nghề mở ra từ đây.
const JOB := "eatery_staff"

## Cờ đánh dấu đã làm ở quán rồi. Người mang cờ này không thấy bảng tuyển dụng
## nữa, dù ra đi hết hợp đồng hay bị cho thôi việc giữa chừng.
const FORMER_FLAG := "eatery_former"

## Danh sách nội dung có nhớ: đã trải qua thì lần sau không gặp lại.
const SEEN_SITUATIONS := "restaurant_situations"

## Hành động kết thúc lượt, phải khớp với id trong buildings.json.
const ACT_LEAVE := "eatery_leave"
const ACT_APPLY := "eatery_apply"
const ACT_SHIFT := "eatery_shift"

## Trang cửa sổ. Giao diện chỉ hiểu bấy nhiêu tên này.
const PAGE_INTRO := "eatery_intro"
const PAGE_SITUATION := "eatery_situation"
const PAGE_JOB := "eatery_job"
const PAGE_APPLY_CONFIRM := "eatery_apply_confirm"
const PAGE_TRAINING := "eatery_training"
const PAGE_BRIEF := "eatery_brief"
const PAGE_WRAP := "eatery_wrap"

## Trang của một bước trong ca: "eatery_step:3".
const PAGE_STEP_PREFIX := "eatery_step:"

## Mã lựa chọn của người chơi trong cửa sổ.
const PICK_ENTER := "eatery_enter"
const PICK_IGNORE := "eatery_ignore"
const PICK_LEAVE := "eatery_leave_pick"
const PICK_JOB := "eatery_job_pick"
const PICK_APPLY := "eatery_apply_pick"
const PICK_YES := "eatery_yes"
const PICK_NO := "eatery_no"
const PICK_GO := "eatery_go"
const PICK_CLOSE := "eatery_close"

## Lựa chọn thứ mấy của bước đang mở: "eatery_opt:2".
const PICK_OPTION_PREFIX := "eatery_opt:"

## Các loại bước trong một ca làm.
const STEP_CLOSE := "close"           ## xác nhận đơn lượt trước đã tới tay khách
const STEP_MENU_PICK := "menu_pick"   ## kéo một món quán yêu cầu vào menu
const STEP_MENU_PRICE := "menu_price" ## đặt giá cho một món trước khi đăng
const STEP_TAKE := "take"             ## tiếp nhận đơn mới
const STEP_PAY := "pay"               ## đối chiếu tiền khách đã trả
const STEP_PREP := "prep"             ## lấy một nguyên liệu trong kho
const STEP_COOK := "cook"             ## đưa vào bếp
const STEP_CHECK := "check"           ## kiểm tra thành phẩm
const STEP_DELIVER := "deliver"       ## gửi món cho khách

## Những bước thuộc về một đơn hàng. Sai bất kỳ bước nào trong số này thì đơn ấy
## coi như hỏng, và lượt sau khách sẽ khiếu nại.
const ORDER_STEPS := [STEP_TAKE, STEP_PAY, STEP_PREP, STEP_CHECK, STEP_DELIVER]

## Chỗ bất thường của một đơn hàng. Chỉ xuất hiện sau khi đã học việc xong.
const FLAW_NONE := ""
const FLAW_OFF_MENU := "off_menu"   ## khách đặt món không có trên menu đang công khai
const FLAW_PAY := "pay"             ## số tiền khách trả không khớp giá menu
const FLAW_DISH := "dish"           ## bếp trả ra thành phẩm không đúng đơn
const FLAW_ADDRESS := "address"     ## thông tin người nhận không khớp

## Trong một ca, làm đúng từ mức này trở lên thì giữ nguyên uy tín nghề; đúng hết
## thì được cộng, dưới mức này thì bị trừ.
const PASS_RATIO := 0.7

## Khoá của trạng thái công việc, cất trong `Player.work_state`.
const KEY_MENU := "menu"             ## 5 món đang công khai trên Ngon Go
const KEY_PRICES := "prices"         ## giá đang niêm yết: id món -> tiền
const KEY_SHIFT := "shift"           ## đã làm bao nhiêu ca
const KEY_DELIVERING := "delivering" ## đơn đã gửi đi, chờ lượt sau xác nhận
const KEY_SERVED := "served"         ## số đơn đã hoàn tất trọn vẹn
const KEY_SPOILED := "spoiled"       ## số đơn để hỏng

static var _data: Dictionary
static var _cookbook: Dictionary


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


static func task_name(key: String) -> String:
	return (work().get("tasks", {}) as Dictionary).get(key, key)


static func step_text(key: String) -> String:
	return (work().get("steps", {}) as Dictionary).get(key, "")


static func label(key: String) -> String:
	return (work().get("labels", {}) as Dictionary).get(key, key)


# --- Bể món ăn và cẩm nang -------------------------------------------------

static func dishes() -> Array:
	return data().get("dishes", [])


static func dish(dish_id: String) -> Dictionary:
	for entry: Dictionary in dishes():
		if entry.get("id", "") == dish_id:
			return entry
	return {}


static func dish_name(dish_id: String) -> String:
	return dish(dish_id).get("name", dish_id)


## Giá quán niêm yết cho một món trong bảng giá gốc. Giá thật đang treo trên Ngon
## Go thì nằm trong menu của người chơi — xem `menu_price()`.
static func dish_price(dish_id: String) -> int:
	return int(dish(dish_id).get("price", 0))


## Công thức của một món: mảng id nguyên liệu. Rỗng khi cẩm nang chưa có trang
## cho món này — lúc ấy bước Chuẩn bị nguyên liệu tự bỏ qua.
static func recipe(dish_id: String) -> Array:
	return (cookbook().get("recipes", {}) as Dictionary).get(dish_id, [])


static func ingredient_name(ingredient_id: String) -> String:
	var entry: Dictionary = (cookbook().get("ingredients", {}) as Dictionary).get(ingredient_id, {})
	return entry.get("name", ingredient_id)


## Cẩm nang đã có nội dung chưa. Chưa có thì cả quán vẫn chạy, chỉ thiếu đúng
## bước chọn nguyên liệu.
static func has_cookbook() -> bool:
	return not (cookbook().get("ingredients", {}) as Dictionary).is_empty()


# --- Bốc tình huống trước cửa ----------------------------------------------

## Tình huống của lượt này khi người chơi bước vào quán.
##
## Danh sách lọc dần cho tới khi gặp bảng tuyển dụng: mỗi lần ghé là một tình
## huống rụng đi. Bảng tuyển dụng là điểm dừng — nó KHÔNG rụng theo, đọc rồi bỏ
## đi thì lần sau quay lại vẫn còn đó.
static func situation(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	var pool: Array = []
	var fallback: Array = []
	for entry: Dictionary in data().get("situations", []):
		if not _is_open(entry, actor):
			continue
		fallback.append(entry)
		if entry.get("recruit", false) or not actor.has_seen(SEEN_SITUATIONS, entry.get("id", "")):
			pool.append(entry)
	return _pick(pool if not pool.is_empty() else fallback, rng)


static func _prunes(entry: Dictionary) -> bool:
	return not entry.get("recruit", false)


static func _is_open(entry: Dictionary, actor: Player) -> bool:
	if entry.get("needs", "") == "recruit":
		return can_apply(actor)
	return true


## Người này còn nộp được hồ sơ vào quán không. Đúng bằng điều kiện của hành động
## ACT_APPLY khai trong buildings.json.
static func can_apply(actor: Player) -> bool:
	return not actor.has_job() and not actor.has_flag(FORMER_FLAG)


static func _pick(list: Array, rng: RandomNumberGenerator) -> Dictionary:
	if list.is_empty():
		return {}
	return list[rng.randi_range(0, list.size() - 1)]


static func _shuffled(list: Array, rng: RandomNumberGenerator) -> Array:
	var out := list.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var keep: Variant = out[i]
		out[i] = out[j]
		out[j] = keep
	return out


## Bốc `count` món khác nhau trong bể 25 món, bỏ qua những id nằm trong `avoid`.
static func _pick_dishes(avoid: Array, count: int, rng: RandomNumberGenerator) -> Array:
	var bag: Array = []
	for entry: Dictionary in dishes():
		if not avoid.has(entry.get("id", "")):
			bag.append(entry.get("id", ""))
	bag = _shuffled(bag, rng)
	return bag.slice(0, mini(count, bag.size()))


## Những món dễ nhầm với `target`, dùng làm mồi nhử trong danh sách món ăn. Món
## trùng chữ đầu được ưu tiên: Phở bò đứng cạnh Phở gà mới là một phép thử thật.
static func _decoys(target: String, count: int, rng: RandomNumberGenerator) -> Array:
	var head: String = dish_name(target).split(" ")[0]
	var near: Array = []
	var far: Array = []
	for entry: Dictionary in dishes():
		var id: String = entry.get("id", "")
		if id == target:
			continue
		if dish_name(id).begins_with(head):
			near.append(id)
		else:
			far.append(id)
	var bag: Array = _shuffled(near, rng) + _shuffled(far, rng)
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


static func menu_size() -> int:
	return int(work().get("menu_size", 5))


static func menu_every() -> int:
	return maxi(int(work().get("menu_every", 2)), 1)


## Ca thứ mấy đang tới, đếm từ 0. Hai ca đầu là học việc.
static func shift_index(actor: Player) -> int:
	return int(work_state(actor).get(KEY_SHIFT, 0))


static func is_training(actor: Player) -> bool:
	return shift_index(actor) < training_turns()


## Ca này có nhiệm vụ cập nhật menu không: cứ hai ca làm thật thì một lần.
static func _menu_due(shift: int) -> bool:
	return shift >= training_turns() and (shift - training_turns()) % menu_every() == 0


## Giá đang treo trên Ngon Go cho một món. Đây là giá của chính người chơi đăng
## lên chứ không phải bảng giá gốc: đặt sai giá thì đơn hàng lệch theo.
static func menu_price(actor: Player, dish_id: String) -> int:
	var prices: Dictionary = work_state(actor).get(KEY_PRICES, {})
	return int(prices.get(dish_id, dish_price(dish_id)))


# --- Dựng ca làm của lượt ---------------------------------------------------

## Toàn bộ ca làm hôm nay: danh sách việc phải làm và từng bước một.
##
## Mỗi bước là { kind, title, body, options, answer, weight }. `answer` là chỉ số
## lựa chọn đúng; `weight` 0 nghĩa là bước kể chuyện, không chấm điểm.
##
## Hàm này không ghi gì vào nhân vật. Giao diện gọi nó mỗi lần vẽ lại một trang,
## Giai đoạn Thực thi gọi nó một lần để chấm — cùng hạt giống thì cùng một ca.
static func plan(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	var state := work_state(actor)
	if state.is_empty():
		return {}

	var shift := int(state.get(KEY_SHIFT, 0))
	var training := shift < training_turns()
	var menu: Array = state.get(KEY_MENU, [])
	var steps: Array = []
	var tasks: Array = []

	# 1. Đơn đã gửi đi từ lượt trước giờ mới tới tay khách.
	var delivering: Dictionary = state.get(KEY_DELIVERING, {})
	if not delivering.is_empty():
		tasks.append(task_name("close"))
		steps.append(_close_step(delivering))

	# 2. Menu cho lượt tiếp theo.
	var wanted: Array = []
	if _menu_due(shift):
		tasks.append(task_name("menu"))
		wanted = _pick_dishes([], menu_size(), rng)
		for id: String in wanted:
			steps.append(_menu_pick_step(id, rng))
		steps.append(_menu_price_step(wanted, rng))

	# 3. Đơn hàng của ca. Học việc thì đơn nào cũng sạch sẽ; qua học việc rồi mới
	#    bắt đầu có đơn bất thường.
	var order := _make_order(menu, training, rng)
	tasks.append(task_name("take"))
	tasks.append(task_name("pay"))
	if not recipe(order["dish"]).is_empty():
		tasks.append(task_name("prep"))
	tasks.append(task_name("cook"))
	tasks.append(task_name("check"))
	tasks.append(task_name("deliver"))
	steps.append_array(_order_steps(actor, order, rng))

	# 4. Đơn rơi vào máy sát giờ đóng cửa. Người của quán được làm nốt trong lúc
	#    quán dọn dẹp — đó là đặc quyền của nghề này, nên nó không tốn một lượt.
	var pending := not training and rng.randf() < float(work().get("pending_chance", 0.25))

	return {
		"shift": shift,
		"training": training,
		"tasks": tasks,
		"steps": steps,
		"order": order,
		"wanted": wanted,
		"pending": pending,
	}


## Đơn hàng của ca: khách nào, món gì, mấy phần, trả bao nhiêu, và lệch ở đâu.
static func _make_order(menu: Array, training: bool, rng: RandomNumberGenerator) -> Dictionary:
	var flaw := FLAW_NONE
	if not training and rng.randf() < float(work().get("anomaly_chance", 0.34)):
		var kinds := [FLAW_OFF_MENU, FLAW_PAY, FLAW_DISH, FLAW_ADDRESS]
		flaw = kinds[rng.randi_range(0, kinds.size() - 1)]

	var pool: Array = menu
	if flaw == FLAW_OFF_MENU:
		# Món khách đặt phải là món KHÔNG nằm trên menu đang công khai, nếu không
		# thì chẳng có gì để người chơi nhìn ra.
		pool = _pick_dishes(menu, 1, rng)
	if pool.is_empty():
		pool = _pick_dishes([], 1, rng)
	var picked: String = pool[rng.randi_range(0, pool.size() - 1)]

	var qty := 1
	if rng.randf() < 0.35:
		qty = rng.randi_range(2, maxi(int(work().get("order_max", 3)), 2))

	var customers: Array = work().get("customers", [])
	var who: String = customers[rng.randi_range(0, customers.size() - 1)] \
		if not customers.is_empty() else "Khách"

	return {
		"dish": picked,
		"qty": qty,
		"customer": who,
		"flaw": flaw,
		# Lệch bao nhiêu tiền, bốc sẵn ở đây để giao diện và khâu chấm cùng thấy
		# một con số.
		"gap": rng.randi_range(1, 3) * 5 * (1 if rng.randf() < 0.5 else -1),
		# Bếp trả nhầm ra món nào, và người nhận trên đơn ghi tên ai.
		"wrong_dish": _pick_dishes([picked], 1, rng)[0],
		"wrong_customer": customers[rng.randi_range(0, customers.size() - 1)] \
			if not customers.is_empty() else "Khách",
	}


## Tiền khách đã trả cho đơn này, theo menu của chính người chơi.
static func paid_amount(actor: Player, order: Dictionary) -> int:
	var due := menu_price(actor, order["dish"]) * int(order["qty"])
	if order.get("flaw", "") == FLAW_PAY:
		return maxi(due + int(order.get("gap", 5)), 0)
	return due


static func order_due(actor: Player, order: Dictionary) -> int:
	return menu_price(actor, order["dish"]) * int(order["qty"])


## Các bước xử lý một đơn hàng. Đơn lệch ở khâu nào thì dừng lại ngay ở khâu ấy:
## báo đơn không hợp lệ hay báo lỗi thanh toán là đơn khép lại, không nấu nữa.
static func _order_steps(actor: Player, order: Dictionary, rng: RandomNumberGenerator) -> Array:
	var flaw: String = order.get("flaw", "")
	var steps: Array = [_two_way(STEP_TAKE, step_text("take"),
		"take_ok", "take_bad", 1 if flaw == FLAW_OFF_MENU else 0)]
	if flaw == FLAW_OFF_MENU:
		return steps

	steps.append(_two_way(STEP_PAY, step_text("pay"),
		"pay_ok", "pay_bad", 1 if flaw == FLAW_PAY else 0))
	if flaw == FLAW_PAY:
		return steps

	for ingredient: String in recipe(order["dish"]):
		steps.append(_prep_step(order["dish"], ingredient, rng))

	steps.append({
		"kind": STEP_COOK,
		"title": task_name("cook"),
		"body": step_text("cook"),
		"options": [label("cook_go")],
		"answer": 0,
		"weight": 0,
	})
	var check := _two_way(STEP_CHECK, step_text("check"),
		"check_ok", "check_bad", 1 if flaw == FLAW_DISH else 0)
	# Thành phẩm còn phụ thuộc vào nguyên liệu người chơi vừa bỏ vào bếp, mà cái
	# đó chỉ biết được lúc chấm, nên đáp án của bước này tính lại ở `answer_at()`.
	check["answer_from"] = STEP_PREP
	steps.append(check)
	steps.append(_two_way(STEP_DELIVER, step_text("deliver"),
		"deliver_ok", "deliver_bad", 1 if flaw == FLAW_ADDRESS else 0))
	return steps


## Một bước hai đường: đi tiếp, hoặc dừng lại báo có vấn đề. Lựa chọn "đi tiếp"
## luôn đứng trước để người chơi không phải dò lại vị trí nút ở mỗi bước.
static func _two_way(kind: String, body: String, go: String, stop: String,
		answer: int) -> Dictionary:
	return {
		"kind": kind,
		"title": task_name(kind),
		"body": body,
		"options": [label(go), label(stop)],
		"answer": answer,
		"weight": 1,
	}


static func _close_step(delivering: Dictionary) -> Dictionary:
	# Đơn làm đúng thì khách nhận món và đơn khép lại; đơn đã hỏng từ trong quán
	# thì lượt này khách quay lại, và việc phải làm là mở khiếu nại chứ không phải
	# bấm hoàn tất cho xong.
	return {
		"kind": STEP_CLOSE,
		"title": task_name("close"),
		"body": step_text("close"),
		"options": [label("close_ok"), label("close_bad")],
		"answer": 0 if delivering.get("good", true) else 1,
		"weight": 1,
	}


static func _menu_pick_step(target: String, rng: RandomNumberGenerator) -> Dictionary:
	var options: Array = _shuffled([target] + _decoys(target, 5, rng), rng)
	var labels: Array = []
	for id: String in options:
		labels.append("%s — %d $" % [dish_name(id), dish_price(id)])
	return {
		"kind": STEP_MENU_PICK,
		"title": task_name("menu"),
		"body": "%s\n\nMón cần đưa vào menu: [b]%s[/b]" % [step_text("menu_pick"), dish_name(target)],
		"options": labels,
		"dishes": options,
		"answer": options.find(target),
		"weight": 1,
	}


static func _menu_price_step(wanted: Array, rng: RandomNumberGenerator) -> Dictionary:
	var target: String = wanted[rng.randi_range(0, wanted.size() - 1)] if not wanted.is_empty() \
		else _pick_dishes([], 1, rng)[0]
	var right := dish_price(target)
	var options: Array = _shuffled([right, right + 5, maxi(right - 5, 1)], rng)
	var labels: Array = []
	for value: int in options:
		labels.append("%d $" % value)
	return {
		"kind": STEP_MENU_PRICE,
		"title": task_name("menu"),
		"body": "%s\n\n[b]%s[/b] — bảng giá của quán ghi bao nhiêu?" % [
			step_text("menu_price"), dish_name(target)],
		"options": labels,
		"prices": options,
		"dish": target,
		"answer": options.find(right),
		"weight": 1,
	}


static func _prep_step(dish_id: String, ingredient: String,
		rng: RandomNumberGenerator) -> Dictionary:
	var shelf: Array = [ingredient]
	var others: Array = []
	for id: String in (cookbook().get("ingredients", {}) as Dictionary):
		if id != ingredient and not recipe(dish_id).has(id):
			others.append(id)
	shelf.append_array(_shuffled(others, rng).slice(0, 4))
	shelf = _shuffled(shelf, rng)
	var labels: Array = []
	for id: String in shelf:
		labels.append(ingredient_name(id))
	return {
		"kind": STEP_PREP,
		"title": task_name("prep"),
		"body": "%s\n\nNguyên liệu cần lấy: [b]%s[/b]" % [
			step_text("prep"), ingredient_name(ingredient)],
		"options": labels,
		"answer": shelf.find(ingredient),
		"weight": 1,
	}


# --- Chấm một bước ----------------------------------------------------------

## Lựa chọn đúng của bước thứ `index`, tính cả những gì người chơi đã làm trước
## đó trong cùng ca.
##
## Chỉ bước kiểm thành phẩm mới cần tới `picks`: bỏ nhầm nguyên liệu vào bếp thì
## món ra lò không còn đúng đơn nữa, và lúc ấy đáp án đúng đổi từ "xác nhận
## thành phẩm" sang "trả lại bếp làm lại".
static func answer_at(shift_plan: Dictionary, index: int, picks: Array) -> int:
	var steps: Array = shift_plan.get("steps", [])
	if index < 0 or index >= steps.size():
		return -1
	var step: Dictionary = steps[index]
	var answer := int(step.get("answer", 0))
	if step.get("answer_from", "") == STEP_PREP and answer == 0 \
			and not _prep_all_right(shift_plan, picks, index):
		return 1
	return answer


## Mọi nguyên liệu bỏ vào bếp có đúng công thức không, xét trong phạm vi những
## bước đứng trước `before`.
static func _prep_all_right(shift_plan: Dictionary, picks: Array, before: int) -> bool:
	var steps: Array = shift_plan.get("steps", [])
	for i in mini(before, steps.size()):
		var step: Dictionary = steps[i]
		if step.get("kind", "") != STEP_PREP:
			continue
		if i >= picks.size() or int(picks[i]) != int(step.get("answer", 0)):
			return false
	return true


## Món ăn thật sự ra lò, sau khi tính cả nguyên liệu người chơi đã bỏ vào bếp.
## Đây là thứ hiện trong khay thành phẩm ở bước kiểm tra.
static func plated_dish(shift_plan: Dictionary, picks: Array, before: int) -> String:
	var order: Dictionary = shift_plan.get("order", {})
	if order.get("flaw", "") == FLAW_DISH:
		return order.get("wrong_dish", "")
	if not _prep_all_right(shift_plan, picks, before):
		return order.get("wrong_dish", "")
	return order.get("dish", "")


# --- Cửa sổ nào đang mở -----------------------------------------------------

## Trang mở ra khi người chơi bấm xem ô quán ăn mình đang đứng.
static func opening_page(actor: Player) -> String:
	if is_staff(actor) and actor.is_busy():
		return PAGE_TRAINING if is_training(actor) else PAGE_BRIEF
	return PAGE_INTRO


static func step_page_id(index: int) -> String:
	return "%s%d" % [PAGE_STEP_PREFIX, index]


static func step_index_of(page_id: String) -> int:
	return int(page_id.trim_prefix(PAGE_STEP_PREFIX)) if page_id.begins_with(PAGE_STEP_PREFIX) \
		else -1


static func option_pick(index: int) -> String:
	return "%s%d" % [PICK_OPTION_PREFIX, index]


static func option_index_of(pick: String) -> int:
	return int(pick.trim_prefix(PICK_OPTION_PREFIX)) if pick.begins_with(PICK_OPTION_PREFIX) \
		else -1


## Nội dung một trang cửa sổ: { title, body, typing, choices }.
static func page(page_id: String, actor: Player, rng: RandomNumberGenerator,
		picks: Array = []) -> Dictionary:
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

		PAGE_TRAINING:
			return _training_page(actor)

		PAGE_BRIEF:
			return _brief_page(actor, rng)

		PAGE_WRAP:
			return {
				"title": work().get("wrap_title", "Hết ca"),
				"body": work().get("wrap", ""),
				"choices": [{"id": PICK_CLOSE, "label": "Kết thúc ca"}],
			}

	if page_id.begins_with(PAGE_STEP_PREFIX):
		return step_page(actor, rng, step_index_of(page_id), picks)
	return {}


## Lời dẫn của một lượt học việc.
static func _training_page(actor: Player) -> Dictionary:
	var sessions: Array = work().get("training", [])
	if sessions.is_empty():
		return _brief_page(actor, null)
	var lesson: Dictionary = sessions[clampi(shift_index(actor), 0, sessions.size() - 1)]
	return {
		"title": lesson.get("title", "Học việc"),
		"body": lesson.get("text", ""),
		"typing": true,
		"choices": [{"id": PICK_GO, "label": lesson.get("start", "BẮT ĐẦU")}],
	}


## Bảng NHIỆM VỤ HÔM NAY: những việc của ca, kèm menu đang công khai.
static func _brief_page(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	var shift_plan := plan(actor, rng) if rng != null else {}
	var lines: PackedStringArray = []
	lines.append(work().get("brief", ""))
	lines.append("")
	for name_: String in shift_plan.get("tasks", []):
		lines.append("☐ %s" % name_)
	if _menu_due(int(shift_plan.get("shift", 0))):
		lines.append("")
		lines.append(work().get("menu_brief", ""))
	lines.append("")
	lines.append(menu_board(actor))
	return {
		"title": work().get("brief_title", "Nhiệm vụ hôm nay"),
		"body": "\n".join(lines),
		"choices": [{"id": PICK_GO, "label": "Bắt đầu làm việc"}],
	}


## Menu khách đang nhìn thấy trên Ngon Go trong lượt này.
static func menu_board(actor: Player) -> String:
	var lines: PackedStringArray = ["[b]MENU ĐANG CÔNG KHAI[/b]"]
	for id: String in work_state(actor).get(KEY_MENU, []):
		lines.append("· %s — %d $" % [dish_name(id), menu_price(actor, id)])
	return "\n".join(lines)


## Một bước trong ca. Phần thân của mấy bước xoay quanh đơn hàng được ghép thêm
## chính tờ đơn ấy, để người chơi có cái mà đối chiếu chứ không phải đoán.
static func step_page(actor: Player, rng: RandomNumberGenerator, index: int,
		picks: Array) -> Dictionary:
	var shift_plan := plan(actor, rng)
	var steps: Array = shift_plan.get("steps", [])
	if index < 0 or index >= steps.size():
		return {}
	var step: Dictionary = steps[index]
	var order: Dictionary = shift_plan.get("order", {})

	var body: String = step.get("body", "")
	match step.get("kind", ""):
		STEP_CLOSE:
			body = "%s\n\n%s" % [body, _slip(work_state(actor).get(KEY_DELIVERING, {}))]
		STEP_TAKE:
			body = "%s\n\n%s\n\n%s" % [body, _order_slip(actor, order), menu_board(actor)]
		STEP_PAY:
			body = "%s\n\n%s" % [body, _payment_slip(actor, order)]
		STEP_CHECK:
			body = "%s\n\n[b]KHAY THÀNH PHẨM[/b]\n· %s × %d\n\n[b]ĐƠN CỦA KHÁCH[/b]\n· %s × %d" % [
				body, dish_name(plated_dish(shift_plan, picks, index)), int(order.get("qty", 1)),
				dish_name(order.get("dish", "")), int(order.get("qty", 1))]
		STEP_DELIVER:
			body = "%s\n\n%s" % [body, _address_slip(order)]

	var choices: Array = []
	for i in (step.get("options", []) as Array).size():
		choices.append({"id": option_pick(i), "label": step["options"][i]})
	return {
		"title": "%s (%d/%d)" % [step.get("title", ""), index + 1, steps.size()],
		"body": body,
		"choices": choices,
	}


static func _order_slip(actor: Player, order: Dictionary) -> String:
	return "[b]ĐƠN NGON GO[/b]\n· Khách: %s\n· Món: %s × %d\n· Giá trên đơn: %d $" % [
		order.get("customer", ""), dish_name(order.get("dish", "")),
		int(order.get("qty", 1)), menu_price(actor, order.get("dish", ""))]


static func _payment_slip(actor: Player, order: Dictionary) -> String:
	return "[b]ĐỐI CHIẾU THANH TOÁN[/b]\n· %s × %d theo menu: %d $\n· Khách đã trả: %d $" % [
		dish_name(order.get("dish", "")), int(order.get("qty", 1)),
		order_due(actor, order), paid_amount(actor, order)]


static func _address_slip(order: Dictionary) -> String:
	var who: String = order.get("customer", "")
	var receiver: String = order.get("wrong_customer", who) \
		if order.get("flaw", "") == FLAW_ADDRESS else who
	return "[b]THÔNG TIN GIAO HÀNG[/b]\n· Người đặt: %s\n· Người nhận trên đơn: %s" % [
		who, receiver]


static func _slip(delivering: Dictionary) -> String:
	if delivering.is_empty():
		return ""
	return "[b]ĐƠN ĐANG GIAO[/b]\n· Khách: %s\n· Món: %s × %d\n· Doanh thu ghi nhận: %d $" % [
		delivering.get("customer", ""), dish_name(delivering.get("dish", "")),
		int(delivering.get("qty", 1)), int(delivering.get("paid", 0))]


# --- Giai đoạn Thực thi -----------------------------------------------------

## Rời khỏi quán. Không được gì, nhưng tình huống vừa xem thì coi như đã trải qua.
static func resolve_leave(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	var picked := situation(actor, rng)
	if _prunes(picked):
		actor.mark_seen(SEEN_SITUATIONS, picked.get("id", ""))
	return {"text": "Bạn rời khỏi quán ăn."}


## Đăng kí làm việc tại quán.
##
## Khác hai nơi kia, ở đây không có vòng xét duyệt nào: quán đang thiếu người,
## ghi tên là nhận. Cái phải trả nằm ở chỗ khác — mười lượt không đi đâu được.
##
## Người chơi chưa từng có menu nên quán tự bốc năm món làm menu ban đầu; menu ấy
## được dùng cho ca làm đầu tiên.
static func resolve_apply(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	var picked := situation(actor, rng)
	if _prunes(picked):
		actor.mark_seen(SEEN_SITUATIONS, picked.get("id", ""))

	actor.job = JOB
	actor.job_level = 1
	actor.job_turns = 0
	actor.salary = int(work().get("salary", 70))
	actor.career = int(work().get("career_start", 4))
	actor.start_busy(Player.BUSY_WORK, lock_turns())

	var menu := _pick_dishes([], menu_size(), rng)
	var prices := {}
	for id: String in menu:
		prices[id] = dish_price(id)
	actor.work_state = {
		KEY_MENU: menu,
		KEY_PRICES: prices,
		KEY_SHIFT: 0,
		KEY_DELIVERING: {},
		KEY_SERVED: 0,
		KEY_SPOILED: 0,
	}
	return {"ok": true, "text": recruit().get("hired", "")}


## Một ca làm trôi qua. `picks` là lựa chọn của người chơi cho từng bước, xếp
## đúng thứ tự các bước trong ca; thiếu bước nào thì bước ấy coi như bỏ trống.
static func resolve_shift(actor: Player, rng: RandomNumberGenerator,
		picks: Array) -> Dictionary:
	var shift_plan := plan(actor, rng)
	if shift_plan.is_empty():
		return {"ok": true, "text": ""}

	var steps: Array = shift_plan.get("steps", [])
	var state: Dictionary = actor.work_state
	var order: Dictionary = shift_plan.get("order", {})

	var graded := 0
	var right := 0
	var order_ok := true
	var delivered := false
	var missed: PackedStringArray = []
	var new_menu: Array = []
	var new_prices := {}

	for i in steps.size():
		var step: Dictionary = steps[i]
		var pick := int(picks[i]) if i < picks.size() else -1
		var correct := pick == answer_at(shift_plan, i, picks)
		var kind: String = step.get("kind", "")

		if int(step.get("weight", 1)) > 0:
			graded += 1
			if correct:
				right += 1
			else:
				missed.append(step.get("title", kind))
			if ORDER_STEPS.has(kind) and not correct:
				order_ok = false

		match kind:
			STEP_MENU_PICK:
				var options: Array = step.get("dishes", [])
				if pick >= 0 and pick < options.size():
					new_menu.append(options[pick])
			STEP_MENU_PRICE:
				var options: Array = step.get("prices", [])
				if pick >= 0 and pick < options.size():
					new_prices[step.get("dish", "")] = int(options[pick])
			STEP_CLOSE:
				# Đơn của lượt trước khép lại ở đây dù người chơi bấm đường nào:
				# nó đã đi khỏi quán rồi, chỉ còn chuyện ghi nhận sao cho đúng.
				var closing: Dictionary = state.get(KEY_DELIVERING, {})
				if closing.get("good", true) and correct:
					state[KEY_SERVED] = int(state.get(KEY_SERVED, 0)) + 1
				else:
					state[KEY_SPOILED] = int(state.get(KEY_SPOILED, 0)) + 1
				state[KEY_DELIVERING] = {}
			STEP_DELIVER:
				# Chỉ khi người chơi thật sự bấm gửi thì đơn mới lên đường.
				if pick == 0:
					delivered = true

	# Menu vừa đăng chỉ có hiệu lực từ lượt sau, mà ca này đã khép lại rồi nên
	# đây đúng là lúc thay bảng.
	if not new_menu.is_empty():
		var prices := {}
		for id: String in new_menu:
			prices[id] = int(new_prices.get(id, dish_price(id)))
		state[KEY_MENU] = new_menu
		state[KEY_PRICES] = prices

	if delivered:
		state[KEY_DELIVERING] = {
			"dish": order.get("dish", ""),
			"qty": order.get("qty", 1),
			"customer": order.get("customer", ""),
			"paid": paid_amount(actor, order),
			"good": order_ok,
		}

	state[KEY_SHIFT] = int(state.get(KEY_SHIFT, 0)) + 1
	actor.work_state = state

	var report := _report(shift_plan, graded, right, missed, picks.is_empty())
	report["career"] = _apply_career(actor, shift_plan, graded, right, picks.is_empty())

	# Ca cuối cùng của hợp đồng, hoặc cạn uy tín nghề giữa chừng.
	var last := actor.spend_busy_turn()
	if actor.career <= 0:
		report["title"] = work().get("fired_title", "Thôi việc")
		report["text"] = "%s\n\n%s" % [report["text"], work().get("fired", "")]
		report["fired"] = true
		_end_job(actor)
		actor.change_reputation(-int(work().get("fired_reputation", 15)))
	elif last:
		report["title"] = work().get("finished_title", "Hết hợp đồng")
		report["text"] = "%s\n\n%s" % [report["text"], work().get("finished", "")]
		report["done"] = true
		_end_job(actor)
	elif int(shift_plan.get("shift", 0)) == training_turns() - 1:
		# Vừa xong lượt học việc cuối: từ lượt sau mới là làm thật.
		var told: Dictionary = work().get("training_done", {})
		report["title"] = told.get("title", "Học việc hoàn tất")
		report["text"] = "%s\n\n%s" % [report["text"], told.get("text", "")]
		report["training_done"] = true

	return report


## Tổng kết một ca thành lời cho người chơi đọc.
static func _report(shift_plan: Dictionary, graded: int, right: int,
		missed: PackedStringArray, idle: bool) -> Dictionary:
	var title := "Sau ca làm"
	if idle:
		return {
			"ok": true,
			"title": title,
			"text": "Bạn để cả ca trôi qua mà không đụng tay vào việc gì. "
				+ "Đơn hàng hôm nay do người khác trong quán gánh nốt.",
		}

	var lines: PackedStringArray = []
	lines.append("Bạn xử lý đúng %d/%d bước của ca hôm nay." % [right, graded])
	if not missed.is_empty():
		lines.append("Sai ở: %s." % ", ".join(missed))
	if shift_plan.get("pending", false):
		lines.append("")
		lines.append(work().get("pending", ""))
	return {"ok": true, "title": title, "text": "\n".join(lines)}


## Cộng trừ uy tín nghề của ca. Học việc thì không tính điểm — hai lượt ấy để làm
## quen, không phải để bị chấm.
static func _apply_career(actor: Player, shift_plan: Dictionary, graded: int,
		right: int, idle: bool) -> int:
	if shift_plan.get("training", false) or idle or graded <= 0:
		return actor.career
	var delta := -1
	if right == graded:
		delta = 1
	elif float(right) / float(graded) >= PASS_RATIO:
		delta = 0
	actor.career = clampi(actor.career + delta, 0, SchoolEvent.career_max())
	return actor.career


## Khép lại chặng đường ở quán: hết hợp đồng hay bị cho thôi việc thì cũng thế.
static func _end_job(actor: Player) -> void:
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
