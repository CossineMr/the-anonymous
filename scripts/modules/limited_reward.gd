class_name LimitedReward
extends RefCounted

## Quản lý sự kiện và cơ chế "Chương trình phần thưởng giới hạn":
## - Là một Ô sự kiện đặc biệt trên bàn cờ.
## - Khi dừng chân tại ô, người chơi có 2 nút: "Vào tìm hiểu" và "Không quan tâm".
## - Nhấn "Vào tìm hiểu" mở cửa sổ thể lệ chương trình.
## - Tối đa 2 người chơi nhanh chân và may mắn nhất được tham gia.
## - Người chơi tham gia nhận nhiệm vụ "Thu thập huy hiệu" (không giới hạn thời gian).
## - Hệ thống chọn ngẫu nhiên 3 ô TRỐNG trên bàn cờ để đặt 3 huy hiệu không tên:
##   + symbolCONSTRUCTION (Huy hiệu Công trình)
##   + symbolHAZARD_EVENT (Huy hiệu Hiểm họa)
##   + symbolNEUTRAL_EVENT (Huy hiệu Biến cố)
## - Cả 2 người chơi tham gia đều nhìn thấy vị trí 3 huy hiệu trên bản đồ (kể cả ô chưa mở).
## - Dừng chân tại ô chứa huy hiệu và bấm "Thu thập" để bỏ huy hiệu vào túi đồ.
## - Khi thu thập đủ 3 huy hiệu, nhận thư chúc mừng kèm 500 $ trong FLOW.

const SCENERY_ID := "limited_reward"
const MAX_PARTICIPANTS := 2
const REWARD_MONEY := 500
const TOTAL_BADGES := 3

const FLAG_PARTICIPATED := "limited_reward_participated"
const FLAG_COLLECTED_PREFIX := "limited_reward_collected_"
const FLAG_IGNORED_PREFIX := "limited_reward_ignored_round_"

const MISSION_SOURCE_ID := "limited_reward"
const MISSION_ID_PREFIX := "mission_limited_reward"

const BADGES: Array[Dictionary] = [
	{
		"id": "badge_construction",
		"name": "Huy hiệu Công trình",
		"desc": "Huy hiệu không tên mang biểu tượng công trình từ Chương trình phần thưởng giới hạn.",
		"icon": "res://art/UTILITIES/symbolCONSTRUCTION.png",
	},
	{
		"id": "badge_hazard",
		"name": "Huy hiệu Hiểm họa",
		"desc": "Huy hiệu không tên mang biểu tượng hiểm họa từ Chương trình phần thưởng giới hạn.",
		"icon": "res://art/UTILITIES/symbolHAZARD_EVENT.png",
	},
	{
		"id": "badge_neutral",
		"name": "Huy hiệu Biến cố",
		"desc": "Huy hiệu không tên mang biểu tượng biến cố từ Chương trình phần thưởng giới hạn.",
		"icon": "res://art/UTILITIES/symbolNEUTRAL_EVENT.png",
	},
]


## Lấy đường dẫn icon của huy hiệu theo ID
static func get_badge_icon(badge_id: String) -> String:
	for b in BADGES:
		if b.get("id", "") == badge_id:
			return b.get("icon", "")
	return ""


## Kiểm tra một item có phải là huy hiệu không
static func is_badge_item(item: Dictionary) -> bool:
	var id := String(item.get("id", ""))
	for b in BADGES:
		if b.get("id", "") == id:
			return true
	return false


## Kiểm tra ô có phải là ô Chương trình phần thưởng giới hạn không
static func is_limited_reward_tile(tile: Tile) -> bool:
	if tile == null:
		return false
	return tile.scenery_id == SCENERY_ID or tile.display_name == "Chương trình phần thưởng giới hạn"


## Tìm ô Chương trình phần thưởng giới hạn trên bàn cờ
static func find_tile(board: Board) -> Tile:
	if board == null:
		return null
	for y in board.size:
		for x in board.size:
			var t := board.tile_at(Vector2i(x, y))
			if is_limited_reward_tile(t):
				return t
	return null


