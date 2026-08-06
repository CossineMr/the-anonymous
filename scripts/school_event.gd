class_name SchoolEvent
extends RefCounted

## Sự kiện của ô Trường học: nội dung các lớp cửa sổ và luật xử lý đi kèm.
##
## Lớp này chỉ đọc dữ liệu và tính toán, không đụng tới giao diện. Giao diện gọi
## `page()` để lấy nội dung cửa sổ đang mở, còn Giai đoạn Thực thi gọi các hàm
## `resolve_*` để ghi kết quả vào nhân vật.
##
## Mọi thứ ngẫu nhiên đều nhận RandomNumberGenerator từ bên gọi. Bên gọi dựng
## nó từ hạt giống ván nên máy nào cũng bốc ra cùng một kết quả — luật của ván
## không được phụ thuộc vào việc ai bấm trước.

const DATA_PATH := "res://data/school.json"

## Công trình mà sự kiện này gắn vào.
const BUILDING_ID := "school"

## Nghề mở ra từ đây.
const JOB := "teacher"

## Cờ đánh dấu đã bị đuổi khỏi nghề giáo, không bao giờ quay lại được nữa.
const BANNED_FLAG := "teacher_banned"

## Cờ đánh dấu đã đi hết nhiệm kỳ rồi tự rời trường. Người mang cờ này cũng
## không ứng tuyển lại nữa, nhưng quay về thì được đón như người nhà.
const RETIRED_FLAG := "teacher_retired"

## Các danh sách nội dung có nhớ: đã trải qua thì lần sau không gặp lại.
const SEEN_SITUATIONS := "school_situations"
const SEEN_RUMORS := "school_rumors"
const SEEN_STORIES := "school_stories"
const SEEN_CASES := "school_cases"

## Hành động kết thúc lượt, phải khớp với id trong buildings.json.
const ACT_LEAVE := "school_leave"
const ACT_APPLY := "school_apply"
const ACT_ENROLL := "school_enroll"
const ACT_TEACH := "school_teach"
const ACT_PROMOTE := "school_promote"

## Trang cửa sổ. Giao diện chỉ hiểu bấy nhiêu tên này.
const PAGE_INTRO := "intro"
const PAGE_SITUATION := "situation"
const PAGE_RECRUIT := "recruit_notice"
const PAGE_GOSSIP := "recruit_gossip"
const PAGE_RECRUIT_CONFIRM := "recruit_confirm"
const PAGE_COURSE := "course_notice"
const PAGE_COURSE_CONFIRM := "course_confirm"
const PAGE_CLASS := "class_session"
const PAGE_CASE := "teaching_case"
const PAGE_PROMOTION := "promotion_offer"

## Mã lựa chọn của người chơi trong cửa sổ.
const PICK_ENTER := "enter"
const PICK_IGNORE := "ignore"
const PICK_LEARN := "learn"
const PICK_LEAVE := "leave"
const PICK_GOSSIP := "gossip"
const PICK_APPLY := "apply"
const PICK_ENROLL := "enroll"
const PICK_YES := "yes"
const PICK_NO := "no"
const PICK_CLOSE := "close"
const PICK_PROMOTE := "promote"

## Lựa chọn xử lý tình huống trên lớp: "teach:0", "teach:1"...
const PICK_TEACH_PREFIX := "teach:"

## Mức cư xử trong tình huống dạy học và số điểm uy tín nghề tương ứng.
const GRADE_POINTS := {"wrong": -1, "half": 0, "right": 1}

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


static func course() -> Dictionary:
	return data().get("course", {})


static func teaching() -> Dictionary:
	return data().get("teaching", {})


# --- Bốc nội dung ---------------------------------------------------------

