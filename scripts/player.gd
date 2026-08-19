class_name Player
extends RefCounted

## Hồ sơ một người tham gia, tạo ngay khi nhân vật được sinh ra trên bản đồ.

## Mức tối đa của thanh đói và thanh khát lúc mới vào ván. Rèn luyện ở trung tâm
## thể thao thì nới ra được, nên con số thật của từng người nằm ở `vital_limit`.
const VITAL_MAX := 100

## Điểm mạng. Ai cũng vào ván với ba trái tim, mỗi trái tim đáng 100 điểm nên
## một trái tim mất được theo từng phần tư — 25, 50, 75 rồi mới hết hẳn.
##
## Điểm mạng đếm bằng PHẦN TRĂM chứ không bằng số trái tim: mọi nguồn tổn thất
## đều ghi vào cùng một thang, nên hai vết thương nhẹ cộng lại đúng bằng một vết
## nặng, không có chỗ nào làm tròn mất phần lẻ.
const HEARTS := 3
const HEART := 100
const LIFE_MAX := HEARTS * HEART

## Đói và khát cùng chạm trần thì mất trọn một trái tim. Đây là nguồn tổn thất
## duy nhất không đi qua trạng thái bất lợi.
const STARVATION_DAMAGE := HEART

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

## Kĩ năng bị động VÕ THUẬT: 100% chiến thắng khi chống/đuổi cướp, mỗi lần
## thành công +20 Uy tín công dân. Học tại Khóa học kỹ năng miễn phí.
const MARTIAL_ARTS := "martial_arts"

## Kĩ năng bị động TINH MẮT: tầm nhìn tạm thời 3×3 quanh vị trí hiện tại.
## Không tính là khám phá, ô rời phạm vi sẽ tối trở lại. Học tại Khóa học kỹ
## năng miễn phí.
const KEEN_EYE := "keen_eye"

## Kĩ năng bị động SƠ CỨU NHANH: tự chữa ngay trạng thái bất lợi cấp 1–3
## (Nhẹ, Trung bình, Nặng), không chữa được cấp 4 (Rất nặng). Học tại Khóa
## học kỹ năng miễn phí.
const FIRST_AID := "first_aid"

## Người mang SẢI CHÂN DÀI đi bộ tốn bao nhiêu phần so với người thường. Đi 3 ô
## với hệ số này tốn xấp xỉ đúng bằng đi 2 ô hồi chưa rèn — đi xa thêm một ô mà
## không mệt thêm, chứ không phải được thêm một ô miễn phí.
const LONG_STRIDE_COST := 2.0 / 3.0

## Đang bận việc gì trong những lượt bị giữ chân.
const BUSY_COURSE := "course"       ## đang theo một khóa học
const BUSY_WORK := "work"           ## đang trong ca làm của nghề
const BUSY_TRAINING := "training"   ## đang theo một chương trình rèn luyện thể lực
const BUSY_TREATMENT := "treatment" ## đang nằm viện chữa trạng thái bất lợi

## Ba loại ghi chú mà người chơi có thể tự gắn lên một ô chưa khám phá. Chúng
## chỉ là trí nhớ cá nhân, không tham gia vào luật của lượt và không nói gì về
## nội dung thật của ô.
const TILE_FLAG_BUILDING := "building"
const TILE_FLAG_NEUTRAL_EVENT := "neutral_event"
const TILE_FLAG_HAZARD_EVENT := "hazard_event"
const TILE_FLAG_KINDS: Array[String] = [
	TILE_FLAG_BUILDING,
	TILE_FLAG_NEUTRAL_EVENT,
	TILE_FLAG_HAZARD_EVENT,
]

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

## Điểm mạng còn lại, tính bằng phần trăm của một trái tim. Vào ván là đủ ba
## trái tim; xem chú thích của LIFE_MAX về chuyện vì sao không đếm bằng trái tim.
##
## Con số này CHỈ ĐI XUỐNG. Không có thuốc, không có bữa ăn, không có ca điều trị
## nào hồi lại được điểm mạng đã mất — bệnh viện chỉ gỡ trạng thái bất lợi để nó
## thôi ăn tiếp, chứ phần đã mất thì mất rồi. Vì vậy ba trái tim là toàn bộ vốn
## liếng của một ván.
var life: int = LIFE_MAX

## Tiền mặt đang cầm, tính bằng đô.
var money: int = 0