## Lấy toạ độ ô Chương trình phần thưởng giới hạn trên bàn cờ
static func get_stall_coord(board: Board) -> Vector2i:
	var t := find_tile(board)
	if t != null:
		return t.coord
	if board != null and "limited_reward_stall_coord" in board:
		var c: Variant = board.limited_reward_stall_coord
		if c is Vector2i and c.x >= 0:
			return c
	return Vector2i(-1, -1)


## Gỡ bỏ ô Chương trình phần thưởng giới hạn trên bàn cờ khi đã nhận đủ 2 người chơi tham gia:
## Biến đổi ô thành ô trống thông thường (EMPTY), không có bất cứ sự kiện hay quầy đặc biệt nào.
static func remove_stall_tile(board: Board) -> void:
	if board == null:
		return
	var t := find_tile(board)
	if t != null:
		t.kind = Tile.Kind.EMPTY
		t.scenery_id = Catalog.EMPTY_ID
		t.display_name = "Khu đất trống"
		t.description = "Một khoảng đất trống bên đường."
		t.image_path = ""
		t.events.clear()
		t.road_event_configs.clear()
		t.states.clear()


## Lấy nội dung chia sẻ bài đăng về Chương trình phần thưởng giới hạn
static func get_share_text(board: Board = null, fallback_coord: Vector2i = Vector2i(-1, -1)) -> String:
	var coord := fallback_coord
	if coord.x < 0 and board != null:
		coord = get_stall_coord(board)
	var coord_text := "[tọa độ]"
	if coord.x >= 0:
		coord_text = Board.coord_label(coord)
	return "Tại đây hiện đang có Chương trình phần thưởng giới hạn chỉ dành cho hai người chơi may mắn đến nhận đầu tiên. Số lượng phần thưởng không phải là vô hạn, vì vậy những người đến sớm sẽ có cơ hội nhận phần thưởng trước khi chương trình kết thúc hoặc phần thưởng được trao hết. Nếu bạn đang tìm kiếm một cơ hội đổi đời, hãy thử ghé qua ô %s để kiểm tra. Đừng chần chừ nữa." % coord_text


## Kiểm tra người chơi đã tham gia chương trình chưa
static func has_participated(actor: Player) -> bool:
	if actor == null:
		return false
	return actor.has_flag(FLAG_PARTICIPATED)


## Kiểm tra người chơi có chọn "Không quan tâm" trong lượt này chưa
static func is_ignored_this_round(actor: Player, round_number: int) -> bool:
	if actor == null:
		return false
	return actor.has_flag("%s%d" % [FLAG_IGNORED_PREFIX, round_number])


## Đánh dấu người chơi đã chọn "Không quan tâm" trong lượt này
static func set_ignored_this_round(actor: Player, round_number: int) -> void:
	if actor == null:
		return
	var flag := "%s%d" % [FLAG_IGNORED_PREFIX, round_number]
	if not actor.has_flag(flag):
		actor.flags.append(flag)


## Lấy số lượng người chơi đã tham gia trong trận
static func participant_count(players: Dictionary) -> int:
	var count := 0
	for p_id: Variant in players:
		var p: Player = players[p_id]
		if p != null and has_participated(p):
			count += 1
	return count


## Danh sách ID người chơi đã tham gia
static func participant_ids(players: Dictionary) -> Array[String]:
	var list: Array[String] = []
	for p_id: Variant in players:
		var p: Player = players[p_id]
		if p != null and has_participated(p):
			list.append(p.id)
	return list


## Số suất tham gia còn lại trong chương trình
static func slots_left(players: Dictionary) -> int:
	return maxi(0, MAX_PARTICIPANTS - participant_count(players))


## Kiểm tra người chơi có đủ điều kiện đăng ký tham gia không
static func can_join(actor: Player, players: Dictionary) -> Dictionary:
	if actor == null:
		return {"ok": false, "reason": "Người chơi không hợp lệ."}
	if has_participated(actor):
		return {"ok": false, "reason": "Bạn đã tham gia Chương trình phần thưởng giới hạn rồi."}
	if participant_count(players) >= MAX_PARTICIPANTS:
		return {"ok": false, "reason": "Chương trình đã đủ 2 người chơi tham gia (đã hết suất)."}
	return {"ok": true, "reason": ""}


