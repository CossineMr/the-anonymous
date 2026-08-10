class_name Inbox
extends RefCounted

## Hộp thư INBOX của ứng dụng FLOW: nội dung các bức thư và luật xử lý đi kèm.
##
## Thư nhờ việc là cái phong bì, không phải bản thân công việc: mỗi lá thư như
## vậy đặt một nhiệm vụ lên bảng nhiệm vụ của người nhận, rồi giao hết phần tiến
## độ, thời hạn, thưởng và phạt cho `Missions`. Lớp này chỉ còn giữ chuyện của
## một bức thư — ai gửi, gửi gì, người nhận trả lời ra sao — nên trong ván chỉ
## có đúng một chỗ biết một nhiệm vụ đang đi tới đâu.
##
## Hộp thư là chỗ nhận thư gửi riêng cho người chơi, khác hẳn mục BUBBLE — nơi
## cả bàn cùng đăng và cùng đọc. Có ba loại thư:
##
##   Thông báo hệ thống — do trò chơi gửi: bản cập nhật, sự kiện đang diễn ra,
##                        quà tặng, lịch bảo trì.
##   Thư giao nhiệm vụ  — nhiệm vụ bốc ngẫu nhiên, nhưng không bao giờ hiện ra
##                        dưới dạng "hệ thống giao việc": mỗi nhiệm vụ là một bức
##                        thư của một cá nhân hoặc một tổ chức đang thuê người
##                        chơi làm giúp một việc.
##   Thư cốt truyện     — mở ra ở những mốc nhất định, dẫn người chơi tới các thế
##                        lực trong thành phố.
##
## Lớp này chỉ đọc dữ liệu và tính toán, không đụng tới giao diện. Mọi thứ ngẫu
## nhiên đều nhận RandomNumberGenerator từ bên gọi, dựng theo hạt giống ván, nên
## máy nào cũng bốc ra đúng những bức thư ấy mà không phải gửi gì qua mạng.

const DATA_PATH := "res://data/inbox.json"

## Ba loại thư.
const KIND_SYSTEM := "system"
const KIND_QUEST := "quest"
const KIND_STORY := "story"

## Đời của một bức thư.
const STATE_NEW := "new"            ## chưa trả lời
const STATE_ACCEPTED := "accepted"  ## đã nhận nhiệm vụ, đang làm
const STATE_DONE := "done"          ## đã đủ điều kiện, chờ nhận thưởng
const STATE_CLAIMED := "claimed"    ## đã xong hẳn
const STATE_DECLINED := "declined"  ## đã từ chối
const STATE_EXPIRED := "expired"    ## quá hạn

## Ba cách trả lời một bức thư. Chúng đi kèm quyết định của lượt chứ không chiếm
## chỗ của nó, và chỉ thành sự thật ở Giai đoạn Thực thi.
const ACT_ACCEPT := "accept"
const ACT_DECLINE := "decline"
const ACT_CLAIM := "claim"

## Mở đường dẫn kèm trong thư. Không phải một cách "trả lời" bức thư — nó không
## đổi trạng thái lá thư — nhưng vẫn đi chung lối để nó cũng chỉ thành sự thật ở
## Giai đoạn Thực thi như mọi việc bấm trong điện thoại.
const ACT_LINK := "link"

## Các kiểu điều kiện hoàn thành ghi trong tệp dữ liệu. Chỉ bấy nhiêu kiểu này
## được nhận ra; thư mang kiểu lạ sẽ không bao giờ xong.
const GOAL_VISIT := "visit"   ## có mặt ở một công trình
const GOAL_WALK := "walk"     ## đi qua đủ số ô
const GOAL_BUY := "buy"       ## đặt đủ số món qua ứng dụng đồ ăn
const GOAL_POST := "post"     ## đăng đủ số bài lên BUBBLE
const GOAL_MONEY := "money"   ## trong ví có đủ tiền
const GOAL_JOB := "job"       ## đã xin được việc

