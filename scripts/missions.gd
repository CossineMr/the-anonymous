class_name Missions
extends RefCounted

## Bảng Nhiệm Vụ: nơi mọi việc người chơi đang được giao cùng nằm một chỗ, và
## là lối duy nhất để đổi trạng thái một nhiệm vụ.
##
## Lớp này không đụng tới giao diện và cũng không tự bốc ngẫu nhiên gì cả. Nghề
## nghiệp, biến cố, công trình, NPC hay hộp thư — hệ thống nào cũng gọi
## `create()` để đưa việc lên bảng, rồi gọi `record()` mỗi khi có chuyện xảy ra
## trong ván. Bảng tự lo phần còn lại: tiến độ, thời hạn, thưởng và phạt.
##
## Một nhiệm vụ luôn thuộc về đúng một người chơi và nằm trong `Player.missions`
## của người ấy, nên việc của người này không bao giờ nhích tiến độ cho người
## kia. Mọi phép ghi đều phải xảy ra ở Giai đoạn Thực thi hoặc lúc mở lượt mới,
## như mọi thứ khác trong ván: máy nào cũng chạy cùng chuỗi lời gọi ấy nên dựng
## ra đúng một tấm bảng như nhau mà không phải gửi gì qua mạng.

## Những chuyện trong ván mà bảng nhiệm vụ lắng nghe. Hệ thống nào làm xong một
## việc thì gọi `record()` với đúng tên ở đây, chứ không tự đi tìm nhiệm vụ nào
## đang cần nó.
const EV_WALK := "walk"      ## đi qua một ô phố
const EV_VISIT := "visit"    ## có mặt tại một công trình (tag: mã công trình)
const EV_BUY := "buy"        ## đặt một món qua ứng dụng đồ ăn
const EV_POST := "post"      ## đăng một bài lên BUBBLE (tag: TAG_ANON nếu ẩn danh)
const EV_ITEM := "item"      ## nhận được một món hàng vào túi
const EV_ORDER := "order"    ## gửi xong một đơn trong ca làm ở quán
const EV_ACTION := "action"  ## làm một việc tại công trình (tag: mã hành động)
const EV_EVENT := "event"    ## giải quyết xong một biến cố (tag: mã biến cố)

## Dấu đi kèm bài vừa đăng, để phân biệt bài ẩn danh với bài ký tên.
const TAG_ANON := "anon"


# --- Đưa việc lên bảng ------------------------------------------------------

## Tạo một nhiệm vụ cho người chơi này và đặt nó lên bảng.
##
## `spec` là bản mô tả việc, mọi khoá đều không bắt buộc trừ `title`:
##   { "id", "title", "description", "source", "source_id", "kind", "event",
##     "tag", "target", "duration", "reward", "penalty", "mandatory",
##     "accepted" }
##
## `accepted` bật lên thì việc được giao thẳng chứ không chờ người chơi nhận —
## dành cho nhiệm vụ của nghề nghiệp và của biến cố, những thứ ập tới chứ không
## mời mọc. Mặc định nhiệm vụ nằm ở AVAILABLE và chờ được nhận.
##
## Trả về nhiệm vụ vừa dựng, hoặc null nếu bản mô tả không dùng được — trùng mã
## với một việc đang có, hoặc không có người nhận.
static func create(actor: Player, spec: Dictionary, round_number: int) -> Mission:
	if actor == null:
		push_warning("Không tạo được nhiệm vụ: không có người chơi.")
		return null
	if String(spec.get("title", "")).is_empty():
		push_warning("Không tạo được nhiệm vụ: thiếu tên việc.")
		return null

	var mission := Mission.new()
	mission.id = String(spec.get("id", ""))
	if mission.id.is_empty():
		mission.id = _next_id(actor, spec)
	if find(actor, mission.id) != null:
		push_warning("Bỏ qua nhiệm vụ trùng mã %s của %s." % [mission.id, actor.id])
		return null

	mission.player_id = actor.id
	mission.title = String(spec.get("title", ""))
	mission.description = String(spec.get("description", ""))
	mission.source = String(spec.get("source", Mission.SRC_SYSTEM))
	mission.source_id = String(spec.get("source_id", ""))
	mission.source_event_id = String(spec.get("source_event_id", ""))
	mission.source_action_id = String(spec.get("source_action_id", ""))
	mission.kind = String(spec.get("kind", Mission.KIND_COUNT))
	mission.event = String(spec.get("event", ""))
	mission.tag = String(spec.get("tag", ""))
	mission.target = maxi(int(spec.get("target", 1)), 1)
	mission.duration = maxi(int(spec.get("duration", 0)), 0)
	mission.reward = (spec.get("reward", {}) as Dictionary).duplicate(true)
	mission.penalty = (spec.get("penalty", {}) as Dictionary).duplicate(true)
	mission.recurring_penalty = (spec.get("recurring_penalty", {}) as Dictionary).duplicate(true)
	mission.mandatory = bool(spec.get("mandatory", false))
	mission.created_turn = round_number

	actor.missions.append(mission)
	if bool(spec.get("accepted", false)):
		_start(mission, round_number)
	return mission


