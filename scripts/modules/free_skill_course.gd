class_name FreeSkillCourse
extends RefCounted

const SpecialEventPostsModule = preload("res://scripts/modules/special_event_posts.gd")

## Quản lý sự kiện và cơ chế "Khóa học kỹ năng miễn phí":
## - Là một Ô sự kiện đặc biệt ẩn trên bàn cờ.
## - Đi ngang qua → nhìn thấy như ô trống.
## - Bước trực tiếp vào → phát hiện sự kiện đặc biệt.
## - Khi đứng tại ô, Quản lý thông tin hiện đúng 3 nút: "Vào tìm hiểu",
##   "Chia sẻ lên BUBBLE" và "Kết thúc lượt".
## - Nhấn "Vào tìm hiểu" mở cửa sổ cho phép chọn 1 trong các kỹ năng còn lại.
## - Mỗi người chơi CHỈ ĐƯỢC THAM GIA 1 LẦN (chọn 1 kỹ năng).
## - Khi có người chọn 1 kỹ năng, kỹ năng đó bị loại khỏi danh sách.
## - Người chơi vào sau chỉ thấy những kỹ năng còn lại.
## - Khi hết kỹ năng (3 người đã chọn) → ô tự biến mất.
##
## Ba kỹ năng:
##   + Võ thuật: 100% chiến thắng khi chống/đuổi cướp, +20 Uy tín công dân mỗi lần.
##   + Tinh mắt: tầm nhìn tạm thời 3×3 quanh vị trí hiện tại (không tính khám phá).
##   + Sơ cứu nhanh: thêm lựa chọn chữa trạng thái cấp 1–3 vào thẻ biến cố.

const SCENERY_ID := "free_skill_course"

const FLAG_PARTICIPATED := "free_skill_course_participated"
const FLAG_CHOSEN_PREFIX := "free_skill_course_chosen_"

## Số kỹ năng tối đa (cũng là số người chơi tối đa được tham gia).
const TOTAL_SKILLS := 3

## Phạm vi tầm nhìn của kỹ năng Tinh mắt (3×3, bán kính 1 ô quanh nhân vật).
const KEEN_EYE_RADIUS := 1

## Điểm Uy tín công dân cộng thêm khi chiến thắng cướp bằng Võ thuật.
const MARTIAL_ARTS_REPUTATION := 20

## Các cấp trạng thái bất lợi mà Sơ cứu nhanh có thể chữa.
## Liệt kê tường minh để một cấp mới bổ sung sau này không vô tình được chữa.
const FIRST_AID_CURABLE_LEVELS: Array[String] = ["Nhẹ", "Trung bình", "Nặng"]

const SKILLS: Array[Dictionary] = [
	{
		"id": "martial_arts",
		"name": "Võ thuật",
		"desc": "Khi đối mặt với sự kiện cướp giật và chọn hành động đuổi theo hoặc chống lại tên cướp: 100% chiến thắng. Mỗi lần thành công: +20 Uy tín công dân.",
		"passive_id": "martial_arts",
	},
	{
		"id": "keen_eye",
		"name": "Tinh mắt",
		"desc": "Tầm nhìn tạm thời 3×3 ô quanh vị trí hiện tại. Nhìn thấy thông tin mờ của các ô xung quanh (không tính là khám phá). Phạm vi di chuyển cùng bạn, ô rời khỏi phạm vi sẽ tối trở lại.",
		"passive_id": "keen_eye",
	},
	{
		"id": "first_aid",
		"name": "Sơ cứu nhanh",
		"desc": "Khi một biến cố vừa gây trạng thái bất lợi cấp 1–3, thẻ biến cố có thêm lựa chọn Sơ cứu nhanh. Chọn phương án này sẽ chữa trạng thái, hoàn thành biến cố và kết thúc lượt. Không chữa được cấp 4 (Rất nặng).",
		"passive_id": "first_aid",
	},
]


## Kiểm tra ô có phải ô Khóa học kỹ năng miễn phí không
static func is_course_tile(tile: Tile) -> bool:
	if tile == null:
		return false
	return tile.scenery_id == SCENERY_ID or tile.display_name == "Khóa học kỹ năng miễn phí"


## Tìm ô Khóa học kỹ năng miễn phí trên bàn cờ
static func find_tile(board: Board) -> Tile:
	if board == null:
		return null
	for y in board.size:
		for x in board.size:
			var t := board.tile_at(Vector2i(x, y))
			if is_course_tile(t):
				return t
	return null


## Lấy toạ độ ô Khóa học kỹ năng miễn phí trên bàn cờ
static func get_course_coord(board: Board) -> Vector2i:
	var t := find_tile(board)
	if t != null:
		return t.coord
	if board != null and "free_skill_course_coord" in board:
		var c: Variant = board.free_skill_course_coord
		if c is Vector2i and c.x >= 0:
			return c
	return Vector2i(-1, -1)