## Điểm uy tín công dân, đo mức ảnh hưởng của người này với xã hội.
var reputation: int = START_REPUTATION

## Túi đồ. Mỗi vật phẩm: { "id": String, "name": String, "count": int }, hàng
## mua qua điện thoại mang thêm "hunger"/"thirst" là tác dụng lúc đem ra dùng.
var inventory: Array[Dictionary] = []

## Bao nhiêu món vừa về túi mà chưa mở ra xem. Chấm báo trên biểu tượng túi đọc
## con số này; mở túi ra là về 0.
var fresh_goods: int = 0

## Những bài trên BUBBLE do chính người này viết: mã bài -> true.
##
## Nằm ở đây chứ không nằm trong bài, vì bài ẩn danh thì trên bảng tin không được
## có một dấu vết nào của tác giả. Dùng để chặn người viết bấm tán thành hay phản
## đối chính bài mình — kể cả bài ẩn danh, nơi bảng tin không biết ai viết.
var authored: Dictionary = {}

## Nhật ký hoạt động, mới nhất nằm đầu. Mỗi dòng:
## { "id": String, "date": String, "time": String, "coord": Vector2i,
##   "kind": String, "text": String, "shared": bool }
##
## Nhật ký dựng ở Giai đoạn Thực thi từ những con số bốc theo hạt giống ván nên
## máy nào cũng ghi ra đúng một cuốn như nhau — "id" cũng vậy, đánh số theo thứ
## tự ghi nên mọi máy gắn cùng một mã cho cùng một dòng.
var history: Array[Dictionary] = []

## Bộ đếm để gắn "id" cho từng dòng nhật ký mới. Chỉ dùng để phân biệt dòng nọ
## với dòng kia trong đúng lượt vừa đăng — khoá nút đăng lại của một dòng thì
## phải biết chắc đang khoá đúng dòng đó, không lẫn sang dòng khác trùng chữ.
var _history_seq: int = 0

## Những điều đã gặp ở ô đang đứng nhưng chưa vào nhật ký. Chuyện ở một ô chỉ
## được chốt lại khi người chơi đã rời khỏi đó.
var pending_here: Array[Dictionary] = []

var phone: Phone

## Hộp thư INBOX của ứng dụng FLOW, mới nhất nằm đầu. FLOW chỉ giữ thư hệ thống
## và thư cốt truyện; nó không còn là một nguồn giao nhiệm vụ.
##
## Thư bốc ở Giai đoạn Thực thi từ hạt giống ván nên máy nào cũng dựng ra đúng
## bấy nhiêu bức, không phải gửi gì qua mạng.
var mail: Array[Dictionary] = []

## Bảng nhiệm vụ của riêng người này: mọi việc đang được giao, đã xong hay đã
## hỏng, xếp theo thứ tự được giao. Nghề nghiệp, biến cố và công trình đưa việc
## vào đây, và `Missions` là lối duy nhất được ghi vào nó.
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

## Mã trạng thái -> còn mấy lượt nữa thì nó bắt đầu ăn vào điểm mạng. Nhận trạng
## thái nào thì đồng hồ của trạng thái ấy chạy từ `Statuses.grace_of`.
##
## Đồng hồ chạy hết thì trừ điểm mạng rồi ĐẶT LẠI chứ trạng thái không mất đi:
## chịu một trái tim để khỏi tốn tiền chữa là đường cụt, vì lượt sau nó lại đòi
## tiếp. Chỉ Bệnh viện mới gỡ được trạng thái ra.
var status_clock: Dictionary = {}

## Cờ tiến trình, ví dụ "has_verified_info".
var flags: Array[String] = []

## Trạng thái riêng của hệ thống biến cố trên đường. pending_road_event giữ biến
## cố đang chờ chọn action; history và completed hỗ trợ condition/cốt truyện sau này.
var pending_road_event: Dictionary = {}
var event_history: Array[Dictionary] = []
var completed_road_events: Array[String] = []

## Biến cố không buộc dừng mà nhân vật đã đi ngang qua nhưng chưa dừng lại để
## xem. Khóa là tọa độ ô, giá trị giữ event/case đã bốc để lần quay lại không
## đổi thành một tình huống khác. BoardView dùng chính danh sách này để vẽ dấu !.
var marked_road_events: Dictionary = {}