## Mã nhiệm vụ, dựng từ nguồn giao việc và số thứ tự riêng của từng người. Đếm
## chứ không bốc ngẫu nhiên: mọi máy chạy cùng chuỗi lời gọi nên đếm ra cùng
## một dãy mã.
static func _next_id(actor: Player, spec: Dictionary) -> String:
	actor.mission_serial += 1
	var stem: String = String(spec.get("source_id", ""))
	if stem.is_empty():
		stem = String(spec.get("source", Mission.SRC_SYSTEM))
	return "%s:%s:%d" % [stem, actor.id, actor.mission_serial]


## Đọc một điều kiện hoàn thành viết theo lối của tệp dữ liệu — { "kind",
## "target", "count", "anon" } — rồi trả về phần mục tiêu của một bản mô tả
## nhiệm vụ.
##
## Nhờ chỗ này mà dữ liệu nội dung không phải biết tới cách bảng nhiệm vụ đặt
## tên sự kiện: người viết nội dung vẫn ghi "visit" như cũ.
static func from_goal(goal: Dictionary) -> Dictionary:
	var count := maxi(int(goal.get("count", 1)), 1)
	match String(goal.get("kind", "")):
		EV_VISIT:
			return {"kind": Mission.KIND_REACH, "event": EV_VISIT,
				"tag": goal.get("target", ""), "target": 1}
		EV_WALK:
			return {"kind": Mission.KIND_COUNT, "event": EV_WALK, "target": count}
		EV_BUY:
			return {"kind": Mission.KIND_COUNT, "event": EV_BUY, "target": count}
		EV_POST:
			return {"kind": Mission.KIND_ACTION, "event": EV_POST,
				"tag": TAG_ANON if goal.get("anon", false) else "", "target": count}
		EV_ORDER:
			return {"kind": Mission.KIND_JOB, "event": EV_ORDER, "target": count}
		EV_EVENT:
			return {"kind": Mission.KIND_EVENT, "event": EV_EVENT,
				"tag": goal.get("target", ""), "target": count}
		"money":
			return {"kind": Mission.KIND_MONEY, "target": count}
		"job":
			return {"kind": Mission.KIND_JOB, "tag": goal.get("target", ""), "target": 1}
	# Kiểu lạ thì vẫn dựng ra một nhiệm vụ, nhưng nó nghe đúng cái tên sự kiện ghi
	# trong dữ liệu — hệ thống nào phát ra tên ấy thì nó nhích.
	return {"kind": Mission.KIND_COUNT, "event": String(goal.get("kind", "")),
		"tag": goal.get("target", ""), "target": count}


