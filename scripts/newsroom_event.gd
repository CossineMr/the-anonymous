class_name NewsroomEvent
extends RefCounted

## Sự kiện của ô Tòa soạn Báo chí: nội dung các lớp cửa sổ và luật xử lý đi kèm.
##
## Cùng khuôn với ô Trường học — lời dẫn trước cửa, một tình huống bốc ngẫu nhiên
## mỗi lượt, và một bảng tuyển dụng dẫn tới một nghề — nhưng nghề mở ra ở đây thì
## khác hẳn: Nhà truyền thông không làm việc tại tòa soạn mà làm việc trên BUBBLE.
## Vì vậy trúng tuyển xong người chơi không bị giữ chân lại đây lượt nào; cái họ
## mang đi là kĩ năng Người thạo tin và một nghề bị công khai với cả bàn.
##
## Lớp này chỉ đọc dữ liệu và tính toán, không đụng tới giao diện. Mọi thứ ngẫu
## nhiên đều nhận RandomNumberGenerator từ bên gọi, dựng từ hạt giống ván, nên máy
## nào cũng bốc ra cùng một kết quả.

const DATA_PATH := "res://data/newsroom.json"

## Công trình mà sự kiện này gắn vào.
const BUILDING_ID := "newsroom"

## Nghề mở ra từ đây.
const JOB := "communicator"

## Cờ đánh dấu đã từng làm nhà truyền thông rồi thôi việc. Người mang cờ này
## không thấy bảng tuyển dụng nữa.
const FORMER_FLAG := "communicator_former"

## Danh sách nội dung có nhớ: đã trải qua thì lần sau không gặp lại.
const SEEN_SITUATIONS := "newsroom_situations"

## Hành động kết thúc lượt, phải khớp với id trong buildings.json.
const ACT_LEAVE := "news_leave"
const ACT_APPLY := "news_apply"
const ACT_QUIT := "news_quit"

## Trang cửa sổ. Giao diện chỉ hiểu bấy nhiêu tên này.
const PAGE_INTRO := "news_intro"
const PAGE_SITUATION := "news_situation"
const PAGE_GOSSIP := "news_gossip"
const PAGE_APPLY_CONFIRM := "news_apply_confirm"
const PAGE_QUIT_CONFIRM := "news_quit_confirm"

## Mã lựa chọn của người chơi trong cửa sổ.
const PICK_ENTER := "news_enter"
const PICK_IGNORE := "news_ignore"
const PICK_LEAVE := "news_leave_pick"
const PICK_APPLY := "news_apply_pick"
const PICK_GOSSIP := "news_gossip_pick"
const PICK_QUIT := "news_quit_pick"
const PICK_YES := "news_yes"
const PICK_NO := "news_no"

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


# --- Bốc nội dung ---------------------------------------------------------

## Bộ lọc tình huống của tòa soạn. Bảng tuyển dụng chỉ còn nghĩa lý với người
## đang không có việc và chưa từng làm nghề này. Xem `SituationFilter`.
static func filter(actor: Player) -> SituationFilter.Rule:
	return SituationFilter.rule(SEEN_SITUATIONS, data().get("situations", []),
		{SituationFilter.RECRUIT: can_apply(actor)}, JOB, data().get("filter", true))