## Lấy nội dung chuẩn để chia sẻ bài đăng về Khóa học kỹ năng miễn phí.
static func get_share_text(board: Board = null, fallback_coord: Vector2i = Vector2i(-1, -1)) -> String:
	var coord := fallback_coord
	if coord.x < 0 and board != null:
		coord = get_course_coord(board)
	return SpecialEventPostsModule.text(SpecialEventPostsModule.FREE_SKILL_COURSE, coord)


## Gỡ bỏ ô Khóa học kỹ năng miễn phí khi đã hết kỹ năng:
## Biến đổi ô thành ô trống thông thường (EMPTY).
static func remove_course_tile(board: Board) -> void:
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
	board.free_skill_course_coord = Vector2i(-1, -1)


## Kiểm tra người chơi đã tham gia chương trình chưa
static func has_participated(actor: Player) -> bool:
	if actor == null:
		return false
	return actor.has_flag(FLAG_PARTICIPATED)


## Lấy ID kỹ năng mà người chơi đã chọn (rỗng nếu chưa chọn)
static func chosen_skill_id(actor: Player) -> String:
	if actor == null:
		return ""
	for f: String in actor.flags:
		if f.begins_with(FLAG_CHOSEN_PREFIX):
			return f.trim_prefix(FLAG_CHOSEN_PREFIX)
	return ""


## Lấy thông tin kỹ năng theo ID
static func get_skill_info(skill_id: String) -> Dictionary:
	for s in SKILLS:
		if s.get("id", "") == skill_id:
			return s
	return {}


## Kiểm tra một kỹ năng đã bị ai đó chọn chưa (trong toàn bộ trận)
static func is_skill_taken(players: Dictionary, skill_id: String) -> bool:
	for p_id: Variant in players:
		var p: Player = players[p_id]
		if p != null and chosen_skill_id(p) == skill_id:
			return true
	return false


