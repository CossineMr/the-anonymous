class_name Inbox
extends RefCounted

## Hộp thư INBOX của ứng dụng FLOW: nội dung các bức thư và luật xử lý đi kèm.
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

## Các kiểu điều kiện hoàn thành. Chỉ bấy nhiêu kiểu này được nhận ra; thư mang
## kiểu lạ sẽ không bao giờ xong.
const GOAL_VISIT := "visit"   ## có mặt ở một công trình
const GOAL_WALK := "walk"     ## đi qua đủ số ô
const GOAL_BUY := "buy"       ## đặt đủ số món qua ứng dụng đồ ăn
const GOAL_POST := "post"     ## đăng đủ số bài lên BUBBLE
const GOAL_MONEY := "money"   ## trong ví có đủ tiền
const GOAL_JOB := "job"       ## đã xin được việc

## Dấu đi kèm một bài vừa đăng, để phân biệt bài ẩn danh với bài ký tên.
const TAG_ANON := "anon"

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
		"progress": 0,
		"goal": (entry.get("goal", {}) as Dictionary).duplicate(),
		"reward": (entry.get("reward", {}) as Dictionary).duplicate(),
		"deadline": int(entry.get("deadline", 0)),
		# Hạn chỉ bắt đầu đếm từ lúc nhận lời, nên bây giờ chưa có.
		"due": 0,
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
	return letter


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
				letter["reply"] = "Bạn không trả lời nên tôi đã nhờ người khác."
			STATE_ACCEPTED:
				var due := int(letter.get("due", 0))
				if due <= 0 or round_number <= due:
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


# --- Tiến độ nhiệm vụ ------------------------------------------------------

## Ghi nhận một việc vừa xảy ra vào mọi nhiệm vụ đang nhận.
##
## `tag` là chi tiết của việc: công trình vừa đặt chân tới, hay dấu ẩn danh của
## bài vừa đăng. Việc không khớp thì nhiệm vụ đứng yên.
static func record(actor: Player, kind: String, amount: int = 1, tag: String = "") -> void:
	for letter: Dictionary in actor.mail:
		if letter.get("state", "") != STATE_ACCEPTED:
			continue
		var goal: Dictionary = letter.get("goal", {})
		if not _matches(goal, kind, tag):
			continue
		letter["progress"] = mini(int(letter.get("progress", 0)) + amount, target(letter))


static func _matches(goal: Dictionary, kind: String, tag: String) -> bool:
	if goal.get("kind", "") != kind:
		return false
	match kind:
		GOAL_VISIT:
			return goal.get("target", "") == tag
		GOAL_POST:
			# Thư đòi bài ẩn danh thì bài ký tên không tính; thư không đòi gì thì
			# bài nào cũng được.
			return not goal.get("anon", false) or tag == TAG_ANON
	return true


## Xét lại những điều kiện đo bằng trạng thái hiện tại — tiền trong ví, nghề
## nghiệp — rồi chốt xem nhiệm vụ nào vừa xong. Trả về những bức vừa xong.
static func settle(actor: Player) -> Array[Dictionary]:
	var finished: Array[Dictionary] = []
	for letter: Dictionary in actor.mail:
		if letter.get("state", "") != STATE_ACCEPTED:
			continue
		var goal: Dictionary = letter.get("goal", {})
		match goal.get("kind", ""):
			GOAL_MONEY:
				letter["progress"] = mini(actor.money, target(letter))
			GOAL_JOB:
				letter["progress"] = 1 if actor.has_job() else 0
		if int(letter.get("progress", 0)) >= target(letter):
			letter["state"] = STATE_DONE
			finished.append(letter)
	return finished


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
				var gift := _pay(actor, letter)
				return "Bạn đã nhận lời %s.%s" % [letter.get("from", ""),
					"" if gift.is_empty() else " %s" % gift]
			letter["state"] = STATE_ACCEPTED
			var deadline := int(letter.get("deadline", 0))
			if deadline > 0:
				letter["due"] = round_number + deadline
			return "Bạn đã nhận nhiệm vụ: %s." % letter.get("subject", "")

		ACT_CLAIM:
			letter["state"] = STATE_CLAIMED
			var paid := _pay(actor, letter)
			var flag: String = letter.get("flag", "")
			if not flag.is_empty():
				actor.add_flag(flag)
			return "Đã xong: %s.%s" % [letter.get("subject", ""),
				"" if paid.is_empty() else " %s" % paid]

	return ""