## Dấu đi kèm một bài vừa đăng, để phân biệt bài ẩn danh với bài ký tên.
const TAG_ANON := Missions.TAG_ANON

## Danh sách nội dung có nhớ: thư đã gửi rồi thì không gửi lại.
const SEEN_LETTERS := "inbox"

## Cùng lúc chỉ một việc đang mở — kể cả thư chưa trả lời. Người ta không thuê
## chồng lên một người còn đang mắc việc của người khác, và một lá thư nằm chờ
## trả lời thì đáng giá hơn một hộp thư đầy việc tồn.
const MAX_OPEN_QUESTS := 1

## Từ lượt này trở đi mới có người thuê tìm tới. Mấy lượt đầu để người chơi làm
## quen với thành phố đã.
const FIRST_QUEST_ROUND := 3

## Sau một bức thư bất kỳ, hộp thư im lặng ít nhất chừng này lượt trước khi có
## người thuê việc tìm tới.
const QUEST_GAP := 4

## Người thuê chờ chừng này lượt để được trả lời. Quá đó thì họ nhờ người khác,
## và chỗ trong hộp thư được nhường lại cho lá thư sau.
const OFFER_PATIENCE := 5

## Khả năng có một lá thư thuê việc tới trong một lượt, khi đã hết thời gian im
## lặng và không còn việc nào dở dang.
##
## Con số nhỏ là cố ý: gộp với QUEST_GAP thì trung bình chừng mươi lượt mới có
## một người tìm tới. Thư tới thưa thì mở hộp thư ra mới thành một chuyện đáng
## kể, chứ lượt nào cũng có việc thì chẳng còn lá nào đáng đọc.
const QUEST_CHANCE := 0.2

## Hộp thư giữ lại nhiều nhất bấy nhiêu bức. Thư còn dở dang thì không bao giờ
## bị dọn, dù hộp có đầy tới đâu.
const MAIL_LIMIT := 40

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


# --- Thư tới trong lượt ----------------------------------------------------

## Những bức thư gửi tới người này ở đầu lượt `round_number`.
##
## Trả về thư đã dựng xong nhưng chưa đóng dấu ngày giờ — bên gọi giữ đồng hồ
## của thành phố nên đóng dấu là việc của bên gọi.
static func deliver(actor: Player, round_number: int, rng: RandomNumberGenerator,
		board: Board) -> Array[Dictionary]:
	var arrived: Array[Dictionary] = []

	for entry: Dictionary in data().get("system", []):
		if int(entry.get("round", 0)) != round_number:
			continue
		if actor.has_seen(SEEN_LETTERS, entry.get("id", "")):
			continue
		arrived.append(_open(actor, entry, KIND_SYSTEM, round_number))

	# Thư cốt truyện chờ tới mốc của nó, và chờ cả những gì người chơi đã trả lời
	# trước đó: chưa nhận lời lá thư đầu thì lá sau không có lý do gì để tới.
	for entry: Dictionary in data().get("story", []):
		if round_number < int(entry.get("round", 0)):
			continue
		if actor.has_seen(SEEN_LETTERS, entry.get("id", "")):
			continue
		var needs: String = entry.get("needs", "")
		if not needs.is_empty() and not actor.has_flag(needs):
			continue
		arrived.append(_open(actor, entry, KIND_STORY, round_number))

	# Lượt nào đã có thông báo hay thư cốt truyện thì thôi thuê việc: mỗi lượt
	# nhiều nhất một bức thư. Hai bức rơi cùng một lúc là cả hai cùng bị đọc lướt.
	if arrived.is_empty():
		var quest := _draw_quest(actor, round_number, rng, board)
		if not quest.is_empty():
			arrived.append(_open(actor, quest, KIND_QUEST, round_number))

	return arrived


