class_name Player
extends RefCounted

## Hồ sơ một người tham gia, tạo ngay khi nhân vật được sinh ra trên bản đồ.

## Mức tối đa của thanh đói và thanh khát.
const VITAL_MAX := 100

## Cái giá của mỗi ô đi bộ, bốc lại cho từng ô trên lộ trình. Đi bộ chừng bảy
## tám ô là hết sạch một thanh, nên đường dài phải tính trước chuyện ăn uống.
const WALK_COST_MIN := 10
const WALK_COST_MAX := 15

## Tiền trợ cấp nhà nước: nhận ngay lượt đầu rồi cứ năm lượt một lần, tức là ở
## các lượt 1, 6, 11...
const SUBSIDY := 200
const SUBSIDY_EVERY := 5

## Uy tín công dân — mức ảnh hưởng của người này với xã hội. Ai cũng vào ván ở
## đúng giữa thang.
const REPUTATION_MAX := 100
const START_REPUTATION := 50

## Nghề mặc định: chưa đi làm. Chừng nào còn mang nghề này thì vẫn được nhận
## trợ cấp thất nghiệp, có việc rồi thì thôi.
const NO_JOB := "citizen"

## Kĩ năng bị động NGƯỜI ĐÁNG KÍNH: bài đăng của người này luôn được đánh giá
## là đáng tin. Nhận được khi lên giáo viên mức 2.
const RESPECTABLE := "respectable"

## Đang bận việc gì trong những lượt bị giữ chân.
const BUSY_COURSE := "course"   ## đang theo một khóa học
const BUSY_WORK := "work"       ## đang trong ca làm của nghề

var id: String = ""
var display_name: String = ""

## Nghề nghiệp. Ai cũng vào ván với NO_JOB rồi tự đi xin việc; nghề quyết định
## những hành động chuyên biệt nào được mở tại công trình.
var job: String = NO_JOB

## Bậc trong nghề: 0 khi chưa đi làm, 1 khi mới vào nghề, 2 sau khi thăng chức.
var job_level: int = 0

## Nghề đã từng làm nhưng nay mất rồi. Người thất nghiệp mang dòng này thì
## không phải kẻ chưa từng đi làm, mà là một người cũ của nghề đó.
var former_job: String = ""

## Lương mỗi lượt của công việc hiện tại.
var salary: int = 0

## Điểm uy tín NGHỀ NGHIỆP, riêng cho công việc đang làm. Cư xử sai trong lúc
## làm thì trừ, cư xử đúng thì cộng; hết điểm là mất việc.
var career: int = 0

## Kĩ năng bị động đã mở, ví dụ RESPECTABLE.
var passives: Array[String] = []

## Việc đang giữ chân người chơi: loại việc và còn mấy lượt nữa mới xong. Trong
## những lượt này người chơi không đi sang ô khác được.
var busy_kind: String = ""
var busy_left: int = 0

## Những mẩu nội dung đã trải qua, xếp theo từng danh sách: khoá -> mảng id.
## Nội dung đã gặp thì lần sau không bốc lại nữa.
var seen: Dictionary = {}

var coord: Vector2i = Vector2i.ZERO

## Đói và khát. Cả hai bắt đầu ván ở 0 và tăng theo từng ô đi qua, nên đi càng
## xa trong một lượt thì càng phải lo cái ăn cái uống.
##
## Thanh đói không bao giờ xuống dưới giá trị hiện tại của thanh khát: ăn mà
## chưa uống thì không nuốt nổi. Muốn hạ mức đói xuống thì phải hạ mức khát
## trước, còn khi khát tăng lên thì đói bị kéo lên theo.
var hunger: int = 0
var thirst: int = 0

## Tiền mặt đang cầm, tính bằng đô.
var money: int = 0

## Điểm uy tín công dân, đo mức ảnh hưởng của người này với xã hội.
var reputation: int = START_REPUTATION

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


## Đi bộ qua `tiles` ô thì tốn bao nhiêu điểm. Mỗi ô bốc riêng một lần trong
## khoảng WALK_COST_MIN..WALK_COST_MAX, nên cùng một quãng đường lượt này với
## lượt sau không tốn y hệt nhau.
##
## RNG do bên gọi truyền vào: giai đoạn Thực thi cần con số này giống nhau trên
## mọi máy nên không được dùng ngẫu nhiên toàn cục.
static func walk_cost(tiles: int, rng: RandomNumberGenerator) -> int:
	var total := 0
	for i in tiles:
		total += rng.randi_range(WALK_COST_MIN, WALK_COST_MAX)
	return total


## Cái giá của việc đi lại: cùng một số điểm cộng vào cả hai thanh, vì đi bộ
## thì vừa mất sức vừa mất nước.
##
## Mức đói mới được tính trước khi khát tăng, nếu không thì phần khát kéo đói
## lên sẽ bị cộng thêm một lần nữa.
func add_travel_cost(points: int) -> void:
	var wanted := hunger + points
	set_thirst(thirst + points)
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


# --- Tiền và uy tín --------------------------------------------------------

func earn(amount: int) -> void:
	money = maxi(money + amount, 0)


## Trả tiền. Không đủ thì không trừ đồng nào và trả về false.
func spend(amount: int) -> bool:
	if amount > money:
		return false
	money -= amount
	return true


func change_reputation(delta: int) -> void:
	reputation = clampi(reputation + delta, 0, REPUTATION_MAX)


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


# --- Nghề nghiệp, việc đang làm và bộ nhớ nội dung ------------------------

## Đã đi làm chưa. Người chưa có việc mới được nhận trợ cấp thất nghiệp.
func has_job() -> bool:
	return job != NO_JOB


func has_passive(passive: String) -> bool:
	return passives.has(passive)


func add_passive(passive: String) -> void:
	if not passives.has(passive):
		passives.append(passive)


## Đang bị một việc giữ chân tại chỗ hay không.
func is_busy() -> bool:
	return busy_left > 0


## Nhận một việc kéo dài `turns` lượt. Trong ngần ấy lượt người chơi không rời
## khỏi ô được, mỗi lượt sẽ có một buổi để giải quyết.
func start_busy(kind: String, turns: int) -> void:
	busy_kind = kind
	busy_left = maxi(turns, 0)


## Trừ một lượt của việc đang làm. Trả về true nếu đây là lượt cuối cùng.
func spend_busy_turn() -> bool:
	if busy_left <= 0:
		return false
	busy_left -= 1
	if busy_left > 0:
		return false
	busy_kind = ""
	return true


func has_seen(list_key: String, id: String) -> bool:
	return (seen.get(list_key, []) as Array).has(id)


## Ghi nhận đã trải qua một mẩu nội dung, để lần sau không gặp lại nó nữa.
func mark_seen(list_key: String, id: String) -> void:
	if id.is_empty():
		return
	if not seen.has(list_key):
		seen[list_key] = []
	var list: Array = seen[list_key]
	if not list.has(id):
		list.append(id)


func add_item(item_id: String, name_: String, count: int = 1) -> void:
	for item: Dictionary in inventory:
		if item["id"] == item_id:
			item["count"] += count
			return
	inventory.append({"id": item_id, "name": name_, "count": count})
