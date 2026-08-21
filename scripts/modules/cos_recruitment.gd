class_name CosRecruitment
extends RefCounted

const SpecialEventPostsModule = preload("res://scripts/modules/special_event_posts.gd")
const UndergroundTrustExchangeModule = preload(
	"res://scripts/modules/underground_trust_exchange.gd"
)
const SupplyStationModule = preload("res://scripts/modules/supply_station.gd")

## Quản lý Quy trình tuyển dụng của COS cho người chơi Trắng,
## gồm:
##   1. Nhóm nhiệm vụ Tuyên truyền (Propaganda)
##   2. Nhóm nhiệm vụ Phá hoại thông tin (Information Sabotage)
##   3. Nhóm nhiệm vụ Thiết lập bẫy (Trap Setup)
##   4. Kiểm tra lòng trung thành (Loyalty Check)

const DATA_PATH := "res://data/cos_documents.json"
const PROPAGANDA_REWARD := 100
const PROPAGANDA_DURATION := 3

const SABOTAGE_REWARD := 150
const SABOTAGE_DURATION := 3

const TRAP_REWARD := 170
const TRAP_DURATION := 2

const LOYALTY_REPUTATION_COST := 30
const LOYALTY_REWARD := 200
const LOYALTY_MISSION_ID := "cos_mission_loyalty"
const LOYALTY_LETTER_ID := "cos_loyalty_check"

const FLAG_RECRUITING := "FLAG_COS_RECRUITING"
const FLAG_PROPAGANDA_ACTIVE := "FLAG_COS_PROPAGANDA_ACTIVE"
const FLAG_PROPAGANDA_DONE := "FLAG_COS_PROPAGANDA_DONE"
const FLAG_PROPAGANDA_REWARD_PENDING := "FLAG_COS_PROPAGANDA_REWARD_PENDING"

const FLAG_SABOTAGE_PENDING := "FLAG_COS_SABOTAGE_PENDING"
const FLAG_SABOTAGE_ACTIVE := "FLAG_COS_SABOTAGE_ACTIVE"
const FLAG_SABOTAGE_DONE := "FLAG_COS_SABOTAGE_DONE"
const FLAG_SABOTAGE_STEP_COORD := "FLAG_COS_SABOTAGE_STEP_COORD"
const FLAG_SABOTAGE_STEP_POST := "FLAG_COS_SABOTAGE_STEP_POST"
const FLAG_SABOTAGE_REWARD_PENDING := "FLAG_COS_SABOTAGE_REWARD_PENDING"

const FLAG_TRAP_PENDING := "FLAG_COS_TRAP_PENDING"
const FLAG_TRAP_ACTIVE := "FLAG_COS_TRAP_ACTIVE"
const FLAG_TRAP_PLACED := "FLAG_COS_TRAP_PLACED"
const FLAG_TRAP_REWARD_PENDING := "FLAG_COS_TRAP_REWARD_PENDING"
const FLAG_TRAP_DONE := "FLAG_COS_TRAP_DONE"
const FLAG_LOYALTY_PENDING := "FLAG_COS_LOYALTY_PENDING"
const FLAG_LOYALTY_ACTIVE := "FLAG_COS_LOYALTY_ACTIVE"
const FLAG_LOYALTY_DONE := "FLAG_COS_LOYALTY_DONE"
const FLAG_BLACK_CONVERSION_PENDING := "FLAG_COS_BLACK_CONVERSION_PENDING"

const TRAP_DELIVERY_ROUND_PREFIX := "cos_trap_delivery_round_"
const TRAP_REWARD_ROUND_PREFIX := "cos_trap_reward_round_"
const TRAP_ID_PREFIX := "cos_trap_id_"
const SABOTAGE_DELIVERY_ROUND_PREFIX := "cos_sabotage_delivery_round_"

static var _data: Dictionary = {}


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


# ==============================================================================
# 1. NHÓM NHIỆM VỤ TUYÊN TRUYỀN (PROPAGANDA)
# ==============================================================================

static func documents() -> Array:
	return data().get("documents", [])


static func find_document(campaign_id: String) -> Dictionary:
	for doc: Dictionary in documents():
		if doc.get("id", "") == campaign_id:
			return doc
	return {}


static func pick_propaganda_campaign(rng: RandomNumberGenerator) -> Dictionary:
	var docs := documents()
	if docs.is_empty():
		return {}
	var idx := rng.randi_range(0, docs.size() - 1)
	return docs[idx]


## Tìm toạ độ phù hợp trên bản đồ cho chiến dịch tuyên truyền.
static func find_target_coord(board: Board, campaign: Dictionary, rng: RandomNumberGenerator) -> Vector2i:
	if board == null:
		return Vector2i(0, 0)
	var keyword: String = campaign.get("target_keyword", "").to_lower()
	var target_area: String = campaign.get("target_area", "").to_lower()

	# 1. Tìm ô có tên hoặc building_id khớp keyword
	for y in board.size:
		for x in board.size:
			var at := Vector2i(x, y)
			var tile := board.tile_at(at)
			if tile != null:
				var dname := tile.display_name.to_lower()
				var b_id := tile.building_id().to_lower()
				var s_id := tile.scenery_id.to_lower()
				if (not keyword.is_empty() and (dname.contains(keyword) or b_id.contains(keyword) or s_id.contains(keyword))) \
						or (not target_area.is_empty() and dname.contains(target_area)):
					return at

	# 2. Nếu không tìm thấy ô khớp tuyệt đối, bốc một ô công trình hoặc ô hợp lệ trên bàn
	var candidates: Array[Vector2i] = []
	for y in board.size:
		for x in board.size:
			var at := Vector2i(x, y)
			var tile := board.tile_at(at)
			if tile != null and not tile.is_empty_place():
				candidates.append(at)
	if not candidates.is_empty():
		return candidates[rng.randi_range(0, candidates.size() - 1)]
	return Vector2i(rng.randi_range(0, board.size - 1), rng.randi_range(0, board.size - 1))