## Bốc một lá thư thuê việc cho lượt này, rỗng nếu lượt này không ai tìm tới.
##
## Người thuê việc không gõ cửa liên tục: phải qua lượt mở màn, phải không còn
## việc nào dở dang, phải im ắng đủ lâu kể từ bức thư gần nhất, rồi mới tới lượt
## may rủi. Lọc xong bấy nhiêu thì lá thư nào tới cũng là một chuyện hiếm.
static func _draw_quest(actor: Player, round_number: int, rng: RandomNumberGenerator,
		board: Board) -> Dictionary:
	# Bốc số trước rồi mới xét, để dòng ngẫu nhiên của lượt chạy giống nhau trên
	# mọi máy dù người chơi đang ở tình cảnh nào.
	var roll := rng.randf()
	if round_number < FIRST_QUEST_ROUND or open_quests(actor) >= MAX_OPEN_QUESTS:
		return {}
	if round_number - last_letter_round(actor) < QUEST_GAP:
		return {}
	if roll >= QUEST_CHANCE:
		return {}
	var pool: Array[Dictionary] = []
	for entry: Dictionary in data().get("quests", []):
		if actor.has_seen(SEEN_LETTERS, entry.get("id", "")):
			continue
		if _quest_fits(entry, actor, board, round_number):
			pool.append(entry)
	if pool.is_empty():
		return {}
	return pool[rng.randi_range(0, pool.size() - 1)]


## Lượt gần nhất hộp thư có thư về, 0 nếu chưa từng nhận gì.
static func last_letter_round(actor: Player) -> int:
	return int(actor.mail[0].get("round", 0)) if not actor.mail.is_empty() else 0


## Lá thư này có nghĩa lý gì với người chơi lúc này không.
##
## Ba tầng lọc: đủ xa trong ván chưa (`min_round`), người chơi đã mở được cánh
## cửa nào chưa (`needs`), và việc nhờ có làm được mà không xong sẵn ngay lúc
## nhận không. Nhờ vậy việc tới theo tiến trình chơi chứ không đổ ra từ đầu ván.
static func _quest_fits(entry: Dictionary, actor: Player, board: Board,
		round_number: int) -> bool:
	if round_number < int(entry.get("min_round", 0)):
		return false
	var needs: String = entry.get("needs", "")
	if not needs.is_empty() and not actor.has_flag(needs):
		return false
	var goal: Dictionary = entry.get("goal", {})
	match goal.get("kind", ""):
		GOAL_VISIT:
			# Bản đồ nhỏ quá thì có công trình không được đặt lên bàn ô.
			return board != null and board.coord_of_building(goal.get("target", "")) != Vector2i(-1, -1)
		GOAL_JOB:
			return not actor.has_job()
		GOAL_MONEY:
			return actor.money < int(goal.get("count", 1))
	return true


## Dựng một bức thư từ mẫu trong tệp dữ liệu và ghi nhớ là đã gửi.
##
## Thư nhờ việc đặt luôn một nhiệm vụ lên bảng, ở trạng thái chưa nhận. Bức thư
## chỉ giữ lại mã của nhiệm vụ ấy: từ đây trở đi tiến độ và thời hạn nằm ở bảng
## nhiệm vụ, không nằm trong phong bì.
static func _open(actor: Player, entry: Dictionary, kind: String,
		round_number: int) -> Dictionary:
	actor.mark_seen(SEEN_LETTERS, entry.get("id", ""))
	var letter := {
		"id": entry.get("id", ""),
		"kind": kind,
		"from": entry.get("from", ""),
		"subject": entry.get("subject", ""),
		"body": entry.get("body", ""),
		"state": STATE_NEW,
		"round": round_number,
		"date": "",
		"time": "",
		"read": false,
		# Mã nhiệm vụ mà bức thư này đã đặt lên bảng, rỗng với thư không nhờ việc.
		"mission": "",
		"reward": (entry.get("reward", {}) as Dictionary).duplicate(),
		"flag": entry.get("flag", ""),
		"accept_label": entry.get("accept_label", ""),
		"decline_label": entry.get("decline_label", ""),
		"accept_text": entry.get("accept_text", ""),
		"decline_text": entry.get("decline_text", ""),
		# Lời đáp lại của người gửi sau khi người chơi đã trả lời.
		"reply": "",
		# Đường dẫn kèm trong thư, rỗng khi thư không có cái nào. Bấm vào là một
		# cú tung đồng xu: có bức mang COS, có bức không, và chỉ Trung tâm An toàn
		# Mạng mới soi trước được. Xem `Cos.link_is_hostile()`.
		"link": entry.get("link", ""),
		"link_opened": false,
		"link_checked": false,
		"link_hostile": false,
	}
	if kind == KIND_QUEST:
		var mission := _post_mission(actor, entry, round_number)
		if mission != null:
			letter["mission"] = mission.id
	return letter