## Hiệu ứng nhiều lượt dạng { type, value, duration, expires_turn, active,
## source_event_id }. Engine dọn các hiệu ứng hết hạn khi mở lượt mới.
var temporary_effects: Array[Dictionary] = []

## Những ô nhân vật đã tới, dùng làm trí nhớ bản đồ. Ô chưa tới thì người
## chơi không được thấy gì.
var discovered: Dictionary = {}

## Cờ ghi nhớ riêng của người chơi: tọa độ -> một trong TILE_FLAG_KINDS. Dữ
## liệu này không được dùng để khám phá ô, bốc sự kiện hay xác nhận thông tin từ
## BUBBLE; nó chỉ phục vụ cách bàn ô của chính người chơi này được vẽ.
var tile_flags: Dictionary = {}

## Những ô mới chỉ NHÌN THẤY chứ chưa từng đặt chân lên: vùng quanh nhà trọ mà
## người đang trú nhìn ra được từ cửa sổ. Đây là trí nhớ đi mượn — hết hợp đồng
## thuê là trả lại, những ô này tối trở lại như chưa từng biết tới.
##
## Nằm riêng khỏi `discovered` chính là để chỗ mượn và chỗ của mình không lẫn
## vào nhau: ô đã tự đặt chân tới thì hết hợp đồng vẫn còn đó.
var glimpsed: Dictionary = {}

## Hợp đồng thuê phòng ở Nhà trọ đang còn hiệu lực, rỗng khi không thuê gì:
## { "coord": Vector2i, "left": int, "inside": bool }.
##
## `left` đếm xuống mỗi lượt kể cả những lượt đi vắng — thuê là thuê một quãng
## thời gian. `inside` mới là chỗ nói người chơi có đang ở trong phòng lúc này
## hay không, và mọi quyền lợi của nhà trọ đều gắn vào nó. Xem `RentHouseEvent`.
var rent: Dictionary = {}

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


## Đặt chân lên một ô. Ô nào từng chỉ nhìn nhờ qua cửa sổ nhà trọ thì tới đây
## thành của mình hẳn: đã tự đi tới rồi thì hết hợp đồng cũng không mất nữa.
func discover(at: Vector2i) -> void:
	discovered[at] = true
	glimpsed.erase(at)
	# Đã tự đặt chân tới thì dự đoán cũ hoàn thành vai trò của nó. Nội dung thật
	# của ô từ đây được vẽ thay cho cờ ghi nhớ.
	tile_flags.erase(at)


## Nhìn thấy một ô từ xa mà chưa đặt chân lên. Trả về true nếu đây là lần đầu ô
## ấy hiện ra — ô đã biết rồi thì không có gì để mượn.
func glimpse(at: Vector2i) -> bool:
	if discovered.has(at) or glimpsed.has(at):
		return false
	glimpsed[at] = true
	return true


## Trả lại toàn bộ chỗ nhìn nhờ. Trả về số ô vừa tối trở lại.
func forget_glimpses() -> int:
	var count := glimpsed.size()
	glimpsed.clear()
	return count


func has_discovered(at: Vector2i) -> bool:
	return discovered.has(at) or glimpsed.has(at)


## Gắn hoặc đổi cờ của một ô còn kín. Trả false khi loại cờ không hợp lệ hoặc
## ô đã được nhìn thấy; dù thành công cũng tuyệt đối không ghi vào `discovered`.
func set_tile_flag(at: Vector2i, kind: String) -> bool:
	if has_discovered(at) or not TILE_FLAG_KINDS.has(kind):
		return false
	tile_flags[at] = kind
	return true


func clear_tile_flag(at: Vector2i) -> void:
	tile_flags.erase(at)


func tile_flag(at: Vector2i) -> String:
	return String(tile_flags.get(at, ""))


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


## Cộng cùng một số điểm vào cả hai thanh đói và khát. Dùng cho cái giá của việc
## đi lại (vừa mất sức vừa mất nước) lẫn cái giá từng lượt của một trạng thái
## bất lợi chưa chữa (Statuses.tick_of).
##
## Mức đói mới được tính trước khi khát tăng, nếu không thì phần khát kéo đói
## lên sẽ bị cộng thêm một lần nữa.
func spend_vitals(points: int) -> void:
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


