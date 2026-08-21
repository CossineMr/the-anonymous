class_name MatchDraftQueries
extends RefCounted

## Các phép đọc bản nháp của lượt. Không dựng Control và không thay đổi trạng
## thái, nên nhánh điện thoại/đặt hàng có thể sửa độc lập với MatchUI.


static func posts_queued(orders: Array) -> int:
	var count := 0
	for entry: Dictionary in orders:
		if entry.get("kind", "") == TurnOrderKinds.POST:
			count += 1
	return count


static func posts_left(orders: Array, limit: int) -> int:
	return maxi(limit - posts_queued(orders), 0)


static func pending_history_posts(orders: Array) -> Dictionary:
	var out := {}
	for entry: Dictionary in orders:
		if entry.get("kind", "") == TurnOrderKinds.POST \
				and entry.get("post", "") == BubbleRules.POST_LOG:
			var id: String = entry.get("history_id", "")
			if not id.is_empty():
				out[id] = true
	return out


## Những nhiệm vụ đã được xếp đăng lên BUBBLE trong bản nháp của lượt hiện tại.
## Dữ liệu nhiệm vụ chỉ được chốt ở Giai đoạn Thực thi, nên UI đọc bảng này để
## khoá nút ngay sau cú bấm xác nhận chia sẻ.
static func pending_mission_shares(orders: Array) -> Dictionary:
	var out := {}
	for entry: Dictionary in orders:
		if entry.get("kind", "") != TurnOrderKinds.POST:
			continue
		var mission_id: String = entry.get("mission_id", "")
		if not mission_id.is_empty():
			out[mission_id] = true
	return out


## Nhiệm vụ COS số 2 có hai nút đăng ở hai cửa sổ khác nhau nhưng cùng sinh một
## lệnh. Mọi UI phải đọc phép hỏi chung này để một nút được bấm thì nút còn lại
## tắt ngay trong cùng lượt.
static func cos_sabotage_post_queued(orders: Array) -> bool:
	for entry: Dictionary in orders:
		if entry.get("kind", "") == TurnOrderKinds.POST \
				and entry.get("cos_action", "") == TurnOrderKinds.COS_SABOTAGE_POST:
			return true
	return false


## Những thẻ đơn ca làm việc (quán ăn, fast food, quán nước, cà phê) đã xếp chia sẻ lên BUBBLE.
static func pending_staff_order_shares(orders: Array, scope: String = "") -> Dictionary:
	var out := {}
	for entry: Dictionary in orders:
		if entry.get("kind", "") != TurnOrderKinds.POST:
			continue
		var staff_order_id: String = entry.get("staff_order_id", "")
		if staff_order_id.is_empty():
			continue
		var entry_scope: String = entry.get("staff_order_scope", "")
		if scope.is_empty() or entry_scope == scope:
			out[staff_order_id] = true
	return out


## Những biên nhận giao hàng sai đã xếp đăng than phiền lên BUBBLE.
static func pending_receipt_shares(orders: Array) -> Dictionary:
	var out := {}
	for entry: Dictionary in orders:
		if entry.get("kind", "") != TurnOrderKinds.POST:
			continue
		var receipt_id: String = entry.get("receipt_id", "")
		if not receipt_id.is_empty():
			out[receipt_id] = true
	return out


