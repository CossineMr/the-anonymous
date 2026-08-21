class_name MatchIntentValidator
extends RefCounted

## Thẩm định và kiểm tra tính hợp lệ của các quyết định lượt (TurnIntent) và các đơn lệnh (orders).


## Soát toàn bộ các đơn việc trong điện thoại và ví tiền trước khi ghi nhận lượt
static func check_orders(actor: Player, intent: TurnIntent, board: Board, round_number: int, game_ref: Node) -> Dictionary:
	if actor == null or intent == null:
		return {"ok": false, "reason": "Người chơi hoặc quyết định không hợp lệ."}

	var spend := 0
	var answered := {}
	var posted := 0

	for entry: Dictionary in intent.orders:
		var id: String = entry.get("id", "")
		match entry.get("kind", ""):
			TurnOrderKinds.BUY:
				var goods := PhoneData.goods(id)
				if goods.is_empty():
					return {"ok": false, "reason": "Ứng dụng không còn món hàng này."}
				spend += Cos.price_seen(actor, Cos.goods_key(id), int(goods["price"])) \
					* maxi(int(entry.get("qty", 1)), 1)
			TurnOrderKinds.POST:
				posted += 1
				if posted > BubbleRules.POST_LIMIT:
					return {"ok": false, "reason":
						"Một lượt bạn chỉ đăng được %d bài lên BUBBLE." % BubbleRules.POST_LIMIT}
				var source_key := ""
				var duplicate_reason := "Thông tin đơn này đã được xếp đăng trong lượt."
				if entry.get("cos_action", "") == TurnOrderKinds.COS_SABOTAGE_POST:
					source_key = "cos_sabotage_post"
					duplicate_reason = "Bài phá hoại thông tin COS đã được xếp đăng trong lượt."
				elif not String(entry.get("mission_id", "")).is_empty():
					source_key = "mission_share:%s" % entry.get("mission_id", "")
					duplicate_reason = "Nhiệm vụ này đã được xếp chia sẻ trong lượt."
				elif not String(entry.get("receipt_id", "")).is_empty():
					source_key = "receipt:%s" % entry.get("receipt_id", "")
				elif not String(entry.get("staff_order_id", "")).is_empty():
					source_key = "staff:%s:%s" % [entry.get("staff_order_scope", ""),
						entry.get("staff_order_id", "")]
				if not source_key.is_empty():
					if answered.has(source_key):
						return {"ok": false, "reason": duplicate_reason}
					answered[source_key] = true
				var post_check: Dictionary = check_post(actor, entry, board, round_number, game_ref)
				if not post_check.get("ok", false):
					return post_check
			TurnOrderKinds.MAIL:
				var letter := Inbox.find(actor, id)
				var mail_mission_id: String = letter.get("mission", "")
				var mail_key := "mission::%s" % mail_mission_id \
					if not mail_mission_id.is_empty() else "mail::%s" % id
				if answered.has(mail_key):
					return {"ok": false, "reason": "Bức thư này bạn đã trả lời trong lượt rồi."}
				answered[mail_key] = true
				var mail_check: Dictionary = Inbox.check(actor, id, entry.get("act", ""))
				if not mail_check.get("ok", false):
					return mail_check
			TurnOrderKinds.MISSION:
				var mission_key := "mission::%s" % id
				if answered.has(mission_key):
					return {"ok": false, "reason": "Nhiệm vụ này bạn đã trả lời trong lượt rồi."}
				answered[mission_key] = true
				var mission_check: Dictionary = check_mission_act(actor, id, entry.get("act", ""))
				if not mission_check.get("ok", false):
					return mission_check
			TurnOrderKinds.DISLIKE, TurnOrderKinds.LIKE:
				if answered.has(id):
					return {"ok": false, "reason": "Bài này bạn đã bấm trong lượt rồi."}
				answered[id] = true
				var post_to_vote := BubbleRules.find_post(game_ref.get("feed") if game_ref != null and "feed" in game_ref else [], id)
				var post_check: Dictionary = game_ref.may_vote(actor, post_to_vote) if game_ref != null and game_ref.has_method("may_vote") else {"ok": false, "reason": "Không thể bình chọn."}
				if not post_check.get("ok", false):
					return post_check
			TurnOrderKinds.LINK:
				var letter := Inbox.find(actor, id)
				if letter.is_empty() or String(letter.get("link", "")).is_empty():
					return {"ok": false, "reason": "Bức thư này không kèm đường dẫn nào."}
				if letter.get("link_opened", false):
					return {"ok": false, "reason": "Đường dẫn này bạn đã mở rồi."}
			TurnOrderKinds.SOS:
				if not HospitalEvent.needs_care(actor):
					return {"ok": false, "reason": HospitalEvent.say("sos_locked")}
				if intent.is_travel():
					return {"ok": false, "reason":
						"Đã gọi cấp cứu thì ngồi yên chờ xe, không đi đâu nữa."}
			TurnOrderKinds.COS_INFECT:
				if answered.has("cos_admin"):
					return {"ok": false, "reason": "Bạn đã xếp một thay đổi COS trong lượt này."}
				answered["cos_admin"] = true
				if actor.id != "1":
					return {"ok": false, "reason": "Chỉ chủ phòng được dùng khung quản lý COS."}
				if Cos.infected(actor):
					return {"ok": false, "reason": "Máy chủ phòng đã nhiễm COS."}
			TurnOrderKinds.COS_CLEANSE:
				if answered.has("cos_admin"):
					return {"ok": false, "reason": "Bạn đã xếp một thay đổi COS trong lượt này."}
				answered["cos_admin"] = true
				if actor.id != "1":
					return {"ok": false, "reason": "Chỉ chủ phòng được dùng khung quản lý COS."}
				if not Cos.infected(actor):
					return {"ok": false, "reason": "Máy chủ phòng đang sạch."}
			_:
				return {"ok": false, "reason": "Việc trong điện thoại không hợp lệ."}

	var fare := EconomyRules.ride_fare(intent.path.size(), actor) if intent.kind == TurnIntent.Kind.RIDE else 0
	if spend + fare > actor.money:
		if fare > 0:
			return {"ok": false, "reason":
				"Đơn hàng %d $ cộng tiền xe %d $ là quá ví %d $ của bạn."
				% [spend, fare, actor.money]}
		return {"ok": false, "reason":
			"Đơn hàng hết %d $, mà bạn chỉ còn %d $." % [spend, actor.money]}
	return {"ok": true, "reason": ""}