## Đặt việc mà một lá thư nhờ tới lên bảng nhiệm vụ, ở trạng thái chưa nhận.
##
## Người gửi là một người hay một tổ chức trong thành phố chứ không phải trò
## chơi, nên nguồn của nhiệm vụ là NPC và mã nguồn chính là mã bức thư — sau này
## lọc bảng theo nguồn thì mấy việc nhận qua hộp thư nằm chung một nhóm.
static func _post_mission(actor: Player, entry: Dictionary,
		round_number: int) -> Mission:
	var goal: Dictionary = entry.get("goal", {})
	var spec := Missions.from_goal(goal)
	spec["title"] = entry.get("subject", "")
	spec["description"] = entry.get("body", "")
	spec["source"] = Mission.SRC_NPC
	spec["source_id"] = entry.get("id", "")
	spec["duration"] = int(entry.get("deadline", 0))
	spec["reward"] = entry.get("reward", {})
	spec["penalty"] = entry.get("penalty", {})
	spec["mandatory"] = bool(entry.get("mandatory", false))
	return Missions.create(actor, spec, round_number)


## Nhiệm vụ mà một bức thư đã đặt lên bảng, null nếu thư không nhờ việc gì hoặc
## việc ấy đã bị gỡ khỏi bảng.
static func mission_of(actor: Player, letter: Dictionary) -> Mission:
	return Missions.find(actor, letter.get("mission", ""))


## Chép trạng thái của nhiệm vụ về bức thư đã giao nó, để hộp thư và bảng nhiệm
## vụ không bao giờ kể hai câu chuyện khác nhau.
##
## Gọi sau mỗi lần bảng nhiệm vụ đổi trạng thái. Bảng mới là nơi giữ sự thật;
## bức thư chỉ chép lại.
static func sync(actor: Player) -> void:
	if actor == null:
		return
	for letter: Dictionary in actor.mail:
		if letter.get("kind", "") != KIND_QUEST:
			continue
		var mission := mission_of(actor, letter)
		if mission == null:
			continue
		match mission.status:
			Mission.Status.ACTIVE:
				letter["state"] = STATE_ACCEPTED
			Mission.Status.COMPLETED:
				letter["state"] = STATE_DONE
			Mission.Status.CLAIMED:
				letter["state"] = STATE_CLAIMED
			Mission.Status.FAILED:
				letter["state"] = STATE_EXPIRED


## Thư nhờ việc khép lại ở đầu lượt khi bên kia đã thôi chờ: việc nhận rồi mà
## quá hạn, hoặc lời mời để đó không trả lời. Trả về những bức vừa hết hạn, kèm
## lời cuối của người gửi đã ghi sẵn trong đó.
##
## Lời mời cũng có hạn là chuyện phải có: không thì một lá thư bỏ mặc sẽ chiếm
## chỗ mãi mãi và người chơi không bao giờ được ai thuê việc nữa.
static func expire(actor: Player, round_number: int) -> Array[Dictionary]:
	var lost: Array[Dictionary] = []
	for letter: Dictionary in actor.mail:
		if letter.get("kind", "") != KIND_QUEST:
			continue
		match letter.get("state", ""):
			STATE_NEW:
				if round_number - int(letter.get("round", 0)) < OFFER_PATIENCE:
					continue
				# Lời mời không được trả lời thì rút luôn khỏi bảng nhiệm vụ: việc
				# chưa nhận thì không có gì để thất bại, và cũng không ai bị phạt.
				Missions.remove(actor, letter.get("mission", ""))
				letter["reply"] = "Bạn không trả lời nên tôi đã nhờ người khác."
			STATE_ACCEPTED:
				# Việc đã nhận thì hạn nằm ở bảng nhiệm vụ, và chính bảng mới là chỗ
				# tuyên bố nó hỏng — kèm theo hình phạt của nó.
				var mission := mission_of(actor, letter)
				if mission == null or mission.status != Mission.Status.FAILED:
					continue
				letter["reply"] = "Quá hạn rồi, việc này tôi không cần nữa."
			_:
				continue
		letter["state"] = STATE_EXPIRED
		lost.append(letter)
	return lost