## Người chơi nhận lời. Đồng hồ đếm ngược bắt đầu chạy từ đây chứ không phải từ
## lúc việc được giao.
static func accept(actor: Player, mission_id: String, round_number: int) -> Dictionary:
	var mission := find(actor, mission_id)
	if mission == null:
		return _no("Không tìm thấy nhiệm vụ này trên bảng.")
	if mission.status != Mission.Status.AVAILABLE:
		return _no("Nhiệm vụ này không còn chờ bạn nhận nữa.")
	_start(mission, round_number)
	return _yes()


static func _start(mission: Mission, round_number: int) -> void:
	if mission.status != Mission.Status.ACTIVE:
		mission.status = Mission.Status.ACTIVE
		mission.seen = false
	mission.accepted_turn = round_number
	# Nhận ở lượt 10 với hạn 5 lượt thì lượt 14 là lượt cuối còn làm được.
	mission.deadline_turn = round_number + mission.duration - 1 if mission.duration > 0 else 0


## Gỡ hẳn một nhiệm vụ khỏi bảng: người chơi từ chối, hoặc bên giao việc rút
## lại. Không thưởng, không phạt — việc này coi như chưa từng được nhận.
static func remove(actor: Player, mission_id: String) -> bool:
	if actor == null:
		return false
	for i in actor.missions.size():
		if actor.missions[i].id == mission_id:
			actor.missions.remove_at(i)
			return true
	return false


# --- Tiến độ ----------------------------------------------------------------

## Ghi nhận một chuyện vừa xảy ra với người chơi này vào mọi nhiệm vụ đang làm.
##
## `tag` là chi tiết của chuyện: công trình vừa đặt chân tới, dấu ẩn danh của
## bài vừa đăng. Nhiệm vụ đòi đúng một chi tiết thì chuyện khác không tính;
## nhiệm vụ không đòi gì thì chuyện nào cùng tên cũng tính.
##
## Chỉ nhiệm vụ ACTIVE mới nhích. Việc đã xong, đã hỏng hay đã lấy thưởng thì
## nằm yên, và tiến độ không bao giờ vượt quá đích.
static func record(actor: Player, event: String, amount: int = 1, tag: String = "") -> void:
	if actor == null or event.is_empty() or amount <= 0:
		return
	for mission: Mission in actor.missions:
		if mission.status != Mission.Status.ACTIVE or mission.event != event:
			continue
		if not mission.tag.is_empty() and mission.tag != tag:
			continue
		mission.progress = mini(mission.progress + amount, mission.target)
		if mission.is_fulfilled() and mission.status != Mission.Status.COMPLETED:
			mission.status = Mission.Status.COMPLETED
			mission.seen = false


## Đặt thẳng tiến độ của một nhiệm vụ, cho những việc mà bên giao tự giữ sổ.
static func set_progress(actor: Player, mission_id: String, value: int) -> Dictionary:
	var mission := find(actor, mission_id)
	if mission == null:
		return _no("Không tìm thấy nhiệm vụ này trên bảng.")
	if mission.status != Mission.Status.ACTIVE:
		return _no("Nhiệm vụ này không còn đang làm nên tiến độ đứng yên.")
	mission.progress = clampi(value, 0, mission.target)
	if mission.is_fulfilled() and mission.status != Mission.Status.COMPLETED:
		mission.status = Mission.Status.COMPLETED
		mission.seen = false
	return _yes()


## Chốt lại cuối lượt: đo mấy mục tiêu tính bằng trạng thái hiện tại — tiền
## trong ví, nghề đang làm — rồi chuyển mọi việc đã đủ điều kiện sang COMPLETED.
##
## Trả về những nhiệm vụ vừa xong trong lần chốt này, để bên gọi báo cho người
## chơi. Việc đã xong từ lượt trước không được kể lại lần nữa.
static func settle(actor: Player) -> Array[Mission]:
	var finished: Array[Mission] = []
	if actor == null:
		return finished
	for mission: Mission in actor.missions:
		if mission.status != Mission.Status.ACTIVE:
			continue
		match mission.kind:
			Mission.KIND_MONEY:
				mission.progress = mini(actor.money, mission.target)
			Mission.KIND_JOB:
				# Không đòi nghề nào cụ thể thì có việc làm là đủ.
				if mission.event.is_empty():
					var wanted := mission.tag
					mission.progress = 1 if actor.has_job() \
						and (wanted.is_empty() or actor.job == wanted) else 0
		if not mission.is_fulfilled():
			continue
		if mission.status != Mission.Status.COMPLETED:
			mission.status = Mission.Status.COMPLETED
			mission.seen = false
		finished.append(mission)
	return finished