## Tình huống của lượt này khi người chơi bước vào tòa soạn.
static func situation(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	return SituationFilter.pick(filter(actor), actor, rng)


## Người này còn nộp được hồ sơ nhà truyền thông không. Đúng bằng điều kiện của
## hành động ACT_APPLY khai trong buildings.json.
static func can_apply(actor: Player) -> bool:
	return not actor.has_job() and not actor.has_flag(FORMER_FLAG)


## Phải làm cho tòa soạn đủ chừng này lượt rồi mới xin thôi việc được.
static func quit_after() -> int:
	return maxi(int(work().get("quit_after", 5)), 0)


## Đã làm cho tòa soạn được mấy lượt. `Player.job_turns` cộng một ở chỗ khép lượt
## cho mọi người đang có nghề, nên nó chính là thâm niên ở đây.
static func served_turns(actor: Player) -> int:
	return actor.job_turns if is_communicator(actor) else 0


## Còn mấy lượt nữa mới xin thôi việc được. 0 là đã đủ.
static func quit_countdown(actor: Player) -> int:
	return maxi(quit_after() - served_turns(actor), 0)


## Người này xin thôi việc được chưa. Nghề này không có hợp đồng đếm lượt như mấy
## quầy bếp — nó theo người chơi đi khắp bản đồ — nên chỗ giữ chân duy nhất là
## quãng thâm niên tối thiểu này.
static func may_quit(actor: Player) -> bool:
	return is_communicator(actor) and quit_countdown(actor) <= 0


# --- Cửa sổ nào đang mở ---------------------------------------------------

## Trang mở ra khi người chơi bấm xem ô tòa soạn mình đang đứng. Nghề này không
## giữ chân ai ở lại tòa soạn nên ai tới đây cũng chỉ là khách ghé thăm.
static func opening_page(_actor: Player) -> String:
	return PAGE_INTRO


## Nội dung một trang cửa sổ: { title, body, typing, choices }.
static func page(page_id: String, actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	match page_id:
		PAGE_INTRO:
			return {
				"title": "Tòa soạn Báo chí",
				"body": data().get("intro", ""),
				"choices": [
					{"id": PICK_ENTER, "label": "Vào tìm hiểu"},
					{"id": PICK_IGNORE, "label": "Không quan tâm"},
				],
			}

		PAGE_SITUATION:
			var picked := situation(actor, rng)
			# Bảng tuyển dụng là một tình huống như mọi tình huống khác, chỉ khác ở
			# chỗ nó mở thêm hai lối đi ngoài lối rời đi.
			var choices: Array = []
			if is_communicator(actor):
				# Người của tòa soạn quay về đây thì không còn gì để tìm hiểu nữa:
				# tòa soạn chỉ còn là chỗ trả lại thẻ tác nghiệp. Đúng hai lối, và
				# lối rời đi đổi giọng — đi khỏi đây là vẫn còn làm nghề.
				return {
					"title": picked.get("title", "Tòa soạn Báo chí"),
					"body": picked.get("text", ""),
					"choices": [
						{"id": PICK_QUIT, "label": "Xin thôi việc"},
						{"id": PICK_LEAVE, "label": "Rời đi và tiếp tục làm việc"},
					],
				}
			if picked.get("recruit", false):
				choices.append({"id": PICK_APPLY, "label": "Đăng kí tuyển dụng"})
				choices.append({"id": PICK_GOSSIP,
					"label": "Trao đổi với những người xung quanh"})
			choices.append({"id": PICK_LEAVE, "label": "Rời đi"})
			return {
				"title": picked.get("title", "Tòa soạn Báo chí"),
				"body": picked.get("text", ""),
				"choices": choices,
			}

		PAGE_QUIT_CONFIRM:
			# Chưa đủ thâm niên thì trang này chỉ còn là lời từ chối: nêu rõ còn mấy
			# lượt nữa rồi trả người chơi về đúng chỗ vừa đứng. Nút [Xin thôi việc]
			# vẫn hiện chứ không bị giấu đi — có bấm vào mới biết luật là gì.
			if not may_quit(actor):
				return {
					"title": String(work().get("quit_early_title", "Chưa thôi việc được")),
					"body": String(work().get("quit_early", "")) % [
						quit_after(), served_turns(actor), quit_countdown(actor)],
					"choices": [
						{"id": PICK_NO, "label": work().get("quit_early_back", "Quay lại")},
					],
				}
			return {
				"title": String(work().get("quit_title", "Xin thôi việc")),
				"body": String(work().get("quit_notice", "")) % [
					served_turns(actor), int(work().get("salary", 90))],
				"choices": [
					{"id": PICK_YES, "label": work().get("quit_yes", "Đồng ý")},
					{"id": PICK_NO, "label": work().get("quit_no", "Thôi")},
				],
			}

		PAGE_GOSSIP:
			return {
				"title": "Trao đổi với những người xung quanh",
				"body": recruit().get("gossip", ""),
				"typing": true,
				"choices": [
					{"id": PICK_APPLY, "label": "Đăng kí tuyển dụng"},
					{"id": PICK_LEAVE, "label": "Rời đi"},
				],
			}

		PAGE_APPLY_CONFIRM:
			return {
				"title": "Xác nhận đăng kí tuyển dụng",
				"body": recruit().get("confirm", ""),
				"choices": [
					{"id": PICK_YES, "label": "Xác nhận"},
					{"id": PICK_NO, "label": "Hủy bỏ"},
				],
			}

	return {}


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


## Rời khỏi tòa soạn. Không được gì, nhưng tình huống vừa xem thì coi như đã trải
## qua nên lần sau sẽ gặp tình huống khác.
static func resolve_leave(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	var rule := filter(actor)
	SituationFilter.note(rule, actor, SituationFilter.pick(rule, actor, rng))
	return {"text": "Bạn rời khỏi tòa soạn."}


## Nộp hồ sơ ứng tuyển nhà truyền thông.
##
## Trúng tuyển là có nghề ngay và mang theo kĩ năng Người thạo tin, nhưng không
## bị giữ chân lượt nào: việc của nghề này nằm trên BUBBLE, đi tới đâu làm tới đó.
static func resolve_apply(actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	var rule := filter(actor)
	SituationFilter.note(rule, actor, SituationFilter.pick(rule, actor, rng))
	var outcome := hiring(rng)
	if outcome["ok"]:
		actor.job = JOB
		actor.job_level = 1
		actor.job_turns = 0
		actor.salary = int(work().get("salary", 90))
		actor.add_passive(Player.INFORMED)
	outcome["steps"] = step_names()
	outcome["text"] = recruit().get("hired", "") if outcome["ok"] else outcome["reason"]
	return outcome


# --- Nghề Nhà truyền thông -------------------------------------------------

## Thôi làm nhà truyền thông theo ý mình.
##
## Khác mọi nghề khác trong ván ở chỗ nghề này không có hợp đồng đếm lượt: nó
## theo người chơi đi khắp bản đồ cho tới khi chính họ trả lại. Vì vậy đây là lối
## ra duy nhất, và nó là lối một chiều — cờ FORMER_FLAG đóng hẳn bảng tuyển dụng
## lại, đúng như điều kiện đã khai cho ACT_APPLY trong buildings.json.
##
## Kĩ năng Người thạo tin đi theo nghề chứ không thuộc về người chơi, nên trả thẻ
## là mất luôn: từ đây bảng tin lại là một mớ thật giả lẫn lộn như với mọi người.
static func resolve_quit(actor: Player) -> Dictionary:
	if not is_communicator(actor):
		return {"ok": false, "text": "Bạn không làm ở tòa soạn này."}
	# Luật thâm niên phải tự đứng được ở đây chứ không chỉ nằm trên màn hình: quyết
	# định của lượt đi qua mạng, nên không tin được rằng nó tới từ đúng cái nút.
	if not may_quit(actor):
		return {"ok": false,
			"text": String(work().get("quit_early_note", "")) % quit_countdown(actor)}
	actor.job = Player.NO_JOB
	actor.former_job = JOB
	actor.job_level = 0
	actor.job_turns = 0
	actor.salary = 0
	actor.career = 0
	actor.remove_passive(Player.INFORMED)
	actor.add_flag(FORMER_FLAG)
	SituationFilter.reset(actor, SEEN_SITUATIONS)
	return {
		"ok": true,
		"quit": true,
		"title": String(work().get("quit_done_title", "Đã thôi việc")),
		"text": String(work().get("quit_done", "")),
	}


## Người này có đang làm nhà truyền thông không.
static func is_communicator(actor: Player) -> bool:
	return actor != null and actor.job == JOB


## Nghề của người này có được công khai với cả bàn không.
##
## Nghề nghiệp vốn là chuyện riêng: người chơi khác không biết ai đang làm gì.
## Nhà truyền thông là ngoại lệ duy nhất, và đó là cái giá của quyền lên tiếng —
## ai cũng biết bạn là nhà truyền thông, nên bạn phản đối bài của ai thì người ấy
## biết ngay là bạn.
static func is_public_job(actor: Player) -> bool:
	return is_communicator(actor)