## Bắt đầu quy trình tuyển dụng cho người chơi Trắng:
## Gửi thư tài liệu mật kèm nhiệm vụ tuyên truyền lên Bảng nhiệm vụ.
static func start_propaganda_mission(actor: Player, board: Board, round_number: int,
		rng: RandomNumberGenerator, date_text: String, time_text: String) -> Dictionary:
	if actor == null:
		return {}
	var campaign := pick_propaganda_campaign(rng)
	if campaign.is_empty():
		return {}

	var target_coord := find_target_coord(board, campaign, rng)
	var campaign_id: String = campaign.get("id", "")
	var code: String = campaign.get("code", "")
	var campaign_title: String = campaign.get("campaign_title", "CHIẾN DỊCH TUYÊN TRUYỀN")
	var target_area: String = campaign.get("target_area", "Khu vực chỉ định")
	var document_text: String = campaign.get("document_text", "")
	var coord_str := Board.coord_label(target_coord)

	var letter_body := "Chúng tôi rất vui khi bạn đã lựa chọn liên lạc với chúng tôi. Tuy nhiên, trước khi có thể chính thức chào đón bạn, chúng tôi cần xác minh rằng bạn thực sự là người mà chúng tôi có thể tin tưởng. Hãy hoàn thành các yêu cầu chúng tôi gửi đến và chứng minh rằng bạn xứng đáng trở thành một phần của tổ chức.\n\n" \
		+ "────────────────────\n" \
		+ "%s\n" % campaign.get("header", "TÀI LIỆU MẬT") \
		+ "%s\n\n" % campaign_title \
		+ "Địa điểm thực hiện: %s %s\n\n" % [target_area, coord_str] \
		+ "%s" % document_text

	var letter := {
		"id": "cos_doc_%s" % campaign_id,
		"kind": Inbox.KIND_STORY,
		"from": "Tổ chức ẩn danh",
		"subject": "Tài liệu mật — %s" % code,
		"body": letter_body,
		"state": Inbox.STATE_ACCEPTED,
		"round": round_number,
		"date": date_text,
		"time": time_text,
		"read": false,
		"mission": "cos_mission_%s" % campaign_id,
		"reward": {},
		"flag": FLAG_PROPAGANDA_ACTIVE,
		"accept_label": "",
		"decline_label": "",
		"accept_text": "",
		"decline_text": "",
		"reply": "",
		"link": "",
		"link_opened": false,
		"link_checked": false,
		"link_hostile": false,
	}
	actor.receive_letter(letter)

	# Gắn dữ liệu chiến dịch vào cờ / metadata của người chơi
	actor.add_flag(FLAG_RECRUITING)
	actor.flags.append("cos_campaign_%s" % campaign_id)
	actor.flags.append("cos_target_%d_%d" % [target_coord.x, target_coord.y])

	# Tạo nhiệm vụ trên Bảng Nhiệm Vụ
	var mission_spec := {
		"id": "cos_mission_%s" % campaign_id,
		"title": "Tuyên truyền: %s" % campaign_title.trim_prefix("CHIẾN DỊCH: "),
		"description": "Đến %s %s và thực hiện hành động 'Phát tán thông tin' để gieo rắc tin đồn." % [target_area, coord_str],
		"source": "cos_propaganda",
		"source_id": campaign_id,
		"kind": Mission.KIND_COUNT,
		"event": "cos_spread",
		"target": 1,
		"duration": PROPAGANDA_DURATION,
		"reward": {"money": PROPAGANDA_REWARD},
		"penalty": {},
		"mandatory": false,
		"accepted": true,
	}
	var mission := Missions.create(actor, mission_spec, round_number)

	return {
		"campaign": campaign,
		"target_coord": target_coord,
		"mission": mission,
		"letter": letter,
	}


## Kiểm tra người chơi có đang trong quy trình tuyển dụng của COS không.
static func is_in_recruitment(actor: Player) -> bool:
	if actor == null:
		return false
	if actor.has_flag(FLAG_RECRUITING) or actor.has_flag(FLAG_PROPAGANDA_ACTIVE) \
			or actor.has_flag(FLAG_SABOTAGE_ACTIVE) or actor.has_flag(FLAG_TRAP_ACTIVE) \
			or actor.has_flag(FLAG_TRAP_REWARD_PENDING) \
			or actor.has_flag(FLAG_LOYALTY_PENDING) \
			or actor.has_flag(FLAG_LOYALTY_ACTIVE):
		return true
	for m: Mission in actor.missions:
		if m.source.begins_with("cos_") and m.status == Mission.Status.ACTIVE:
			return true
	return false


## Kiểm tra người chơi có đang có nhiệm vụ tuyên truyền tại toạ độ này không.
static func has_propaganda_at(actor: Player, at: Vector2i) -> bool:
	if actor == null:
		return false
	var flag_target := "cos_target_%d_%d" % [at.x, at.y]
	if not actor.has_flag(flag_target):
		return false
	for m: Mission in actor.missions:
		if m.source == "cos_propaganda" and m.status == Mission.Status.ACTIVE:
			return true
	return false


## Lấy nhiệm vụ tuyên truyền đang hoạt động của người chơi.
static func active_propaganda_mission(actor: Player) -> Mission:
	if actor == null:
		return null
	for m: Mission in actor.missions:
		if m.source == "cos_propaganda" and m.status == Mission.Status.ACTIVE:
			return m
	return null


## Thực hiện phát tán thông tin:
## Đặt thẻ sự kiện tin đồn lên ô và hoàn thành nhiệm vụ 1. Thưởng 100$ cùng thư
## nhiệm vụ 2 chỉ được mở/gửi khi lượt kế tiếp bắt đầu.
static func execute_spread(actor: Player, tile: Tile, round_number: int,
		_board: Board = null, _rng: RandomNumberGenerator = null,
		_date_text: String = "15/08", _time_text: String = "08:00") -> Dictionary:
	if actor == null or tile == null:
		return {"ok": false, "reason": "Không thể phát tán thông tin."}
	var mission := active_propaganda_mission(actor)
	if mission == null:
		return {"ok": false, "reason": "Bạn không có nhiệm vụ tuyên truyền nào tại đây."}

	var campaign_id := mission.source_id
	var campaign := find_document(campaign_id)
	if campaign.is_empty():
		return {"ok": false, "reason": "Không tìm thấy dữ liệu chiến dịch."}

	# Cấy sự kiện tin đồn vào ô
	var rumor_event := {
		"kind": "cos_rumor",
		"planter_id": actor.id,
		"campaign_id": campaign_id,
		"event_card": (campaign.get("event_card", {}) as Dictionary).duplicate(true),
		"planted_round": round_number,
		"place_name": tile.display_name,
	}
	tile.events.append(rumor_event)

	# Hoàn thành nhiệm vụ 1 nhưng không tự trả thưởng. FLOW và Bảng nhiệm vụ cùng
	# chuyển sang trạng thái chờ để người chơi tự nhận 100$.
	Missions.record(actor, "cos_spread", 1)
	Missions.settle(actor)
	actor.add_flag(FLAG_PROPAGANDA_REWARD_PENDING)
	queue_sabotage_delivery(actor, round_number + 1)
	mission.description = "Nhiệm vụ đã hoàn thành. Bạn có thể tự nhận 100$ từ lượt kế tiếp, cùng lúc thư nhiệm vụ 2 được gửi."
	mission.seen = false
	Inbox.sync(actor)

	# Gỡ cờ mục tiêu cũ
	var flag_target := "cos_target_%d_%d" % [tile.coord.x, tile.coord.y]
	actor.remove_flag(flag_target)
	actor.remove_flag(FLAG_PROPAGANDA_ACTIVE)
	actor.add_flag(FLAG_PROPAGANDA_DONE)

	return {
		"ok": true,
		"text": "Bạn đã phát tán thành công tài liệu mật tại %s. Từ lượt sau, bạn có thể tự nhận %d $ và sẽ nhận thư nhiệm vụ tiếp theo." % [tile.display_name, PROPAGANDA_REWARD],
		"reward_due": PROPAGANDA_REWARD,
		"campaign": campaign,
		"next_mission_due_round": round_number + 1,
	}


