class_name Player
extends RefCounted

## Hồ sơ một người tham gia, tạo ngay khi nhân vật được sinh ra trên bản đồ.

## Mức tối đa của thanh đói và thanh khát lúc mới vào ván. Rèn luyện ở trung tâm
## thể thao thì nới ra được, nên con số thật của từng người nằm ở `vital_limit`.
const VITAL_MAX := 100

## Cái giá của mỗi ô đi bộ, bốc lại cho từng ô trên lộ trình. Đi bộ chừng bảy
## tám ô là hết sạch một thanh, nên đường dài phải tính trước chuyện ăn uống.
const WALK_COST_MIN := 10
const WALK_COST_MAX := 15

## Đôi chân đi được nhiều nhất bấy nhiêu ô trong một lượt. Muốn đi xa hơn thì
## phải gọi xe trong ứng dụng ViVu và trả tiền cho từng ô — đó là chỗ đồng tiền
## đổi lấy quãng đường trong ván này.
const WALK_LIMIT := 2

## Rèn xong khóa thể lực thì đi được thêm một ô nữa mỗi lượt.
const LONG_STRIDE_LIMIT := 3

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

## Kĩ năng bị động NGƯỜI THẠO TIN: nhìn ra bài nào trên BUBBLE là tin thật, bài
## nào là tin giả. Nhận được khi trúng tuyển nhà truyền thông của tòa soạn.
const INFORMED := "informed"

## Kĩ năng bị động SẢI CHÂN DÀI: mỗi lượt đi bộ được 3 ô thay vì 2. Bốc được ở
## cuối khóa rèn luyện thể lực.
const LONG_STRIDE := "long_stride"

## Người mang SẢI CHÂN DÀI đi bộ tốn bao nhiêu phần so với người thường. Đi 3 ô
## với hệ số này tốn xấp xỉ đúng bằng đi 2 ô hồi chưa rèn — đi xa thêm một ô mà
## không mệt thêm, chứ không phải được thêm một ô miễn phí.
const LONG_STRIDE_COST := 2.0 / 3.0

## Đang bận việc gì trong những lượt bị giữ chân.
const BUSY_COURSE := "course"       ## đang theo một khóa học
const BUSY_WORK := "work"           ## đang trong ca làm của nghề
const BUSY_TRAINING := "training"   ## đang theo một chương trình rèn luyện thể lực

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

## Đã gắn bó với công việc hiện tại bao nhiêu lượt. Mỗi nghề có một nhiệm kỳ,
## đi hết nhiệm kỳ là tới lúc khép lại chặng đường đó.
var job_turns: int = 0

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

## Việc đang giữ chân thuộc chương trình nào, khi một công trình có nhiều chương
## trình cùng khoá chân người chơi — ví dụ khóa rèn luyện và ngày hội sức khỏe
## của trung tâm thể thao.
var busy_program: String = ""

## Trạng thái riêng của công việc đang làm, do chính nghề ấy định nghĩa. Nghề nào
## cần nhớ gì giữa các lượt thì cất vào đây: menu đang treo trên Ngon Go và đơn
## hàng đang giao của Nhân viên quán ăn nằm ở chỗ này.
##
## Chỉ Giai đoạn Thực thi mới ghi vào đây, và ghi từ những con số bốc theo hạt
## giống ván, nên máy nào cũng dựng ra đúng một trạng thái như nhau. Mất việc thì
## dọn sạch.
var work_state: Dictionary = {}

## Mức trần thật của thanh đói và thanh khát của riêng người này. Ai cũng vào ván
## ở VITAL_MAX; rèn luyện thể lực thì nới ra được.
var vital_limit: int = VITAL_MAX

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

## Túi đồ. Mỗi vật phẩm: { "id": String, "name": String, "count": int }, hàng
## mua qua điện thoại mang thêm "hunger"/"thirst" là tác dụng lúc đem ra dùng.
var inventory: Array[Dictionary] = []

## Nhật ký hoạt động, mới nhất nằm đầu. Mỗi dòng:
## { "date": String, "time": String, "coord": Vector2i, "kind": String,
##   "text": String, "shared": bool }
##
## Nhật ký dựng ở Giai đoạn Thực thi từ những con số bốc theo hạt giống ván nên
## máy nào cũng ghi ra đúng một cuốn như nhau.
var history: Array[Dictionary] = []