# --- Thưởng và phạt ---------------------------------------------------------

## Người chơi tới lấy thưởng. Đây là lần duy nhất phần thưởng được trao: cái
## chốt `rewarded` giữ cho không ai lấy được hai lần, kể cả khi lời gọi tới hai
## lần vì đường mạng.
static func claim(actor: Player, mission_id: String) -> Dictionary:
	var mission := find(actor, mission_id)
	if mission == null:
		return _no("Không tìm thấy nhiệm vụ này trên bảng.")
	# Thưởng COS 1–3 có mốc mở khóa theo lượt. Chặn ở tầng dữ liệu để cả FLOW,
	# Bảng nhiệm vụ và mọi lời gọi nền đều không thể nhận sớm.
	if mission.source == "cos_propaganda" and actor.has_flag("FLAG_COS_PROPAGANDA_REWARD_PENDING"):
		return _no("Bạn chỉ có thể tự nhận 100$ từ lượt sau, cùng lúc nhiệm vụ tiếp theo được giao.")
	if mission.source == "cos_sabotage" and actor.has_flag("FLAG_COS_SABOTAGE_REWARD_PENDING"):
		return _no("Bạn chỉ có thể tự nhận 150$ từ lượt sau, cùng lúc nhiệm vụ tiếp theo được giao.")
	if mission.source == "cos_trap" and actor.has_flag("FLAG_COS_TRAP_REWARD_PENDING"):
		return _no("Bạn chỉ có thể tự nhận 170$ từ lượt sau.")
	match mission.status:
		Mission.Status.COMPLETED:
			pass
		Mission.Status.CLAIMED:
			return _no("Phần thưởng của nhiệm vụ này bạn đã nhận rồi.")
		Mission.Status.FAILED:
			return _no("Nhiệm vụ này đã thất bại nên không còn gì để nhận.")
		_:
			return _no("Nhiệm vụ chưa xong nên chưa có gì để nhận.")

	mission.status = Mission.Status.CLAIMED
	mission.seen = true
	var paid := ""
	if not mission.rewarded:
		mission.rewarded = true
		paid = grant(actor, mission.reward)
	Inbox.sync(actor)
	var result := _yes()
	result["text"] = paid
	return result


## Khép lại một nhiệm vụ vì thất bại: quá hạn, hoặc bên giao việc rút lại giữa
## chừng. Hình phạt chỉ giáng xuống đúng một lần nhờ cái chốt `penalized`, nên
## gọi lại hàm này với cùng một nhiệm vụ cũng không phạt thêm lần nữa.
##
## Việc đã lấy thưởng rồi thì không thất bại được nữa.
static func fail(actor: Player, mission_id: String) -> Dictionary:
	var mission := find(actor, mission_id)
	if mission == null:
		return _no("Không tìm thấy nhiệm vụ này trên bảng.")
	if mission.status == Mission.Status.CLAIMED:
		return _no("Nhiệm vụ này đã xong xuôi, không thất bại được nữa.")
	if mission.status == Mission.Status.FAILED:
		return _no("Nhiệm vụ này đã thất bại từ trước.")
	mission.status = Mission.Status.FAILED
	mission.seen = false
	var fined := ""
	if not mission.penalized:
		mission.penalized = true
		fined = punish(actor, mission.penalty)
	var result := _yes()
	result["text"] = fined
	return result


