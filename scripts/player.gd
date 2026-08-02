class_name Player
extends RefCounted

## Hồ sơ một người tham gia, tạo ngay khi nhân vật được sinh ra trên bản đồ.

var id: String = ""
var display_name: String = ""

## Nghề nghiệp, bốc ngẫu nhiên lúc bắt đầu ván. Nghề quyết định những hành
## động chuyên biệt nào được mở tại công trình.
var job: String = "citizen"

var coord: Vector2i = Vector2i.ZERO

## Túi đồ. Mỗi vật phẩm: { "id": String, "name": String, "count": int }
var inventory: Array[Dictionary] = []

var phone: Phone

## Nhiệm vụ đang nhận. Mỗi nhiệm vụ: { "id": String, "title": String, ... }
var quests: Array[Dictionary] = []

## Trạng thái nhân vật đang mang, ví dụ "mệt mỏi". Bệnh viện xử lý nhóm này.
var statuses: Array[String] = []

## Cờ tiến trình, ví dụ "has_verified_info".
var flags: Array[String] = []

## Những ô nhân vật đã tới, dùng làm trí nhớ bản đồ. Ô chưa tới thì người
## chơi không được thấy gì.
var discovered: Dictionary = {}

## Màu quân cờ, gán theo thứ tự tham gia.
var color: Color = Color.WHITE


static func create(player_id: String, name_: String, job_: String, at: Vector2i) -> Player:
	var player := Player.new()
	player.id = player_id
	player.display_name = name_
	player.job = job_
	player.coord = at
	player.phone = Phone.new()
	player.discover(at)
	return player


## Chữ cái hiển thị trên quân cờ.
func initial() -> String:
	return display_name.substr(0, 1).to_upper() if not display_name.is_empty() else "?"


func discover(at: Vector2i) -> void:
	discovered[at] = true


func has_discovered(at: Vector2i) -> bool:
	return discovered.has(at)


func has_flag(flag: String) -> bool:
	return flags.has(flag)


func add_flag(flag: String) -> void:
	if not flags.has(flag):
		flags.append(flag)


func remove_flag(flag: String) -> void:
	flags.erase(flag)


func has_status(status: String) -> bool:
	return statuses.has(status)


func add_status(status: String) -> void:
	if not statuses.has(status):
		statuses.append(status)


func remove_status(status: String) -> void:
	statuses.erase(status)


func add_item(item_id: String, name_: String, count: int = 1) -> void:
	for item: Dictionary in inventory:
		if item["id"] == item_id:
			item["count"] += count
			return
	inventory.append({"id": item_id, "name": name_, "count": count})
