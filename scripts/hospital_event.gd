class_name HospitalEvent
extends RefCounted

## Sự kiện của ô Bệnh viện: bốn tình huống dựng bối cảnh, và cơ chế chữa trị.
##
## Khác mọi ô công trình khác ở một chỗ: bốn tình huống ở đây KHÔNG có bộ lọc.
## Mỗi lần ghé là bốc lại từ đầu cả bốn, gặp lại cái vừa gặp cũng được. Bệnh viện
## không kể một câu chuyện tiến dần như trường học hay tòa soạn — nó chỉ là một
## nơi lúc nào cũng bận rộn như thế.
##
## Phần chữa trị thì khác hẳn phần tình huống: người đang mang thương tích hay
## bệnh trong người thì nhập viện được, và những lượt nằm viện là những lượt bị
## khoá chân — không đi đâu, không làm gì khác. Xuất viện mới trả tiền.
##
## Mỗi trạng thái còn mang theo một cái hạn: quá hạn mà chưa chữa thì nó ăn vào
## điểm mạng, và ăn lại sau mỗi chừng ấy lượt nữa. Chính cái hạn đó biến ô này
## thành một nơi phải cân nhắc đường đi, chứ không phải một ô công trình ghé lúc
## nào cũng được. Đồng hồ ấy đứng lại trong lúc nằm viện (`Player.tick_statuses`).

const DATA_PATH := "res://data/hospital.json"

const BUILDING_ID := "hospital"

## Hành động kết thúc lượt, phải khớp với id trong buildings.json.
const ACT_LEAVE := "hosp_leave"
const ACT_TREAT := "hosp_treat"

## Trang cửa sổ. Giao diện chỉ hiểu bấy nhiêu tên này.
const PAGE_INTRO := "hosp_intro"
const PAGE_SITUATION := "hosp_situation"
const PAGE_TREAT_CONFIRM := "hosp_treat_confirm"
const PAGE_DAY := "hosp_day"

## Mã lựa chọn của người chơi trong cửa sổ.
const PICK_ENTER := "hosp_enter"
const PICK_IGNORE := "hosp_ignore"
const PICK_LEAVE := "hosp_leave_pick"
const PICK_TREAT := "hosp_treat_pick"
const PICK_YES := "hosp_yes"
const PICK_NO := "hosp_no"
const PICK_CLOSE := "hosp_close"

const SEEN_SITUATIONS := "hospital_situations"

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


static func treat() -> Dictionary:
	return data().get("treat", {})


static func say(key: String) -> String:
	return I18n.text(treat().get(key, ""))


# --- Bốc nội dung & Bộ lọc tình huống --------------------------------------

## Bộ lọc tình huống của bệnh viện. Xem `SituationFilter`.
static func filter(_actor: Player = null) -> SituationFilter.Rule:
	return SituationFilter.rule(SEEN_SITUATIONS, data().get("situations", []),
		{}, "", data().get("filter", true))


## Tình huống của lượt này khi người chơi bước vào bệnh viện.
static func situation(arg1 = null, arg2 = null) -> Dictionary:
	var actor: Player = null
	var rng: RandomNumberGenerator = null
	if arg1 is Player:
		actor = arg1
		if arg2 is RandomNumberGenerator:
			rng = arg2
	elif arg1 is RandomNumberGenerator:
		rng = arg1
		if arg2 is Player:
			actor = arg2
	if rng == null:
		rng = RandomNumberGenerator.new()
	return SituationFilter.pick(filter(actor), actor, rng)


# --- Chữa trị ---------------------------------------------------------------

## Người này có gì để chữa không.
static func needs_care(actor: Player) -> bool:
	return actor != null and not actor.statuses.is_empty()


## Đang nằm viện hay không.
static func is_admitted(actor: Player) -> bool:
	return actor != null and actor.busy_kind == Player.BUSY_TREATMENT


static func treat_turns(actor: Player) -> int:
	return Statuses.treat_turns(actor.statuses) if actor != null else 0


static func treat_fee(actor: Player) -> int:
	return Statuses.treat_fee(actor.statuses) if actor != null else 0


