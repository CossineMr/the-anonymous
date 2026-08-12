class_name CyberEvent
extends RefCounted

## Sự kiện của ô Trung tâm An toàn Mạng: bốn tình huống dựng bối cảnh, và đường
## duy nhất trong thành phố để biết chắc máy mình có COS hay không.
##
## CHỖ NÀY NÓI THẬT. Đó là ngoại lệ được cố ý giữ, và nó phải được giữ: COS bẻ
## cong LUỒNG TIN đi tới thiết bị, còn đây là một chuyến đi tới tận nơi, đưa máy
## cho người ta cắm vào trạm. Nếu cả câu trả lời ở đây cũng bị bẻ thì người chơi
## không còn một điểm tựa nào, và cơ chế COS biến thành nhiễu thuần tuý.
##
## Hai bước tách rời nhau, và đó cũng là chủ ý:
##
##   rà soát  — quầy ngoài, trả lời có hay không, và gắn phiếu vào hồ sơ;
##   gỡ       — phòng kỹ thuật, chỉ nhận máy đã có phiếu.
##
## Tách ra vì cái nút gỡ mà tự sáng lên là nó tố cáo máy đang nhiễm — mà người bị
## nhiễm thì không được báo gì cả. Có đi rà thì mới có phiếu, có phiếu thì mới
## thấy nút. Người chưa rà nhìn vào ô này không đọc ra được điều gì về máy mình.

const DATA_PATH := "res://data/cyber.json"

const BUILDING_ID := "cyber_safety_center"

## Hành động kết thúc lượt, phải khớp với id trong buildings.json.
const ACT_CHECK := "check_attack_signs"
const ACT_VERIFY := "verify_link_or_app"
const ACT_ALERTS := "read_security_alerts"
const ACT_CLEAN := "analyze_malware"

## Phiếu rà soát đã tìm ra COS, gắn vào `Player.flags`.
##
## Đây là thứ mở cửa phòng kỹ thuật. Nó chỉ có sau khi người chơi TỰ MÌNH mang máy
## tới rà, nên nó không bao giờ là một lời báo chưa được hỏi.
const FLAG_FOUND := "cos_found"

## Trang cửa sổ. Giao diện chỉ hiểu bấy nhiêu tên này.
const PAGE_INTRO := "cyber_intro"
const PAGE_SITUATION := "cyber_situation"
const PAGE_DESK := "cyber_desk"

## Mã lựa chọn của người chơi trong cửa sổ.
const PICK_ENTER := "cyber_enter"
const PICK_IGNORE := "cyber_ignore"
const PICK_DESK := "cyber_desk_pick"
const PICK_CHECK := "cyber_check"
const PICK_CLEAN := "cyber_clean"
const PICK_ALERTS := "cyber_alerts"
const PICK_VERIFY := "cyber_verify"
const PICK_LEAVE := "cyber_leave"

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


static func desk() -> Dictionary:
	return data().get("desk", {})


static func say(key: String) -> String:
	return I18n.text(desk().get(key, ""))


static func check_fee() -> int:
	return int(desk().get("check_fee", 60))


static func clean_fee() -> int:
	return int(desk().get("clean_fee", 120))


## Tình huống của lượt này. Bốc thẳng trong cả bốn, không nhớ gì cả — như Bệnh
## viện, đây là một nơi lúc nào cũng bận rộn như thế.
static func situation(rng: RandomNumberGenerator) -> Dictionary:
	var list: Array = data().get("situations", [])
	if list.is_empty():
		return {}
	return list[rng.randi_range(0, list.size() - 1)]


## Người này đã cầm phiếu rà soát có COS chưa.
static func has_report(actor: Player) -> bool:
	return actor != null and actor.flags.has(FLAG_FOUND)


## Bức thư đầu tiên trong hộp còn kèm đường dẫn chưa mở, rỗng nếu không có.
static func pending_link(actor: Player) -> Dictionary:
	if actor == null:
		return {}
	for letter: Dictionary in actor.mail:
		if String(letter.get("link", "")).is_empty():
			continue
		if letter.get("link_opened", false) or letter.get("link_checked", false):
			continue
		return letter
	return {}


# --- Cửa sổ nào đang mở -----------------------------------------------------