static func queue_sabotage_delivery(actor: Player, due_round: int) -> void:
	if actor == null:
		return
	_clear_flags_with_prefix(actor, SABOTAGE_DELIVERY_ROUND_PREFIX)
	actor.add_flag(FLAG_SABOTAGE_PENDING)
	actor.add_flag("%s%d" % [SABOTAGE_DELIVERY_ROUND_PREFIX, maxi(due_round, 1)])


static func sabotage_delivery_due(actor: Player, round_number: int) -> bool:
	return actor != null and actor.has_flag(FLAG_SABOTAGE_PENDING) \
		and _round_flag(actor, SABOTAGE_DELIVERY_ROUND_PREFIX) <= round_number


## Mở khóa 100$ của nhiệm vụ 1 đúng lượt thư nhiệm vụ 2 được giao. Không cộng
## tiền tự động; người chơi phải tự nhận trong FLOW hoặc Bảng nhiệm vụ.
static func unlock_propaganda_reward(actor: Player, round_number: int) -> Dictionary:
	if actor == null or not actor.has_flag(FLAG_PROPAGANDA_REWARD_PENDING) \
			or not sabotage_delivery_due(actor, round_number):
		return {}
	var mission: Mission = null
	for candidate: Mission in actor.missions:
		if candidate.source == "cos_propaganda" and candidate.status == Mission.Status.COMPLETED:
			mission = candidate
			break
	if mission == null:
		return {"ok": false, "reason": "Không tìm thấy nhiệm vụ tuyên truyền đang chờ mở thưởng."}
	actor.remove_flag(FLAG_PROPAGANDA_REWARD_PENDING)
	mission.description = "Nhiệm vụ đã hoàn thành. Khoản 100$ đã sẵn sàng; hãy tự nhấn Nhận thưởng trong FLOW hoặc Bảng nhiệm vụ."
	mission.seen = false
	Inbox.sync(actor)
	return {"ok": true, "reward": PROPAGANDA_REWARD}


# ==============================================================================
# 2. NHÓM NHIỆM VỤ PHÁ HOẠI THÔNG TIN (INFORMATION SABOTAGE)
# ==============================================================================

static func sabotage_campaigns() -> Array:
	var result: Array = []
	for raw: Dictionary in data().get("sabotage_campaigns", []):
		var campaign := raw.duplicate(true)
		var canonical := SpecialEventPostsModule.sabotage_template(campaign.get("id", ""))
		if not canonical.is_empty():
			campaign["template"] = canonical
		result.append(campaign)
	return result


static func find_sabotage_campaign(campaign_id: String) -> Dictionary:
	for camp: Dictionary in sabotage_campaigns():
		if camp.get("id", "") == campaign_id:
			return camp
	return {}


static func pick_sabotage_campaign(rng: RandomNumberGenerator) -> Dictionary:
	var camps := sabotage_campaigns()
	if camps.is_empty():
		return {}
	var idx := rng.randi_range(0, camps.size() - 1)
	return camps[idx]


## Gửi thư mật và giao Nhiệm vụ 2: Phá hoại thông tin lên Bảng nhiệm vụ.
static func start_sabotage_mission(actor: Player, round_number: int,
		rng: RandomNumberGenerator, date_text: String, time_text: String) -> Dictionary:
	if actor == null:
		return {}
	var campaign := pick_sabotage_campaign(rng)
	if campaign.is_empty():
		return {}

	var campaign_id: String = campaign.get("id", "")
	var code: String = campaign.get("code", "")
	var title: String = campaign.get("title", "Phá hoại thông tin")
	var template: String = campaign.get("template", "")

	var letter_body := "Chúc mừng bạn đã hoàn thành thử thách đầu tiên. Bây giờ là lúc chứng minh khả năng định hướng và can thiệp vào luồng thông tin trong thành phố của bạn.\n\n" \
		+ "────────────────────\n" \
		+ "NHIỆM VỤ 2: PHÁ HOẠI THÔNG TIN — %s\n" % code \
		+ "%s\n\n" % title \
		+ "Mục tiêu: Sử dụng nội dung thông tin được chuẩn bị sẵn, chọn một tọa độ trên bản đồ để gán vào bài viết, sau đó đăng bài lên BUBBLE dưới chế độ ẨN DANH.\n\n" \
		+ "Điều kiện chọn tọa độ:\n" \
		+ "• Phải là ô mà bạn ĐÃ TỪNG KHÁM PHÁ trước đó.\n" \
		+ "• Ô đó KHÔNG CHỨA bất kỳ sự kiện hay công trình nào.\n\n" \
		+ "Yêu cầu: Hãy bấm vào một ô đã khám phá (không có sự kiện hay công trình) trên bàn ô để gán tọa độ, sau đó mở BUBBLE và đăng bài ẩn danh.\n\n" \
		+ "Nội dung dự kiến:\n" \
		+ "%s" % template.replace("{coord}", "[TỌA ĐỘ BẠN CHỌN]")

	var letter := {
		"id": "cos_sabotage_%s" % campaign_id,
		"kind": Inbox.KIND_STORY,
		"from": "Tổ chức ẩn danh",
		"subject": "Nhiệm vụ 2: Phá hoại thông tin — %s" % code,
		"body": letter_body,
		"state": Inbox.STATE_ACCEPTED,
		"round": round_number,
		"date": date_text,
		"time": time_text,
		"read": false,
		"mission": "cos_mission_sabotage_%s" % campaign_id,
		"reward": {},
		"flag": FLAG_SABOTAGE_ACTIVE,
		"accept_label": "",
		"decline_label": "",
		"accept_text": "",
		"decline_text": "",
		"reply": "",
		"link": "",
		"link_opened": false,
		"link_checked": false,
		"link_hostile": false,
	}
	actor.receive_letter(letter)

	# Gắn cờ và metadata
	actor.add_flag(FLAG_RECRUITING)
	actor.remove_flag(FLAG_SABOTAGE_PENDING)
	_clear_flags_with_prefix(actor, SABOTAGE_DELIVERY_ROUND_PREFIX)
	actor.add_flag(FLAG_SABOTAGE_ACTIVE)
	actor.add_flag(FLAG_SABOTAGE_STEP_COORD)
	actor.flags.append("cos_sabotage_id_%s" % campaign_id)

	# Tạo nhiệm vụ trên Bảng Nhiệm Vụ
	var mission_spec := {
		"id": "cos_mission_sabotage_%s" % campaign_id,
		"title": "Phá hoại thông tin: %s" % title,
		"description": "Hãy chọn một tọa độ trên bàn ô (điều kiện: ô đã khám phá và không chứa sự kiện hay công trình).",
		"source": "cos_sabotage",
		"source_id": campaign_id,
		"kind": Mission.KIND_COUNT,
		"event": "cos_sabotage_post",
		"target": 1,
		"duration": SABOTAGE_DURATION,
		"reward": {"money": SABOTAGE_REWARD},
		"penalty": {},
		"mandatory": false,
		"accepted": true,
	}
	var mission := Missions.create(actor, mission_spec, round_number)

	return {
		"campaign": campaign,
		"mission": mission,
		"letter": letter,
	}