## Trả công cho một bức thư và kể lại đã nhận được gì.
static func _pay(actor: Player, letter: Dictionary) -> String:
	var reward: Dictionary = letter.get("reward", {})
	var parts: PackedStringArray = []
	var money := int(reward.get("money", 0))
	if money > 0:
		actor.earn(money)
		parts.append("%d $" % money)
	var respect := int(reward.get("reputation", 0))
	if respect != 0:
		actor.change_reputation(respect)
		parts.append("%+d uy tín" % respect)
	if parts.is_empty():
		return ""
	return "Bạn nhận được %s." % " và ".join(parts)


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


static func target(letter: Dictionary) -> int:
	return maxi(int((letter.get("goal", {}) as Dictionary).get("count", 1)), 1)


# --- Chữ nghĩa cho giao diện ------------------------------------------------

## Điều kiện hoàn thành, viết ra thành lời.
static func goal_text(letter: Dictionary) -> String:
	var goal: Dictionary = letter.get("goal", {})
	var count := target(letter)
	match goal.get("kind", ""):
		GOAL_VISIT:
			return "Có mặt tại %s" % Catalog.shared().building_name(goal.get("target", ""))
		GOAL_WALK:
			return "Đi qua %d ô phố" % count
		GOAL_BUY:
			return "Đặt %d món qua NgonGo" % count
		GOAL_POST:
			if goal.get("anon", false):
				return "Đăng %d bài ẩn danh lên BUBBLE" % count
			return "Đăng %d bài lên BUBBLE" % count
		GOAL_MONEY:
			return "Có %d $ trong ví" % count
		GOAL_JOB:
			return "Xin được một công việc"
	return ""


## Tiến độ, dạng "3/8". Việc chỉ có làm hay không làm thì không đếm.
static func progress_text(letter: Dictionary) -> String:
	var count := target(letter)
	if count <= 1:
		return ""
	return "%d/%d" % [mini(int(letter.get("progress", 0)), count), count]


## Phần thưởng của một bức thư, viết ra thành chữ.
##
## `reader` là người đang mở bức thư. Khoản TIỀN đi qua COS trước khi hiện lên:
## máy nhiễm thì người ta đọc ra một con số khác, nhận việc vì con số ấy, rồi cuối
## việc mới thấy về ví một con số khác hẳn. `_pay()` luôn trả đúng số thật —
## dữ liệu gốc của bức thư không hề bị đụng tới.
##
## Uy tín thì không bị bẻ: COS chỉ đụng tiền và toạ độ.
static func reward_text(letter: Dictionary, reader: Player = null) -> String:
	var reward: Dictionary = letter.get("reward", {})
	var parts: PackedStringArray = []
	var money := int(reward.get("money", 0))
	if money > 0:
		parts.append("%d $" % Cos.price_seen(reader,
			Cos.reward_key(letter.get("id", "")), money))
	if int(reward.get("reputation", 0)) != 0:
		parts.append("%+d uy tín" % int(reward["reputation"]))
	return " · ".join(parts)


## Thời hạn còn lại, tính theo lượt.
##
## Thư chưa trả lời thì cái đang đếm ngược là sự kiên nhẫn của người gửi, không
## phải hạn làm việc — nói rõ ra để người chơi biết mình còn bao lâu mà cân nhắc.
static func deadline_text(letter: Dictionary, round_number: int) -> String:
	var deadline := int(letter.get("deadline", 0))
	if letter.get("state", "") == STATE_EXPIRED:
		return "Đã quá hạn"
	if letter.get("state", "") == STATE_NEW and letter.get("kind", "") == KIND_QUEST:
		var patience := maxi(OFFER_PATIENCE - (round_number - int(letter.get("round", 0))), 1)
		var waiting := "Người gửi còn chờ %d lượt" % patience
		if deadline <= 0:
			return "%s · việc thì không có thời hạn" % waiting
		return "%s · nhận rồi thì có %d lượt để làm" % [waiting, deadline]
	if deadline <= 0:
		return "Không có thời hạn"
	var due := int(letter.get("due", 0))
	if due <= 0:
		return "Thời hạn %d lượt kể từ khi nhận" % deadline
	var left := due - round_number
	if left < 0:
		return "Đã quá hạn"
	return "Còn %d lượt" % (left + 1)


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