## Đăng ký tham gia chương trình
static func join_program(actor: Player, players: Dictionary, round_number: int,
		world_date: String = "", time_text: String = "", board: Board = null) -> Dictionary:
	var check := can_join(actor, players)
	if not check.get("ok", false):
		return check

	actor.flags.append(FLAG_PARTICIPATED)

	# Giao nhiệm vụ Thu thập huy hiệu
	var mission_id := "%s:%s" % [MISSION_ID_PREFIX, actor.id]
	var spec := {
		"id": mission_id,
		"title": "Thu thập huy hiệu",
		"description": "Dừng chân tại 3 ô trống chứa huy hiệu trên bản đồ để thu thập và nhận 500 $ tiền thưởng từ FLOW.",
		"source": Mission.SRC_SYSTEM,
		"source_id": MISSION_SOURCE_ID,
		"kind": Mission.KIND_COUNT,
		"target": TOTAL_BADGES,
		"duration": 0,
		"reward": {"money": REWARD_MONEY},
		"accepted": true,
		"mandatory": false,
	}
	Missions.create(actor, spec, round_number)

	actor.remember({
		"id": "limited_reward_join_%s_%d" % [actor.id, round_number],
		"date": world_date,
		"time": time_text,
		"coord": actor.coord,
		"kind": Game.LOG_EVENT if "LOG_EVENT" in Game else "event",
		"text": get_share_text(null, actor.coord),
	})

	# Khi đã đủ 2 người chơi tham gia, ô sự kiện Chương trình phần thưởng giới hạn biến mất khỏi bàn cờ
	var target_board := board
	if target_board == null and Game != null and Game.board != null:
		target_board = Game.board
	if participant_count(players) >= MAX_PARTICIPANTS:
		remove_stall_tile(target_board)

	return {
		"ok": true,
		"reason": "",
		"text": "Bạn đã đăng ký tham gia Chương trình phần thưởng giới hạn thành công!\nHãy quan sát các biểu tượng huy hiệu trên bản đồ để đến thu thập.",
	}


## Lấy thông tin huy hiệu theo chỉ số (0, 1, 2)
static func get_badge(index: int) -> Dictionary:
	if index >= 0 and index < BADGES.size():
		return BADGES[index]
	return {}


## Lấy chỉ số huy hiệu tại toạ độ nếu có
static func badge_index_at_coord(board: Board, coord: Vector2i) -> int:
	if board == null or not ("limited_reward_badge_coords" in board):
		return -1
	var coords: Array = board.limited_reward_badge_coords
	for i in coords.size():
		if coords[i] is Vector2i and coords[i] == coord:
			return i
	return -1


## Lấy thông tin huy hiệu tại toạ độ nếu có
static func badge_at_coord(board: Board, coord: Vector2i) -> Dictionary:
	var idx := badge_index_at_coord(board, coord)
	if idx >= 0:
		return get_badge(idx)
	return {}


## Kiểm tra người chơi đã thu thập huy hiệu tại chỉ số index chưa
static func has_collected_badge_index(actor: Player, index: int) -> bool:
	if actor == null or index < 0 or index >= TOTAL_BADGES:
		return false
	return actor.has_flag("%s%d" % [FLAG_COLLECTED_PREFIX, index])


## Kiểm tra người chơi đã thu thập huy hiệu tại toạ độ chưa
static func has_collected_badge_at_coord(actor: Player, board: Board, coord: Vector2i) -> bool:
	var idx := badge_index_at_coord(board, coord)
	if idx < 0:
		return false
	return has_collected_badge_index(actor, idx)


## Đếm số huy hiệu người chơi đã thu thập được
static func collected_count(actor: Player) -> int:
	if actor == null:
		return 0
	var count := 0
	for i in TOTAL_BADGES:
		if has_collected_badge_index(actor, i):
			count += 1
	return count


## Kiểm tra tại toạ độ có huy hiệu đang chờ người chơi này thu thập không
static func is_badge_available_for(actor: Player, board: Board, coord: Vector2i) -> bool:
	if actor == null or not has_participated(actor) or board == null:
		return false
	var idx := badge_index_at_coord(board, coord)
	if idx < 0:
		return false
	return not has_collected_badge_index(actor, idx)