## Lấy nhiệm vụ phá hoại thông tin đang hoạt động của người chơi.
static func active_sabotage_mission(actor: Player) -> Mission:
	if actor == null:
		return null
	for m: Mission in actor.missions:
		if m.source == "cos_sabotage" and m.status == Mission.Status.ACTIVE:
			return m
	return null


## Lấy toạ độ đã chọn cho nhiệm vụ phá hoại thông tin (nếu có).
static func selected_sabotage_coord(actor: Player) -> Variant:
	if actor == null:
		return null
	for f: String in actor.flags:
		if f.begins_with("cos_sabotage_coord_"):
			var parts := f.trim_prefix("cos_sabotage_coord_").split("_")
			if parts.size() == 2:
				return Vector2i(int(parts[0]), int(parts[1]))
	return null


## Kiểm tra ô có hợp lệ cho nhiệm vụ phá hoại thông tin không:
## Ô hợp lệ BẮT BUỘC phải thoả mãn ĐỒNG THỜI:
## 1. ĐÃ ĐƯỢC NGƯỜI CHƠI KHÁM PHÁ TRƯỚC ĐÓ (actor.has_discovered(coord))
## 2. TRƯỚC ĐÓ KHÔNG CHỨA SỰ KIỆN VÀ CÔNG TRÌNH:
##    - Không phải công trình (is_building)
##    - Không có sự kiện thực sự đang tồn tại trên ô (events)
##    - Không phải một trong các ô sự kiện đặc biệt cố định của ván
##
## `road_event_configs` chỉ là cấu hình xác suất cho một biến cố có thể xảy ra,
## không phải sự kiện đang tồn tại. `states` cũng là dữ liệu môi trường ẩn. Hai
## trường này được gieo dày trên bàn và người chơi không thể nhận biết, nên không
## được dùng để vô hiệu hóa một ô đường phố bình thường.
##
## Lưu ý: Thông báo lỗi KHÔNG được tiết lộ ô chứa gì, chỉ thông báo ô được chọn không hợp lệ.
static func validate_sabotage_tile(actor: Player, board: Board, coord: Vector2i) -> Dictionary:
	var coord_label := Board.coord_label(coord)
	if board == null or not board.in_bounds(coord):
		return {
			"ok": false,
			"reason": "Tọa độ %s không hợp lệ. Hãy chọn lại một tọa độ khác trên bàn ô!" % coord_label
		}
	var tile := board.tile_at(coord)
	if tile == null:
		return {
			"ok": false,
			"reason": "Tọa độ %s không hợp lệ. Hãy chọn lại một tọa độ khác trên bàn ô!" % coord_label
		}

	# Điều kiện 1: Bắt buộc ô phải ĐÃ ĐƯỢC NGƯỜI CHƠI KHÁM PHÁ TRƯỚC ĐÓ
	if actor == null or not actor.has_discovered(coord):
		return {
			"ok": false,
			"reason": "Tọa độ %s không hợp lệ. Hãy chọn lại một tọa độ khác trên bàn ô!" % coord_label
		}

	# Điều kiện 2: Ô trước đó KHÔNG CHỨA SỰ KIỆN VÀ CÔNG TRÌNH
	if tile.is_building() or not tile.events.is_empty() \
			or LotteryStall.is_lottery_tile(tile) or LimitedReward.is_limited_reward_tile(tile) \
			or FreeSkillCourse.is_course_tile(tile) \
			or UndergroundTrustExchangeModule.is_exchange_tile(tile) \
			or SupplyStationModule.is_station_tile(tile):
		return {
			"ok": false,
			"reason": "Tọa độ %s không hợp lệ. Hãy chọn lại một tọa độ khác trên bàn ô!" % coord_label
		}

	return {"ok": true, "reason": ""}


## Người chơi chọn tọa độ trên bàn ô cho nhiệm vụ phá hoại thông tin.
## Kiểm tra tọa độ đã khám phá và không chứa sự kiện; nếu hợp lệ, chuyển sang Đăng bài Bubble.
static func select_sabotage_coord(actor: Player, board: Board, coord: Vector2i) -> Dictionary:
	if actor == null:
		return {"ok": false, "reason": "Không có người chơi."}
	var mission := active_sabotage_mission(actor)
	if mission == null:
		return {"ok": false, "reason": "Bạn không có nhiệm vụ phá hoại thông tin nào đang thực hiện."}

	var val_res := validate_sabotage_tile(actor, board, coord)
	if not val_res.get("ok", false):
		return val_res

	# Xoá toạ độ cũ nếu có
	for f: String in actor.flags.duplicate():
		if f.begins_with("cos_sabotage_coord_"):
			actor.flags.erase(f)

	actor.flags.append("cos_sabotage_coord_%d_%d" % [coord.x, coord.y])
	actor.remove_flag(FLAG_SABOTAGE_STEP_COORD)
	actor.add_flag(FLAG_SABOTAGE_STEP_POST)

	var coord_label := Board.coord_label(coord)
	mission.description = "Hãy đăng bài đăng này lên Bubble với chế độ ẩn danh (tọa độ: %s)." % coord_label

	return {
		"ok": true,
		"coord": coord,
		"coord_label": coord_label,
		"text": "Đã chọn tọa độ %s. Hãy đăng bài đăng này lên Bubble với chế độ ẩn danh." % coord_label,
	}