## Vừa cạn sức vừa cạn nước cùng một lúc. Đây là lúc hai thanh thôi làm phiền
## mà bắt đầu lấy mạng.
func is_exhausted() -> bool:
	return is_starving() and is_parched()


## Trả giá xong thì hai thanh về lại vạch xuất phát.
##
## Không có bước này thì người chạm đỉnh sẽ đứng nguyên ở 100/100 và mất tim đều
## đặn mỗi lượt cho tới lúc bị loại, chẳng còn đường nào gỡ. Mất một trái tim là
## đủ đắt rồi; đổi lại người chơi được làm lại từ đầu.
##
## Hạ khát trước rồi mới hạ đói: sàn của thanh đói chính là thanh khát.
func recover_from_exhaustion() -> void:
	set_thirst(0)
	set_hunger(0)


# --- Điểm mạng -------------------------------------------------------------

## Còn mấy trái tim hiện trên màn hình. Một trái tim sứt mẻ vẫn là một trái tim,
## chỉ khi mất hết phần cuối cùng của nó thì số này mới tụt xuống.
func hearts_left() -> int:
	return int(ceil(float(life) / float(HEART)))


## Trái tim thứ `index` (đếm từ 0) đang đầy bao nhiêu phần, từ 0.0 tới 1.0. Giao
## diện vẽ nửa hay một phần tư trái tim đều dựa vào con số này.
func heart_fill(index: int) -> float:
	return clampf(float(life - index * HEART) / float(HEART), 0.0, 1.0)


## Mất `percent` phần trăm của một trái tim. Trả về số điểm thật sự mất — chỉ còn
## 25 điểm mà lãnh 100 thì mất 25, không có nợ điểm mạng.
##
## Không có hàm ngược lại: điểm mạng đã mất thì không hồi được (xem `life`).
func lose_life(percent: int) -> int:
	var taken := mini(maxi(percent, 0), life)
	life -= taken
	return taken


## Đã mất trái tim cuối cùng hoặc uy tín công dân rơi xuống dưới 0. Người này bị loại khỏi ván.
func is_dead() -> bool:
	return life <= 0 or reputation < 0


## Còn ở trong ván hay không. Người đã bị loại vẫn còn trong danh sách người
## chơi — cả bàn vẫn thấy tên họ — nhưng không còn nước đi nào nữa.
func is_playing() -> bool:
	return not is_dead()


## Dọn sạch những gì thế giới còn đang giữ của người vừa bị loại: việc đang làm,
## nghề nghiệp, trạng thái bất lợi. Không dọn thì cái quán vẫn nhận họ là nhân
## viên, phiên chợ vẫn trả họ lương, và trạng thái vẫn tiếp tục chạy đồng hồ cho
## một người không còn chơi nữa.
##
## Vị trí thì GIỮ NGUYÊN: quân cờ của họ được nhấc khỏi bàn (`Tile.occupants`)
## nhưng toạ độ vẫn còn để bảng thông tin và nhật ký cũ đọc được.
func eliminate() -> void:
	life = 0
	busy_kind = ""
	busy_left = 0
	busy_program = ""
	job = NO_JOB
	job_level = 0
	salary = 0
	career = 0
	work_state.clear()
	clear_statuses()
	# Cả căn phòng đang thuê lẫn vùng nhìn nhờ từ cửa sổ của nó: người đã rời ván
	# thì không còn giữ chỗ của ai, mà bản đồ của họ cũng thôi cần vùng mượn ấy.
	RentHouseEvent.clear(self)


# --- Đồng hồ của trạng thái bất lợi ----------------------------------------

## Trạng thái này còn mấy lượt nữa mới ăn vào điểm mạng.
func status_left(status: String) -> int:
	return int(status_clock.get(status, Statuses.grace_of(status)))


## Một lượt trôi qua với đám trạng thái đang mang. Trả về danh sách những cái vừa
## hết hạn: [{ "id": String, "damage": int, "hearts": int }].
##
## Ai được miễn một lượt đếm thì bên gọi quyết định — chỗ ấy mới biết người này
## đã tới được Bệnh viện hay chưa (`GameState.reached_hospital`).
func tick_statuses() -> Array[Dictionary]:
	var struck: Array[Dictionary] = []
	for status: String in statuses:
		var left := status_left(status) - 1
		if left > 0:
			status_clock[status] = left
			continue
		# Hết hạn: lấy điểm mạng rồi lên dây lại từ đầu. Trạng thái vẫn còn đó.
		status_clock[status] = Statuses.grace_of(status)
		struck.append({
			"id": status,
			"damage": Statuses.damage_of(status),
			"hearts": Statuses.hearts_of(status),
		})
	return struck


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
	reputation = mini(reputation + delta, REPUTATION_MAX)