## Soát một bài sắp đăng lên BUBBLE
static func check_post(actor: Player, entry: Dictionary, board: Board, round_number: int, game_ref: Node) -> Dictionary:
	if entry.get("cos_action", "") == TurnOrderKinds.COS_SABOTAGE_POST:
		var mission := CosRecruitment.active_sabotage_mission(actor)
		if mission == null:
			return {"ok": false, "reason": "Bạn không có nhiệm vụ phá hoại thông tin nào đang thực hiện."}
		var coord := Vector2i(int(entry.get("x", -1)), int(entry.get("y", -1)))
		return CosRecruitment.validate_sabotage_tile(actor, board, coord)

	var history_id: String = entry.get("history_id", "")
	if not history_id.is_empty():
		var history_entry := _history_entry(actor, history_id)
		if history_entry.is_empty():
			return {"ok": false, "reason": "Hoạt động này không còn trong nhật ký."}
		if not history_entry.get("bubble_shareable", true):
			return {"ok": false, "reason": "Hoạt động này không thể đăng lên BUBBLE."}

	var mission_id: String = entry.get("mission_id", "")
	var checked_entry := entry
	if not mission_id.is_empty():
		var mission := Missions.find(actor, mission_id)
		if mission == null or mission.bubble_shared:
			return {"ok": false, "reason": "Nhiệm vụ này đã được chia sẻ lên BUBBLE."}
		if mission.source == "cos_propaganda" or mission.source.begins_with("cos_") or mission.id.begins_with("cos_"):
			return {"ok": false, "reason": "Nhiệm vụ bí mật của COS không thể chia sẻ lên BUBBLE."}
		if mission.source_id == LimitedReward.MISSION_SOURCE_ID or mission.id.begins_with(LimitedReward.MISSION_ID_PREFIX):
			return {"ok": false, "reason": "Nhiệm vụ này được chia sẻ trực tiếp từ ô sự kiện."}
		checked_entry = entry.duplicate(true)
		checked_entry["text"] = Missions.share_text(mission, round_number)

	var receipt_id: String = entry.get("receipt_id", "")
	if not receipt_id.is_empty():
		var receipt := shareable_receipt(actor, receipt_id)
		if receipt.is_empty():
			return {"ok": false, "reason":
				"Chỉ đơn giao sai món và chưa chia sẻ mới có thể đăng lên BUBBLE."}

	var staff_order_id: String = entry.get("staff_order_id", "")
	if not staff_order_id.is_empty() and game_ref != null:
		if entry.get("anon", false):
			return {"ok": false, "reason": "Người đứng quầy phải đăng bài này công khai."}
		var order: Dictionary = game_ref.staff_order_for(actor, entry.get("staff_order_scope", ""), staff_order_id)
		if order.is_empty() or not Cos.order_has_error(order) or order.get("bubble_shared", false):
			return {"ok": false, "reason":
				"Chỉ thẻ đơn có thông tin bị sai và chưa chia sẻ mới có thể đăng lên BUBBLE."}
	return BubbleRules.check_post(actor, checked_entry, board)


