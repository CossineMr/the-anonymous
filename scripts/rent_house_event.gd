class_name RentHouseEvent
extends RefCounted

## Sự kiện của ô Nhà trọ: thuê phòng, trú ẩn, và cái nhìn 5×5 mượn tạm.
##
## Ô này không mở ra nghề nào và cũng không khoá chân ai. Cái nó bán là một chỗ
## khuất mắt: trả tiền theo lượt để có một căn phòng, và chừng nào còn ở trong
## phòng thì người chơi biến mất khỏi bàn ô — không ai thấy, không đói thêm,
## không khát thêm, điện thoại được cắm sạc, còn từ ô cửa sổ thì nhìn ra được cả
## vùng 5×5 quanh nhà trọ.
##
## Hai chỗ cần phân biệt cho rõ, vì cả cơ chế nằm ở đó:
##
##   HỢP ĐỒNG (`Player.rent`) — trả tiền một lần, chạy đủ số lượt đã đăng ký rồi
##     hết, KHÔNG phụ thuộc vào việc người chơi có ở lại hay không. Trong thời
##     gian ấy người chơi tự do đi làm việc khác trên bản đồ; quay về đúng ô nhà
##     trọ là vào phòng lại được, không phải trả thêm đồng nào.
##
##   TRÚ ẨN (`inside`) — đang thật sự ở trong phòng lúc này. Mọi quyền lợi kể
##     trên đều gắn vào cái này chứ không gắn vào hợp đồng: bước ra sân là mất
##     hết, quay vào là có lại.
##
## Vùng nhìn thấy từ cửa sổ thì đi theo HỢP ĐỒNG: nó được ghi vào trí nhớ bản đồ
## dưới dạng "nhìn nhờ" (`Player.glimpsed`), sống tới lúc hợp đồng hết hạn rồi
## tối trở lại. Ô nào chính chân người chơi đã đặt lên thì vẫn là của họ — xem
## `Player.discover()`.

const DATA_PATH := "res://data/rent_house.json"

## Công trình mà sự kiện này gắn vào.
const BUILDING_ID := "rent_house"

const SEEN_SITUATIONS := "rent_situations"

## Cờ đánh dấu đang có hợp đồng thuê, và đang ở trong phòng. Hai cờ này là chỗ
## `buildings.json` dựa vào để mở hay đóng từng hành động của ô, nên chúng phải
## được bật tắt cùng nhịp với `Player.rent`.
const FLAG_RENTING := "rent_contract"
const FLAG_INSIDE := "rent_inside"

## Hành động kết thúc lượt, phải khớp với id trong buildings.json.
const ACT_LEAVE := "rent_leave"
const ACT_RENT := "rent_room"
const ACT_STAY := "rent_stay"

## Trang cửa sổ. Giao diện chỉ hiểu bấy nhiêu tên này.
const PAGE_INTRO := "rent_intro"
const PAGE_SITUATION := "rent_situation"
const PAGE_TERMS := "rent_terms"
const PAGE_CONFIRM := "rent_confirm"
const PAGE_INSIDE := "rent_inside_page"

## Mã lựa chọn của người chơi trong cửa sổ.
const PICK_ENTER := "rent_enter"
const PICK_IGNORE := "rent_ignore"
const PICK_LEAVE := "rent_leave_pick"
const PICK_TERMS := "rent_terms_pick"
const PICK_STAY := "rent_stay_pick"
const PICK_YES := "rent_yes"
const PICK_NO := "rent_no"
const PICK_CLOSE := "rent_close"

## Đầu mã của nút chọn số lượt thuê: PICK_TURNS_PREFIX + số lượt.
const PICK_TURNS_PREFIX := "rent_turns_"

## Khoá trong `Player.rent`.
const KEY_COORD := "coord"
const KEY_LEFT := "left"
const KEY_INSIDE := "inside"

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


static func rent() -> Dictionary:
	return data().get("rent", {})


static func say(key: String) -> String:
	return I18n.text(rent().get(key, ""))


# --- Bảng giá ---------------------------------------------------------------

## Giá một lượt trú.
static func fee_per_turn() -> int:
	return int(rent().get("fee_per_turn", 5))


## Những gói lượt thuê bày sẵn trên bảng giá.
static func options() -> Array:
	return rent().get("options", [1, 2, 3, 5])


## Tiền thuê `turns` lượt. Giá tính thẳng, không có giá mở cửa.
static func bill(turns: int) -> int:
	return maxi(turns, 0) * fee_per_turn()


## Gói lượt thuê này có nằm trên bảng giá không. Quyết định gửi qua mạng có thể
## mang bất kỳ con số nào, nên phải soát lại chứ không tin vào giao diện.
static func is_option(turns: int) -> bool:
	for value: int in options():
		if int(value) == turns:
			return true
	return false


## Cạnh của vùng nhìn thấy từ cửa sổ, tính bằng ô. Nhà trọ nằm ở ô giữa.
static func vision() -> int:
	return int(rent().get("vision", 5))