## Kiểm tra xem sự kiện đặc biệt (lottery_stall, limited_reward...) đã được xếp đăng lên BUBBLE hoặc đã đăng chưa
static func is_special_event_shared(orders: Array, actor: Player, event_type: String, feed: Array = []) -> bool:
	if actor == null:
		return false
	# Kiểm tra trong các đơn nháp của lượt hiện tại
	for entry: Dictionary in orders:
		if entry.get("kind", "") == TurnOrderKinds.POST:
			var hid: String = entry.get("history_id", "")
			if hid.begins_with(event_type):
				return true
	# Kiểm tra trong cờ người chơi
	if actor.has_flag("shared:" + event_type) or actor.has_flag("shared_" + event_type):
		return true
	# Kiểm tra trong nhật ký đã ghi
	for item: Dictionary in actor.history:
		var eid: String = item.get("id", "")
		if eid.begins_with(event_type) and item.get("posted", false):
			return true
	# Kiểm tra trong feed BUBBLE toàn cục
	for post: Dictionary in feed:
		if post.get("author_id", "") == actor.id or (post.get("anonymous", false) and actor.authored.has(post.get("id", ""))):
			var ptext: String = post.get("text", "")
			if event_type == "lottery_stall" and ptext.contains("Quầy sổ số"):
				return true
			elif event_type == "limited_reward" and ptext.contains("Chương trình phần thưởng giới hạn"):
				return true
			elif event_type == "free_skill_course" and ptext.contains("Khóa học kỹ năng miễn phí"):
				return true
			elif event_type == "underground_trust_exchange" \
					and ptext.contains("Sàn Tín Nhiệm Ngầm"):
				return true
			elif event_type == "supply_station" and ptext.contains("Trạm Tiếp Tế"):
				return true
	return false


static func goods_cost(orders: Array, viewer: Player) -> int:
	var total := 0
	for entry: Dictionary in orders:
		if entry.get("kind", "") != TurnOrderKinds.BUY:
			continue
		var id: String = entry.get("id", "")
		total += Cos.price_seen(viewer, Cos.goods_key(id),
			int(PhoneData.goods(id).get("price", 0))) \
			* maxi(int(entry.get("qty", 1)), 1)
	return total


static func placed_lines(orders: Array) -> Array:
	var out: Array = []
	for entry: Dictionary in orders:
		if entry.get("kind", "") == TurnOrderKinds.BUY:
			out.append({"id": entry.get("id", ""),
				"qty": maxi(int(entry.get("qty", 1)), 1)})
	return out


static func pending_mail(orders: Array, viewer: Player = null) -> Dictionary:
	var waiting := {}
	for entry: Dictionary in orders:
		if entry.get("kind", "") == TurnOrderKinds.MAIL:
			waiting[entry.get("id", "")] = entry.get("act", "")
		elif entry.get("kind", "") == TurnOrderKinds.MISSION and viewer != null:
			var mission := Missions.find(viewer, entry.get("id", ""))
			if mission == null:
				continue
			var letter := Inbox.find(viewer, mission.source_id)
			if letter.is_empty():
				for mail_item: Dictionary in viewer.mail:
					if mail_item.get("mission", "") == mission.id:
						letter = mail_item
						break
			if letter.is_empty():
				continue
			match entry.get("act", ""):
				TurnOrderKinds.MISSION_ACCEPT:
					waiting[letter.get("id", "")] = Inbox.ACT_ACCEPT
				TurnOrderKinds.MISSION_ABANDON:
					waiting[letter.get("id", "")] = Inbox.ACT_DECLINE
				TurnOrderKinds.MISSION_CLAIM:
					waiting[letter.get("id", "")] = Inbox.ACT_CLAIM
				TurnOrderKinds.MISSION_LOYALTY:
					waiting[letter.get("id", "")] = TurnOrderKinds.MISSION_LOYALTY
		elif entry.get("kind", "") == TurnOrderKinds.DISLIKE \
				or entry.get("kind", "") == TurnOrderKinds.LIKE:
			waiting[entry.get("id", "")] = entry.get("kind", "")
	return waiting


static func pending_missions(orders: Array, viewer: Player) -> Dictionary:
	var waiting := {}
	for entry: Dictionary in orders:
		if entry.get("kind", "") == TurnOrderKinds.MISSION:
			waiting[entry.get("id", "")] = entry.get("act", "")
		elif entry.get("kind", "") == TurnOrderKinds.MAIL:
			var letter := Inbox.find(viewer, entry.get("id", ""))
			var mission_id: String = letter.get("mission", "")
			if mission_id.is_empty():
				continue
			match entry.get("act", ""):
				Inbox.ACT_ACCEPT:
					waiting[mission_id] = TurnOrderKinds.MISSION_ACCEPT
				Inbox.ACT_DECLINE:
					waiting[mission_id] = TurnOrderKinds.MISSION_ABANDON
				Inbox.ACT_CLAIM:
					waiting[mission_id] = TurnOrderKinds.MISSION_CLAIM
	return waiting
