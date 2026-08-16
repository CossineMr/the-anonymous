class_name Catalog
extends RefCounted

## Đọc và giữ dữ liệu tĩnh của thế giới: danh mục công trình, hành động và
## các loại khung cảnh dùng cho ô trống. Dữ liệu chỉ nạp một lần rồi dùng lại.

const BUILDINGS_PATH := "res://data/buildings.json"
const SCENERY_PATH := "res://data/scenery.json"
const CHAT_LINES_PATH := "res://data/chat_lines.json"

## Đánh dấu "cần bất kỳ trạng thái bất lợi nào" trong requires_statuses.
const ANY_STATUS := "*"

## Ô trống nằm chung danh sách khung cảnh để được bốc theo trọng số như mọi
## loại khác, nhưng nó không có tranh, không có biểu tượng, chỉ có lời dẫn.
const EMPTY_ID := "empty"

var jobs: Dictionary = {}           ## job_id -> tên nghề hiển thị

## Kĩ năng bị động: skill_id -> { name, note, from }. Mã kĩ năng nằm trong
## player.gd, còn chữ nghĩa của nó thì để ngoài dữ liệu như tên nghề.
var skills: Dictionary = {}
var buildings: Dictionary = {}      ## building_id -> Dictionary
var building_order: Array[String] = []
var scenery: Dictionary = {}        ## scenery_id -> Dictionary
var scenery_order: Array[String] = []

## Câu thoại dựng sẵn, thứ duy nhất người chơi được gửi khi đang chờ lượt.
var chat_lines: Dictionary = {}     ## line_id -> Dictionary
var chat_line_order: Array[String] = []

## Ảnh đã nạp, giữ lại theo đường dẫn. Cùng một tấm dùng cho rất nhiều ô nên
## chỉ đọc từ đĩa đúng một lần.
var _textures: Dictionary = {}      ## đường dẫn -> Texture2D (hoặc null)

static var _shared: Catalog


## Trả về bản dùng chung, nạp ở lần gọi đầu tiên.
static func shared() -> Catalog:
	if _shared == null:
		_shared = Catalog.new()
		_shared.load_all()
	return _shared


func load_all() -> void:
	var buildings_data: Dictionary = _read_json(BUILDINGS_PATH)
	jobs = buildings_data.get("jobs", {})
	skills = buildings_data.get("skills", {})
	buildings.clear()
	building_order.clear()
	for entry: Dictionary in buildings_data.get("buildings", []):
		var id: String = entry.get("id", "")
		if id.is_empty():
			push_warning("Bỏ qua công trình không có id trong %s" % BUILDINGS_PATH)
			continue
		buildings[id] = entry
		building_order.append(id)

	_load_list(SCENERY_PATH, "scenery", scenery, scenery_order)
	_load_list(CHAT_LINES_PATH, "lines", chat_lines, chat_line_order)


## Nạp một danh sách có id vào bảng tra cứu kèm mảng giữ thứ tự khai báo.
func _load_list(path: String, key: String, table: Dictionary, order: Array[String]) -> void:
	table.clear()
	order.clear()
	for entry: Dictionary in _read_json(path).get(key, []):
		var id: String = entry.get("id", "")
		if id.is_empty():
			push_warning("Bỏ qua mục không có id trong %s" % path)
			continue
		table[id] = entry
		order.append(id)


func has_building(id: String) -> bool:
	return buildings.has(id)


func building(id: String) -> Dictionary:
	return buildings.get(id, {})


func building_name(id: String) -> String:
	return building(id).get("name", id)


func job_name(id: String) -> String:
	return jobs.get(id, id)


func has_job(id: String) -> bool:
	return jobs.has(id)


## Tên một kĩ năng bị động. Chưa khai trong dữ liệu thì trả về chính cái mã, để
## thiếu sót lộ ra trên màn hình chứ không lặng lẽ mất tiêu.
func skill_name(id: String) -> String:
	return (skills.get(id, {}) as Dictionary).get("name", id)


## Kĩ năng ấy làm được gì.
func skill_note(id: String) -> String:
	return (skills.get(id, {}) as Dictionary).get("note", "")


## Kĩ năng ấy mở ra từ đâu.
func skill_source(id: String) -> String:
	return (skills.get(id, {}) as Dictionary).get("from", "")


## Danh sách nghề theo thứ tự khai báo, dùng khi bốc nghề cho người chơi.
func job_ids() -> Array[String]:
	var ids: Array[String] = []
	for id: String in jobs:
		ids.append(id)
	return ids


func building_abbr(id: String) -> String:
	return building(id).get("abbr", id.substr(0, 3).to_upper())