## Dọn bớt hộp thư khi đã quá đầy. Chỉ dọn từ đáy lên và chỉ dọn những bức đã
## khép lại — thư còn dở thì giữ nguyên dù hộp có đầy tới đâu.
static func trim(actor: Player) -> void:
	var i := actor.mail.size() - 1
	while actor.mail.size() > MAIL_LIMIT and i >= 0:
		if is_closed(actor.mail[i]):
			actor.mail.remove_at(i)
		i -= 1


# --- Trả lời một bức thư ---------------------------------------------------

## Trả lời này có hợp lệ không. Giao diện hỏi trước khi cho bấm, Giai đoạn Thực
## thi hỏi lại lần nữa trước khi ghi.
static func check(actor: Player, letter_id: String, act: String) -> Dictionary:
	var letter := find(actor, letter_id)
	if letter.is_empty():
		return {"ok": false, "reason": "Không tìm thấy bức thư này trong hộp thư."}
	var state: String = letter.get("state", "")
	match act:
		ACT_ACCEPT, ACT_DECLINE:
			if state != STATE_NEW:
				return {"ok": false, "reason": "Bức thư này bạn đã trả lời rồi."}
		ACT_CLAIM:
			if state == STATE_NEW and letter.get("kind", "") == KIND_SYSTEM:
				return {"ok": true, "reason": ""}
			if state != STATE_DONE:
				return {"ok": false, "reason": "Nhiệm vụ chưa xong nên chưa có gì để nhận."}
		_:
			return {"ok": false, "reason": "Cách trả lời thư không hợp lệ."}
	return {"ok": true, "reason": ""}


## Ghi trả lời của người chơi vào hộp thư. Gọi ở Giai đoạn Thực thi, sau khi
## `check()` đã đồng ý. Trả về một câu để báo lại cho người chơi.
static func answer(actor: Player, letter_id: String, act: String, round_number: int) -> String:
	var letter := find(actor, letter_id)
	if letter.is_empty():
		return ""
	letter["read"] = true

	match act:
		ACT_DECLINE:
			letter["state"] = STATE_DECLINED
			letter["reply"] = letter.get("decline_text", "")
			# Từ chối thì việc rời khỏi bảng nhiệm vụ ngay, không thưởng không phạt.
			Missions.remove(actor, letter.get("mission", ""))
			return "Bạn đã từ chối thư của %s." % letter.get("from", "")

		ACT_ACCEPT:
			# Thư cốt truyện không có việc phải làm: nhận lời là xong ngay, kèm
			# theo đó là một cánh cửa mới mở ra.
			if letter.get("kind", "") != KIND_QUEST:
				letter["state"] = STATE_CLAIMED
				letter["reply"] = letter.get("accept_text", "")
				var flag: String = letter.get("flag", "")
				if not flag.is_empty():
					actor.add_flag(flag)
				var gift := Missions.grant(actor, letter.get("reward", {}))
				return "Bạn đã nhận lời %s.%s" % [letter.get("from", ""),
					"" if gift.is_empty() else " %s" % gift]
			# Việc thì để bảng nhiệm vụ nhận; hạn của nó cũng bắt đầu chạy ở đó.
			var taken := Missions.accept(actor, letter.get("mission", ""), round_number)
			if not taken["ok"]:
				return taken["reason"]
			letter["state"] = STATE_ACCEPTED
			return "Bạn đã nhận nhiệm vụ: %s." % letter.get("subject", "")

		ACT_CLAIM:
			var flag: String = letter.get("flag", "")
			if not flag.is_empty():
				actor.add_flag(flag)
			# Thưởng của một bức thư nhờ việc do bảng nhiệm vụ trao, và bảng chỉ trao
			# đúng một lần. Thư không nhờ việc thì quà nằm ngay trong phong bì.
			var mission := mission_of(actor, letter)
			var paid := ""
			if mission != null:
				var got := Missions.claim(actor, mission.id)
				if not got["ok"]:
					return got["reason"]
				paid = got["text"]
			elif letter.get("state", "") != STATE_CLAIMED:
				paid = Missions.grant(actor, letter.get("reward", {}))
			letter["state"] = STATE_CLAIMED
			return "Đã xong: %s.%s" % [letter.get("subject", ""),
				"" if paid.is_empty() else " %s" % paid]

	return ""