## Thực hiện thu thập huy hiệu tại toạ độ
static func collect_badge(actor: Player, board: Board, coord: Vector2i, round_number: int, world_date: String = "", time_text: String = "") -> Dictionary:
	if actor == null:
		return {"ok": false, "reason": "Không có người chơi."}
	if not has_participated(actor):
		return {"ok": false, "reason": "Bạn chưa tham gia Chương trình phần thưởng giới hạn."}

	var idx := badge_index_at_coord(board, coord)
	if idx < 0:
		return {"ok": false, "reason": "Ô này không có huy hiệu phần thưởng giới hạn."}
	if has_collected_badge_index(actor, idx):
		return {"ok": false, "reason": "Bạn đã thu thập huy hiệu tại ô này rồi."}

	var badge := get_badge(idx)
	if badge.is_empty():
		return {"ok": false, "reason": "Không tìm thấy thông tin huy hiệu."}

	# Đánh dấu đã thu thập
	actor.flags.append("%s%d" % [FLAG_COLLECTED_PREFIX, idx])

	# Bỏ huy hiệu vào túi đồ
	actor.store_goods({
		"id": badge.get("id", ""),
		"name": badge.get("name", "Huy hiệu"),
		"desc": badge.get("desc", ""),
		"icon": badge.get("icon", ""),
		"image": badge.get("icon", ""),
		"consumable": false,
	}, 1)

	var current_total := collected_count(actor)

	# Ghi nhận tiến độ nhiệm vụ
	var mission_id := "%s:%s" % [MISSION_ID_PREFIX, actor.id]
	var m := Missions.find(actor, mission_id)
	if m != null:
		m.progress = current_total

	actor.remember({
		"date": world_date,
		"time": time_text,
		"coord": coord,
		"kind": Game.LOG_BAG if "LOG_BAG" in Game else "bag",
		"text": "Thu thập được %s (%d/%d huy hiệu)" % [badge.get("name", "Huy hiệu"), current_total, TOTAL_BADGES],
	})

	var is_completed := (current_total >= TOTAL_BADGES)
	var letter_sent := false

	# Nếu đã thu thập đủ 3 huy hiệu -> Hoàn thành nhiệm vụ và gửi thư FLOW
	if is_completed:
		if m != null:
			m.status = Mission.Status.COMPLETED
			m.seen = false
		var letter := _build_congratulation_letter(actor, round_number, world_date, time_text)
		actor.receive_letter(letter)
		letter_sent = true

	return {
		"ok": true,
		"badge": badge,
		"collected_total": current_total,
		"total_needed": TOTAL_BADGES,
		"completed": is_completed,
		"letter_sent": letter_sent,
		"text": "Bạn đã thu thập thành công %s! (%d/%d huy hiệu)" % [badge.get("name", "Huy hiệu"), current_total, TOTAL_BADGES],
	}


## Tạo thư chúc mừng và trao thưởng 500 $ vào FLOW
static func _build_congratulation_letter(actor: Player, round_number: int, world_date: String, time_text: String) -> Dictionary:
	var body := "CHÚC MỪNG HOÀN THÀNH CHƯƠNG TRÌNH PHẦN THƯỞNG GIỚI HẠN!\n\n" \
		+ "Xin chúc mừng bạn đã xuất sắc tìm kiếm và thu thập đủ 3 huy hiệu không tên rải rác trên toàn thành phố.\n\n" \
		+ "Phần thưởng đặc biệt trị giá 500 $ đã sẵn sàng chuyển vào ví của bạn.\n" \
		+ "Hãy bấm nút [Nhận thưởng] bên dưới để nhận tiền thưởng."

	return {
		"id": "letter_limited_reward_%s" % actor.id,
		"kind": Inbox.KIND_STORY,
		"from": "Chương trình phần thưởng giới hạn",
		"subject": "Chúc mừng hoàn thành Chương trình phần thưởng giới hạn!",
		"body": body,
		"state": Inbox.STATE_DONE,
		"round": round_number,
		"date": world_date,
		"time": time_text,
		"read": false,
		"mission": "%s:%s" % [MISSION_ID_PREFIX, actor.id],
		"reward": {"money": REWARD_MONEY},
		"immune_cos": true,
		"accept_label": "",
		"decline_label": "",
		"claim_label": "Nhận thưởng",
		"reply": "Bạn đã nhận thành công 500 $ từ Chương trình phần thưởng giới hạn!",
	}