func building_color(id: String) -> Color:
	return Color.from_string(building(id).get("color", ""), Color("#8a8a8a"))


## Biểu tượng của công trình, vẽ ngay trên ô. Null nếu công trình chưa có tranh.
func building_icon(id: String) -> Texture2D:
	return texture_at(building(id).get("icon", ""))


## Ảnh nền của công trình, dùng làm phông khi người xem đứng tại đây.
func building_image(id: String) -> String:
	return building(id).get("image", "")


func scenery_color(id: String) -> Color:
	return Color.from_string(scenery.get(id, {}).get("color", ""), Color("#303036"))


## Toàn bộ hành động của một công trình, chưa lọc theo người chơi.
func building_actions(id: String) -> Array:
	return building(id).get("actions", [])


## Nhãn hiển thị của một hành động, tra trong mọi công trình.
func action_label(action_id: String) -> String:
	if action_id == "cos_spread":
		return "Phát tán thông tin"
	for building_id: String in building_order:
		for action: Dictionary in building_actions(building_id):
			if action.get("id", "") == action_id:
				return action.get("label", action_id)
	return action_id


## Biểu tượng của một hành động, tra trong mọi công trình.
func action_icon(action_id: String) -> String:
	for building_id: String in building_order:
		for action: Dictionary in building_actions(building_id):
			if action.get("id", "") == action_id:
				return action.get("icon", Glyph.FALLBACK)
	return Glyph.FALLBACK


func chat_line_text(line_id: String) -> String:
	return chat_lines.get(line_id, {}).get("text", "")


func chat_line_icon(line_id: String) -> String:
	return chat_lines.get(line_id, {}).get("icon", Glyph.FALLBACK)


## Chọn một loại khung cảnh theo trọng số, dùng RNG truyền vào để kết quả
## lặp lại được với cùng một hạt giống. Kết quả có thể là EMPTY_ID: ô trống
## cũng nằm trong cùng một lần bốc chứ không phải một lớp riêng.
func pick_scenery(rng: RandomNumberGenerator) -> String:
	return _pick_weighted(scenery, scenery_order, rng)


func is_empty_scenery(id: String) -> bool:
	return id == EMPTY_ID


## Bốc một lời dẫn cho ô trống. Chốt luôn lúc dựng bản đồ nên mỗi ô trống giữ
## nguyên một câu trong suốt ván.
func pick_empty_line(rng: RandomNumberGenerator) -> String:
	var lines: Array = scenery.get(EMPTY_ID, {}).get("lines", [])
	if lines.is_empty():
		return ""
	return lines[rng.randi_range(0, lines.size() - 1)]


func scenery_name(id: String) -> String:
	return scenery.get(id, {}).get("name", id)


## Biểu tượng đại diện cho loại khung cảnh, vẽ ngay trên ô. Trả về null nếu
## loại đó chưa có tranh.
func scenery_icon(id: String) -> Texture2D:
	return texture_at(scenery.get(id, {}).get("icon", ""))


## Bốc một biến thể của loại khung cảnh: { "image": ..., "description": ... }.
##
## Ảnh và lời dẫn đi thành cặp chứ không bốc rời, nên lời dẫn luôn tả đúng tấm
## tranh đang làm phông. Chốt luôn lúc dựng bản đồ để mỗi ô giữ nguyên một khung
## cảnh trong suốt ván.
func pick_scenery_variant(id: String, rng: RandomNumberGenerator) -> Dictionary:
	var options: Array = scenery.get(id, {}).get("variants", [])
	if options.is_empty():
		return {"image": "", "description": ""}
	return options[rng.randi_range(0, options.size() - 1)]


## Ảnh tại một đường dẫn, null nếu chưa khai báo hoặc tệp không tồn tại.
func texture_at(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if not _textures.has(path):
		if ResourceLoader.exists(path):
			_textures[path] = load(path)
		else:
			push_warning("Không tìm thấy ảnh %s" % path)
			_textures[path] = null
	return _textures[path]


## Bốc một id theo trọng số khai báo trong dữ liệu.
func _pick_weighted(table: Dictionary, order: Array[String], rng: RandomNumberGenerator) -> String:
	if order.is_empty():
		return ""
	var total := 0.0
	for id: String in order:
		total += float(table[id].get("weight", 1))
	var roll := rng.randf() * total
	for id: String in order:
		roll -= float(table[id].get("weight", 1))
		if roll <= 0.0:
			return id
	return order[-1]


func _read_json(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("Không đọc được %s (mã lỗi %d)" % [path, FileAccess.get_open_error()])
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Nội dung %s không phải một đối tượng JSON hợp lệ" % path)
		return {}
	return parsed