## Trao một bảng phần thưởng cho người chơi và kể lại đã nhận được những gì.
##
## Bảng thưởng nhận những khoá này, khoá nào cũng không bắt buộc:
##
##   money       int          tiền vào ví
##   reputation  int          uy tín công dân
##   career      int          uy tín nghề của công việc đang làm
##   vital       int          nới trần hai thanh đói khát
##   item        Dictionary   một món vào túi: { id, name, count }
##               hoặc Array   nhiều món cùng lúc
##   flag        String/Array cờ tiến trình được bật, ví dụ mở một cánh cửa mới
##   passive     String/Array kĩ năng bị động mở ra
##   status      String/Array trạng thái bất lợi được gỡ bỏ
##
## Trò chơi có thêm hệ thống nào thì thêm một khoá vào đây, không phải sửa chỗ
## nào khác. Khoá lạ thì bỏ qua chứ không làm hỏng ván.
static func grant(actor: Player, reward: Dictionary) -> String:
	if actor == null or reward.is_empty():
		return ""
	var parts: PackedStringArray = []

	var money := int(reward.get("money", 0))
	if money != 0:
		actor.earn(money)
		parts.append("%+d $" % money)

	var respect := int(reward.get("reputation", 0))
	if respect != 0:
		actor.change_reputation(respect)
		parts.append("%+d uy tín" % respect)

	var career := int(reward.get("career", 0))
	if career != 0 and actor.has_job():
		actor.career = maxi(actor.career + career, 0)
		parts.append("%+d uy tín nghề" % career)

	for item: Dictionary in _items(reward):
		var count := maxi(int(item.get("count", 1)), 1)
		actor.store_goods(item, count)
		parts.append("%s ×%d" % [item.get("name", ""), count])

	for flag: String in _list(reward, "flag"):
		actor.add_flag(flag)
	for passive: String in _list(reward, "passive"):
		actor.add_passive(passive)
	for status: String in _list(reward, "status"):
		actor.remove_status(status)

	var vital := int(reward.get("vital", 0))
	if vital != 0:
		actor.raise_vital_limit(vital)
		parts.append("%+d sức chứa" % vital)

	if parts.is_empty():
		return ""
	return "Bạn nhận được %s." % " · ".join(parts)


## Giáng một bảng hình phạt xuống người chơi và kể lại đã mất những gì.
##
## Bảng phạt nhận những khoá này, khoá nào cũng không bắt buộc:
##
##   money       int          tiền bị lấy đi
##   reputation  int          uy tín công dân bị trừ
##   career      int          uy tín nghề bị trừ
##   item        Dictionary   một món bị lấy khỏi túi: { id, name, count }
##               hoặc Array   nhiều món cùng lúc
##   flag        String/Array cờ tiến trình bị tắt
##   status      String/Array trạng thái bất lợi phải mang
##
## Số ghi trong bảng là phần bị lấy đi, viết bằng số dương hay số âm đều được —
## mất mát thì vẫn là mất mát.
static func punish(actor: Player, penalty: Dictionary) -> String:
	if actor == null or penalty.is_empty():
		return ""
	var parts: PackedStringArray = []

	var money := absi(int(penalty.get("money", 0)))
	if money != 0:
		# Ví cạn thì mất tới đồng cuối cùng chứ không âm: `earn()` đã chặn sẵn.
		var before := actor.money
		actor.earn(-money)
		parts.append("−%d $" % (before - actor.money))

	var respect := absi(int(penalty.get("reputation", 0)))
	if respect != 0:
		actor.change_reputation(-respect)
		parts.append("−%d uy tín" % respect)

	var career := absi(int(penalty.get("career", 0)))
	if career != 0 and actor.has_job():
		actor.career = maxi(actor.career - career, 0)
		parts.append("−%d uy tín nghề" % career)

	for item: Dictionary in _items(penalty):
		for i in maxi(int(item.get("count", 1)), 1):
			actor.take_item(item.get("id", ""))
		parts.append("mất %s" % item.get("name", ""))

	for flag: String in _list(penalty, "flag"):
		actor.remove_flag(flag)
	for status: String in _list(penalty, "status"):
		actor.add_status(status)
		parts.append(status)

	if parts.is_empty():
		return ""
	return "Bạn chịu %s." % " · ".join(parts)