# --- Tra cứu ---------------------------------------------------------------

static func find(actor: Player, letter_id: String) -> Dictionary:
	for letter: Dictionary in actor.mail:
		if letter.get("id", "") == letter_id:
			return letter
	return {}


## Nhiệm vụ đang nhận hoặc đã xong mà chưa lấy thưởng.
static func active_quests(actor: Player) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for letter: Dictionary in actor.mail:
		if letter.get("kind", "") != KIND_QUEST:
			continue
		var state: String = letter.get("state", "")
		if state == STATE_ACCEPTED or state == STATE_DONE:
			result.append(letter)
	return result


## Số nhiệm vụ đang chiếm chỗ trong hộp thư: đang làm, chờ lấy thưởng, hoặc còn
## chưa trả lời.
static func open_quests(actor: Player) -> int:
	var count := 0
	for letter: Dictionary in actor.mail:
		if letter.get("kind", "") != KIND_QUEST:
			continue
		if not is_closed(letter):
			count += 1
	return count


## Bức thư này đã khép lại chưa — nhận thưởng xong, từ chối, hay quá hạn.
static func is_closed(letter: Dictionary) -> bool:
	var state: String = letter.get("state", "")
	return state == STATE_CLAIMED or state == STATE_DECLINED or state == STATE_EXPIRED


## Thư có việc phải làm gì với nó không: chưa đọc, chưa trả lời, hoặc đang chờ
## người chơi tới lấy thưởng.
static func needs_attention(letter: Dictionary) -> bool:
	if letter.get("state", "") == STATE_DONE:
		return true
	return not letter.get("read", false)


static func attention_count(actor: Player) -> int:
	var count := 0
	for letter: Dictionary in actor.mail:
		if needs_attention(letter):
			count += 1
	return count


## Bức thư này còn chờ người chơi trả lời không.
static func is_waiting(letter: Dictionary) -> bool:
	if letter.get("state", "") != STATE_NEW:
		return false
	return letter.get("kind", "") != KIND_SYSTEM or not (letter.get("reward", {}) as Dictionary).is_empty()


## Số lần phải làm để xong việc nhờ trong thư.
static func target(actor: Player, letter: Dictionary) -> int:
	var mission := mission_of(actor, letter)
	return mission.target if mission != null else 1


# --- Chữ nghĩa cho giao diện ------------------------------------------------
#
# Việc trong thư nằm ở bảng nhiệm vụ nên chữ nghĩa cũng lấy từ đó: hộp thư và
# bảng nhiệm vụ phải nói y hệt nhau về cùng một công việc.

## Điều kiện hoàn thành, viết ra thành lời.
static func goal_text(actor: Player, letter: Dictionary) -> String:
	return Missions.goal_text(mission_of(actor, letter))


