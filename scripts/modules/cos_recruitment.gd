class_name CosRecruitment
extends RefCounted

## Quản lý Quy trình tuyển dụng của COS cho người chơi Trắng,
## khởi đầu bằng Nhóm nhiệm vụ Tuyên truyền.

const DATA_PATH := "res://data/cos_documents.json"
const PROPAGANDA_REWARD := 100
const PROPAGANDA_DURATION := 3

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
		"state": Inbox.STATE_CLAIMED,
		"round": round_number,
		"date": date_text,
		"time": time_text,
		"read": false,
		"mission": "",
		"reward": {},
		"flag": "FLAG_COS_PROPAGANDA_ACTIVE",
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
	if actor.has_flag("FLAG_COS_RECRUITING"):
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
## Đặt thẻ sự kiện tin đồn lên ô, hoàn thành nhiệm vụ và thưởng 100$.
static func execute_spread(actor: Player, tile: Tile, round_number: int) -> Dictionary:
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

	# Hoàn thành nhiệm vụ & nhận thưởng
	Missions.record(actor, "cos_spread", 1)
	Missions.settle(actor)
	actor.earn(PROPAGANDA_REWARD)

	# Gỡ cờ mục tiêu cũ
	var flag_target := "cos_target_%d_%d" % [tile.coord.x, tile.coord.y]
	actor.remove_flag(flag_target)
	actor.add_flag("FLAG_COS_PROPAGANDA_DONE")

	return {
		"ok": true,
		"text": "Bạn đã phát tán thành công tài liệu mật tại %s và nhận được %d $." % [tile.display_name, PROPAGANDA_REWARD],
		"reward": PROPAGANDA_REWARD,
		"campaign": campaign,
	}