## Danh sách kỹ năng còn lại (chưa ai chọn)
static func available_skills(players: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for s: Dictionary in SKILLS:
		if not is_skill_taken(players, s.get("id", "")):
			result.append(s)
	return result


## Số kỹ năng còn lại
static func skills_left(players: Dictionary) -> int:
	return available_skills(players).size()


## Số người đã tham gia
static func participant_count(players: Dictionary) -> int:
	var count := 0
	for p_id: Variant in players:
		var p: Player = players[p_id]
		if p != null and has_participated(p):
			count += 1
	return count


## Kiểm tra người chơi có đủ điều kiện tham gia không
static func can_join(actor: Player, players: Dictionary) -> Dictionary:
	if actor == null:
		return {"ok": false, "reason": "Người chơi không hợp lệ."}
	if has_participated(actor):
		return {"ok": false, "reason": "Bạn đã tham gia Khóa học kỹ năng miễn phí rồi."}
	if skills_left(players) <= 0:
		return {"ok": false, "reason": "Chương trình đã hết kỹ năng (tất cả kỹ năng đã được chọn)."}
	return {"ok": true, "reason": ""}


## Người chơi chọn một kỹ năng để học
static func choose_skill(actor: Player, players: Dictionary, skill_id: String,
		round_number: int, world_date: String = "", time_text: String = "",
		board: Board = null) -> Dictionary:
	var check := can_join(actor, players)
	if not check.get("ok", false):
		return check

	# Kiểm tra kỹ năng hợp lệ
	var skill_info := get_skill_info(skill_id)
	if skill_info.is_empty():
		return {"ok": false, "reason": "Kỹ năng không hợp lệ."}

	# Kiểm tra kỹ năng còn trống
	if is_skill_taken(players, skill_id):
		return {"ok": false, "reason": "Kỹ năng \"%s\" đã được người chơi khác chọn." % skill_info.get("name", skill_id)}

	# Đánh dấu đã tham gia
	actor.flags.append(FLAG_PARTICIPATED)
	actor.flags.append("%s%s" % [FLAG_CHOSEN_PREFIX, skill_id])

	# Thêm kỹ năng bị động (passive)
	var passive_id: String = skill_info.get("passive_id", "")
	if not passive_id.is_empty():
		actor.add_passive(passive_id)

	# Ghi nhật ký
	actor.remember({
		"id": "free_skill_course_%s_%d" % [actor.id, round_number],
		"date": world_date,
		"time": time_text,
		"coord": actor.coord,
		"kind": Game.LOG_EVENT if "LOG_EVENT" in Game else "event",
		"text": get_share_text(null, actor.coord),
	})

	# Khi hết kỹ năng → ô sự kiện biến mất
	var target_board := board
	if target_board == null and Game != null and Game.board != null:
		target_board = Game.board
	if skills_left(players) <= 0:
		remove_course_tile(target_board)

	# Tự động kích hoạt tầm nhìn Tinh mắt ngay khi vừa học xong
	if passive_id == Player.KEEN_EYE and target_board != null:
		refresh_keen_eye_glimpses(actor, target_board)

	return {
		"ok": true,
		"reason": "",
		"skill": skill_info,
		"text": "Chúc mừng! Bạn đã hoàn thành Khóa học kỹ năng miễn phí và nhận được kỹ năng \"%s\"!\n\n%s" % [skill_info.get("name", skill_id), skill_info.get("desc", "")],
	}


# ---------------------------------------------------------------------------
#  Tiện ích cho các kỹ năng cụ thể
# ---------------------------------------------------------------------------

## Kiểm tra người chơi có kỹ năng Võ thuật không
static func has_martial_arts(actor: Player) -> bool:
	if actor == null:
		return false
	return actor.has_passive(Player.MARTIAL_ARTS)


## Kiểm tra người chơi có kỹ năng Tinh mắt không
static func has_keen_eye(actor: Player) -> bool:
	if actor == null:
		return false
	return actor.has_passive(Player.KEEN_EYE)


## Kiểm tra người chơi có kỹ năng Sơ cứu nhanh không
static func has_first_aid(actor: Player) -> bool:
	if actor == null:
		return false
	return actor.has_passive(Player.FIRST_AID)


## Danh sách 9 ô trong phạm vi 3×3 quanh vị trí center (có wrap qua biên của bàn cờ).
static func vision_tiles(board: Board, center: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if board == null:
		return out
	for dy in range(-KEEN_EYE_RADIUS, KEEN_EYE_RADIUS + 1):
		for dx in range(-KEEN_EYE_RADIUS, KEEN_EYE_RADIUS + 1):
			var at := board.wrapped(center + Vector2i(dx, dy))
			if not out.has(at):
				out.append(at)
	return out


## Cập nhật tầm nhìn Tinh mắt quanh vị trí của người chơi (hoặc at_coord chỉ định).
## Gọi mỗi khi người chơi di chuyển hoặc bước đi. Trả về số ô mới được nhìn thấy.
##
## Cơ chế: xoá toàn bộ glimpse cũ (chỉ của Tinh mắt, không ảnh hưởng
## glimpse từ nhà trọ), rồi glimpse lại khu vực 3×3 quanh vị trí tâm.
static func refresh_keen_eye_glimpses(actor: Player, board: Board, at_coord: Vector2i = Vector2i(-1, -1)) -> int:
	if actor == null or board == null or not has_keen_eye(actor):
		return 0

	var center := at_coord if at_coord != Vector2i(-1, -1) else actor.coord

	# Xoá glimpse cũ từ Tinh mắt (sử dụng danh sách riêng)
	var old_coords: Array = actor.flags.duplicate()
	for f: String in old_coords:
		if f.begins_with("keen_eye_glimpse_"):
			var parts := f.trim_prefix("keen_eye_glimpse_").split(",")
			if parts.size() == 2:
				var gx := int(parts[0])
				var gy := int(parts[1])
				var gc := Vector2i(gx, gy)
				# Chỉ xoá glimpse nếu ô đó chưa được khám phá thực sự
				if not actor.discovered.has(gc):
					actor.glimpsed.erase(gc)
			actor.flags.erase(f)

	# Glimpse toàn bộ khu vực 3×3 quanh vị trí tâm
	var new_count := 0
	for target: Vector2i in vision_tiles(board, center):
		if not actor.discovered.has(target):
			actor.glimpsed[target] = true
			var flag := "keen_eye_glimpse_%d,%d" % [target.x, target.y]
			if not actor.has_flag(flag):
				actor.flags.append(flag)
			new_count += 1

	return new_count


## Xoá toàn bộ glimpse do Tinh mắt tạo ra.
## Gọi khi cần reset (ví dụ khi mất kỹ năng, hoặc cho mục đích test).
static func clear_keen_eye_glimpses(actor: Player) -> int:
	if actor == null:
		return 0
	var count := 0
	for f: String in actor.flags.duplicate():
		if f.begins_with("keen_eye_glimpse_"):
			var parts := f.trim_prefix("keen_eye_glimpse_").split(",")
			if parts.size() == 2:
				var gx := int(parts[0])
				var gy := int(parts[1])
				var gc := Vector2i(gx, gy)
				if not actor.discovered.has(gc):
					actor.glimpsed.erase(gc)
					count += 1
			actor.flags.erase(f)
	return count


## Kiểm tra trạng thái bất lợi có thể chữa bằng Sơ cứu nhanh không.
## Trả về true nếu cấp trạng thái ≤ Nặng (cấp 1–3).
static func can_first_aid_cure(status_id: String) -> bool:
	var level := Statuses.level_of(status_id)
	return FIRST_AID_CURABLE_LEVELS.has(level)


## Thực hiện Sơ cứu nhanh cho các trạng thái do thẻ biến cố hiện tại vừa gây ra.
## Không quét toàn bộ trạng thái của nhân vật để tránh chữa bệnh/vết thương cũ.
## Trả về danh sách ID trạng thái đã được chữa.
static func apply_first_aid(actor: Player, event_statuses: Array) -> Array[String]:
	if actor == null or not has_first_aid(actor):
		return []
	var cured: Array[String] = []
	for status_value: Variant in event_statuses:
		var status_id := String(status_value)
		if actor.has_status(status_id) and can_first_aid_cure(status_id):
			actor.remove_status(status_id)
			cured.append(status_id)
	return cured