## Mỗi lượt trú thì điện thoại được sạc thêm bấy nhiêu phần trăm.
static func battery_gain() -> int:
	return int(rent().get("battery", 2))


## Vùng 5×5 quanh nhà trọ. Bản đồ nối vòng nên vùng này cũng cuộn qua mép: đứng
## ở nhà trọ sát biên thì cửa sổ nhìn sang tận mép bên kia thành phố.
static func vision_tiles(board: Board, center: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if board == null:
		return out
	var reach := vision() / 2
	for dy in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var at := board.wrapped(center + Vector2i(dx, dy))
			if not out.has(at):
				out.append(at)
	return out


# --- Tình huống trước sân ---------------------------------------------------

## Bộ lọc tình huống của nhà trọ. Ô này không tuyển ai và cũng không có tình
## huống nào bị khoá: nút thuê phòng luôn hiện dù gặp tình huống nào (thiết kế
## nói rõ như vậy), nên bộ lọc ở đây chỉ còn việc trải đều năm tình huống ra năm
## lần ghé. Xem `SituationFilter`.
static func filter(_actor: Player) -> SituationFilter.Rule:
	return SituationFilter.rule(SEEN_SITUATIONS, data().get("situations", []),
		{}, "", data().get("filter", true))


static func situation(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	return SituationFilter.pick(filter(actor), actor, rng)


# --- Hợp đồng và trạng thái trú ---------------------------------------------

## Người này đang có hợp đồng thuê còn hiệu lực không.
static func has_contract(actor: Player) -> bool:
	return actor != null and not actor.rent.is_empty() \
		and int(actor.rent.get(KEY_LEFT, 0)) > 0


## Đang thật sự ở trong phòng lúc này.
static func is_sheltered(actor: Player) -> bool:
	return has_contract(actor) and bool(actor.rent.get(KEY_INSIDE, false))


## Hợp đồng còn mấy lượt nữa.
static func turns_left(actor: Player) -> int:
	return int(actor.rent.get(KEY_LEFT, 0)) if actor != null else 0


## Ô nhà trọ đã thuê. Toạ độ hỏng nếu không có hợp đồng nào.
static func rented_at(actor: Player) -> Vector2i:
	return actor.rent.get(KEY_COORD, Vector2i(-1, -1)) if actor != null \
		else Vector2i(-1, -1)


## Người này đang đứng đúng ô nhà trọ mình đã thuê không. Cả bản đồ chỉ có một ô
## nhà trọ, nhưng vẫn soát bằng toạ độ chứ không bằng mã công trình: hợp đồng là
## hợp đồng của MỘT căn phòng ở MỘT chỗ.
static func at_rented_room(actor: Player) -> bool:
	return has_contract(actor) and actor.coord == rented_at(actor)


# --- Giai đoạn Thực thi -----------------------------------------------------

static func resolve_leave(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	var rule := filter(actor)
	SituationFilter.note(rule, actor, SituationFilter.pick(rule, actor, rng))
	return {"ok": true, "text": "Bạn rời khỏi khu nhà trọ."}


## Thuê phòng. Trả trọn tiền ngay tại đây, rồi vào phòng luôn — thiết kế nói
## "sau khi thanh toán, người chơi chuyển sang trạng thái đang trú".
##
## Không đủ tiền thì không trừ đồng nào và hợp đồng không được lập.
static func resolve_rent(actor: Player, turns: int,
		rng: RandomNumberGenerator) -> Dictionary:
	var rule := filter(actor)
	SituationFilter.note(rule, actor, SituationFilter.pick(rule, actor, rng))

	if has_contract(actor):
		return {"ok": false, "text": say("no_room")}
	if not is_option(turns):
		return {"ok": false, "text": say("no_contract")}
	var due := bill(turns)
	if due > actor.money:
		return {"ok": false, "text": String(say("poor")) % [turns, due, actor.money]}

	actor.spend(due)
	actor.rent = {KEY_COORD: actor.coord, KEY_LEFT: turns, KEY_INSIDE: true}
	actor.add_flag(FLAG_RENTING)
	actor.add_flag(FLAG_INSIDE)
	return {
		"ok": true,
		"entered": true,
		"title": say("signed_title"),
		"text": String(say("signed")) % [turns, due],
		"turns": turns,
		"paid": due,
	}


## Quay vào căn phòng đang thuê. Không thu thêm đồng nào: hợp đồng còn hiệu lực
## thì cái quyền ấy đã trả tiền rồi.
static func resolve_stay(actor: Player) -> Dictionary:
	if not has_contract(actor):
		return {"ok": false, "text": say("no_contract")}
	if not at_rented_room(actor):
		return {"ok": false, "text": say("no_contract")}
	if is_sheltered(actor):
		return {"ok": true, "text": ""}
	actor.rent[KEY_INSIDE] = true
	actor.add_flag(FLAG_INSIDE)
	return {
		"ok": true,
		"entered": true,
		"title": say("back_title"),
		"text": String(say("back")) % turns_left(actor),
	}


## Bước ra khỏi phòng mà hợp đồng vẫn còn. Gọi khi người chơi rời ô nhà trọ:
## quyền lợi của việc trú tắt ngay, nhưng cái chìa khoá thì vẫn còn trong túi.
##
## Trả về true nếu vừa thật sự bước ra, để bên gọi biết có phải đặt lại quân cờ
## lên bàn ô hay không.
static func step_out(actor: Player) -> bool:
	if not is_sheltered(actor):
		return false
	actor.rent[KEY_INSIDE] = false
	actor.remove_flag(FLAG_INSIDE)
	return true


## Một lượt của hợp đồng trôi qua. Trả về số lượt còn lại.
##
## Đồng hồ này chạy MỖI LƯỢT chứ không chỉ những lượt nằm trong phòng: thuê là
## thuê một quãng thời gian, đi vắng thì cũng hết ngần ấy lượt như thường.
static func tick(actor: Player) -> int:
	if not has_contract(actor):
		return 0
	actor.rent[KEY_LEFT] = maxi(int(actor.rent.get(KEY_LEFT, 0)) - 1, 0)
	return int(actor.rent[KEY_LEFT])


## Hết hạn hợp đồng: trả chìa khoá, ra khỏi phòng, và vùng nhìn nhờ tối trở lại.
##
## Trả về số ô vừa tối lại, để lời báo nói được đúng con số.
static func expire(actor: Player) -> int:
	if actor == null:
		return 0
	actor.rent.clear()
	actor.remove_flag(FLAG_RENTING)
	actor.remove_flag(FLAG_INSIDE)
	return actor.forget_glimpses()


## Dọn sạch mọi dấu vết của việc thuê trọ. Dùng khi người chơi rời ván — người
## đã bị loại thì không còn giữ phòng của ai nữa.
static func clear(actor: Player) -> void:
	if actor == null:
		return
	actor.rent.clear()
	actor.remove_flag(FLAG_RENTING)
	actor.remove_flag(FLAG_INSIDE)
	actor.forget_glimpses()


# --- Trang cửa sổ -----------------------------------------------------------

static func opening_page(actor: Player) -> String:
	return PAGE_INSIDE if is_sheltered(actor) else PAGE_INTRO


## Nội dung một trang cửa sổ: { title, body, typing, choices }.
##
## `turns` chỉ có nghĩa với trang xác nhận: đó là gói lượt thuê người chơi vừa
## bấm trên bảng giá.
static func page(page_id: String, actor: Player, rng: RandomNumberGenerator,
		turns: int = 0) -> Dictionary:
	match page_id:
		PAGE_INTRO:
			return {
				"title": "Nhà trọ",
				"body": data().get("intro", ""),
				"choices": [
					{"id": PICK_ENTER, "label": "Vào hỏi phòng"},
					{"id": PICK_IGNORE, "label": "Đi tiếp"},
				],
			}

		PAGE_SITUATION:
			var picked := situation(actor, rng)
			var choices: Array = []
			# Nút thuê phòng LUÔN hiện, dù gặp tình huống nào — thiết kế dặn vậy.
			# Người đang còn hợp đồng thì thay bằng nút về phòng, khỏi trả tiền lần
			# nữa cho một căn phòng đã là của mình.
			if has_contract(actor):
				choices.append({"id": PICK_STAY,
					"label": "Về phòng (còn %d lượt thuê)" % turns_left(actor)})
			else:
				choices.append({"id": PICK_TERMS, "label": "Thuê phòng trọ"})
			choices.append({"id": PICK_LEAVE, "label": "Rời đi"})
			return {
				"title": picked.get("title", "Nhà trọ"),
				"body": picked.get("text", ""),
				"choices": choices,
			}

		PAGE_TERMS:
			var choices: Array = []
			for value: int in options():
				var count := int(value)
				choices.append({
					"id": "%s%d" % [PICK_TURNS_PREFIX, count],
					"label": "Thuê %d lượt · %d $" % [count, bill(count)],
				})
			choices.append({"id": PICK_LEAVE, "label": "Rời đi"})
			return {
				"title": say("title"),
				"body": String(say("notice")) % [fee_per_turn(), vision(), vision()],
				"choices": choices,
			}

		PAGE_CONFIRM:
			return {
				"title": "Xác nhận thuê phòng",
				"body": String(say("confirm")) % [turns, bill(turns), turns],
				"choices": [
					{"id": PICK_YES, "label": say("yes")},
					{"id": PICK_NO, "label": say("no")},
				],
			}

		PAGE_INSIDE:
			var left := turns_left(actor)
			return {
				"title": say("inside_title"),
				"body": say("inside_last") if left <= 1
					else String(say("inside")) % left,
				"typing": true,
				"choices": [{"id": PICK_CLOSE, "label": "Đóng"}],
			}

	return {}


## Câu kể lại những ai đang đi ngoài kia, dựng từ danh sách mà `observe()` đưa
## sang. Người trú trong phòng đọc câu này ở bảng thông tin.
static func watch_line(names: PackedStringArray) -> String:
	if names.is_empty():
		return say("watch_none")
	return String(say("watch_some")) % ", ".join(names)