## Tình huống của lượt này khi người chơi bước vào cổng trường.
##
## Danh sách được lọc hai tầng: bỏ đi những tình huống không còn nghĩa lý gì với
## người này nữa, rồi trong phần còn lại thì bỏ tiếp những cái đã trải qua. Trải
## qua hết cả danh sách thì mới bốc lại từ đầu.
static func situation(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	var pool: Array = []
	var fallback: Array = []
	for entry: Dictionary in data().get("situations", []):
		if not _is_open(entry, actor):
			continue
		fallback.append(entry)
		if not actor.has_seen(SEEN_SITUATIONS, entry.get("id", "")):
			pool.append(entry)
	return _pick(pool if not pool.is_empty() else fallback, rng)


## Tình huống này còn hiện ra với người chơi không.
##
## Bảng tuyển dụng chỉ còn nghĩa lý với người chưa từng đi dạy và chưa bị gạch
## tên khỏi ngành. Ngược lại, buổi hội ngộ với bác bảo vệ chỉ dành cho người đã
## đi hết nhiệm kỳ rồi tự rời trường — tức là chỉ một trong hai tình huống này
## có mặt trong danh sách, tuỳ chặng đường của người chơi.
static func _is_open(entry: Dictionary, actor: Player) -> bool:
	match entry.get("needs", ""):
		"recruit":
			return can_apply(actor)
		"retired":
			return actor.has_flag(RETIRED_FLAG)
	return true


## Người này còn nộp được hồ sơ ứng tuyển giáo viên không. Đúng bằng điều kiện
## của hành động ACT_APPLY khai trong buildings.json.
##
## Đã từng đứng lớp rồi thì thôi: dù ra đi trong danh dự hay bị mời ra khỏi
## cổng, bảng tuyển dụng cũng không còn dành cho bạn nữa.
static func can_apply(actor: Player) -> bool:
	return not actor.has_job() and actor.former_job != JOB \
		and not actor.has_flag(BANNED_FLAG) and not actor.has_flag(RETIRED_FLAG)


static func rumor(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	return _pick_unseen(course().get("rumors", []), SEEN_RUMORS, actor, rng)


static func story(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	return _pick_unseen(course().get("stories", []), SEEN_STORIES, actor, rng)


static func teaching_case(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	return _pick_unseen(teaching().get("cases", []), SEEN_CASES, actor, rng)


## Địa danh ghép từ hai danh sách, ví dụ "làng Riềng Sả".
static func place_name(rng: RandomNumberGenerator) -> String:
	var prefixes: Array = course().get("place_prefixes", [])
	var names: Array = course().get("place_names", [])
	if prefixes.is_empty() or names.is_empty():
		return ""
	return "%s %s" % [
		prefixes[rng.randi_range(0, prefixes.size() - 1)],
		names[rng.randi_range(0, names.size() - 1)],
	]


static func _pick_unseen(list: Array, key: String, actor: Player,
		rng: RandomNumberGenerator) -> Dictionary:
	var pool: Array = []
	for entry: Dictionary in list:
		if not actor.has_seen(key, entry.get("id", "")):
			pool.append(entry)
	# Trải qua hết cả danh sách rồi thì đành bốc lại từ đầu, còn hơn để trống.
	return _pick(pool if not pool.is_empty() else list, rng)


static func _pick(list: Array, rng: RandomNumberGenerator) -> Dictionary:
	if list.is_empty():
		return {}
	return list[rng.randi_range(0, list.size() - 1)]


# --- Cửa sổ nào đang mở ---------------------------------------------------

## Trang mở ra khi người chơi bấm xem ô trường học mình đang đứng.
##
## Đang trong buổi học hay ca dạy thì lượt này thuộc về việc đó, không còn là
## khách vãng lai nữa. Đủ điểm uy tín nghề thì lời mời thăng chức chen lên trước.
## Ngoài hai trường hợp ấy, ai đứng trước cổng trường cũng gặp lời dẫn rồi tới
## tình huống của lượt — kể cả giáo viên đang rảnh.
static func opening_page(actor: Player) -> String:
	if actor.is_busy():
		return PAGE_CLASS if actor.busy_kind == Player.BUSY_COURSE else PAGE_CASE
	if actor.job == JOB and actor.job_level < 2 \
			and actor.career >= career_max():
		return PAGE_PROMOTION
	return PAGE_INTRO


## Nội dung một trang cửa sổ: { title, body, typing, choices }.
##
## `choices` là mảng { id, label }; `id` chính là mã lựa chọn PICK_*. Giao diện
## chỉ việc vẽ ra rồi báo lại mã người chơi bấm.
static func page(page_id: String, actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	match page_id:
		PAGE_INTRO:
			return {
				"title": "Trường học",
				"body": data().get("intro", ""),
				"choices": [
					{"id": PICK_ENTER, "label": "Vào tìm hiểu"},
					{"id": PICK_IGNORE, "label": "Không quan tâm"},
				],
			}

		PAGE_SITUATION:
			var picked := situation(actor, rng)
			var choices: Array = []
			if not String(picked.get("enter", "")).is_empty():
				choices.append({"id": PICK_LEARN, "label": "Vào tìm hiểu"})
			choices.append({"id": PICK_LEAVE, "label": "Rời đi"})
			return {
				"title": picked.get("title", "Trường học"),
				"body": picked.get("text", ""),
				"choices": choices,
			}

		PAGE_RECRUIT:
			return {
				"title": recruit().get("title", ""),
				"body": recruit().get("notice", ""),
				"choices": [
					{"id": PICK_APPLY, "label": "Đăng kí tuyển dụng"},
					{"id": PICK_GOSSIP, "label": "Trao đổi với những người xung quanh"},
					{"id": PICK_LEAVE, "label": "Rời đi"},
				],
			}

		PAGE_GOSSIP:
			return {
				"title": recruit().get("title", ""),
				"body": recruit().get("gossip", ""),
				"typing": true,
				"choices": [
					{"id": PICK_APPLY, "label": "Đăng kí tuyển dụng"},
					{"id": PICK_LEAVE, "label": "Rời đi"},
				],
			}

		PAGE_RECRUIT_CONFIRM:
			return {
				"title": "Xác nhận đăng kí tuyển dụng",
				"body": recruit().get("confirm", ""),
				"choices": [
					{"id": PICK_YES, "label": "Xác nhận"},
					{"id": PICK_NO, "label": "Hủy bỏ"},
				],
			}

		PAGE_COURSE:
			return {
				"title": course().get("title", ""),
				"body": course().get("notice", ""),
				"choices": [
					{"id": PICK_ENROLL, "label": "Đăng kí học"},
					{"id": PICK_LEAVE, "label": "Rời đi"},
				],
			}

		PAGE_COURSE_CONFIRM:
			return {
				"title": "Xác nhận đăng kí học",
				"body": course().get("confirm", ""),
				"choices": [
					{"id": PICK_YES, "label": "Xác nhận"},
					{"id": PICK_NO, "label": "Hủy bỏ"},
				],
			}

		PAGE_CLASS:
			return _class_page(actor, rng)

		PAGE_CASE:
			return _case_page(actor, rng)

		PAGE_PROMOTION:
			return {
				"title": "Cơ hội thăng chức",
				"body": teaching().get("promotion_offer", ""),
				"choices": [
					{"id": PICK_PROMOTE, "label": "Thăng chức"},
					{"id": PICK_CLOSE, "label": "Không quan tâm"},
				],
			}

	return {}


## Một buổi của khóa an toàn thông tin: mẩu chuyện trong lớp, rồi một tin đồn
## nghe được trong giờ giải lao. Buổi cuối cùng có thêm lời chia tay của giảng
## viên.
static func _class_page(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	var told := story(actor, rng)
	var gossip := rumor(actor, rng)
	var body := "%s\n\n%s" % [
		told.get("text", ""),
		String(gossip.get("text", "")).replace("{place}", place_name(rng)),
	]
	if actor.busy_left <= 1:
		body += "\n\n%s" % course().get("closing", "")
	return {
		"title": told.get("title", "Buổi học"),
		"body": body,
		"typing": true,
		"choices": [{"id": PICK_CLOSE, "label": "Tiếp tục"}],
	}


## Một tình huống phải xử lý trong giờ dạy. Ba cách cư xử không được nói trước
## là cách nào đúng — người chơi tự cân nhắc.
static func _case_page(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	var picked := teaching_case(actor, rng)
	var choices: Array = []
	var options: Array = picked.get("choices", [])
	for i in options.size():
		choices.append({
			"id": "%s%d" % [PICK_TEACH_PREFIX, i],
			"label": options[i].get("label", ""),
		})
	return {
		"title": picked.get("title", "Trong giờ dạy"),
		"body": picked.get("text", ""),
		"choices": choices,
	}


## Lời kể sau khi đã chọn cách cư xử, lấy từ đúng tình huống của lượt đó.
static func case_result(actor: Player, rng: RandomNumberGenerator, choice: int) -> String:
	var options: Array = teaching_case(actor, rng).get("choices", [])
	if choice < 0 or choice >= options.size():
		return ""
	return options[choice].get("result", "")


# --- Giai đoạn Thực thi ---------------------------------------------------

## Chạy quy trình tuyển dụng. Mỗi bước có `step_chance` cơ hội qua được; hỏng ở
## bước nào thì dừng lại ngay tại đó kèm một lý do bốc trong danh sách của bước.
static func hiring(rng: RandomNumberGenerator) -> Dictionary:
	var steps: Array = recruit().get("steps", [])
	var chance: float = float(recruit().get("step_chance", 0.9))
	for i in steps.size():
		if rng.randf() > chance:
			var reasons: Array = steps[i].get("failures", [])
			return {
				"ok": false,
				"reached": i,
				"reason": reasons[rng.randi_range(0, reasons.size() - 1)] if not reasons.is_empty() else "",
			}
	return {"ok": true, "reached": steps.size(), "reason": ""}


static func step_names() -> Array:
	var names: Array = []
	for step: Dictionary in recruit().get("steps", []):
		names.append(step.get("name", ""))
	return names


## Rời khỏi cổng trường. Không được gì, nhưng tình huống vừa xem thì coi như đã
## trải qua nên lần sau sẽ gặp tình huống khác.
static func resolve_leave(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	actor.mark_seen(SEEN_SITUATIONS, situation(actor, rng).get("id", ""))
	return {"text": "Bạn rời khỏi cổng trường."}


## Nộp hồ sơ ứng tuyển giáo viên.
static func resolve_apply(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	actor.mark_seen(SEEN_SITUATIONS, situation(actor, rng).get("id", ""))
	var outcome := hiring(rng)
	if outcome["ok"]:
		actor.job = JOB
		actor.job_level = 1
		actor.job_turns = 0
		actor.salary = int(teaching().get("salary", 80))
		actor.career = int(teaching().get("credit_start", 3))
		actor.start_busy(Player.BUSY_WORK, int(recruit().get("lock_turns", 5)))
	outcome["steps"] = step_names()
	outcome["text"] = recruit().get("hired", "") if outcome["ok"] else outcome["reason"]
	return outcome


## Ghi danh khóa an toàn thông tin.
static func resolve_enroll(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	actor.mark_seen(SEEN_SITUATIONS, situation(actor, rng).get("id", ""))
	actor.start_busy(Player.BUSY_COURSE, int(course().get("lock_turns", 3)))
	return {"ok": true, "text": course().get("enrolled", "")}


## Một buổi học trôi qua: nhận uy tín công dân, ghi nhớ mẩu chuyện và tin đồn
## vừa gặp, rồi trừ một lượt của khóa học.
static func resolve_class_turn(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	actor.mark_seen(SEEN_STORIES, story(actor, rng).get("id", ""))
	actor.mark_seen(SEEN_RUMORS, rumor(actor, rng).get("id", ""))
	var gain := rng.randi_range(
		int(course().get("reputation_min", 10)), int(course().get("reputation_max", 17)))
	actor.change_reputation(gain)
	var last := actor.spend_busy_turn()
	return {
		"ok": true,
		"reputation": gain,
		"last": last,
		"text": "Buổi học hôm nay cho bạn %d điểm uy tín công dân." % gain,
	}


## Một lượt đứng lớp: cộng trừ uy tín nghề theo cách cư xử đã chọn. Không chọn
## gì thì coi như xử lý qua loa — không được điểm mà cũng không bị trừ.
static func resolve_teaching_turn(actor: Player, rng: RandomNumberGenerator,
		choice: int) -> Dictionary:
	var picked := teaching_case(actor, rng)
	actor.mark_seen(SEEN_CASES, picked.get("id", ""))

	var options: Array = picked.get("choices", [])
	var grade := ""
	var told := ""
	if choice >= 0 and choice < options.size():
		grade = options[choice].get("grade", "")
		told = options[choice].get("result", "")
	actor.career = clampi(
		actor.career + int(GRADE_POINTS.get(grade, 0)),
		0, career_max())

	if actor.is_busy():
		actor.spend_busy_turn()
	return {"ok": true, "grade": grade, "career": actor.career, "text": told}


## Ứng cử vào vị trí chủ chốt của tổ bộ môn.
static func resolve_promotion(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	if rng.randf() > float(teaching().get("promotion_chance", 0.3)):
		return {"ok": false, "text": teaching().get("promotion_failed", "")}
	actor.job_level = 2
	actor.salary = int(teaching().get("salary_level2", 120))
	actor.change_reputation(int(teaching().get("promotion_reputation", 15)))
	actor.add_passive(Player.RESPECTABLE)
	# Lên chức xong thì ngôi trường mở ra trước mắt một lần nữa: bộ nhớ tình
	# huống xoá sạch, người chơi gặp lại từ đầu những gì còn mở cho mình.
	actor.seen.erase(SEEN_SITUATIONS)
	return {"ok": true, "text": teaching().get("promoted", "")}


## Lương thực nhận của một lượt. Uy tín nghề rơi xuống mức cảnh báo thì lương
## bị cắt cho tới khi gỡ lại được điểm.
static func wage(actor: Player) -> int:
	if actor.job != JOB:
		return actor.salary
	if actor.career <= career_warning():
		return int(teaching().get("salary_warning", 30))
	return actor.salary


## Thang điểm uy tín nghề nghiệp: chạm đỉnh là đủ điều kiện ứng cử thăng chức.
static func career_max() -> int:
	return int(teaching().get("credit_promotion", 6))


## Xuống tới mức này là lương bị cắt; xuống dưới nữa thì mất việc.
static func career_warning() -> int:
	return int(teaching().get("credit_warning", 1))


## Lương bị cắt còn bao nhiêu khi uy tín nghề chạm mức cảnh báo.
static func warning_wage() -> int:
	return int(teaching().get("salary_warning", 30))


## Nhiệm kỳ của một người đứng lớp kéo dài bao nhiêu lượt.
static func tenure_turns() -> int:
	return int(teaching().get("tenure_turns", 10))


## Đã hết điểm uy tín nghề thì lượt sau bị cho thôi việc.
static func should_fire(actor: Player) -> bool:
	return actor.job == JOB and actor.career <= 0


## Đã đứng lớp đủ nhiệm kỳ thì tự khép lại chặng đường này.
static func should_retire(actor: Player) -> bool:
	return actor.job == JOB and actor.job_turns >= tenure_turns()


## Rời trường sau khi đi hết nhiệm kỳ. Khác hẳn bị đuổi: giữ nguyên uy tín công
## dân, giữ nguyên kĩ năng đã mở, và cửa trường vẫn mở cho những lần ghé thăm.
static func retire(actor: Player) -> String:
	actor.job = Player.NO_JOB
	actor.former_job = JOB
	actor.job_level = 0
	actor.salary = 0
	actor.career = 0
	actor.job_turns = 0
	actor.busy_kind = ""
	actor.busy_left = 0
	actor.add_flag(RETIRED_FLAG)
	# Trường cũ mở ra một trang khác: bộ nhớ tình huống xoá sạch để lần ghé thăm
	# đầu tiên nào cũng có thể là buổi hội ngộ.
	actor.seen.erase(SEEN_SITUATIONS)
	return teaching().get("farewell", "")


## Cho thôi việc: mất nghề, mất lương, mất uy tín công dân và không bao giờ
## quay lại nghề giáo được nữa.
static func fire(actor: Player) -> String:
	actor.job = Player.NO_JOB
	actor.former_job = JOB
	actor.job_level = 0
	actor.salary = 0
	actor.career = 0
	actor.busy_kind = ""
	actor.busy_left = 0
	actor.add_flag(BANNED_FLAG)
	actor.change_reputation(-int(teaching().get("fired_reputation", 40)))
	return teaching().get("fired", "")
