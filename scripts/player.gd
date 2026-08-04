class_name Player
extends RefCounted

## Hồ sơ một người tham gia, tạo ngay khi nhân vật được sinh ra trên bản đồ.

## Mức tối đa của thanh đói và thanh khát.
const VITAL_MAX := 10

var id: String = ""
var display_name: String = ""

## Nghề nghiệp, bốc ngẫu nhiên lúc bắt đầu ván. Nghề quyết định những hành
## động chuyên biệt nào được mở tại công trình.
var job: String = "citizen"

var coord: Vector2i = Vector2i.ZERO

## Đói và khát. Cả hai bắt đầu ván ở 0 và tăng 1 điểm cho mỗi ô đi qua, nên đi
## càng xa trong một lượt thì càng phải lo cái ăn cái uống.
##
## Thanh đói không bao giờ xuống dưới giá trị hiện tại của thanh khát: ăn mà
## chưa uống thì không nuốt nổi. Muốn hạ mức đói xuống thì phải hạ mức khát
## trước, còn khi khát tăng lên thì đói bị kéo lên theo.
var hunger: int = 0
var thirst: int = 0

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


# --- Đói và khát ----------------------------------------------------------

## Giới hạn dưới của thanh đói lúc này, chính là mức khát hiện tại.
func hunger_floor() -> int:
	return thirst


## Cái giá của việc đi lại: mỗi ô đi qua tăng 1 điểm cho cả hai thanh.
##
## Mức đói mới được tính trước khi khát tăng, nếu không thì phần khát kéo đói
## lên sẽ bị cộng thêm một lần nữa.
func add_travel_cost(tiles: int) -> void:
	var wanted := hunger + tiles
	set_thirst(thirst + tiles)
	set_hunger(wanted)


func set_hunger(value: int) -> void:
	hunger = clampi(value, hunger_floor(), VITAL_MAX)


## Đổi mức khát cũng kéo thanh đói theo sàn mới: hạ khát thì mở đường cho đói
## hạ xuống, tăng khát thì đói bị đẩy lên cùng.
func set_thirst(value: int) -> void:
	thirst = clampi(value, 0, VITAL_MAX)
	hunger = clampi(hunger, hunger_floor(), VITAL_MAX)


## Ăn: chỉ hạ được tới mức khát hiện tại, phần vượt quá coi như bỏ phí.
func relieve_hunger(amount: int) -> void:
	set_hunger(hunger - amount)


func relieve_thirst(amount: int) -> void:
	set_thirst(thirst - amount)


func is_starving() -> bool:
	return hunger >= VITAL_MAX


func is_parched() -> bool:
	return thirst >= VITAL_MAX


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