## Lấy nội dung hoàn chỉnh của bài đăng phá hoại thông tin.
static func get_sabotage_post_text(actor: Player, board: Board) -> String:
	if actor == null:
		return ""
	var mission := active_sabotage_mission(actor)
	if mission == null:
		return ""
	var campaign := find_sabotage_campaign(mission.source_id)
	if campaign.is_empty():
		return ""
	var coord_var: Variant = selected_sabotage_coord(actor)
	if coord_var == null:
		return ""
	var coord: Vector2i = coord_var
	var coord_str := Board.coord_label(coord)
	if board != null:
		var tile := board.tile_at(coord)
		if tile != null and not tile.is_empty_place():
			coord_str += " (%s)" % tile.display_name
	var template: String = campaign.get("template", "")
	return template.replace("{coord}", coord_str)


## Đăng bài phá hoại thông tin ẩn danh lên Bubble:
## - Đưa bài vào feed với author = "Người ẩn danh", anonymous = true, fake = true, gắn toạ độ đã chọn.
## - Hoàn thành nhiệm vụ 2, hẹn mở thưởng 150$ ở lượt giao nhiệm vụ 3 và gắn cờ FLAG_COS_SABOTAGE_DONE.
static func execute_sabotage_publish(actor: Player, board: Board, world: WorldState,
		feed: Array, post_serial: int, posted_time: String,
		completion_round: int = -1) -> Dictionary:
	if actor == null:
		return {"ok": false, "reason": "Không có người chơi."}
	var mission := active_sabotage_mission(actor)
	if mission == null:
		return {"ok": false, "reason": "Bạn không có nhiệm vụ phá hoại thông tin nào đang thực hiện."}
	var coord_var: Variant = selected_sabotage_coord(actor)
	if coord_var == null:
		return {"ok": false, "reason": "Bạn chưa chọn tọa độ cho bài đăng."}

	var post_text := get_sabotage_post_text(actor, board)
	if post_text.is_empty():
		return {"ok": false, "reason": "Không tạo được nội dung bài đăng."}

	var coord: Vector2i = coord_var
	var tile := board.tile_at(coord) if board != null else null
	var place_name := ""
	if tile != null and not tile.is_empty_place():
		place_name = tile.display_name

	var post := {
		"id": "bot%d" % post_serial,
		"author": BubbleRules.ANONYMOUS_NAME,
		"author_id": "",
		"anonymous": true,
		"fake": true,
		"dislikes": [],
		"likes": [],
		"credibility": actor.reputation,
		"date": world.date_text() if world != null else "",
		"time": posted_time,
		"coord": coord,
		"place": place_name,
		"text": post_text,
	}

	actor.authored[post["id"]] = true
	actor.mark_bubble_post_seen(post["id"])
	feed.push_front(post)
	if feed.size() > BubbleRules.FEED_LIMIT:
		feed.resize(BubbleRules.FEED_LIMIT)

	actor.remember({
		"date": post["date"],
		"time": post["time"],
		"coord": post["coord"],
		"kind": BubbleRules.LOG_POST,
		"text": "Đăng lên BUBBLE ẩn danh (Nhiệm vụ COS): %s" % post["text"],
	})

	# Hoàn thành nhiệm vụ ở lượt hiện tại. Khoản 150$ được chốt cùng lúc nhiệm vụ
	# 3 được giao ở đầu lượt kế tiếp, không trao ngay tại đây.
	Missions.record(actor, "cos_sabotage_post", 1)
	Missions.settle(actor)
	actor.add_flag(FLAG_SABOTAGE_REWARD_PENDING)
	Inbox.sync(actor)

	# Cập nhật cờ tiến trình
	actor.remove_flag(FLAG_SABOTAGE_ACTIVE)
	actor.remove_flag(FLAG_SABOTAGE_STEP_COORD)
	actor.remove_flag(FLAG_SABOTAGE_STEP_POST)
	actor.add_flag(FLAG_SABOTAGE_DONE)

	# Nhiệm vụ 3 không đến ngay trong lượt đăng bài. Đánh dấu để GameState giao
	# thư khi lượt kế tiếp thực sự mở ra.
	var finished_round := completion_round
	if finished_round < 1:
		finished_round = Game.round_number if Game != null else maxi(mission.accepted_turn, 1)
	queue_trap_delivery(actor, finished_round + 1)

	return {
		"ok": true,
		"text": "Bạn đã đăng bài phá hoại thông tin ẩn danh lên BUBBLE thành công. Bạn có thể tự nhận %d $ từ lượt sau; nhiệm vụ tiếp theo cũng sẽ được gửi vào lượt đó." % SABOTAGE_REWARD,
		"reward_due": SABOTAGE_REWARD,
		"post": post,
	}


## Bản đồng bộ của cú đăng nhiệm vụ 2. Tọa độ nằm ngay trong lệnh đã được chủ
## phòng duyệt, nên các máy không phụ thuộc vào việc người chơi đã bấm chọn ô chỉ
## trên UI cục bộ hay chưa.
static func execute_sabotage_publish_at(actor: Player, board: Board, world: WorldState,
		feed: Array, coord: Vector2i, post_serial: int, posted_time: String,
		completion_round: int = -1) -> Dictionary:
	var selected := select_sabotage_coord(actor, board, coord)
	if not selected.get("ok", false):
		return selected
	return execute_sabotage_publish(actor, board, world, feed, post_serial, posted_time,
		completion_round)