static func page(page_id: String, actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	match page_id:
		PAGE_INTRO:
			return {
				"title": "Trung tâm An toàn Mạng",
				"body": data().get("intro", ""),
				"choices": [
					{"id": PICK_ENTER, "label": "Vào tìm hiểu"},
					{"id": PICK_IGNORE, "label": "Không quan tâm"},
				],
			}

		PAGE_SITUATION:
			var picked := situation(rng)
			return {
				"title": picked.get("title", "Trung tâm An toàn Mạng"),
				"body": picked.get("text", ""),
				"choices": [
					{"id": PICK_DESK, "label": "Tới quầy tiếp nhận"},
					{"id": PICK_LEAVE, "label": "Rời đi"},
				],
			}

		PAGE_DESK:
			return {
				"title": "Quầy tiếp nhận",
				"body": say("menu"),
				"choices": _desk_choices(actor),
			}

	return {}


## Bốn việc làm được ở quầy. Nút gỡ chỉ hiện khi đã có phiếu rà soát — xem chú
## thích đầu tệp về chuyện vì sao.
static func _desk_choices(actor: Player) -> Array:
	var choices: Array = [
		{"id": PICK_CHECK, "label": "Kiểm tra dấu hiệu tấn công · %d $" % check_fee()},
	]
	if has_report(actor):
		choices.append({"id": PICK_CLEAN, "label": "Phân tích mã độc · %d $" % clean_fee()})
	if not pending_link(actor).is_empty():
		choices.append({"id": PICK_VERIFY, "label": "Xác minh đường dẫn đáng ngờ"})
	choices.append({"id": PICK_ALERTS, "label": "Xem cảnh báo bảo mật"})
	choices.append({"id": PICK_LEAVE, "label": "Rời đi"})
	return choices


# --- Giai đoạn Thực thi -----------------------------------------------------

static func resolve_leave(_actor: Player) -> Dictionary:
	return {"ok": true, "text": "Bạn rời khỏi Trung tâm An toàn Mạng."}


## Rà máy. Trả lời ĐÚNG SỰ THẬT, và chỉ ở đây mới có câu trả lời ấy.
static func resolve_check(actor: Player, round_number: int) -> Dictionary:
	var fee := mini(check_fee(), actor.money)
	actor.spend(fee)
	if not Cos.infected(actor):
		# Máy sạch cũng phải trả tiền: biết chắc mình sạch cũng là một thứ đáng
		# tiền, và miễn phí cho người sạch thì cái hoá đơn tự nó thành lời báo.
		return {
			"ok": true,
			"title": say("check_title"),
			"text": "%s\n\n%s" % [say("check_clean"), String(say("check_paid")) % fee],
			"found": false,
		}
	# Phiếu vào hồ sơ, và phòng kỹ thuật mở cửa từ đây.
	if not actor.flags.has(FLAG_FOUND):
		actor.flags.append(FLAG_FOUND)
	return {
		"ok": true,
		"title": say("check_title"),
		"text": "%s\n\n%s" % [
			String(say("check_found")) % Cos.age(actor, round_number),
			String(say("check_paid")) % fee],
		"found": true,
	}


## Gỡ COS khỏi máy. Chỉ nhận máy đã có phiếu, và phải đủ tiền — không gỡ chịu.
static func resolve_clean(actor: Player) -> Dictionary:
	if not has_report(actor):
		return {"ok": false, "title": say("clean_title"), "text": say("clean_locked")}
	if not Cos.infected(actor):
		actor.flags.erase(FLAG_FOUND)
		return {"ok": true, "title": say("clean_title"), "text": say("clean_none")}
	var fee := clean_fee()
	if actor.money < fee:
		return {
			"ok": false,
			"title": say("clean_title"),
			"text": String(say("clean_short")) % [fee, actor.money],
		}
	actor.spend(fee)
	Cos.cleanse(actor)
	# Phiếu hết giá trị cùng lúc với con COS nó nói về. Giữ lại thì lần sau ô này
	# mở sẵn nút gỡ, và cái nút ấy tự nó là một lời báo.
	actor.flags.erase(FLAG_FOUND)
	return {"ok": true, "title": say("clean_title"), "text": say("clean_done")}


static func resolve_alerts(_actor: Player) -> Dictionary:
	return {"ok": true, "title": say("alerts_title"), "text": say("alerts")}


## Soi một đường dẫn đang nằm trong hộp thư TRƯỚC KHI bấm vào nó.
##
## Đây là chỗ duy nhất biến việc bấm link thành một lựa chọn có cân nhắc thay vì
## một cú tung đồng xu. Soi rồi thì bức thư mang dấu, và nút mở link bên hộp thư
## nói rõ nó sạch hay độc.
static func resolve_verify(actor: Player) -> Dictionary:
	var letter := pending_link(actor)
	if letter.is_empty():
		return {"ok": false, "title": say("verify_title"), "text": say("verify_none")}
	letter["link_checked"] = true
	var hostile := Cos.link_is_hostile(letter.get("id", ""))
	letter["link_hostile"] = hostile
	return {
		"ok": true,
		"title": say("verify_title"),
		"text": String(say("verify_hostile") if hostile else say("verify_safe"))
			% letter.get("subject", ""),
		"hostile": hostile,
	}