## Đọc khoá "item" của một bảng thưởng/phạt: một món hoặc cả một danh sách món.
static func _items(table: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var raw: Variant = table.get("item", null)
	if raw is Dictionary:
		out.append(raw)
	elif raw is Array:
		for entry: Variant in raw:
			if entry is Dictionary:
				out.append(entry)
	return out


## Đọc một khoá nhận cả chuỗi lẻ lẫn danh sách chuỗi.
static func _list(table: Dictionary, key: String) -> Array[String]:
	var out: Array[String] = []
	var raw: Variant = table.get(key, null)
	if raw is String and not (raw as String).is_empty():
		out.append(raw)
	elif raw is Array:
		for entry: Variant in raw:
			if entry is String and not (entry as String).is_empty():
				out.append(entry)
	return out


# --- Lượt trôi qua ----------------------------------------------------------

## Khép lại những việc đã quá hạn của một người chơi khi lượt mới vừa mở.
##
## Gọi đúng một lần cho mỗi người ở đầu mỗi lượt, sau khi `Game.round_number` đã
## nhảy. Trả về những nhiệm vụ vừa hỏng, kèm lời kể hình phạt đã giáng xuống.
static func advance_turn(actor: Player, round_number: int) -> Array[Mission]:
	var lost: Array[Mission] = []
	if actor == null:
		return lost
	for mission: Mission in actor.missions:
		if mission.status == Mission.Status.ACTIVE and not mission.recurring_penalty.is_empty():
			punish(actor, mission.recurring_penalty)
		if not mission.is_overdue(round_number):
			continue
		fail(actor, mission.id)
		lost.append(mission)
	return lost


# --- Tra cứu ----------------------------------------------------------------

static func find(actor: Player, mission_id: String) -> Mission:
	if actor == null:
		return null
	for mission: Mission in actor.missions:
		if mission.id == mission_id:
			return mission
	return null


## Cả tấm bảng, xếp đúng thứ tự việc được giao.
static func all(actor: Player) -> Array[Mission]:
	var out: Array[Mission] = []
	if actor != null:
		out.append_array(actor.missions)
	return out


## Những việc còn nằm trên bảng: chưa nhận, đang làm, hoặc xong mà chưa lấy
## thưởng.
static func open(actor: Player) -> Array[Mission]:
	return _filter(actor, func(mission: Mission) -> bool: return mission.is_open())


static func active(actor: Player) -> Array[Mission]:
	return _filter(actor, func(mission: Mission) -> bool:
		return mission.status == Mission.Status.ACTIVE)


static func completed(actor: Player) -> Array[Mission]:
	return _filter(actor, func(mission: Mission) -> bool:
		return mission.status == Mission.Status.COMPLETED)


## Phần lịch sử của bảng: việc đã lấy thưởng và việc đã hỏng.
static func history(actor: Player) -> Array[Mission]:
	return _filter(actor, func(mission: Mission) -> bool: return mission.is_closed())


static func urgent(actor: Player, round_number: int) -> Array[Mission]:
	return _filter(actor, func(mission: Mission) -> bool:
		return mission.is_urgent(round_number))


## Những việc đang làm mà chỗ phải tới là công trình này.
static func reaching(actor: Player, building_id: String) -> Array[Mission]:
	return _filter(actor, func(mission: Mission) -> bool:
		return mission.status == Mission.Status.ACTIVE \
			and mission.event == EV_VISIT and mission.tag == building_id)


## Người này có đang mắc việc nào của một nguồn nhất định không. Nghề nghiệp và
## biến cố hỏi câu này trước khi giao thêm việc mới.
static func has_open(actor: Player, source: String, source_id: String = "") -> bool:
	if actor == null:
		return false
	for mission: Mission in actor.missions:
		if not mission.is_open() or mission.source != source:
			continue
		if source_id.is_empty() or mission.source_id == source_id:
			return true
	return false


## Số việc trên bảng người chơi chưa mở xem chi tiết.
## Đây là con số hiện trên chấm báo biểu tượng Bảng nhiệm vụ.
static func attention_count(actor: Player) -> int:
	return unread_count(actor)


## Số nhiệm vụ người chơi chưa mở trang chi tiết để đọc.
static func unread_count(actor: Player) -> int:
	var count := 0
	if actor == null:
		return count
	for mission: Mission in actor.missions:
		if mission.is_open() and not mission.seen:
			count += 1
	return count


## Đánh dấu một nhiệm vụ là đã đọc khi người chơi mở trang chi tiết của nó.
## `mission_id` rỗng vẫn đánh dấu cả bảng để giữ tương thích cho những chỗ cũ
## muốn chủ động dọn toàn bộ trạng thái chưa đọc.
static func mark_seen(actor: Player, mission_id: String = "") -> void:
	if actor == null:
		return
	for mission: Mission in actor.missions:
		if mission_id.is_empty() or mission.id == mission_id:
			mission.seen = true
			if not mission_id.is_empty():
				return


static func _filter(actor: Player, keep: Callable) -> Array[Mission]:
	var out: Array[Mission] = []
	if actor == null:
		return out
	for mission: Mission in actor.missions:
		if keep.call(mission):
			out.append(mission)
	return out


static func _yes() -> Dictionary:
	return {"ok": true, "reason": "", "text": ""}


static func _no(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason, "text": ""}


# --- Chữ nghĩa cho giao diện ------------------------------------------------

## Điều kiện hoàn thành, viết ra thành lời.
static func goal_text(mission: Mission) -> String:
	if mission == null:
		return ""
	var count := mission.target
	match mission.event:
		EV_VISIT:
			return "Có mặt tại %s" % Catalog.shared().building_name(mission.tag)
		EV_WALK:
			return "Đi qua %d ô phố" % count
		EV_BUY:
			return "Đặt %d món qua NgonGo" % count
		EV_POST:
			if mission.tag == TAG_ANON:
				return "Đăng %d bài ẩn danh lên BUBBLE" % count
			return "Đăng %d bài lên BUBBLE" % count
		EV_ITEM:
			return "Nhận về %d món hàng" % count
		EV_ORDER:
			return "Gửi xong %d đơn ở quán" % count
		EV_ACTION:
			return "Làm %d lần: %s" % [count, Catalog.shared().action_label(mission.tag)] \
				if count > 1 else Catalog.shared().action_label(mission.tag)
		EV_EVENT:
			return "Giải quyết biến cố đang diễn ra"
	match mission.kind:
		Mission.KIND_MONEY:
			return "Có %d $ trong ví" % count
		Mission.KIND_JOB:
			return "Xin được một công việc"
	return ""


## Tiến độ, dạng "2/3". Việc chỉ có làm hay không làm thì không đếm.
static func progress_text(mission: Mission) -> String:
	if mission == null or mission.target <= 1:
		return ""
	return "%d/%d" % [mini(mission.progress, mission.target), mission.target]


static func reward_text(mission: Mission) -> String:
	return table_text(mission.reward, false) if mission != null else ""


static func penalty_text(mission: Mission) -> String:
	return table_text(mission.penalty, true) if mission != null else ""


## Một bảng thưởng hoặc phạt, viết gọn thành một dòng.
static func table_text(table: Dictionary, negative: bool) -> String:
	if table.is_empty():
		return ""
	var sign := -1 if negative else 1
	var parts: PackedStringArray = []
	var money := int(table.get("money", 0))
	if money != 0:
		parts.append("%+d $" % (absi(money) * sign))
	var respect := int(table.get("reputation", 0))
	if respect != 0:
		parts.append("%+d uy tín" % (absi(respect) * sign))
	var career := int(table.get("career", 0))
	if career != 0:
		parts.append("%+d uy tín nghề" % (absi(career) * sign))
	for item: Dictionary in _items(table):
		parts.append("%s%s ×%d" % ["−" if negative else "", item.get("name", ""),
			maxi(int(item.get("count", 1)), 1)])
	for status: String in _list(table, "status"):
		parts.append(status if negative else "hết %s" % status)
	var vital := int(table.get("vital", 0))
	if vital != 0:
		parts.append("%+d sức chứa" % (absi(vital) * sign))
	return " · ".join(parts)


## Thời hạn còn lại, tính theo lượt. Không bao giờ nói ra một con số âm.
static func deadline_text(mission: Mission, round_number: int) -> String:
	if mission == null:
		return ""
	if not mission.has_deadline():
		return "Không có thời hạn"
	match mission.status:
		Mission.Status.AVAILABLE:
			return "Nhận rồi thì có %d lượt để làm" % mission.duration
		Mission.Status.FAILED:
			return "Đã quá hạn"
		Mission.Status.COMPLETED, Mission.Status.CLAIMED:
			return "Đã xong trong hạn"
	return "Còn %d lượt" % mission.remaining_turns(round_number)


## Nhãn ngắn nói nhiệm vụ đang ở đâu trong đời nó.
static func status_text(mission: Mission) -> String:
	if mission == null:
		return ""
	match mission.status:
		Mission.Status.AVAILABLE:
			return "Chưa nhận"
		Mission.Status.ACTIVE:
			return "Đang làm"
		Mission.Status.COMPLETED:
			return "Chờ nhận thưởng"
		Mission.Status.FAILED:
			return "Thất bại"
		Mission.Status.CLAIMED:
			return "Đã xong"
	return ""


## Nội dung công khai khi người chơi chia sẻ một nhiệm vụ lên BUBBLE. Bài đăng
## phải đủ để người khác hiểu việc gì đang được làm mà không cần nhìn Bảng nhiệm
## vụ riêng của người đăng.
static func share_text(mission: Mission, round_number: int) -> String:
	if mission == null:
		return ""
	if mission.source_id == LimitedReward.MISSION_SOURCE_ID or mission.id.begins_with(LimitedReward.MISSION_ID_PREFIX):
		return LimitedReward.get_share_text(Game.board if Game != null else null)
	var lines := PackedStringArray([
		"Việc \"%s\" — %s · %s." % [
			mission.title, source_text(mission), status_text(mission)],
	])
	if not mission.description.strip_edges().is_empty():
		lines.append("")
		lines.append("Mô tả: %s" % mission.description.strip_edges())
	var goal := goal_text(mission)
	if not goal.is_empty():
		lines.append("Mục tiêu: %s" % goal)
	var progress := progress_text(mission)
	if not progress.is_empty():
		lines.append("Tiến độ: %s" % progress)
	lines.append("Thời hạn: %s" % deadline_text(mission, round_number))
	var reward := reward_text(mission)
	if not reward.is_empty():
		lines.append("Phần thưởng: %s" % reward)
	var penalty := penalty_text(mission)
	if not penalty.is_empty():
		lines.append("Nếu thất bại: %s" % penalty)
	return "\n".join(lines)


## Nguồn giao việc, viết ra thành lời.
static func source_text(mission: Mission) -> String:
	if mission == null:
		return ""
	match mission.source:
		Mission.SRC_JOB:
			return "Nghề nghiệp"
		Mission.SRC_NPC:
			return "Người trong thành phố"
		Mission.SRC_BUILDING:
			return "Công trình"
		Mission.SRC_EVENT:
			return "Biến cố"
		Mission.SRC_SPECIAL:
			return "Nhiệm vụ đặc biệt"
	return "Hệ thống"


## Câu báo có việc mới, rỗng nếu lượt này không ai giao gì.
static func arrival_notice(count: int) -> String:
	if count <= 0:
		return ""
	return "Bạn nhận được %d nhiệm vụ mới. Mở bảng nhiệm vụ để xem." % count