## Mở khóa thưởng nhiệm vụ 2 đúng đầu lượt mà nhiệm vụ 3 đến. Hàm chỉ bỏ khóa;
## người chơi vẫn phải tự nhấn nhận 150$ trong FLOW hoặc Bảng nhiệm vụ.
static func unlock_sabotage_reward(actor: Player, round_number: int) -> Dictionary:
	if actor == null or not actor.has_flag(FLAG_SABOTAGE_REWARD_PENDING) \
			or not trap_delivery_due(actor, round_number):
		return {}
	var mission: Mission = null
	for candidate: Mission in actor.missions:
		if candidate.source == "cos_sabotage" and candidate.status == Mission.Status.COMPLETED:
			mission = candidate
			break
	if mission == null:
		return {"ok": false, "reason": "Không tìm thấy nhiệm vụ phá hoại thông tin đang chờ mở thưởng."}
	actor.remove_flag(FLAG_SABOTAGE_REWARD_PENDING)
	mission.description = "Nhiệm vụ đã hoàn thành. Khoản 150$ đã sẵn sàng; hãy tự nhấn Nhận thưởng trong FLOW hoặc Bảng nhiệm vụ."
	mission.seen = false
	Inbox.sync(actor)
	return {
		"ok": true,
		"reward": SABOTAGE_REWARD,
		"text": "Khoản %d $ thưởng nhiệm vụ Phá hoại thông tin đã sẵn sàng để bạn tự nhận." % SABOTAGE_REWARD,
	}


# ==============================================================================
# 3. NHÓM NHIỆM VỤ THIẾT LẬP BẪY (TRAP SETUP)
# ==============================================================================

static func trap_campaigns() -> Array:
	return data().get("trap_campaigns", [])


static func find_trap_campaign(trap_id: String) -> Dictionary:
	for trap: Dictionary in trap_campaigns():
		if trap.get("id", "") == trap_id:
			return trap
	return {}


## Bốc không lặp trong một chu kỳ dùng chung của ván. `drawn_ids` thuộc
## GameState; hết năm loại thì xóa ngay để lần kế tiếp mở chu kỳ mới.
static func draw_trap_campaign(rng: RandomNumberGenerator, drawn_ids: Array) -> Dictionary:
	var traps := trap_campaigns()
	if traps.is_empty():
		return {}
	var available: Array = []
	for trap: Dictionary in traps:
		if not drawn_ids.has(trap.get("id", "")):
			available.append(trap)
	if available.is_empty():
		drawn_ids.clear()
		available = traps.duplicate()
	var gen := rng
	if gen == null:
		gen = RandomNumberGenerator.new()
		gen.randomize()
	var picked: Dictionary = available[gen.randi_range(0, available.size() - 1)]
	var picked_id: String = picked.get("id", "")
	if not picked_id.is_empty() and not drawn_ids.has(picked_id):
		drawn_ids.append(picked_id)
	if drawn_ids.size() >= traps.size():
		drawn_ids.clear()
	return picked


static func queue_trap_delivery(actor: Player, due_round: int) -> void:
	if actor == null:
		return
	_clear_flags_with_prefix(actor, TRAP_DELIVERY_ROUND_PREFIX)
	actor.add_flag(FLAG_TRAP_PENDING)
	actor.add_flag("%s%d" % [TRAP_DELIVERY_ROUND_PREFIX, maxi(due_round, 1)])


static func trap_delivery_due(actor: Player, round_number: int) -> bool:
	return actor != null and actor.has_flag(FLAG_TRAP_PENDING) \
		and _round_flag(actor, TRAP_DELIVERY_ROUND_PREFIX) <= round_number


static func start_trap_mission(actor: Player, round_number: int,
		rng: RandomNumberGenerator, date_text: String, time_text: String,
		drawn_ids: Array) -> Dictionary:
	if actor == null:
		return {}
	var coord_var: Variant = selected_sabotage_coord(actor)
	if coord_var == null:
		return {}
	var trap := draw_trap_campaign(rng, drawn_ids)
	if trap.is_empty():
		return {}

	var coord: Vector2i = coord_var
	var coord_text := Board.coord_label(coord)
	var trap_id: String = trap.get("id", "")
	var code: String = trap.get("code", "")
	var title: String = trap.get("title", "Thiết lập bẫy")
	var letter_body := "Bạn đã chứng minh rằng mình có thể can thiệp vào luồng thông tin. Bây giờ hãy biến thông tin đó thành một mối nguy thực sự.\n\n" \
		+ "────────────────────\n" \
		+ "NHIỆM VỤ 3: THIẾT LẬP BẪY — %s\n" % code \
		+ "%s\n\n" % title \
		+ "%s\n\n" % trap.get("mission_text", "") \
		+ "Tọa độ bắt buộc: %s\n" % coord_text \
		+ "Thời hạn: 2 lượt, tính cả lượt nhận thư.\n" \
		+ "Phần thưởng 170$ có thể tự nhận trong FLOW hoặc Bảng nhiệm vụ từ lượt kế tiếp sau khi bạn đặt bẫy thành công."

	var mission_spec := {
		"id": "cos_mission_trap_%s" % trap_id,
		"title": "Thiết lập bẫy: %s" % title,
		"description": "Đến đúng ô %s và thực hiện hành động 'Thiết lập bẫy'. Phần thưởng 170$ có thể tự nhận từ lượt sau khi đặt thành công." % coord_text,
		"source": "cos_trap",
		"source_id": trap_id,
		"kind": Mission.KIND_COUNT,
		"event": "cos_trap_place",
		"target": 1,
		"duration": TRAP_DURATION,
		"reward": {"money": TRAP_REWARD},
		"penalty": {},
		"mandatory": false,
		"accepted": true,
	}
	var mission := Missions.create(actor, mission_spec, round_number)
	if mission == null:
		return {}

	var letter := {
		"id": "cos_trap_%s" % trap_id,
		"kind": Inbox.KIND_STORY,
		"from": "Tổ chức ẩn danh",
		"subject": "Nhiệm vụ 3: Thiết lập bẫy — %s" % code,
		"body": letter_body,
		"state": Inbox.STATE_ACCEPTED,
		"round": round_number,
		"date": date_text,
		"time": time_text,
		"read": false,
		# Liên kết thật với nhiệm vụ để FLOW và Bảng nhiệm vụ luôn cùng trạng thái.
		"mission": mission.id,
		"reward": {},
		"flag": FLAG_TRAP_ACTIVE,
		"accept_label": "",
		"decline_label": "",
		"accept_text": "",
		"decline_text": "",
		"reply": "",
		"link": "",
		"link_opened": false,
		"link_checked": false,
		"link_hostile": false,
	}
	actor.receive_letter(letter)
	actor.add_flag(FLAG_RECRUITING)
	actor.add_flag(FLAG_TRAP_ACTIVE)
	actor.remove_flag(FLAG_TRAP_PENDING)
	_clear_flags_with_prefix(actor, TRAP_DELIVERY_ROUND_PREFIX)
	_clear_flags_with_prefix(actor, TRAP_ID_PREFIX)
	actor.add_flag("%s%s" % [TRAP_ID_PREFIX, trap_id])

	return {"trap": trap, "target_coord": coord, "mission": mission, "letter": letter}


