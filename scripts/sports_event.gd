class_name SportsEvent
extends RefCounted

## Sự kiện của ô Trung tâm thể thao: nội dung các lớp cửa sổ và luật xử lý.
##
## Ô này không mở ra nghề nào. Cái nó cho là thể lực: hai khóa tập giữ chân người
## chơi lại sân vận động vài lượt, đổi lấy một cơ thể đi đường dài tốt hơn.
##
##   Khóa rèn luyện — mất phí, khoá 4 lượt, xong thì bốc một trong hai phần
##                    thưởng: nới giới hạn đói khát, hoặc đi bộ đỡ tốn sức hẳn.
##   Ngày hội       — không mất phí, khoá 2 lượt, xong thì nới nhẹ giới hạn.
##
## Suốt những lượt bị khoá, đói khát không tăng: người chơi không đi đâu cả, mà
## đói khát trong ván này chỉ tăng theo bước chân.
##
## Lớp này chỉ đọc dữ liệu và tính toán, không đụng tới giao diện. Mọi thứ ngẫu
## nhiên đều nhận RandomNumberGenerator từ bên gọi, dựng từ hạt giống ván.

const DATA_PATH := "res://data/sports_center.json"

## Công trình mà sự kiện này gắn vào.
const BUILDING_ID := "sports_center"

## Hai chương trình của trung tâm, cũng là khoá dữ liệu của chúng.
const COURSE := "course"
const FESTIVAL := "festival"

## Danh sách nội dung có nhớ: đã trải qua thì lần sau không gặp lại.
const SEEN_SITUATIONS := "sports_situations"

## Hành động kết thúc lượt, phải khớp với id trong buildings.json.
const ACT_LEAVE := "sports_leave"
const ACT_JOIN_COURSE := "sports_course"
const ACT_JOIN_FESTIVAL := "sports_festival"

## Buổi tập của lượt đang bị khoá — không phải một lựa chọn, chỉ là một lượt trôi
## qua trong sân, nên nó không nằm trong danh mục hành động của công trình.
const ACT_SESSION := "sports_session"

## Trang cửa sổ. Giao diện chỉ hiểu bấy nhiêu tên này.
const PAGE_INTRO := "sports_intro"
const PAGE_SITUATION := "sports_situation"
const PAGE_COURSE_CONFIRM := "sports_course_confirm"
const PAGE_FESTIVAL_CONFIRM := "sports_festival_confirm"
const PAGE_SESSION := "sports_session_page"

## Mã lựa chọn của người chơi trong cửa sổ.
const PICK_ENTER := "sports_enter"
const PICK_IGNORE := "sports_ignore"
const PICK_LEAVE := "sports_leave_pick"
const PICK_JOIN := "sports_join"
const PICK_YES := "sports_yes"
const PICK_NO := "sports_no"
const PICK_CLOSE := "sports_close"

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


## Dữ liệu của một chương trình: khóa rèn luyện hoặc ngày hội.
static func program(kind: String) -> Dictionary:
	return data().get(kind, {})


# --- Bốc nội dung ---------------------------------------------------------

## Bộ lọc tình huống của trung tâm. Ô này không tuyển ai nên chẳng có bảng tuyển
## dụng lẫn cấp nghề: bộ lọc ở đây chỉ còn việc trải đều bốn tình huống ra bốn
## lần ghé. Xem `SituationFilter`.
static func filter(_actor: Player) -> SituationFilter.Rule:
	return SituationFilter.rule(SEEN_SITUATIONS, data().get("situations", []),
		{}, "", data().get("filter", true))