static func _history_entry(actor: Player, history_id: String) -> Dictionary:
	if actor == null:
		return {}
	for entry: Dictionary in actor.history:
		if entry.get("id", "") == history_id:
			return entry
	return {}


## Kiểm tra biên nhận có đủ điều kiện chia sẻ không
static func shareable_receipt(actor: Player, receipt_id: String) -> Dictionary:
	if actor == null:
		return {}
	for receipt: Dictionary in actor.receipts:
		if receipt.get("order_id", "") != receipt_id:
			continue
		var ordered_id: String = receipt.get("ordered", "")
		if not ordered_id.is_empty() and receipt.get("sent", "") != ordered_id \
				and not receipt.get("shared", false):
			return receipt
	return {}


## Cách trả lời một việc trên bảng có hợp lệ không
static func check_mission_act(actor: Player, mission_id: String, act: String) -> Dictionary:
	var mission := Missions.find(actor, mission_id)
	if mission == null:
		return {"ok": false, "reason": "Không tìm thấy nhiệm vụ này trên bảng."}
	match act:
		TurnOrderKinds.MISSION_ACCEPT, TurnOrderKinds.MISSION_ABANDON:
			if mission.status != Mission.Status.AVAILABLE:
				return {"ok": false, "reason": "Nhiệm vụ này không còn chờ bạn nhận nữa."}
		TurnOrderKinds.MISSION_CLAIM:
			if mission.source == "cos_propaganda" \
					and actor.has_flag(CosRecruitment.FLAG_PROPAGANDA_REWARD_PENDING):
				return {"ok": false, "reason": "Bạn chỉ có thể tự nhận 100$ từ lượt sau, cùng lúc nhiệm vụ tiếp theo được giao."}
			if mission.source == "cos_sabotage" \
					and actor.has_flag(CosRecruitment.FLAG_SABOTAGE_REWARD_PENDING):
				return {"ok": false, "reason": "Bạn chỉ có thể tự nhận 150$ từ lượt sau, cùng lúc nhiệm vụ tiếp theo được giao."}
			if mission.source == "cos_trap" \
					and actor.has_flag(CosRecruitment.FLAG_TRAP_REWARD_PENDING):
				return {"ok": false, "reason": "Bạn chỉ có thể tự nhận 170$ từ lượt sau."}
			if mission.status == Mission.Status.CLAIMED:
				return {"ok": false, "reason": "Phần thưởng của nhiệm vụ này bạn đã nhận rồi."}
			if mission.status != Mission.Status.COMPLETED:
				return {"ok": false, "reason": "Nhiệm vụ chưa xong nên chưa có gì để nhận."}
		TurnOrderKinds.MISSION_LOYALTY:
			if mission.source != "cos_loyalty" \
					or mission.status != Mission.Status.ACTIVE \
					or not actor.has_flag(CosRecruitment.FLAG_LOYALTY_ACTIVE):
				return {"ok": false, "reason": "Nhiệm vụ kiểm tra lòng trung thành không còn hoạt động."}
		_:
			return {"ok": false, "reason": "Cách trả lời nhiệm vụ không hợp lệ."}
	return {"ok": true, "reason": ""}