## Những điều đã gặp ở ô đang đứng nhưng chưa vào nhật ký. Chuyện ở một ô chỉ
## được chốt lại khi người chơi đã rời khỏi đó.
var pending_here: Array[Dictionary] = []

var phone: Phone

## Hộp thư INBOX của ứng dụng FLOW, mới nhất nằm đầu. Mỗi bức thư do
## `Inbox._open()` dựng ra; nhiệm vụ của người chơi cũng nằm ở đây chứ không có
## danh sách riêng — nhận việc trong trò chơi này là đọc thư rồi trả lời.
##
## Thư bốc ở Giai đoạn Thực thi từ hạt giống ván nên máy nào cũng dựng ra đúng
## bấy nhiêu bức, không phải gửi gì qua mạng.
var mail: Array[Dictionary] = []

## Bảng nhiệm vụ của riêng người này: mọi việc đang được giao, đã xong hay đã
## hỏng, xếp theo thứ tự được giao. Nghề nghiệp, biến cố, công trình và hộp thư
## đều đưa việc vào đây, và `Missions` là lối duy nhất được ghi vào nó.
##
## Nhiệm vụ dựng ở Giai đoạn Thực thi từ những lời gọi giống nhau trên mọi máy
## nên bảng của một người trông y hệt nhau ở mọi chỗ, không phải gửi qua mạng.
var missions: Array[Mission] = []

## Góc đọc dành cho các UI/hệ thống mới; nguồn dữ liệu duy nhất vẫn là missions.
var active_tasks: Array[Mission]:
	get:
		return Missions.active(self)

## Alias đúng tên trong đặc tả tích hợp Task List về sau.
var activeTasks: Array[Mission]:
	get:
		return active_tasks

## Đếm số việc đã từng được giao cho người này, dùng để đánh mã nhiệm vụ. Đếm
## chứ không bốc ngẫu nhiên, để mã trên mọi máy trùng nhau.
var mission_serial: int = 0

## Biên nhận của những đơn Ngon Go đã tới tay, mới nhất nằm đầu. Mỗi tờ nhớ mình
## đặt món gì và thật ra nhận được món gì — quán gửi nhầm thì hai chỗ ấy lệch
## nhau, và đó là lúc nút báo lỗi đơn hàng trong ứng dụng có nghĩa lý.
var receipts: Array[Dictionary] = []

## Trạng thái nhân vật đang mang, ví dụ "mệt mỏi". Bệnh viện xử lý nhóm này.
var statuses: Array[String] = []

## Cờ tiến trình, ví dụ "has_verified_info".
var flags: Array[String] = []

## Trạng thái riêng của hệ thống biến cố trên đường. pending_road_event giữ biến
## cố đang chờ chọn action; history và completed hỗ trợ condition/cốt truyện sau này.
var pending_road_event: Dictionary = {}
var event_history: Array[Dictionary] = []
var completed_road_events: Array[String] = []

## Hiệu ứng nhiều lượt dạng { type, value, duration, expires_turn, active,
## source_event_id }. Engine dọn các hiệu ứng hết hạn khi mở lượt mới.
var temporary_effects: Array[Dictionary] = []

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


## Một lượt đi bộ của riêng người này dài nhất được mấy ô.
func walk_limit() -> int:
	return LONG_STRIDE_LIMIT if has_passive(LONG_STRIDE) else WALK_LIMIT


## Cái giá đi bộ của riêng người này, sau khi đã tính kĩ năng đã rèn được. Bốc số
## trước rồi mới nhân, để ai đi cùng quãng đường trong cùng một lượt cũng bốc ra
## cùng một dòng ngẫu nhiên.
func travel_cost(tiles: int, rng: RandomNumberGenerator) -> int:
	var raw := walk_cost(tiles, rng)
	if not has_passive(LONG_STRIDE):
		return raw
	return int(round(float(raw) * LONG_STRIDE_COST))