## Bảng kê những thứ đang phải chữa, mỗi thứ một dòng. Cái gấp nhất nằm trên
## cùng, kèm luôn cái hạn của nó — người chơi cân nhắc "chữa hay để sau" thì phải
## thấy ngay để sau là mất bao nhiêu điểm mạng.
static func chart(actor: Player) -> String:
	var lines: PackedStringArray = []
	for alert: Dictionary in Statuses.alerts(actor.statuses, actor.status_clock):
		lines.append(I18n.text("· %s (%s) — chữa %d lượt, %d $; %s") % [
			I18n.text(alert["name"]), I18n.text(alert["level"]),
			Statuses.turns_of(alert["id"]), Statuses.fee_of(alert["id"]),
			I18n.text(alert["text"])])
	return "\n".join(lines)


# --- Cửa sổ nào đang mở -----------------------------------------------------

static func opening_page(actor: Player) -> String:
	return PAGE_DAY if is_admitted(actor) else PAGE_INTRO


static func page(page_id: String, actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	match page_id:
		PAGE_INTRO:
			return {
				"title": "Bệnh viện",
				"body": data().get("intro", ""),
				"choices": [
					{"id": PICK_ENTER, "label": "Vào tìm hiểu"},
					{"id": PICK_IGNORE, "label": "Không quan tâm"},
				],
			}

		PAGE_SITUATION:
			var picked := situation(actor, rng)
			var choices: Array = []
			# Chỉ người đang mang bệnh mới có việc để làm ở đây; còn lại chỉ là
			# khách đi ngang qua một buổi trực bận rộn.
			if needs_care(actor):
				choices.append({"id": PICK_TREAT, "label": "Vào khám và điều trị"})
			choices.append({"id": PICK_LEAVE, "label": "Rời đi"})
			return {
				"title": picked.get("title", "Bệnh viện"),
				"body": picked.get("text", ""),
				"choices": choices,
			}

		PAGE_TREAT_CONFIRM:
			if not needs_care(actor):
				return {
					"title": "Phòng khám",
					"body": say("healthy"),
					"choices": [{"id": PICK_LEAVE, "label": "Rời đi"}],
				}
			return {
				"title": "Phiếu chỉ định điều trị",
				"body": String(say("confirm")) % [
					chart(actor), treat_turns(actor), treat_fee(actor)],
				"choices": [
					{"id": PICK_YES, "label": "Nhập viện"},
					{"id": PICK_NO, "label": "Để sau"},
				],
			}

		PAGE_DAY:
			return {
				"title": "Trong bệnh viện",
				"body": say("day_last") if actor.busy_left <= 1 else say("day"),
				"typing": true,
				"choices": [{"id": PICK_CLOSE, "label": "Tiếp tục"}],
			}

	return {}


# --- Giai đoạn Thực thi -----------------------------------------------------

static func resolve_leave(actor: Player, rng: RandomNumberGenerator = null) -> Dictionary:
	var rule := filter(actor)
	if rng != null:
		SituationFilter.note(rule, actor, SituationFilter.pick(rule, actor, rng))
	return {"ok": true, "text": "Bạn rời khỏi bệnh viện."}


## Nhập viện. Khoá chân đúng bằng trạng thái lâu nhất, không cộng dồn.
static func resolve_admit(actor: Player, rng: RandomNumberGenerator = null) -> Dictionary:
	var rule := filter(actor)
	if rng != null:
		SituationFilter.note(rule, actor, SituationFilter.pick(rule, actor, rng))
	if not needs_care(actor):
		return {"ok": false, "text": say("healthy")}
	actor.start_busy(Player.BUSY_TREATMENT, Statuses.treat_turns(actor.statuses))
	return {"ok": true, "text": say("admitted"), "turns": actor.busy_left}


## Một lượt nằm viện trôi qua. Lượt cuối thì chữa xong, thu tiền và cho ra viện.
##
## Tiền thu lúc xuất viện chứ không thu trước, và không đủ tiền cũng vẫn được ra:
## bệnh viện lấy hết chỗ đang có rồi ghi nợ phần còn lại. Giữ người lại vì thiếu
## tiền thì cả ván sẽ có một người kẹt trong bệnh viện mãi mãi.
static func resolve_day(actor: Player) -> Dictionary:
	if not actor.spend_busy_turn():
		return {"ok": true, "done": false, "text": say("day")}

	var healed := actor.statuses.duplicate()
	var fee := Statuses.treat_fee(healed)
	var paid := mini(fee, actor.money)
	actor.spend(paid)
	actor.clear_statuses()

	var told := String(say("discharged")) % [Statuses.names(healed), fee]
	if paid < fee:
		told = "%s\n\n%s" % [told, String(say("short")) % paid]
	return {
		"ok": true,
		"done": true,
		"title": say("discharged_title"),
		"text": told,
		"fee": fee,
		"paid": paid,
	}