static func active_trap_mission(actor: Player) -> Mission:
	if actor == null:
		return null
	for mission: Mission in actor.missions:
		if mission.source == "cos_trap" and mission.status == Mission.Status.ACTIVE:
			return mission
	return null


static func assigned_trap(actor: Player) -> Dictionary:
	var mission := active_trap_mission(actor)
	if mission != null:
		return find_trap_campaign(mission.source_id)
	if actor != null:
		for flag: String in actor.flags:
			if flag.begins_with(TRAP_ID_PREFIX):
				return find_trap_campaign(flag.trim_prefix(TRAP_ID_PREFIX))
	return {}


static func can_place_trap(actor: Player, coord: Vector2i) -> bool:
	if actor == null or actor.has_flag(FLAG_TRAP_REWARD_PENDING):
		return false
	var mission := active_trap_mission(actor)
	var target: Variant = selected_sabotage_coord(actor)
	return mission != null and target is Vector2i and target == coord


static func execute_place_trap(actor: Player, tile: Tile, round_number: int) -> Dictionary:
	if actor == null or tile == null:
		return {"ok": false, "reason": "Không thể thiết lập bẫy tại đây."}
	if not can_place_trap(actor, tile.coord):
		return {"ok": false, "reason": "Bạn phải đến đúng tọa độ được giao để thiết lập bẫy."}
	var mission := active_trap_mission(actor)
	var trap := find_trap_campaign(mission.source_id)
	if trap.is_empty():
		return {"ok": false, "reason": "Không tìm thấy dữ liệu loại bẫy được giao."}

	tile.events.append({
		"kind": "cos_trap",
		"trap_id": trap.get("id", ""),
		"planter_id": actor.id,
		"event_card": (trap.get("event_card", {}) as Dictionary).duplicate(true),
		"effects": (trap.get("effects", []) as Array).duplicate(true),
		"stop_travel": true,
		"planted_round": round_number,
		"place_name": tile.display_name,
	})

	actor.remove_flag(FLAG_TRAP_ACTIVE)
	actor.add_flag(FLAG_TRAP_PLACED)
	actor.add_flag(FLAG_TRAP_REWARD_PENDING)
	_clear_flags_with_prefix(actor, TRAP_REWARD_ROUND_PREFIX)
	actor.add_flag("%s%d" % [TRAP_REWARD_ROUND_PREFIX, round_number + 1])
	Missions.record(actor, "cos_trap_place", 1)
	Missions.settle(actor)
	# Nhiệm vụ đã hoàn thành, nhưng cờ chờ phía trên khóa mọi đường nhận thưởng
	# cho tới khi lượt kế tiếp mở ra.
	mission.description = "Bẫy đã được thiết lập tại %s. Bạn có thể tự nhận 170$ từ lượt kế tiếp." % Board.coord_label(tile.coord)
	mission.seen = false
	Inbox.sync(actor)

	return {
		"ok": true,
		"text": "Bạn đã thiết lập %s tại %s. Bạn có thể tự nhận %d $ trong FLOW hoặc Bảng nhiệm vụ từ lượt kế tiếp." % [trap.get("title", "bẫy"), Board.coord_label(tile.coord), TRAP_REWARD],
		"trap": trap,
		"coord": tile.coord,
		"reward_due_round": round_number + 1,
	}


static func trap_reward_due(actor: Player, round_number: int) -> bool:
	return actor != null and actor.has_flag(FLAG_TRAP_REWARD_PENDING) \
		and _round_flag(actor, TRAP_REWARD_ROUND_PREFIX) <= round_number


static func unlock_trap_reward(actor: Player, round_number: int) -> Dictionary:
	if not trap_reward_due(actor, round_number):
		return {}
	var mission: Mission = null
	for candidate: Mission in actor.missions:
		if candidate.source == "cos_trap" and candidate.status == Mission.Status.COMPLETED:
			mission = candidate
			break
	if mission == null:
		return {"ok": false, "reason": "Không tìm thấy nhiệm vụ đặt bẫy đang chờ mở thưởng."}
	mission.description = "Bẫy đã được thiết lập. Khoản 170$ đã sẵn sàng; hãy tự nhấn Nhận thưởng trong FLOW hoặc Bảng nhiệm vụ."
	mission.seen = false

	actor.remove_flag(FLAG_TRAP_REWARD_PENDING)
	actor.remove_flag(FLAG_TRAP_PLACED)
	actor.add_flag(FLAG_TRAP_DONE)
	actor.add_flag(FLAG_LOYALTY_PENDING)
	_clear_flags_with_prefix(actor, TRAP_REWARD_ROUND_PREFIX)
	Inbox.sync(actor)
	return {
		"ok": true,
		"reward": TRAP_REWARD,
		"text": "Tổ chức đã xác nhận nhiệm vụ Thiết lập bẫy. Khoản %d $ đã sẵn sàng; hãy tự nhấn Nhận thưởng trong FLOW hoặc Bảng nhiệm vụ." % TRAP_REWARD,
	}


# ==============================================================================
# 4. KIỂM TRA LÒNG TRUNG THÀNH (LOYALTY CHECK)
# ==============================================================================