## Nới trần hai thanh đói khát. Thanh đang đầy thì vẫn đầy, chỗ nới ra là chỗ
## trống mới — người chơi dự trữ được nhiều hơn chứ không no lên ngay.
func raise_vital_limit(points: int) -> void:
	vital_limit = maxi(vital_limit + points, 1)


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
	hunger = clampi(value, hunger_floor(), vital_limit)


## Đổi mức khát cũng kéo thanh đói theo sàn mới: hạ khát thì mở đường cho đói
## hạ xuống, tăng khát thì đói bị đẩy lên cùng.
func set_thirst(value: int) -> void:
	thirst = clampi(value, 0, vital_limit)
	hunger = clampi(hunger, hunger_floor(), vital_limit)


## Ăn: chỉ hạ được tới mức khát hiện tại, phần vượt quá coi như bỏ phí.
func relieve_hunger(amount: int) -> void:
	set_hunger(hunger - amount)


func relieve_thirst(amount: int) -> void:
	set_thirst(thirst - amount)


func is_starving() -> bool:
	return hunger >= vital_limit


func is_parched() -> bool:
	return thirst >= vital_limit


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


# --- Hộp thư ---------------------------------------------------------------

## Nhận một bức thư vào hộp. Thư mới nhất nằm đầu như mọi danh sách khác trong
## điện thoại.
func receive_letter(letter: Dictionary) -> void:
	mail.push_front(letter)


## Việc đang làm trên bảng nhiệm vụ. Hộp thư chỉ là một trong những nơi giao
## việc, nên câu hỏi "tôi đang mắc việc gì" phải hỏi thẳng bảng nhiệm vụ.
func quests() -> Array[Mission]:
	return Missions.active(self)


func add_item(item_id: String, name_: String, count: int = 1) -> void:
	for item: Dictionary in inventory:
		if item["id"] == item_id:
			item["count"] += count
			return
	inventory.append({"id": item_id, "name": name_, "count": count})


## Bỏ vào túi một món vừa mua. Món mang theo luôn cả tác dụng của nó, để lúc
## đem ra dùng không phải dò lại bảng giá — đồ đã nằm trong túi thì cái bụng
## của người chơi mới là chỗ quyết định, không phải thực đơn ngoài hàng.
func store_goods(goods: Dictionary) -> void:
	for item: Dictionary in inventory:
		if item["id"] == goods.get("id", ""):
			item["count"] += 1
			return
	var entry := goods.duplicate()
	entry["count"] = 1
	inventory.append(entry)


func find_item(item_id: String) -> Dictionary:
	for item: Dictionary in inventory:
		if item["id"] == item_id:
			return item
	return {}


## Lấy một món ra khỏi túi. Trả về chính món đó, hoặc rỗng nếu túi không có.
func take_item(item_id: String) -> Dictionary:
	for i in inventory.size():
		var item: Dictionary = inventory[i]
		if item["id"] != item_id:
			continue
		item["count"] -= 1
		if item["count"] <= 0:
			inventory.remove_at(i)
		return item
	return {}


func item_count() -> int:
	var total := 0
	for item: Dictionary in inventory:
		total += int(item.get("count", 0))
	return total


# --- Nhật ký hoạt động -----------------------------------------------------

## Ghi thêm một dòng vào nhật ký. Dòng mới nhất nằm đầu danh sách.
func remember(entry: Dictionary) -> void:
	history.push_front(entry)


## Ghi nhận một điều gặp phải ở ô đang đứng. Nó chưa vào nhật ký ngay: chừng
## nào người chơi còn ở đây thì chuyện vẫn đang diễn ra, phải rời khỏi ô rồi nó
## mới thành một mẩu ký ức có đầu có cuối.
##
## Đứng lì ở một ô mấy lượt thì cũng chỉ ghi một lần cho mỗi chuyện: ngày giờ
## giữ nguyên của lần đầu gặp, vì đó mới là lúc chuyện xảy ra.
func note_here(note: Dictionary) -> void:
	for existing: Dictionary in pending_here:
		if existing.get("text", "") == note.get("text", ""):
			return
	pending_here.append(note)


## Dọn hết những điều đang ghi dở ở ô vừa rời khỏi và trả chúng về cho bên gọi
## đưa vào nhật ký.
func flush_here() -> Array[Dictionary]:
	var notes := pending_here.duplicate()
	pending_here.clear()
	return notes