## Tiến độ, dạng "3/8". Việc chỉ có làm hay không làm thì không đếm.
static func progress_text(actor: Player, letter: Dictionary) -> String:
	return Missions.progress_text(mission_of(actor, letter))


## Phần thưởng của một bức thư, viết ra thành chữ.
##
## `actor` vừa là người nhận việc vừa là người đang đọc bức thư. Khoản TIỀN đi qua
## COS trước khi hiện lên: máy nhiễm thì người ta đọc ra một con số khác, nhận việc
## vì con số ấy, rồi cuối việc mới thấy về ví một con số khác hẳn. Chỗ trao thưởng
## luôn trả đúng số thật — dữ liệu gốc của bức thư lẫn của việc trong bảng nhiệm vụ
## không hề bị đụng tới.
##
## Uy tín thì không bị bẻ: COS chỉ đụng tiền và toạ độ.
static func reward_text(actor: Player, letter: Dictionary) -> String:
	var mission := mission_of(actor, letter)
	# Thư không nhờ việc — quà của thông báo hệ thống, lời cảm ơn của cốt truyện —
	# thì phần thưởng nằm ngay trong phong bì.
	var reward: Dictionary = mission.reward if mission != null else letter.get("reward", {})
	return Missions.table_text(_reward_seen(actor, letter, reward), false)


## Bảng thưởng như người này đọc ra: chỉ khoản tiền bị COS bẻ, mọi thứ còn lại giữ
## nguyên. Không có gì phải bẻ thì trả về chính bảng gốc, để mỗi lần vẽ lại giao
## diện không sinh thêm một bản sao thừa.
static func _reward_seen(reader: Player, letter: Dictionary, reward: Dictionary) -> Dictionary:
	var money := int(reward.get("money", 0))
	if money <= 0:
		return reward
	var shown := Cos.price_seen(reader, Cos.reward_key(letter.get("id", "")), money)
	if shown == money:
		return reward
	var bent := reward.duplicate(true)
	bent["money"] = shown
	return bent


## Hình phạt nếu để việc quá hạn, rỗng khi thư không phạt gì.
static func penalty_text(actor: Player, letter: Dictionary) -> String:
	return Missions.penalty_text(mission_of(actor, letter))


## Thời hạn còn lại, tính theo lượt.
##
## Thư chưa trả lời thì cái đang đếm ngược là sự kiên nhẫn của người gửi, không
## phải hạn làm việc — nói rõ ra để người chơi biết mình còn bao lâu mà cân nhắc.
static func deadline_text(actor: Player, letter: Dictionary, round_number: int) -> String:
	var mission := mission_of(actor, letter)
	if letter.get("state", "") == STATE_EXPIRED:
		return "Đã quá hạn"
	if mission == null:
		return ""
	if letter.get("state", "") == STATE_NEW and letter.get("kind", "") == KIND_QUEST:
		var patience := maxi(OFFER_PATIENCE - (round_number - int(letter.get("round", 0))), 1)
		var waiting := "Người gửi còn chờ %d lượt" % patience
		if not mission.has_deadline():
			return "%s · việc thì không có thời hạn" % waiting
		return "%s · nhận rồi thì có %d lượt để làm" % [waiting, mission.duration]
	return Missions.deadline_text(mission, round_number)


## Nhãn ngắn nói bức thư đang ở đâu trong đời nó.
static func state_text(letter: Dictionary) -> String:
	match letter.get("state", ""):
		STATE_ACCEPTED:
			return "Đang làm"
		STATE_DONE:
			return "Chờ nhận thưởng"
		STATE_CLAIMED:
			return "Đã xong"
		STATE_DECLINED:
			return "Đã từ chối"
		STATE_EXPIRED:
			return "Quá hạn"
	return "Chưa trả lời" if is_waiting(letter) else ""


## Câu báo có thư mới ở đầu lượt, rỗng nếu lượt này hộp thư im lìm.
static func arrival_notice(count: int) -> String:
	if count <= 0:
		return ""
	return "Bạn có %d thư mới trong hộp thư FLOW." % count