## Tình huống của lượt này khi người chơi bước vào trung tâm. Gặp rồi thì lần sau
## không gặp lại; đi hết cả danh sách mới bốc lại từ đầu.
static func situation(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	return SituationFilter.pick(filter(actor), actor, rng)


## Buổi tập của lượt này, tính theo số lượt còn lại của chương trình đang theo.
## Buổi tập của lượt này.
##
## Đếm theo ĐỘ DÀI KHOÁ chứ không theo số buổi. Khoá rèn luyện dài bốn lượt mà
## chỉ có ba buổi tập — lượt thứ tư là ngày tổng kết — nên lấy số buổi làm mốc là
## lệch mất một nhịp: bản trước cho ra buổi 1 ở cả lượt đầu lẫn lượt hai, người
## chơi đọc lại đúng một bài "làm quen với thể lực" hai lần.
static func session(actor: Player) -> Dictionary:
	var kind := actor.busy_program
	var sessions: Array = program(kind).get("sessions", [])
	if sessions.is_empty():
		return {}
	var index := int(program(kind).get("lock_turns", sessions.size())) - actor.busy_left
	if index >= sessions.size():
		# Hết buổi tập mà khoá chưa hết: lượt còn lại là ngày tổng kết. Lời tổng
		# kết nào có chỗ điền số thì để dành cho cửa sổ trao thưởng, đừng in ra
		# đây kèm nguyên cái "%d".
		var closing: String = program(kind).get("closing", "")
		return {
			"id": "tong_ket",
			"title": program(kind).get("closing_title", ""),
			"text": "" if closing.find("%d") >= 0 else closing,
		}
	return sessions[clampi(index, 0, sessions.size() - 1)]


# --- Cửa sổ nào đang mở ---------------------------------------------------

## Trang mở ra khi người chơi bấm xem ô trung tâm thể thao mình đang đứng.
static func opening_page(actor: Player) -> String:
	return PAGE_SESSION if actor.is_busy() else PAGE_INTRO


## Nội dung một trang cửa sổ: { title, body, typing, choices }.
static func page(page_id: String, actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	match page_id:
		PAGE_INTRO:
			return {
				"title": "Trung tâm thể thao",
				"body": data().get("intro", ""),
				"choices": [
					{"id": PICK_ENTER, "label": "Vào tìm hiểu"},
					{"id": PICK_IGNORE, "label": "Không quan tâm"},
				],
			}

		PAGE_SITUATION:
			var picked := situation(actor, rng)
			var choices: Array = []
			# Hai tình huống có chương trình để ghi danh, hai tình huống còn lại thì
			# chỉ có đường rời đi.
			if not String(picked.get("offer", "")).is_empty():
				choices.append({"id": PICK_JOIN, "label": "Đăng kí"})
			choices.append({"id": PICK_LEAVE, "label": "Rời đi"})
			return {
				"title": picked.get("title", "Trung tâm thể thao"),
				"body": picked.get("text", ""),
				"choices": choices,
			}

		PAGE_COURSE_CONFIRM:
			return _confirm_page(COURSE)

		PAGE_FESTIVAL_CONFIRM:
			return _confirm_page(FESTIVAL)

		PAGE_SESSION:
			return _session_page(actor)

	return {}


## Bảng xác nhận của một chương trình: nói thẳng mình sẽ bị khoá mấy lượt và mất
## bao nhiêu tiền, trước khi người chơi chốt.
static func _confirm_page(kind: String) -> Dictionary:
	var fee := int(program(kind).get("fee", 0))
	var body: String = program(kind).get("confirm", "")
	if body.find("%d") >= 0:
		body = body % fee
	return {
		"title": "Xác nhận đăng kí",
		"body": body,
		"choices": [
			{"id": PICK_YES, "label": "Xác nhận"},
			{"id": PICK_NO, "label": "Hủy bỏ"},
		],
	}


## Một buổi trong chương trình đang theo. Buổi cuối cùng đọc xong là cả chương
## trình khép lại, nên nó mang luôn lời tổng kết.
static func _session_page(actor: Player) -> Dictionary:
	var picked := session(actor)
	return {
		"title": picked.get("title", "Buổi tập"),
		"body": picked.get("text", ""),
		"typing": true,
		"choices": [{"id": PICK_CLOSE, "label": "Tiếp tục"}],
	}


# --- Giai đoạn Thực thi ---------------------------------------------------

## Rời khỏi trung tâm. Tình huống vừa xem coi như đã trải qua.
static func resolve_leave(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	var rule := filter(actor)
	SituationFilter.note(rule, actor, SituationFilter.pick(rule, actor, rng))
	return {"text": "Bạn rời khỏi trung tâm thể thao."}


## Ghi danh một chương trình. Không đủ tiền đóng phí thì không ghi danh được.
static func resolve_join(actor: Player, kind: String, rng: RandomNumberGenerator) -> Dictionary:
	var rule := filter(actor)
	SituationFilter.note(rule, actor, SituationFilter.pick(rule, actor, rng))
	var fee := int(program(kind).get("fee", 0))
	if fee > actor.money:
		return {
			"ok": false,
			"text": "Phí tham gia là %d $, mà bạn chỉ còn %d $." % [fee, actor.money],
		}
	actor.spend(fee)
	actor.start_busy(Player.BUSY_TRAINING, int(program(kind).get("lock_turns", 2)))
	actor.busy_program = kind
	return {"ok": true, "text": program(kind).get("enrolled", "")}


## Một lượt của chương trình đang theo trôi qua. Lượt cuối cùng thì trao thưởng.
##
## Đói khát không tăng trong những lượt này: người chơi đứng yên tại sân, mà đói
## khát trong ván chỉ tăng theo bước chân — nên lời hứa của trung tâm tự nó đúng,
## không phải chặn thêm ở đâu cả.
static func resolve_session(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	var kind := actor.busy_program
	# Buổi tập không đi qua bộ lọc: nó được chọn theo số lượt còn lại của chương
	# trình chứ không bốc, nên chẳng có gì để nhớ.
	if not actor.spend_busy_turn():
		return {"ok": true, "done": false, "text": ""}

	# Lượt cuối: khép chương trình và trao phần thưởng.
	actor.busy_program = ""
	if kind == FESTIVAL:
		var bonus := int(program(kind).get("vital_bonus", 8))
		actor.raise_vital_limit(bonus)
		var closing: String = program(kind).get("closing", "")
		return {
			"ok": true,
			"done": true,
			"title": program(kind).get("closing_title", ""),
			"text": closing % bonus if closing.find("%d") >= 0 else closing,
		}

	var rewards: Array = program(kind).get("rewards", [])
	if rewards.is_empty():
		return {"ok": true, "done": true, "text": program(kind).get("closing", "")}
	var prize: Dictionary = rewards[rng.randi_range(0, rewards.size() - 1)]
	var told: String = prize.get("text", "")
	if prize.get("stride", false):
		actor.add_passive(Player.LONG_STRIDE)
	else:
		var bonus := int(prize.get("vital_bonus", 20))
		actor.raise_vital_limit(bonus)
		if told.find("%d") >= 0:
			told = told % bonus
	return {
		"ok": true,
		"done": true,
		"reward": prize.get("id", ""),
		"title": program(kind).get("closing_title", ""),
		"text": "%s\n\n%s" % [program(kind).get("closing", ""), told],
	}