## Nhiệm vụ cuối chỉ tới sau khi người chơi đã tự nhận khoản 170$ của nhiệm vụ
## bẫy. Hàm có chốt bằng cờ và id cố định để một cú nhận thưởng từ FLOW hay từ
## Bảng nhiệm vụ cũng chỉ có thể giao đúng một thư.
static func start_loyalty_mission(actor: Player, round_number: int,
		date_text: String, time_text: String) -> Dictionary:
	if actor == null or not actor.has_flag(FLAG_LOYALTY_PENDING):
		return {}
	var trap_claimed := false
	for candidate: Mission in actor.missions:
		if candidate.source == "cos_trap" and candidate.status == Mission.Status.CLAIMED:
			trap_claimed = true
			break
	if not trap_claimed:
		return {}
	var existing := Missions.find(actor, LOYALTY_MISSION_ID)
	if existing != null:
		actor.remove_flag(FLAG_LOYALTY_PENDING)
		return {"mission": existing, "letter": Inbox.find(actor, LOYALTY_LETTER_ID)}

	var letter_body := "Bạn đã hoàn thành những yêu cầu trước và tiến đến bước cuối cùng của quy trình tuyển dụng.\n\n" \
		+ "────────────────────\n" \
		+ "NHIỆM VỤ 4: KIỂM TRA LÒNG TRUNG THÀNH\n\n" \
		+ "Để chứng minh lòng trung thành và chính thức gia nhập tổ chức, bạn phải trao cho tổ chức 30 điểm Uy tín công dân.\n\n" \
		+ "Nếu bạn có dưới 30 điểm, toàn bộ số Uy tín công dân hiện có sẽ được trao. Sau khi hoàn thành, bạn nhận 200$ và quy trình tuyển dụng kết thúc. Sang lượt tiếp theo, bạn sẽ chính thức trở thành Đen."
	var mission_spec := {
		"id": LOYALTY_MISSION_ID,
		"title": "Kiểm tra lòng trung thành",
		"description": "Trao 30 điểm Uy tín công dân cho tổ chức; nếu đang có dưới 30 điểm, bạn phải trao toàn bộ số điểm hiện có. Phần thưởng: 200$. Sau khi hoàn thành, bạn sẽ chuyển thành Đen ở lượt tiếp theo.",
		"source": "cos_loyalty",
		"source_id": LOYALTY_LETTER_ID,
		"kind": Mission.KIND_ACTION,
		"event": "cos_loyalty_transfer",
		"target": 1,
		"duration": 0,
		"reward": {"money": LOYALTY_REWARD},
		"penalty": {},
		"mandatory": true,
		"accepted": true,
	}
	var mission := Missions.create(actor, mission_spec, round_number)
	if mission == null:
		return {}
	var letter := {
		"id": LOYALTY_LETTER_ID,
		"kind": Inbox.KIND_STORY,
		"from": "Tổ chức ẩn danh",
		"subject": "Nhiệm vụ 4: Kiểm tra lòng trung thành",
		"body": letter_body,
		"state": Inbox.STATE_ACCEPTED,
		"round": round_number,
		"date": date_text,
		"time": time_text,
		"read": false,
		"mission": mission.id,
		"reward": {},
		"flag": FLAG_LOYALTY_ACTIVE,
		"accept_label": "",
		"decline_label": "",
		"accept_text": "",
		"decline_text": "",
		"reply": "",
		"link": "",
		"link_opened": false,
		"link_checked": false,
		"link_hostile": false,
	}
	actor.receive_letter(letter)
	actor.remove_flag(FLAG_LOYALTY_PENDING)
	actor.add_flag(FLAG_RECRUITING)
	actor.add_flag(FLAG_LOYALTY_ACTIVE)
	return {"mission": mission, "letter": letter}


static func active_loyalty_mission(actor: Player) -> Mission:
	if actor == null:
		return null
	var mission := Missions.find(actor, LOYALTY_MISSION_ID)
	if mission != null and mission.source == "cos_loyalty" \
			and mission.status == Mission.Status.ACTIVE:
		return mission
	return null


static func loyalty_reputation_due(actor: Player) -> int:
	if actor == null:
		return 0
	return mini(maxi(actor.reputation, 0), LOYALTY_REPUTATION_COST)


## Trao Uy tín, hoàn thành nhiệm vụ và trả 200$ trong cùng một thao tác đồng bộ.
## Việc chuyển Đen được đánh dấu riêng để Game thực hiện khi lượt kế tiếp mở ra,
## đúng luật tổng quát của quy trình tuyển dụng trong COS.txt.
static func execute_loyalty_check(actor: Player) -> Dictionary:
	var mission := active_loyalty_mission(actor)
	if mission == null or not actor.has_flag(FLAG_LOYALTY_ACTIVE):
		return {"ok": false, "reason": "Nhiệm vụ kiểm tra lòng trung thành không còn hoạt động."}
	var transferred := loyalty_reputation_due(actor)
	actor.change_reputation(-transferred)
	Missions.record(actor, "cos_loyalty_transfer", 1)
	var paid := Missions.claim(actor, mission.id)
	if not paid.get("ok", false):
		# Nhánh này chỉ là hàng rào dữ liệu; trả lại Uy tín nếu nhiệm vụ không thể
		# chốt để một trạng thái lỗi không làm người chơi mất tài nguyên.
		actor.change_reputation(transferred)
		return {"ok": false, "reason": paid.get("reason", "Không thể hoàn thành nhiệm vụ.")}

	mission.description = "Bạn đã trao %d điểm Uy tín công dân và nhận 200$. Quy trình tuyển dụng đã hoàn tất; sang lượt tiếp theo bạn sẽ chính thức trở thành Đen." % transferred
	mission.seen = false
	actor.remove_flag(FLAG_LOYALTY_ACTIVE)
	actor.remove_flag(FLAG_RECRUITING)
	actor.add_flag(FLAG_LOYALTY_DONE)
	actor.add_flag(FLAG_BLACK_CONVERSION_PENDING)
	Inbox.sync(actor)
	return {
		"ok": true,
		"transferred": transferred,
		"reward": LOYALTY_REWARD,
		"text": "Bạn đã trao %d điểm Uy tín công dân, nhận %d$ và hoàn tất quy trình tuyển dụng. Sang lượt tiếp theo, bạn sẽ chính thức trở thành Đen." % [transferred, LOYALTY_REWARD],
	}


static func promotion_due(actor: Player) -> bool:
	return actor != null and actor.has_flag(FLAG_BLACK_CONVERSION_PENDING) \
		and actor.has_flag(FLAG_LOYALTY_DONE)


static func finish_promotion(actor: Player) -> void:
	if actor == null:
		return
	actor.remove_flag(FLAG_BLACK_CONVERSION_PENDING)
	actor.remove_flag(FLAG_RECRUITING)
	actor.remove_flag(FLAG_LOYALTY_ACTIVE)


static func _clear_flags_with_prefix(actor: Player, prefix: String) -> void:
	if actor == null:
		return
	for index in range(actor.flags.size() - 1, -1, -1):
		if String(actor.flags[index]).begins_with(prefix):
			actor.flags.remove_at(index)


static func _round_flag(actor: Player, prefix: String) -> int:
	if actor == null:
		return 0
	for flag: String in actor.flags:
		if flag.begins_with(prefix):
			return int(flag.trim_prefix(prefix))
	return 0