func has_flag(flag: String) -> bool:
	return flags.has(flag)


func add_flag(flag: String) -> void:
	if not flags.has(flag):
		flags.append(flag)


func remove_flag(flag: String) -> void:
	flags.erase(flag)


func has_status(status: String) -> bool:
	return statuses.has(status)


## Dính thêm một trạng thái. Đồng hồ của nó bắt đầu chạy ngay từ đây, nên quỹ
## thời gian tới Bệnh viện tính từ đúng lượt nhận chứ không phải từ lượt sau.
func add_status(status: String) -> void:
	if statuses.has(status):
		return
	if FreeSkillCourse.has_first_aid(self) and FreeSkillCourse.can_first_aid_cure(status):
		# Kỹ năng Sơ cứu nhanh: tự động chữa ngay trạng thái cấp 1–3 mà không cần vào bệnh viện
		return
	statuses.append(status)
	status_clock[status] = Statuses.grace_of(status)


## Lùi thời điểm một trạng thái bất lợi kích hoạt trừ mạng. Chỉ dùng cho những
## trạng thái đã có trên người chơi; không tự tạo lại trạng thái đã được chữa.
func delay_status(status: String, turns: int = 1) -> void:
	if not statuses.has(status) or turns <= 0:
		return
	status_clock[status] = status_left(status) + turns


func remove_status(status: String) -> void:
	statuses.erase(status)
	status_clock.erase(status)


## Sạch mọi trạng thái, dùng khi xuất viện. Đồng hồ phải dọn cùng, để lần sau
## dính lại đúng trạng thái ấy thì nó chạy từ đầu chứ không nối tiếp lần trước.
func clear_statuses() -> void:
	statuses.clear()
	status_clock.clear()


# --- Nghề nghiệp, việc đang làm và bộ nhớ nội dung ------------------------

## Đã đi làm chưa. Người chưa có việc mới được nhận trợ cấp thất nghiệp.
func has_job() -> bool:
	return job != NO_JOB


func has_passive(passive: String) -> bool:
	return passives.has(passive)


func add_passive(passive: String) -> void:
	if not passives.has(passive):
		passives.append(passive)


## Gỡ một kĩ năng bị động. Dùng cho những kĩ năng do NGHỀ cấp: thôi nghề là thôi
## kĩ năng. Kĩ năng rèn được ở trung tâm thể thao thì không đi lối này — cái đó
## là của thân thể người chơi, mất việc cũng không mất đi.
func remove_passive(passive: String) -> void:
	passives.erase(passive)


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


const SEEN_BUBBLE := "bubble"


func has_seen_bubble_post(post_id: String) -> bool:
	return has_seen(SEEN_BUBBLE, post_id) or authored.has(post_id)


func mark_bubble_post_seen(post_id: String) -> void:
	mark_seen(SEEN_BUBBLE, post_id)


func mark_bubble_feed_seen(feed: Array) -> void:
	for post: Dictionary in feed:
		var pid: String = post.get("id", "")
		if not pid.is_empty():
			mark_seen(SEEN_BUBBLE, pid)


func unread_bubble_count(feed: Array) -> int:
	var count := 0
	for post: Dictionary in feed:
		var pid: String = post.get("id", "")
		if not pid.is_empty() and not has_seen_bubble_post(pid):
			count += 1
	return count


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
func store_goods(goods: Dictionary, count: int = 1) -> void:
	# Hàng vừa về thì đếm thêm một món chưa xem. Chấm báo trên túi đọc con số này,
	# y như chấm báo thư mới trên vỏ điện thoại.
	fresh_goods += count
	for item: Dictionary in inventory:
		if item["id"] == goods.get("id", ""):
			item["count"] += count
			return
	var entry := goods.duplicate()
	entry["count"] = count
	inventory.append(entry)


## Đã mở túi ra xem: chấm báo tắt đi.
func clear_fresh_goods() -> void:
	fresh_goods = 0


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
	entry["id"] = "hist:%d" % _history_seq
	_history_seq += 1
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
