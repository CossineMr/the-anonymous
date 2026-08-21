extends Node

## Trạng thái ván chơi và vòng lặp lượt.
##
## Trò chơi chạy theo lượt đồng thời: trong một lượt, mọi người cùng suy nghĩ
## và chốt đúng một quyết định. Quyết định đã chốt KHÔNG làm thay đổi thế giới
## ngay; tất cả chỉ được thực thi cùng lúc ở Giai đoạn Thực thi cuối lượt, nên
## không ai có lợi thế vì bấm nhanh hơn.
##
## Mọi thứ hiển thị cho người chơi phải đi qua `observe()`. Bản đồ đầy đủ nằm
## ở đây nhưng không được đưa thẳng ra giao diện.

signal game_started(board: Board)
signal round_started(round_number: int)
signal intent_recorded(player_id: String)
signal round_executed(results: Array)

## Một người vừa mất trái tim cuối cùng và rời ván.
signal player_eliminated(player_id: String)

## Không còn ai trong ván nữa.
signal match_over()

## Một ca làm ở quán ăn vừa được chấm xong, trên mọi máy cùng lúc.
signal shift_resolved(player_id: String, result: Dictionary)

## Một báo cáo của Bộ Công an vừa được giải quyết tức thời.
signal player_report_resolved(reporter_id: String, target_id: String, result: Dictionary)

const REPORT_COST := 20
const FALSE_REPORT_PENALTY := 30
const SELF_SCAN_COST := 140
const SELF_SCAN_COOLDOWN_ROUNDS := 3

## Thời gian chạy hoạt ảnh cho mỗi ô đi qua. Giai đoạn Thực thi kéo dài đúng
## bằng thời gian hoạt ảnh cần, nên con số này quyết định lượt nhanh hay chậm.
## Đi bộ chỉ vài ô nên nhanh; chuyến xe dài thì lượt lâu hơn hẳn.
const MOVE_STEP_SECONDS := 0.7

## Khoảng lặng ngắn sau khi hoạt ảnh chạy xong, trước khi mở lượt mới.
const EXECUTION_TAIL_SECONDS := 0.4

## Mỗi bước của một quy trình nhiều bước (ví dụ vòng tuyển dụng) chạy chừng này
## giây. Chậm hẳn lại như vậy thì mỗi bước mới ra dáng một vòng xét duyệt đang
## được cân nhắc, chứ không phải một danh sách chớp qua trong nháy mắt.
const PROCESS_STEP_SECONDS := 1.8

## Việc bốc nội dung của sự kiện trường học, dùng làm hạt giống cho event_rng.
const SCHOOL_PURPOSE := "truong"

## Việc bốc nội dung của sự kiện tòa soạn.
const NEWSROOM_PURPOSE := "toasoan"

## Việc bốc nội dung của sự kiện trung tâm thể thao.
const SPORTS_PURPOSE := "theethao"

## Việc bốc nội dung của sự kiện quán ăn, gồm cả ca làm của nhân viên quán.
const RESTAURANT_PURPOSE := "quanan"

## Việc bốc nội dung của sự kiện cửa hàng thức ăn nhanh.
const FASTFOOD_PURPOSE := "annhanh"

## Việc bốc nội dung của sự kiện quán nước vỉa hè.
const TEA_STALL_PURPOSE := "quannuoc"

## Việc bốc nội dung của sự kiện quán cà phê.
const CAFE_PURPOSE := "caphe"

## Việc bốc nội dung của sự kiện bệnh viện.
const HOSPITAL_PURPOSE := "benhvien"

## Việc bốc nội dung của sự kiện nhà trọ.
const RENT_PURPOSE := "nhatro"

## Việc bốc thư gửi tới hộp thư INBOX của một người.
const MAIL_PURPOSE := "thu"

## Giá một chuyến xe của dịch vụ tài xế online: cứ thêm một ô vào lộ trình là
## cộng thêm chừng này tiền, không có giá mở cửa. Tính thẳng như vậy thì người
## chơi nhìn lộ trình đang vẽ là nhẩm ra tiền, không phải đoán.
const RIDE_FARE_PER_TILE := EconomyRules.RIDE_FARE_PER_TILE

## Buổi học của khóa cộng đồng — không phải một lựa chọn, chỉ là lượt học trôi
## qua, nên nó không nằm trong danh mục hành động của công trình.
const ACT_CLASS := "school_class"

## Những việc làm được qua điện thoại trong một lượt.
##
## Lấy đồ trong túi ra dùng thì không nằm ở đây: miếng ăn ngụm nước có tác dụng
## ngay lúc đưa lên miệng, xem `consume_item()`.
const ORDER_BUY := TurnOrderKinds.BUY
const ORDER_POST := TurnOrderKinds.POST
const ORDER_MAIL := TurnOrderKinds.MAIL         ## trả lời một bức thư trong hộp thư INBOX
const ORDER_DISLIKE := TurnOrderKinds.DISLIKE   ## phản đối một bài trên BUBBLE
const ORDER_MISSION := TurnOrderKinds.MISSION   ## trả lời một việc trên bảng nhiệm vụ
const ORDER_LIKE := TurnOrderKinds.LIKE         ## tán thành một bài trên BUBBLE
const ORDER_SOS := TurnOrderKinds.SOS           ## gọi xe cấp cứu, tỉnh dậy ở bệnh viện
const ORDER_LINK := TurnOrderKinds.LINK          ## mở một đường dẫn kèm trong thư INBOX
const ORDER_COS_INFECT := TurnOrderKinds.COS_INFECT ## công cụ kiểm thử của chủ phòng
const ORDER_COS_CLEANSE := TurnOrderKinds.COS_CLEANSE

## Ba cách trả lời một việc trên bảng nhiệm vụ. Chúng đi kèm quyết định của lượt
## chứ không chiếm chỗ của nó, và chỉ thành sự thật ở Giai đoạn Thực thi.
const MISSION_ACCEPT := TurnOrderKinds.MISSION_ACCEPT    ## nhận việc
const MISSION_CLAIM := TurnOrderKinds.MISSION_CLAIM      ## tới lấy thưởng
const MISSION_ABANDON := TurnOrderKinds.MISSION_ABANDON  ## bỏ một việc chưa nhận
const MISSION_LOYALTY := TurnOrderKinds.MISSION_LOYALTY  ## trao Uy tín ở nhiệm vụ COS cuối

## Một lượt tán thành hay phản đối đổi bấy nhiêu uy tín của người đăng. Nhà
## truyền thông phản đối thì nặng hơn hẳn: cả bàn biết họ là ai và biết họ có
## nghề nhìn ra tin thật tin giả, nên tiếng nói của họ có sức nặng khác.
const LIKE_WEIGHT := BubbleRules.LIKE_WEIGHT
const DISLIKE_WEIGHT := BubbleRules.DISLIKE_WEIGHT
## Giữ đúng tỉ lệ gấp ba của bản trước (1 và 3) sau khi mức nền lên 5.
const DISLIKE_WEIGHT_COMMUNICATOR := BubbleRules.DISLIKE_WEIGHT_COMMUNICATOR

## Hai kiểu bài người chơi đăng lên mục BUBBLE.
const POST_TILE := BubbleRules.POST_TILE   ## vị trí và những gì thấy được ở một ô
const POST_LOG := BubbleRules.POST_LOG     ## một chuyện mình đã trải qua, chép từ nhật ký

## Một lượt chỉ đăng được chừng này bài lên BUBBLE. Giao diện dùng con số này để
## báo phần còn lại, còn check_orders() kiểm tra lại ở tầng trạng thái ván.
const POST_LIMIT := BubbleRules.POST_LIMIT

## Tên hiện lên thay cho tên thật khi người chơi đăng ẩn danh.
const ANONYMOUS_NAME := BubbleRules.ANONYMOUS_NAME

## Bảng tin giữ lại chừng này mẩu gần nhất. Ván dài thì phần đuôi chẳng ai đọc,
## mà giữ hết thì mỗi máy phải ôm một danh sách lớn dần mãi.
const FEED_LIMIT := BubbleRules.FEED_LIMIT

## Các loại dòng trong nhật ký hoạt động.
const LOG_MOVE := "move"      ## lộ trình của một lượt
const LOG_PLACE := "place"    ## chuyện gặp ở một ô, chốt lại khi đã rời đi
const LOG_SHOP := "shop"      ## mua bán qua điện thoại
const LOG_BAG := "bag"        ## lấy đồ trong túi ra dùng
const LOG_MEET := "meet"      ## chạm mặt người chơi khác
const LOG_POST := "post"      ## bài đã đăng lên bảng tin
const LOG_EVENT := "event"    ## lựa chọn hành động đề xuất khi gặp biến cố trên đường
const LOG_MISSION := "mission" ## thành tích vừa hoàn thành một nhiệm vụ

## Màu quân cờ, gán theo thứ tự người chơi tham gia.
const PLAYER_COLORS: Array[Color] = [
	Color("#e8b04b"),
	Color("#5bc0eb"),
	Color("#e8685d"),
	Color("#7fc97f"),
	Color("#c48fd9"),
	Color("#e89ab8"),
	Color("#7f8fe0"),
	Color("#d9d055"),
]

enum Phase {
	PLANNING,   ## Mọi người đang suy nghĩ và chốt quyết định
	EXECUTING,  ## Đang thực thi đồng loạt, không nhận thêm quyết định
}

var catalog: Catalog
var board: Board
var world: WorldState
var road_events: RoadEventEngine

## Hạt giống của ván. Giữ lại để dựng những lần bốc ngẫu nhiên giữa ván sao cho
## mọi máy ra cùng kết quả.
var match_seed: int = 0

var players: Dictionary = {}            ## player_id -> Player
var player_order: Array[String] = []    ## thứ tự tham gia, dùng để duyệt xác định
var round_number: int = 1
var phase: Phase = Phase.PLANNING

var cos_invite_queue: Array[String] = []
var cos_invite_target: String = ""
var cos_invite_round_sent: int = 0

## Các loại bẫy COS đã bốc trong chu kỳ hiện tại. Dùng chung cho cả ván để năm
## lần giao liên tiếp không trùng loại; CosRecruitment xóa khi chu kỳ cạn.
var cos_trap_drawn_ids: Array[String] = []

## Thông báo bẫy đã nổ được giữ qua ranh giới lượt. Không ghi thẳng vào
## round_notices trong Giai đoạn Thực thi vì bảng ấy được dọn khi mở lượt mới.
var cos_trap_trigger_notices: Dictionary = {}

## Quyết định đã chốt của lượt này: player_id -> TurnIntent. Bên chủ ván giữ
## bản đầy đủ; máy khách chỉ giữ quyết định của chính mình.
var intents: Dictionary = {}

## Ai đã chốt xong lượt. Danh sách này được đồng bộ cho mọi máy để hiển thị
## tiến độ, nhưng nội dung quyết định thì không.
var confirmed: Array[String] = []

## Lựa chọn đang dở, chưa bấm xác nhận. Hết giờ suy nghĩ thì bản nháp này vẫn
## được đem đi thực thi, nên người chơi chọn xong đường là đủ.
var drafts: Dictionary = {}

## Giai đoạn Thực thi của lượt vừa rồi kéo dài bao lâu, tính từ hoạt ảnh dài
## nhất phải chạy.
var execution_seconds: float = 0.0

## Thời lượng thực thi thật sự cần cho hoạt ảnh, không tính 20 giây làm bù ở quầy.
## Lobby dùng mốc này để bỏ phần chờ thừa ngay khi ca làm bù cuối cùng hoàn tất.
var execution_base_seconds: float = 0.0

## Mục BUBBLE của ứng dụng FLOW: những bài do chính người chơi đăng lên, mới
## nhất nằm đầu. Mỗi bài:
## { "author": String, "anonymous": bool, "date": String, "time": String,
##   "coord": Vector2i hoặc null, "place": String, "text": String }
##
## Bảng tin này là của chung cả bàn: nó chỉ được viết thêm ở Giai đoạn Thực thi
## từ những con số bốc theo hạt giống ván, nên máy nào cũng dựng ra đúng một
## bảng như nhau mà không cần gửi gì qua mạng.
var feed: Array[Dictionary] = []

## Số bài đã từng lên bảng tin, dùng để đánh mã cho từng bài. Đếm chứ không dựng
## mã từ tên người đăng, để bài ẩn danh không lộ chủ nhân qua chính cái mã của nó.
var _feed_serial: int = 0

## Lời báo dành riêng cho từng người ở đầu lượt mới, ví dụ quyết định thôi việc
## hay ngày cuối ở trường: player_id -> { title, text, label }. Dọn sạch mỗi khi
## mở lượt.
var round_notices: Dictionary = {}

## Lượt vừa khép lại đã lấy đi điểm mạng của ai: player_id -> câu kể lại vì sao.
##
## Khác `round_notices` ở chỗ nó không chặn màn hình: mất điểm mạng thì hàng trái
## tim đã tự vơi đi trước mắt rồi, câu này chỉ nói rõ tại cái gì. Dọn sạch mỗi
## khi mở lượt.
var life_notices: Dictionary = {}

## Lượt này hộp thư của ai nhận được mấy bức: player_id -> số thư. Giao diện đọc
## để nhắc một câu, vì thư nằm trong điện thoại chứ không tự hiện ra. Dọn sạch
## mỗi khi mở lượt.
var mail_arrivals: Dictionary = {}

## Lượt này ai được giao thẳng mấy việc mới: player_id -> số nhiệm vụ. Chỉ đếm
## việc do các hệ thống trong ván giao tận tay; việc mời qua hộp thư thì đã có
## lời nhắc của hộp thư rồi. Dọn sạch mỗi khi mở lượt.
var mission_arrivals: Dictionary = {}

var commerce: CommerceSystem = CommerceSystem.new()
var shifts: ShiftSystem = ShiftSystem.new()

var shifts_done: Dictionary:
	get: return shifts.shifts_done
	set(v): shifts.shifts_done = v

var shift_overtime: Dictionary:
	get: return shifts.shift_overtime
	set(v): shifts.shift_overtime = v

var restaurant_orders: Array[Dictionary]:
	get: return commerce.restaurant_orders
	set(v): commerce.restaurant_orders = v

var fastfood_orders: Array[Dictionary]:
	get: return commerce.fastfood_orders
	set(v): commerce.fastfood_orders = v

var tea_stall_orders: Array[Dictionary]:
	get: return commerce.tea_stall_orders
	set(v): commerce.tea_stall_orders = v

var cafe_orders: Array[Dictionary]:
	get: return commerce.cafe_orders
	set(v): commerce.cafe_orders = v

var deliveries: Array[Dictionary]:
	get: return commerce.deliveries
	set(v): commerce.deliveries = v

var _fresh_shop_orders: Array[Dictionary]:
	get: return commerce._fresh_shop_orders
	set(v): commerce._fresh_shop_orders = v

var _fresh_fast_orders: Array[Dictionary]:
	get: return commerce._fresh_fast_orders
	set(v): commerce._fresh_fast_orders = v

var _order_serial: int:
	get: return commerce._order_serial
	set(v): commerce._order_serial = v

var shop_dishes: Array:
	get: return commerce.shop_dishes
	set(v): commerce.shop_dishes = v

var shop_prices: Dictionary:
	get: return commerce.shop_prices
	set(v): commerce.shop_prices = v

var _shop_menu_round: int:
	get: return commerce._shop_menu_round
	set(v): commerce._shop_menu_round = v

var cos_last_order_changes: Array[Dictionary]:
	get: return commerce.cos_last_order_changes
	set(v): commerce.cos_last_order_changes = v


func _ready() -> void:
	catalog = Catalog.shared()
	road_events = RoadEventEngine.load_default()


## Khởi tạo trọn vẹn một ván mới: bản đồ, công trình cố định, người chơi,
## thời gian, rồi trạng thái thế giới.
##
## `player_defs` là mảng Dictionary dạng { "id": "p1", "name": "An" }. Nghề
## nghiệp do đây bốc ngẫu nhiên chứ người chơi không tự chọn.
func start_game(player_defs: Array, board_seed: int = 0, board_size: int = 0) -> void:
	if catalog == null:
		catalog = Catalog.shared()

	var rng := RandomNumberGenerator.new()
	rng.seed = board_seed
	match_seed = board_seed

	if board_size > 0:
		board = Board.custom(board_size, board_seed, catalog)
	else:
		board = Board.for_players(player_defs.size(), board_seed, catalog)

	# Mọi lệnh bẻ màn hình của ván trước. `Readout._bends` là static nên nó sống
	# qua cả lần chơi, không dọn thì ván mới mở ra đã có sẵn mấy con số nói dối.
	Readout.clear()

	players.clear()
	player_order.clear()
	intents.clear()
	drafts.clear()
	confirmed.clear()
	feed.clear()
	shifts.reset()
	commerce.reset()
	_feed_serial = 0
	execution_seconds = 0.0
	execution_base_seconds = 0.0
	round_number = 1
	phase = Phase.PLANNING

	var starts := board.random_coords(player_defs.size(), rng)
	for def: Dictionary in player_defs:
		var id: String = def.get("id", "")
		if id.is_empty() or players.has(id):
			push_warning("Bỏ qua người chơi thiếu id hoặc trùng id: %s" % def)
			continue
		var index := player_order.size()
		var at: Vector2i = starts[index] if index < starts.size() else Vector2i.ZERO
		# Ai cũng vào ván với hai bàn tay trắng: chưa nghề, chưa lương, sống bằng
		# trợ cấp cho tới khi tự đi xin được việc.
		var new_player := Player.create(id, def.get("name", id), Player.NO_JOB, at)
		new_player.color = PLAYER_COLORS[index % PLAYER_COLORS.size()]
		players[id] = new_player
		player_order.append(id)
		board.tile_at(at).add_occupant(id)

	world = WorldState.create(rng, board_seed)
	if road_events == null:
		road_events = RoadEventEngine.load_default()
	road_events.configure_board(board, match_seed)

	cos_invite_queue = player_order.duplicate()
	for i in range(cos_invite_queue.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: String = cos_invite_queue[i]
		cos_invite_queue[i] = cos_invite_queue[j]
		cos_invite_queue[j] = tmp
	cos_invite_target = ""
	cos_invite_round_sent = 0
	cos_trap_drawn_ids.clear()
	cos_trap_trigger_notices.clear()

	# Quán ăn treo menu ngay từ lượt đầu, chưa cần ai vào làm.
	_rotate_shop_menu()

	# Lượt 1 cũng là một kỳ trợ cấp, nên ai cũng vào ván với tiền sẵn trong túi.
	pay_subsidy()
	# Mở máy ra ở lượt đầu là đã có lời chào của FLOW nằm sẵn trong hộp thư.
	round_notices.clear()
	mission_arrivals.clear()
	_deliver_mail()

	for id: String in players:
		if FreeSkillCourse.has_keen_eye(players[id]):
			FreeSkillCourse.refresh_keen_eye_glimpses(players[id], board)

	game_started.emit(board)
	round_started.emit(round_number)


## Lượt này có phải kỳ phát trợ cấp không: lượt 1, 6, 11...
func is_subsidy_round(which_round: int) -> bool:
	return LifeRentSystem.is_subsidy_round(which_round)


## Phát trợ cấp nhà nước. Chỉ người chưa có việc mới được nhận: đã đi làm thì
## sống bằng lương của mình.
func pay_subsidy() -> void:
	LifeRentSystem.pay_subsidy(living(), players)


## Lương thực nhận một lượt của một người, sau khi đã tính luật cắt lương của
## chính nghề ấy. Mỗi nghề cắt một kiểu nên phải hỏi đúng nghề đó.
func wage_of(actor: Player) -> int:
	return EconomyRules.wage_of(actor)


## Thang uy tín nghề của nghề người này đang làm, và mốc bị cắt lương.
func career_max_of(actor: Player) -> int:
	return EconomyRules.career_max_of(actor)


func career_warning_of(actor: Player) -> int:
	return EconomyRules.career_warning_of(actor)


## Trả lương của lượt cho những ai đang có việc.
func pay_wages() -> void:
	LifeRentSystem.pay_wages(living(), players)


func player(player_id: String) -> Player:
	return players.get(player_id, null)


func is_running() -> bool:
	return board != null and not player_order.is_empty()


## Những ai còn nước đi. Người đã bị loại vẫn nằm trong `player_order` — cả bàn
## vẫn thấy tên và màu quân của họ — nên mọi vòng lặp nào có hệ quả lên thế giới
## đều phải duyệt danh sách này chứ không duyệt `player_order`.
func living() -> Array[String]:
	var out: Array[String] = []
	for id: String in player_order:
		if players[id].is_playing():
			out.append(id)
	return out


## Những công dân còn sống mà một người có thể chọn báo cáo. Không bao giờ đưa
## chính người báo cáo hoặc người đã bị loại vào danh sách.
func report_targets(reporter_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in living():
		if id == reporter_id:
			continue
		var target: Player = players[id]
		out.append({"id": id, "name": target.display_name, "color": target.color})
	return out


## Kiểm tra rồi giải quyết báo cáo ngay. Chỉ Lobby gọi hàm này để máy chủ có thể
## tuần tự hoá hai báo cáo cùng nhắm một người.
func apply_player_report(reporter_id: String, target_id: String) -> Dictionary:
	var reporter := player(reporter_id)
	var target := player(target_id)
	if reporter == null or not reporter.is_playing():
		return {"ok": false, "text": "Người báo cáo không còn trong ván."}
	if target == null or target_id == reporter_id or not target.is_playing():
		return {"ok": false, "text": "Công dân được chọn không còn có thể bị báo cáo."}
	if reporter.reputation < REPORT_COST:
		return {"ok": false, "text":
			"Bạn cần ít nhất %d điểm Uy tín công dân để gửi báo cáo." % REPORT_COST}

	# Khoản 20 điểm được thu đúng lúc báo cáo được xác nhận cuối cùng.
	reporter.change_reputation(-REPORT_COST)
	var correct := Cos.reportable(target)
	if correct:
		reporter.change_reputation(REPORT_COST)
		_eliminate_reported(target_id, reporter.display_name)
		var success := {
			"ok": true,
			"correct": true,
			"title": "Báo cáo chính xác",
			"text": "%s thuộc trạng thái Xám hoặc Đen và đã bị loại khỏi ván. " \
				+ "Bạn được hoàn lại %d điểm Uy tín công dân.",
			"target_name": target.display_name,
			"reputation": reporter.reputation,
		}
		success["text"] = String(success["text"]) % [target.display_name, REPORT_COST]
		player_report_resolved.emit(reporter_id, target_id, success)
		return success

	reporter.change_reputation(-FALSE_REPORT_PENALTY)
	if reporter.reputation < 0:
		_eliminate(reporter_id)
	var failed := {
		"ok": true,
		"correct": false,
		"title": "Báo cáo sai",
		"text": "%s thuộc trạng thái Trắng và không bị loại. Bạn mất tổng cộng " \
			+ "%d điểm Uy tín công dân: %d điểm phí báo cáo và %d điểm phạt thêm.",
		"target_name": target.display_name,
		"reputation": reporter.reputation,
	}
	failed["text"] = String(failed["text"]) % [target.display_name,
		REPORT_COST + FALSE_REPORT_PENALTY, REPORT_COST, FALSE_REPORT_PENALTY]
	player_report_resolved.emit(reporter_id, target_id, failed)
	return failed


func _eliminate_reported(player_id: String, reporter_name: String) -> void:
	var actor: Player = players[player_id]
	var tile := board.tile_at(actor.coord)
	if tile != null:
		tile.remove_occupant(player_id)
	# `Player.eliminate()` dọn nghề và việc nhưng các ca loại thông thường gọi nó
	# sau khi life đã về 0. Báo cáo là nguyên nhân loại độc lập nên phải hạ life tại đây.
	actor.life = 0
	actor.eliminate()
	clear_intent(player_id)
	round_notices[player_id] = {
		"title": "Bạn đã bị loại",
		"text": "Bộ Công an xác nhận tài khoản của bạn thuộc trạng thái Xám hoặc Đen " \
			+ "sau báo cáo của %s. Bạn đã bị loại khỏi ván." % reporter_name,
		"label": "Đã hiểu",
	}
	player_eliminated.emit(player_id)


## Ván đã hết người chơi. Ván một mình thì đây chính là lúc thua.
func is_over() -> bool:
	return is_running() and living().is_empty()


# --- Bước 1: đọc trạng thái ------------------------------------------------

## Ảnh chụp toàn bộ trạng thái thế giới ở đầu lượt. Đây là góc nhìn của hệ
## thống, dùng cho kiểm thử và ghi vết — không bao giờ hiển thị cho người chơi.
func world_snapshot() -> Dictionary:
	var player_states := {}
	for id: String in player_order:
		var p: Player = players[id]
		player_states[id] = {
			"name": p.display_name,
			"job": p.job,
			"coord": p.coord,
			"hunger": p.hunger,
			"thirst": p.thirst,
			"life": p.life,
			"hearts": p.hearts_left(),
			"out": p.is_dead(),
			"money": p.money,
			"reputation": p.reputation,
			"statuses": p.statuses.duplicate(),
			"status_clock": p.status_clock.duplicate(),
			"inventory": p.inventory.size(),
			"quests": p.quests().size(),
			"missions": mission_snapshot(p),
			"mail": p.mail.size(),
			"discovered": p.discovered.size(),
		}

	var building_states := {}
	for building_id: String in board.building_ids():
		building_states[building_id] = {
			"coord": board.coord_of_building(building_id),
			"events": board.tile_at(board.coord_of_building(building_id)).events.size(),
		}

	var active_events: Array[Dictionary] = []
	var occupied: Dictionary = {}
	for y in board.size:
		for x in board.size:
			var tile := board.tile_at(Vector2i(x, y))
			for event: Dictionary in tile.events:
				active_events.append({"coord": tile.coord, "event": event})
			if not tile.occupants.is_empty():
				occupied[tile.coord] = tile.occupants.duplicate()

	return {
		"round": round_number,
		"phase": phase,
		"time": world.time_text(),
		"elapsed": world.elapsed_text(),
		"peaceful": world.is_peaceful(),
		"city_systems": world.city_systems.duplicate(),
		"players": player_states,
		"buildings": building_states,
		"events": active_events,
		"occupied_tiles": occupied,
		"mission_serials": _mission_serials(),
	}


## Cả bảng nhiệm vụ của một người dưới dạng thuần dữ liệu.
##
## Trò chơi chưa có chỗ lưu ván, nhưng bảng nhiệm vụ thì đã sẵn sàng cho ngày
## có: cất mảng này đi rồi dựng lại bằng `Mission.from_dict()` là mọi tiến độ,
## thời hạn và cả những cái chốt chống trao thưởng hai lần đều trở về nguyên vẹn.
func mission_snapshot(actor: Player) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if actor == null:
		return out
	for mission: Mission in actor.missions:
		out.append(mission.to_dict())
	return out


## Những việc đang làm của một người, viết gọn cho giao diện đọc.
func _quest_rows(actor: Player) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for mission: Mission in Missions.active(actor):
		out.append({
			"id": mission.id,
			"title": mission.title,
			"source": Missions.source_text(mission),
			"goal": Missions.goal_text(mission),
			"progress": Missions.progress_text(mission),
			"left": mission.remaining_turns(round_number),
			"urgent": mission.is_urgent(round_number),
		})
	return out


## Số việc đã từng giao cho mỗi người, phần còn lại của bảng nhiệm vụ cần cất đi
## để mã nhiệm vụ dựng lại không đụng vào mã cũ.
func _mission_serials() -> Dictionary:
	var out := {}
	for id: String in player_order:
		out[id] = (players[id] as Player).mission_serial
	return out


# --- Bước 2 & 3: dữ liệu ô hiện tại và những gì được phép thấy -------------

## Tất cả những gì một người chơi được phép biết ngay lúc này. Giao diện chỉ
## được đọc từ đây, không được đọc thẳng bản đồ.
func observe(player_id: String) -> Dictionary:
	var actor := player(player_id)
	if actor == null:
		return {}
	var tile := board.tile_at(actor.coord)

	var buildings_here: Array[Dictionary] = []
	for building_id: String in tile.buildings:
		buildings_here.append({
			"id": building_id,
			"name": catalog.building_name(building_id),
			"description": catalog.building(building_id).get("description", ""),
		})

	# Chỉ thấy người đứng cùng ô với mình — và người đang trú trong nhà trọ đã
	# được nhấc khỏi `Tile.occupants`, nên họ không lọt vào danh sách này của bất
	# kỳ ai, kể cả người đang đứng ngay tại sân nhà trọ.
	var people_here: Array[Dictionary] = []
	for other_id: String in tile.occupants:
		if other_id == player_id:
			continue
		var other: Player = players[other_id]
		# Nghề nghiệp là chuyện riêng của mỗi người, trừ đúng một ngoại lệ: nhà
		# truyền thông thì cả bàn đều biết. Đó là cái giá của quyền lên tiếng.
		people_here.append({
			"id": other.id,
			"name": other.display_name,
			"color": other.color,
			"job_name": catalog.job_name(other.job) if NewsroomEvent.is_public_job(other) else "",
		})

	# Thành phố nối vòng nên không cạnh nào là đường cụt: từ ô nào cũng đi được
	# đủ bốn hướng, đứng ở mép thì bước tiếp là sang mép bên kia.
	var exits: Array[Dictionary] = []
	for key: String in Board.DIRECTIONS:
		exits.append({"id": key, "name": Board.DIRECTION_NAMES[key]})

	return {
		"round": round_number,
		"date": world.date_text(),
		"time": world.time_text(),
		"elapsed": world.elapsed_text(),
		"self": {
			"id": actor.id,
			"name": actor.display_name,
			"hunger": actor.hunger,
			"thirst": actor.thirst,
			# Thanh đói không hạ xuống dưới mốc này chừng nào chưa uống nước.
			"hunger_floor": actor.hunger_floor(),
			"vital_max": actor.vital_limit,
			"money": actor.money,
			"reputation": actor.reputation,
			"reputation_max": Player.REPUTATION_MAX,
			# Điểm mạng đếm bằng phần trăm của một trái tim; "hearts" là số trái tim
			# còn hiện trên màn hình, kể cả trái tim đang sứt mẻ.
			"life": actor.life,
			"life_max": Player.LIFE_MAX,
			"hearts": actor.hearts_left(),
			"out": actor.is_dead(),
			"statuses": actor.statuses,
			"status_alerts": Statuses.alerts(actor.statuses, actor.status_clock),
			"inventory": actor.inventory,
			# Việc đang làm, dạng thuần dữ liệu: giao diện đọc từ đây chứ không
			# cầm thẳng đối tượng nhiệm vụ của ván.
			"quests": _quest_rows(actor),
			"messages": actor.phone.messages.size(),
			# Số thư đang chờ đọc, chờ trả lời hoặc chờ lấy thưởng.
			"mail_waiting": Inbox.attention_count(actor),
			# Số việc trên bảng đang gọi người chơi: chưa nhận, xong mà chưa lấy
			# thưởng, hoặc vừa được giao mà chưa mở bảng ra nhìn.
			"missions_waiting": Missions.attention_count(actor),
			# Nghề nghiệp và công việc đang làm — chỉ mình người chơi thấy.
			"job": actor.job,
			"job_name": catalog.job_name(actor.job) if actor.has_job() else "",
			"job_level": actor.job_level,
			"career": actor.career,
			"wage": EconomyRules.wage_of(actor) if actor.has_job() else 0,
			"busy_kind": actor.busy_kind,
			"busy_left": actor.busy_left,
			"passives": actor.passives,
		},
		"coord": actor.coord,
		"place_name": tile.display_name,
		"scene": tile.description,
		# Ô trống thì lời dẫn đứng một mình, giao diện không nêu tên nơi chốn.
		"empty": tile.is_empty_place(),
		"buildings": buildings_here,
		"people": people_here,
		# Chỗ trọ đang thuê và vùng nhìn ra được từ cửa sổ của nó. Ngoài lúc đang
		# trú thì `watch` rỗng: đứng ngoài sân thì cửa sổ không nhìn hộ ai cả.
		"shelter": {
			"renting": RentHouseEvent.has_contract(actor),
			"inside": RentHouseEvent.is_sheltered(actor),
			"left": RentHouseEvent.turns_left(actor),
			"coord": RentHouseEvent.rented_at(actor),
		},
		"watch": rent_watch(player_id),
		"watch_area": rent_watch_area(player_id),
		"events": tile.events,
		"quests_here": quests_available_at(player_id),
		"exits": exits,
		"actions": available_actions(player_id),
	}


## Nhiệm vụ đang làm mà chỗ phải tới nằm đúng ở ô này. Phần lớn nhiệm vụ không
## gắn với một chỗ nào cả — chỉ những việc nhờ tới tận một công trình mới hiện
## lên ở đây, và chỉ khi người chơi đang đứng tại đó.
func quests_available_at(player_id: String) -> Array:
	var actor := player(player_id)
	if actor == null:
		return []
	var tile := board.tile_at(actor.coord)
	if tile == null:
		return []
	var result: Array = []
	for building_id: String in tile.buildings:
		for mission: Mission in Missions.reaching(actor, building_id):
			result.append({
				"id": mission.id,
				"title": mission.title,
				"source": Missions.source_text(mission),
			})
	return result


## Những hành động đặc biệt tại ô mà người chơi này được mở (như Phát tán thông tin của COS).
## Các tương tác công trình thông thường được quản lý qua giao diện sự kiện công trình.
func available_actions(player_id: String) -> Array:
	var actor := player(player_id)
	# Người đã bị loại không còn hành động nào.
	if actor == null or actor.is_dead():
		return []
	var result: Array = []
	if CosRecruitment.has_propaganda_at(actor, actor.coord):
		result.append({
			"id": "cos_spread",
			"name": "Phát tán thông tin",
			"label": "Phát tán thông tin",
			"cost": 0,
			"desc": "Đưa tài liệu mật của COS vào ô này để gieo rắc tin đồn.",
		})
	if CosRecruitment.can_place_trap(actor, actor.coord):
		var trap := CosRecruitment.assigned_trap(actor)
		result.append({
			"id": "cos_set_trap",
			"name": "Thiết lập bẫy",
			"label": "Thiết lập bẫy",
			"cost": 0,
			"desc": "Đặt %s tại tọa độ COS đã chỉ định." % trap.get("title", "bẫy"),
		})
	return result


# --- Bước 5: kiểm tra hành động -------------------------------------------

## Lời giải thích vì sao người chơi đang không rời chỗ được, kèm số lượt còn
## phải ở lại.
func busy_reason(actor: Player) -> String:
	if actor.busy_kind == Player.BUSY_COURSE:
		return "Đang theo khóa học: bị khoá di chuyển, còn %d lượt nữa mới rời lớp được." \
			% actor.busy_left
	if actor.busy_kind == Player.BUSY_TRAINING:
		return "Đang rèn luyện tại sân vận động: bị khoá di chuyển, còn %d lượt nữa. " \
			% actor.busy_left + "Bù lại, những lượt này bạn không đói khát thêm."
	if RestaurantEvent.is_staff(actor):
		return "Đang làm việc tại quán ăn: bị khoá di chuyển, còn %d lượt nữa mới hết hợp đồng." \
			% actor.busy_left
	if FastfoodEvent.is_staff(actor):
		return "Đang làm việc tại cửa hàng thức ăn nhanh: bị khoá di chuyển, còn %d lượt nữa." \
			% actor.busy_left
	if TeaStallEvent.is_staff(actor):
		return "Đang phụ quán nước: bị khoá di chuyển, còn %d lượt nữa mới hết hợp đồng." \
			% actor.busy_left
	if CafeEvent.is_staff(actor):
		return "Đang đứng quầy quán cà phê: bị khoá di chuyển, còn %d lượt nữa." \
			% actor.busy_left
	if actor.busy_kind == Player.BUSY_TREATMENT:
		return "Đang nằm viện: bị khoá di chuyển, còn %d lượt nữa mới xuất viện được." \
			% actor.busy_left
	return "Đang trong ca dạy: bị khoá di chuyển, còn %d lượt nữa mới rời trường được." \
		% actor.busy_left


## Soát những việc đã bấm trong điện thoại của một lượt: tiền hàng cộng với tiền
## xe có vượt ví không, bài sắp đăng có kể về nơi mình đã thấy không, và thư có
## đang chờ đúng câu trả lời ấy không.
func check_orders(actor: Player, intent: TurnIntent) -> Dictionary:
	if intent.orders.is_empty():
		return {"ok": true, "reason": ""}
	return MatchIntentValidator.check_orders(actor, intent, board, round_number, self)


## Cách trả lời một việc trên bảng có hợp lệ không. Giao diện hỏi trước khi cho
## bấm, Giai đoạn Thực thi hỏi lại lần nữa trước khi ghi.
func check_mission_act(actor: Player, mission_id: String, act: String) -> Dictionary:
	return MatchIntentValidator.check_mission_act(actor, mission_id, act)


## Soát một bài sắp đăng: người chơi chỉ kể được về nơi mình đã thấy, và bài
## chép từ nhật ký thì phải có chữ.
func _check_post(actor: Player, entry: Dictionary) -> Dictionary:
	return MatchIntentValidator.check_post(actor, entry, board, round_number, self)


func _shareable_receipt(actor: Player, receipt_id: String) -> Dictionary:
	return MatchIntentValidator.shareable_receipt(actor, receipt_id)


## Tìm thẻ đơn trong đúng quầy mà người chơi đang làm. Không trả dữ liệu quầy
## cho người ngoài nghề, nên metadata gửi từ máy khách không thể dùng để đăng
## tùy tiện một đơn của người khác.
func staff_order_for(actor: Player, scope: String, order_id: String) -> Dictionary:
	if actor == null or order_id.is_empty():
		return {}
	var queue: Array = []
	match scope:
		Readout.SCOPE_RESTAURANT:
			queue = restaurant_order_queue(actor.id)
		Readout.SCOPE_FASTFOOD:
			queue = fastfood_order_queue(actor.id)
		Readout.SCOPE_TEA_STALL:
			queue = tea_stall_order_queue(actor.id)
		Readout.SCOPE_CAFE:
			queue = cafe_order_queue(actor.id)
	for order: Dictionary in queue:
		if order.get("id", "") == order_id:
			return order
	return {}


## Một bài trên bảng tin theo mã của nó, rỗng nếu không có.
func find_post(post_id: String) -> Dictionary:
	return BubbleRules.find_post(feed, post_id)


## Soát một lượt phản đối: bài phải có thật, không phải bài của chính mình, và
## mỗi người chỉ phản đối một bài đúng một lần.
func _check_dislike(actor: Player, post_id: String) -> Dictionary:
	return may_vote(actor, find_post(post_id))


## Uy tín mà một lượt phản đối của người này lấy đi. Nhà truyền thông nặng tay
## hơn — đó là quyền của nghề ấy.
func dislike_weight(actor: Player) -> int:
	return BubbleRules.dislike_weight(actor)


## Người này đã bấm tán thành hay phản đối bài ấy chưa. Một bài chỉ được bấm ĐÚNG
## MỘT trong hai nút, và chỉ một lần.
func has_voted(actor: Player, post: Dictionary) -> bool:
	return BubbleRules.has_voted(actor, post)


## Bài này có mở nút tán thành / phản đối cho người này không.
##
## Toạ độ KHÔNG bắt buộc: bài chép từ nhật ký và tin của người trong thành phố
## vốn chẳng gắn với ô nào, mà vẫn là thứ người đọc có quyền tán thành hay phản
## đối. Chỉ khi bài có kèm toạ độ thì mới đòi người bấm TỰ MÌNH thấy ô ấy rồi:
## bài đã chỉ đích danh một chỗ thì chưa tới đó lấy gì mà biết nó đúng hay sai.
## Nhìn ra từ ô cửa sổ nhà trọ cũng là thấy — vùng 5×5 quanh nhà trọ được coi là
## đã khám phá chừng nào hợp đồng còn hiệu lực. Bài của chính mình thì không bấm,
## và bấm rồi thì thôi.
func may_vote(actor: Player, post: Dictionary) -> Dictionary:
	return BubbleRules.may_vote(actor, post)


## Ghi một lượt phản đối lên bảng tin.
##
## Bài ký tên thì người đăng mất uy tín và nhận được lời báo — họ biết ai vừa
## phản đối mình, và nếu người ấy là nhà truyền thông thì biết cả nghề của người
## ta. Bài ẩn danh thì phản đối vẫn được ghi nhận nhưng không rơi vào ai: không ai
## biết tác giả là ai, kể cả hệ thống bảng tin.
func _apply_dislike(player_id: String, post_id: String) -> Array:
	return BubbleRules.apply_dislike(player_id, post_id, players, feed, catalog)


## Ghi một lượt tán thành lên bảng tin.
##
## Đối xứng với phản đối: bài ký tên thì người đăng được cộng uy tín và biết ai
## vừa tán thành mình; bài ẩn danh thì lượt bấm vẫn được đếm nhưng không rơi vào
## ai cả.
func _apply_like(player_id: String, post_id: String) -> Array:
	return BubbleRules.apply_like(player_id, post_id, players, feed)


## Tiền của một chuyến xe dài `tiles` ô.
func ride_fare(tiles: int, actor: Player = null) -> int:
	return EconomyRules.ride_fare(tiles, actor)


## Chuyến xe dài nhất mà người này còn đủ tiền trả, tính bằng ô. Bàn ô lấy con
## số này làm chỗ dừng bút: vẽ thêm một ô nữa là vượt ví.
func ride_limit(actor: Player) -> int:
	return EconomyRules.ride_limit(actor)


## Giờ giấc của một việc chỉ mình người chơi trải qua: bốc riêng theo người và
## theo việc, nên hai chuyện khác nhau trong cùng một lượt không trùng giờ.
func personal_stamp(player_id: String, purpose: String) -> String:
	return world.stamp_within_day(event_rng("gio:%s" % purpose, player_id))


## Giờ giấc của một việc có nhiều người trong cuộc.
##
## Hạt giống dựng từ danh sách người trong cuộc đã xếp thứ tự, nên ai ghi nhật
## ký cũng ra đúng một giờ: hai người mua bán với nhau thì nhật ký của họ chép
## lại cùng một thời điểm, không ai lệch ai một phút nào.
func shared_stamp(purpose: String, participants: Array) -> String:
	var ids: Array = participants.duplicate()
	ids.sort()
	return world.stamp_within_day(
		event_rng("chung:%s:%s" % [purpose, ":".join(PackedStringArray(ids))], ""))


## Bộ sinh ngẫu nhiên cho một lần bốc nội dung hoặc một phép thử của sự kiện.
##
## Hạt giống dựng từ hạt giống ván, việc đang bốc, số vòng và người chơi, nên
## giao diện bốc trước hay Giai đoạn Thực thi bốc sau đều ra cùng kết quả, và
## máy nào cũng vậy.
func event_rng(purpose: String, player_id: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	var h: int = hash("%d:%s:%d:%s" % [match_seed, purpose, round_number, player_id])
	# Phân phối đều toàn bộ bit hạt giống (avalanche mixing) để các lượt kế tiếp
	# không bao giờ tạo ra chuỗi giá trị tương quan hay theo thứ tự.
	h = (h ^ (h >> 30)) * -4658895280553007687
	h = (h ^ (h >> 27)) * -7723592293117605633
	h = h ^ (h >> 31)
	rng.seed = h
	rng.randi() # Khởi động nhịp sinh ngẫu nhiên
	return rng


## Kiểm tra một quyết định mà không đụng tới dữ liệu nào. Trả về
## { ok: bool, reason: String } — `reason` là lời giải thích để đưa lại cho
## người chơi khi hành động không hợp lệ.
func validate(player_id: String, intent: TurnIntent) -> Dictionary:
	if phase != Phase.PLANNING:
		return {"ok": false, "reason": "Lượt đang được thực thi, chưa nhận quyết định mới."}
	return check_legality(player_id, intent)


## Kiểm tra thuần tính hợp lệ của một quyết định, không xét đang ở giai đoạn
## nào. Giai đoạn Thực thi dùng lại đúng hàm này để soát lại điều kiện.
func check_legality(player_id: String, intent: TurnIntent) -> Dictionary:
	var actor := player(player_id)
	if actor == null:
		return {"ok": false, "reason": "Không có người chơi %s." % player_id}
	# Người đã mất trái tim cuối cùng thì không còn nước đi nào — chặn ngay ở đây
	# một lần cho mọi loại quyết định, kể cả việc bấm trong điện thoại.
	if actor.is_dead():
		return {"ok": false, "reason": "Bạn đã bị loại khỏi ván, không đi hay làm gì được nữa."}

	# Việc bấm trong điện thoại đi kèm mọi loại quyết định nên soát trước, không
	# nằm trong nhánh nào cả.
	var phone_check := check_orders(actor, intent)
	if not phone_check["ok"]:
		return phone_check
	if not actor.pending_road_event.is_empty():
		if intent.kind != TurnIntent.Kind.ACTION or (not road_events.is_road_action(intent.action_id) and not intent.action_id.begins_with("cos_choice_")):
			return {"ok": false, "reason": "Bạn cần xử lý biến cố đang diễn ra trước."}
		var action_check := road_events.check_action(actor, intent.action_id)
		if not action_check.get("ok", false):
			return action_check
		var action_calls_sos := road_events.action_calls_sos(actor, intent.action_id)
		if action_calls_sos != _called_sos(intent):
			return {"ok": false, "reason":
				"Lựa chọn Gọi cấp cứu phải đi kèm đúng lệnh Cấp cứu trong điện thoại."}
		return {"ok": true, "reason": ""}

	match intent.kind:
		TurnIntent.Kind.WAIT:
			return {"ok": true, "reason": ""}

		TurnIntent.Kind.MOVE, TurnIntent.Kind.RIDE:
			# Việc đang làm giữ chân người chơi tại chỗ cho tới khi xong.
			if actor.is_busy():
				return {"ok": false, "reason": busy_reason(actor)}
			if intent.path.is_empty():
				return {"ok": false, "reason": "Bạn chưa vẽ lộ trình cho chuyến xe."
					if intent.kind == TurnIntent.Kind.RIDE else "Bạn chưa chọn ô nào để đi tới."}
			# Đôi chân có giới hạn của nó: quá số ô ấy thì phải gọi xe mà trả tiền.
			# Chuyến xe thì đi bao xa cũng được, ví tiền mới là chỗ chặn.
			var allowed_walk := actor.walk_limit() + road_events.free_movement_tiles(actor, round_number)
			if intent.kind == TurnIntent.Kind.MOVE and intent.path.size() > allowed_walk:
				return {"ok": false, "reason":
					"Đi bộ mỗi lượt được nhiều nhất %d ô. Muốn đi xa hơn thì gọi xe trong ViVu."
					% allowed_walk}
			# Đường đi phải liền mạch và không quay lại ô đã qua trong cùng lượt.
			var previous := actor.coord
			var seen := {actor.coord: true}
			for step: Vector2i in intent.path:
				# Bản đồ nối vòng nên không có ô nào "ngoài thành phố" để đi tới,
				# nhưng toạ độ vẫn phải là toạ độ thật: lộ trình gửi qua mạng luôn
				# ở dạng chuẩn, số nằm ngoài bảng là dữ liệu hỏng.
				if not board.in_bounds(step):
					return {"ok": false, "reason": "Lộ trình có toạ độ không tồn tại."}
				if not board.is_adjacent(previous, step):
					return {"ok": false, "reason": "Đường đi phải gồm các ô liền kề nhau."}
				if seen.has(step):
					return {"ok": false, "reason": "Không được đi lại ô đã qua trong cùng lượt."}
				var road_block := road_events.movement_block_reason(actor, previous, step, board, round_number)
				if not road_block.is_empty():
					return {"ok": false, "reason": road_block}
				seen[step] = true
				previous = step
			# Tiền xe phải soát lại ở đây chứ không tin vào giao diện: ví có thể
			# đã vơi đi vì chuyện khác trong lúc người chơi còn đang vẽ lộ trình.
			if intent.kind == TurnIntent.Kind.RIDE:
				var fare := EconomyRules.ride_fare(intent.path.size(), actor)
				if fare > actor.money:
					return {"ok": false, "reason":
						"Chuyến xe %d ô hết %d $, mà bạn chỉ còn %d $."
						% [intent.path.size(), fare, actor.money]}
			return {"ok": true, "reason": ""}

		TurnIntent.Kind.ACTION:
			if road_events.is_road_action(intent.action_id) or intent.action_id.begins_with("cos_choice_"):
				return road_events.check_action(actor, intent.action_id)
			if intent.action_id == "cos_spread":
				if not CosRecruitment.has_propaganda_at(actor, actor.coord):
					return {"ok": false, "reason": "Bạn không có nhiệm vụ tuyên truyền nào tại ô này."}
				return {"ok": true, "reason": ""}
			if intent.action_id == "cos_set_trap":
				if not CosRecruitment.can_place_trap(actor, actor.coord):
					return {"ok": false, "reason": "Bạn phải đến đúng tọa độ được giao để thiết lập bẫy."}
				return {"ok": true, "reason": ""}
			# Đang bận thì chỉ còn giải quyết được đúng việc mình đang làm.
			if actor.is_busy() and intent.action_id != SchoolEvent.ACT_TEACH \
					and intent.action_id != RestaurantEvent.ACT_SHIFT \
					and intent.action_id != FastfoodEvent.ACT_SHIFT \
					and intent.action_id != TeaStallEvent.ACT_SHIFT \
					and intent.action_id != CafeEvent.ACT_SHIFT:
				return {"ok": false, "reason": busy_reason(actor)}
			var tile := board.tile_at(actor.coord)
			if road_events.has_effect(actor, "building_interaction_restriction", round_number):
				return {"ok": false, "reason": "Mất điện khiến công trình tạm thời không thể tương tác."}
			if tile == null or not tile.is_building():
				return {"ok": false, "reason": "Ở đây không có công trình nào để tương tác."}
			for action: Dictionary in catalog.building_actions(tile.building_id()):
				if action.get("id", "") != intent.action_id:
					continue
				if not _is_action_open(action, actor):
					return {
						"ok": false,
						"reason": "%s chưa mở cho bạn: %s"
							% [action.get("label", intent.action_id), _blocking_reason(action, actor)],
					}
				return {"ok": true, "reason": ""}
			return {
				"ok": false,
				"reason": "%s không có hành động bạn vừa chọn." % tile.display_name,
			}

	return {"ok": false, "reason": "Loại hành động không nhận ra."}


## Ghi nhận quyết định hợp lệ và chốt lượt của người chơi đó. Không thay đổi
## thế giới — chỉ lưu lại chờ Giai đoạn Thực thi.
func record_intent(player_id: String, intent: TurnIntent) -> Dictionary:
	var check := validate(player_id, intent)
	if not check["ok"]:
		return check
	if has_confirmed(player_id):
		return {"ok": false, "reason": "Bạn đã chốt lượt rồi, không đổi được nữa."}

	intents[player_id] = intent
	drafts.erase(player_id)
	if not confirmed.has(player_id):
		confirmed.append(player_id)
	intent_recorded.emit(player_id)
	return {"ok": true, "reason": ""}


## Sau khi đã chốt hành động chính, người chơi vẫn được nối thêm đơn mua trong
## lúc pha Lập kế hoạch còn chờ người khác. Phần đầu danh sách lệnh phải giữ
## nguyên hoàn toàn; phần nối thêm chỉ được là ORDER_BUY, nên đường đi, hành
## động, bài đăng và mọi quyết định khác vẫn bị khóa như trước.
func check_confirmed_purchase_amendment(player_id: String, wanted_orders: Array) -> Dictionary:
	if phase != Phase.PLANNING:
		return {"ok": false, "reason": "Lượt đã sang giai đoạn thực thi."}
	if not has_confirmed(player_id):
		return {"ok": false, "reason": "Bạn chưa chốt quyết định của lượt này."}
	if everyone_confirmed():
		return {"ok": false, "reason": "Không còn người chơi nào đang được chờ chốt lượt."}
	var current: TurnIntent = intents.get(player_id, null)
	if current == null:
		return {"ok": false, "reason": "Không tìm thấy quyết định đã chốt của bạn."}
	if wanted_orders.size() < current.orders.size():
		return {"ok": false, "reason": "Không được bỏ lệnh đã chốt khỏi lượt."}
	for i in current.orders.size():
		if wanted_orders[i] != current.orders[i]:
			return {"ok": false, "reason": "Không được sửa lệnh đã chốt trước đó."}
	for i in range(current.orders.size(), wanted_orders.size()):
		if not wanted_orders[i] is Dictionary:
			return {"ok": false, "reason": "Dữ liệu đơn hàng không hợp lệ."}
		var entry: Dictionary = wanted_orders[i]
		if entry.get("kind", "") != ORDER_BUY:
			return {"ok": false, "reason":
				"Sau khi chốt lượt, bạn chỉ có thể đặt thêm hàng trong NgonGo."}
	var amended := TurnIntent.from_dict(current.to_dict())
	amended.orders.clear()
	for entry: Dictionary in wanted_orders:
		amended.orders.append(entry.duplicate(true))
	return check_legality(player_id, amended)


func amend_confirmed_purchases(player_id: String, wanted_orders: Array) -> Dictionary:
	var checked := check_confirmed_purchase_amendment(player_id, wanted_orders)
	if not checked.get("ok", false):
		return checked
	var amended := TurnIntent.from_dict((intents[player_id] as TurnIntent).to_dict())
	amended.orders.clear()
	for entry: Dictionary in wanted_orders:
		amended.orders.append(entry.duplicate(true))
	intents[player_id] = amended
	intent_recorded.emit(player_id)
	return {"ok": true, "reason": ""}


## Ghi lại lựa chọn đang dở. Chưa khoá lượt, nhưng nếu hết giờ mà người chơi
## chưa kịp bấm xác nhận thì đây là thứ được đem đi thực thi.
func record_draft(player_id: String, intent: TurnIntent) -> void:
	if has_confirmed(player_id):
		return
	# Đứng yên mà có bấm điện thoại thì vẫn là một bản nháp đáng giữ.
	if intent.kind == TurnIntent.Kind.WAIT and intent.orders.is_empty():
		drafts.erase(player_id)
	elif check_legality(player_id, intent).get("ok", false):
		drafts[player_id] = intent
	else:
		drafts.erase(player_id)


func clear_draft(player_id: String) -> void:
	drafts.erase(player_id)


func has_confirmed(player_id: String) -> bool:
	return confirmed.has(player_id)


## Gỡ quyết định đã ghi, dùng khi chủ ván từ chối một quyết định mà máy khách
## đã tạm khoá ở phía mình.
func clear_intent(player_id: String) -> void:
	intents.erase(player_id)
	confirmed.erase(player_id)
	drafts.erase(player_id)


func mark_confirmed(player_id: String) -> void:
	if not confirmed.has(player_id):
		confirmed.append(player_id)
		intent_recorded.emit(player_id)


## Không chờ người đã bị loại: họ không có gì để chốt, mà chờ họ thì lượt chỉ khép
## lại được khi đồng hồ suy nghĩ chạy hết.
func everyone_confirmed() -> bool:
	return confirmed.size() >= living().size()


func pending_count() -> int:
	return maxi(living().size() - confirmed.size(), 0)


## Quyết định của chính mình trong lượt này, null nếu chưa chốt.
func my_intent(player_id: String) -> TurnIntent:
	return intents.get(player_id, null)


## Bộ quyết định đầy đủ để gửi đi thực thi. Ai đã chốt thì dùng quyết định đã
## chốt; ai mới chọn dở mà chưa xác nhận thì vẫn dùng bản nháp của họ; ai
## không làm gì cả thì mặc định đứng yên.
func collect_intents() -> Dictionary:
	var full := {}
	for id: String in player_order:
		var intent: TurnIntent = intents.get(id, null)
		if intent == null:
			var draft: TurnIntent = drafts.get(id, null)
			if draft != null and check_legality(id, draft)["ok"]:
				intent = draft
		if intent == null and not players[id].pending_road_event.is_empty():
			var fallback := road_events.fallback_action(players[id])
			if not fallback.is_empty():
				intent = TurnIntent.interact(fallback)
				if road_events.action_calls_sos(players[id], fallback):
					intent.orders.append({"kind": ORDER_SOS, "id": ""})
		full[id] = intent.to_dict() if intent != null else TurnIntent.wait_turn().to_dict()
	return full


# --- Bước 6: giai đoạn thực thi -------------------------------------------

## Thực thi đồng loạt quyết định của tất cả người chơi.
##
## Mọi máy chạy hàm này với cùng một bộ quyết định và duyệt theo `player_order`
## nên kết quả giống hệt nhau. Đường đi của mọi người được chốt hết dựa trên
## trạng thái đầu lượt trước khi ghi bất cứ thay đổi nào, để không ai đi trước
## ai.
##
## Hàm này chưa mở lượt mới: giao diện còn phải chạy hoạt ảnh. Lượt kế tiếp
## bắt đầu khi `begin_next_round()` được gọi sau `execution_seconds` giây.
func execute_round(all_intents: Dictionary) -> Array:
	phase = Phase.EXECUTING
	var results: Array = []
	# Việc giao trong lượt này và trong lúc mở lượt sau đều gom vào đây, rồi mới
	# được nhắc một câu ở đầu lượt mới.
	mission_arrivals.clear()

	# Người đã bị loại không còn nước đi nào, nên cả giai đoạn này bỏ qua họ. Chốt
	# danh sách một lần ở đây: trong lượt không ai bị loại thêm, vì điểm mạng chỉ
	# được kết ở chỗ khép lượt.
	var active := living()

	var parsed := {}
	for id: String in active:
		if all_intents.has(id):
			parsed[id] = TurnIntent.from_dict(all_intents[id])
		else:
			parsed[id] = TurnIntent.wait_turn()

	# Chốt trước đường đi của mọi người dựa trên vị trí đầu lượt. Đi bộ hay đi xe
	# thì cũng là dời chỗ, chỉ khác cái giá phải trả nên chỉ cần nhớ ai đi xe.
	var routes := {}
	var by_car := {}
	var interrupted_routes := {}
	var longest := 0
	for id: String in active:
		var intent: TurnIntent = parsed[id]
		if not intent.is_travel():
			continue
		if not check_legality(id, intent)["ok"]:
			continue
		# Lối ra bị dòng nước chặn là thông tin ẩn trong lúc chọn đường. Việc một
		# biến cố buộc dừng khi bước vào ô được xử lý bên dưới bằng `stop_travel`.
		var traced := road_events.trace_route(players[id].coord, intent.path, board)
		var travelled: Array = traced.get("path", [])
		if traced.get("stopped", false):
			interrupted_routes[id] = traced
		if travelled.is_empty():
			continue
		routes[id] = travelled
		by_car[id] = intent.kind == TurnIntent.Kind.RIDE
		longest = maxi(longest, travelled.size())

	execution_base_seconds = MOVE_STEP_SECONDS * float(longest) + EXECUTION_TAIL_SECONDS
	execution_seconds = execution_base_seconds

	# Người đang bận thì cả lượt của họ trôi qua trong buổi học hoặc ca làm.
	# Người rảnh thì tương tác được giải quyết tại chỗ họ đứng đầu lượt.
	for id: String in active:
		var intent: TurnIntent = parsed[id]
		if players[id].is_busy():
			results.append(_apply_busy_turn(id, intent))
		elif intent.kind == TurnIntent.Kind.ACTION:
			var done := _apply_action(id, intent.action_id, intent.choice, intent.picks,
				intent.orders)
			results.append(done)
			# Hoạt ảnh quy trình tuyển dụng phải chạy hết trong Giai đoạn Thực
			# thi, nên giai đoạn này không được kết thúc trước nó.
			if done.get("action", "") == SchoolEvent.ACT_APPLY \
					or done.get("action", "") == NewsroomEvent.ACT_APPLY:
				var process_seconds := PROCESS_STEP_SECONDS \
					* float((done.get("steps", []) as Array).size()) + EXECUTION_TAIL_SECONDS
				execution_base_seconds = maxf(execution_base_seconds, process_seconds)
				execution_seconds = maxf(execution_seconds, process_seconds)

	# Việc bấm trong điện thoại giải quyết trước khi dời quân: người chơi đặt
	# hàng lúc còn đang đứng ở chỗ cũ.
	for id: String in active:
		results.append_array(_apply_orders(id, parsed[id]))

	# Bốc biến cố trước khi dời quân để case có `stop_travel` cắt đúng phần đường,
	# tiền xe và hoạt ảnh còn lại.
	var road_triggers := {}
	for id: String in active:
		if not routes.has(id):
			continue
		var entered_for_event: Array = routes[id]
		if interrupted_routes.has(id):
			# Biến cố giới hạn một modal mỗi lượt. Khi hiểm họa đã cắt đường, ưu tiên
			# chính ô làm nhân vật khựng lại thay vì một biến cố ngẫu nhiên ở ô trước.
			entered_for_event = [interrupted_routes[id].get("tile", routes[id][-1])]
		var road_result := road_events.try_trigger(players[id], entered_for_event, board, feed,
			round_number, match_seed, by_car[id])
		if road_result.is_empty():
			continue
		_record_cos_trap_history(id, road_result)
		_queue_cos_trap_notice(road_result)
		road_triggers[id] = road_result
		if road_result.get("stop_travel", false):
			var stop_at: Vector2i = road_result.get("tile", routes[id][-1])
			var stopped_path: Array = []
			for step: Vector2i in routes[id]:
				stopped_path.append(step)
				if step == stop_at:
					break
			routes[id] = stopped_path
			# Case là nguồn quyết định việc dừng. Ghi cùng dạng với một lối ngập bị
			# chặn để kết quả move, hoạt ảnh và lời báo đều biết chuyến đi đã đứt.
			if not interrupted_routes.has(id):
				interrupted_routes[id] = {
					"tile": stop_at,
					"reason": "%s phải dừng hành trình tại đây." \
						% road_result.get("text", "Biến cố trên đường"),
				}

	# Rồi mới dời quân, tất cả cùng lúc.
	for id: String in active:
		if routes.has(id):
			var moved := _apply_move(id, routes[id], by_car[id])
			if interrupted_routes.has(id):
				moved["interrupted"] = true
				moved["text"] = interrupted_routes[id].get("reason",
					"Hành trình bị gián đoạn đột ngột tại đây.")
			results.append(moved)
			if road_triggers.has(id):
				# UI đã giữ lý do trong kết quả move và chỉ hiện khi hoạt ảnh chạm ô
				# cuối. Không để kết quả biến cố kế tiếp báo tên hiểm họa sớm hơn.
				if interrupted_routes.has(id):
					road_triggers[id]["defer_notice_until_stopped"] = true
				results.append(road_triggers[id])
		elif interrupted_routes.has(id):
			results.append({
				"player": id,
				"kind": "move",
				"ok": false,
				"text": "%s bị chặn đột ngột và phải đứng lại tại chỗ."
					% players[id].display_name,
			})
		elif parsed[id].is_travel():
			results.append({
				"player": id,
				"kind": "move",
				"ok": false,
				"text": "%s không đi được, đứng lại tại chỗ." % players[id].display_name,
			})
		elif parsed[id].kind == TurnIntent.Kind.WAIT and not _called_sos(parsed[id]):
			results.append({
				"player": id,
				"kind": "wait",
				"ok": true,
				"text": "%s đứng yên hết lượt." % players[id].display_name,
			})

	# Cuối cùng mới ghi lại chỗ ai nấy đang đứng: người vừa đi tới nơi mới và
	# người đứng yên cả lượt đều đang có mặt ở một ô nào đó, và những gì gặp ở
	# đó bắt đầu được ghi dở từ đây.
	for id: String in active:
		_note_surroundings(id)

	# Ai đang ngồi sau ô cửa sổ nhà trọ thì lúc này mới nhìn ra: cả bàn đã dời
	# quân xong, nên vùng 5×5 quanh nhà trọ đúng là cảnh cuối lượt.
	for id: String in active:
		_watch_from_shelter(id)

	for id: String in active:
		if FreeSkillCourse.has_keen_eye(players[id]):
			FreeSkillCourse.refresh_keen_eye_glimpses(players[id], board)

	# Bảng nhiệm vụ cũng chỉ biết lượt đã khép lại thế nào, nên tiến độ tính sau
	# cùng, từ chính những kết quả vừa ghi ra.
	var mission_news: Array = []
	for id: String in active:
		mission_news.append_array(_advance_missions(id, results))
	results.append_array(mission_news)

	round_executed.emit(results)
	return results


## Đưa một bài lên mục BUBBLE của bảng tin chung.
##
## Giờ đăng bốc theo hạt giống của chính bài đó chứ không theo người đăng: bài
## là thứ cả bàn cùng đọc nên ai mở điện thoại ra cũng phải thấy đúng một mốc
## giờ. Bài ẩn danh thì tên người đăng không được ghi vào bảng tin dưới bất kỳ
## dạng nào — có ghi kèm rồi giấu đi thì máy nào cũng đọc ra được.
func _publish(player_id: String, entry: Dictionary, index: int) -> Dictionary:
	var actor: Player = players[player_id]
	var mission_id: String = entry.get("mission_id", "")
	var published_entry := entry
	if not mission_id.is_empty():
		var mission := Missions.find(actor, mission_id)
		if mission != null:
			published_entry = entry.duplicate(true)
			published_entry["text"] = Missions.share_text(mission, round_number)
			mission.bubble_shared = true
	var receipt_id: String = entry.get("receipt_id", "")
	if not receipt_id.is_empty():
		var receipt := _shareable_receipt(actor, receipt_id)
		if not receipt.is_empty():
			receipt["shared"] = true
	var staff_order_id: String = entry.get("staff_order_id", "")
	if not staff_order_id.is_empty():
		var staff_order := staff_order_for(actor, entry.get("staff_order_scope", ""),
			staff_order_id)
		if not staff_order.is_empty():
			staff_order["bubble_shared"] = true
	_feed_serial += 1
	return BubbleRules.publish(player_id, published_entry, index, actor, board, world, feed,
		_feed_serial, shared_stamp("bai:%d:%s" % [index, player_id], player_order))


## Ghi dở lại những gì người chơi đang gặp ở ô mình đứng: công trình ở đây, và
## những người chơi khác đang cùng ô.
##
## Chưa vào nhật ký ngay — chuyện ở một ô chỉ được chốt khi người chơi rời đi.
## Riêng giờ giấc thì đóng dấu ngay lúc này: chuyện xảy ra hôm nay thì phải mang
## ngày hôm nay, dù mãi mấy lượt sau người chơi mới bước khỏi ô.
func _note_surroundings(player_id: String) -> void:
	var actor: Player = players[player_id]
	var tile := board.tile_at(actor.coord)
	if tile == null:
		return
	var today := world.date_text()

	for building_id: String in tile.buildings:
		actor.note_here({
			"text": "Ghé %s" % catalog.building_name(building_id),
			"kind": LOG_PLACE,
			"date": today,
			"time": personal_stamp(player_id, "ghe:%s" % building_id),
		})

	# Chạm mặt nhau là chuyện của cả hai bên nên giờ giấc phải khớp: cả hai
	# cùng bốc từ một hạt giống dựng trên tên hai người.
	for other_id: String in tile.occupants:
		if other_id == player_id or not players.has(other_id):
			continue
		actor.note_here({
			"text": "Chạm mặt %s" % players[other_id].display_name,
			"kind": LOG_MEET,
			"date": today,
			"time": shared_stamp("gapmat", [player_id, other_id]),
			"shared": true,
		})


## Vùng quanh nhà trọ hiện ra trên bản đồ của người đang trú.
##
## Đây là trí nhớ ĐI MƯỢN: nó vào `Player.glimpsed` chứ không vào `discovered`,
## nên hết hợp đồng là trả lại. Ô nào người chơi đã tự đặt chân tới thì `glimpse()`
## bỏ qua, và đó chính là chỗ "đã khám phá từ trước" không bị reset.
func _watch_from_shelter(player_id: String) -> void:
	var actor: Player = players[player_id]
	if not RentHouseEvent.is_sheltered(actor):
		return
	for at: Vector2i in RentHouseEvent.vision_tiles(board, actor.coord):
		actor.glimpse(at)


## Vùng nhìn ra được từ chỗ trú hoặc kỹ năng Tinh mắt lúc này.
##
## Kiểu trả về khai hẳn `Array[Vector2i]` để cả hai nhánh cùng ra một kiểu: bàn ô
## giữ vùng này trong một biến có kiểu, mà một mảng rỗng không kiểu thì không gán
## vào đó được.
func rent_watch_area(player_id: String) -> Array[Vector2i]:
	var actor := player(player_id)
	var area: Array[Vector2i] = []
	if actor != null and RentHouseEvent.is_sheltered(actor):
		area = RentHouseEvent.vision_tiles(board, actor.coord)
	if actor != null and FreeSkillCourse.has_keen_eye(actor):
		for t: Vector2i in FreeSkillCourse.vision_tiles(board, actor.coord):
			if not area.has(t):
				area.append(t)
	return area


## Những người đang đi lại trong vùng nhìn thấy từ cửa sổ nhà trọ hoặc tầm nhìn Tinh mắt, xếp theo ô:
## [{ "coord": Vector2i, "people": [{ id, name, color, job_name }] }].
##
## Chỉ người đang trú hoặc có Tinh mắt mới đọc được danh sách này, và trong đó KHÔNG có ai đang
## cùng trú: người trú đã được nhấc khỏi `Tile.occupants` nên hai người trong hai
## căn phòng cạnh nhau vẫn không biết gì về nhau.
func rent_watch(player_id: String) -> Array:
	var actor := player(player_id)
	if actor == null:
		return []
	var area := rent_watch_area(player_id)
	if area.is_empty():
		return []
	var out: Array = []
	for at: Vector2i in area:
		var tile := board.tile_at(at)
		if tile == null:
			continue
		var seen: Array[Dictionary] = []
		for other_id: String in tile.occupants:
			if other_id == player_id or not players.has(other_id):
				continue
			var other: Player = players[other_id]
			seen.append({
				"id": other.id,
				"name": other.display_name,
				"color": other.color,
				"job_name": catalog.job_name(other.job)
					if NewsroomEvent.is_public_job(other) else "",
			})
		if not seen.is_empty():
			out.append({"coord": at, "people": seen})
	return out


## Chốt lại mọi chuyện đã gặp ở ô vừa rời khỏi và đưa chúng vào nhật ký.
func _log_departure(actor: Player, from: Vector2i) -> void:
	for note: Dictionary in actor.flush_here():
		var entry := note.duplicate()
		entry["coord"] = from
		actor.remember(entry)


## Giải quyết những việc đã bấm trong điện thoại của một lượt.
func _apply_orders(player_id: String, intent: TurnIntent) -> Array:
	if intent.orders.is_empty():
		return []
	var actor: Player = players[player_id]
	# Soát lại lần nữa ở đây: ví có thể đã vơi đi vì chuyện khác trong lượt.
	if not check_orders(actor, intent)["ok"]:
		return [{
			"player": player_id,
			"kind": "phone",
			"ok": false,
			"text": "Đơn hàng trong điện thoại không thực hiện được.",
		}]

	var done: Array = []
	var today := world.date_text()
	for i in intent.orders.size():
		var entry: Dictionary = intent.orders[i]
		var id: String = entry.get("id", "")
		if entry.get("kind", "") == ORDER_BUY:
			var goods := PhoneData.goods(id)
			var count := maxi(int(entry.get("qty", 1)), 1)
			# Người mua trả ĐÚNG CON SỐ HỌ NHÌN THẤY. Máy sạch thì đó là giá thật;
			# máy nhiễm COS thì đó là con số đã bị bẻ, và chính nó đi vào đơn hàng
			# dưới dạng "khách đã trả bấy nhiêu". Giá niêm yết của quán không hề
			# suy suyển — chỗ lệch nằm giữa hai con số ấy, và đó là chỗ tranh chấp
			# giữa người mua với người bán bắt đầu.
			var unit := Cos.price_seen(actor, Cos.goods_key(id), int(goods["price"]))
			var bill := unit * count
			# Quán ăn mỗi lượt chỉ ôm được ba đơn. Bấm đặt chậm chân hơn người
			# khác thì đơn không lọt vào bếp, và tiền cũng không bị trừ.
			if not PhoneData.dish_of(id).is_empty() and shop_slots_left() <= 0:
				done.append({
					"player": player_id,
					"kind": "phone",
					"ok": false,
					"text": "Quán đã nhận đủ %d đơn của lượt này, đơn %s của bạn không vào bếp."
						% [shop_order_cap(), goods["name"]],
				})
				continue
			actor.spend(bill)
			# Hàng không vào túi ngay nữa: đặt lượt này thì hai lượt sau mới cầm
			# được. Món của quán ăn còn phải qua tay nhân viên quán trước đã.
			_queue_delivery(player_id, goods, count, id, unit)
			actor.remember({
				"date": today,
				"time": personal_stamp(player_id, "mua:%d" % i),
				"coord": actor.coord,
				"kind": LOG_SHOP,
				"text": "Đặt mua %s ×%d của %s, trả %d $" % [
					goods["name"], count, goods["shop"], bill],
			})
			done.append({
				"player": player_id,
				"kind": "phone",
				"ok": true,
				"order": ORDER_BUY,
				"text": "Đã đặt %s ×%d. Hàng về túi sau hai lượt nữa."
					% [goods["name"], count],
			})
		elif entry.get("kind", "") == ORDER_POST:
			if entry.get("cos_action", "") == TurnOrderKinds.COS_SABOTAGE_POST:
				done.append(_publish_cos_sabotage(player_id, entry, i))
			else:
				done.append(_publish(player_id, entry, i))
		elif entry.get("kind", "") == ORDER_MAIL:
			done.append(_reply_mail(player_id, entry))
		elif entry.get("kind", "") == ORDER_MISSION:
			done.append(_answer_mission(player_id, entry))
		elif entry.get("kind", "") == ORDER_DISLIKE:
			done.append_array(_apply_dislike(player_id, id))
		elif entry.get("kind", "") == ORDER_LIKE:
			done.append_array(_apply_like(player_id, id))
		elif entry.get("kind", "") == ORDER_LINK:
			done.append(_open_link(player_id, id))
		elif entry.get("kind", "") == ORDER_SOS:
			done.append(_apply_sos(player_id))
		elif entry.get("kind", "") == ORDER_COS_INFECT:
			Cos.infect(actor, round_number)
			done.append({"player": player_id, "kind": "cos_admin", "ok": true, "text": ""})
		elif entry.get("kind", "") == ORDER_COS_CLEANSE:
			Cos.cleanse(actor)
			done.append({"player": player_id, "kind": "cos_admin", "ok": true, "text": ""})
	return done


func _publish_cos_sabotage(player_id: String, entry: Dictionary, index: int) -> Dictionary:
	var actor: Player = players[player_id]
	var coord := Vector2i(int(entry.get("x", -1)), int(entry.get("y", -1)))
	_feed_serial += 1
	var result := CosRecruitment.execute_sabotage_publish_at(
		actor, board, world, feed, coord, _feed_serial,
		shared_stamp("bai:cos:%d:%s" % [index, player_id], player_order), round_number)
	return {
		"player": player_id,
		"kind": "phone",
		"ok": result.get("ok", false),
		"order": ORDER_POST,
		"anon": true,
		"text": result.get("text", result.get("reason", "Không thể đăng bài COS.")),
	}


## Người chơi bấm mở một đường dẫn kèm trong thư.
##
## Đây là đường lây thứ hai của COS, và là đường DUY NHẤT người chơi tự chọn.
## Đường dẫn độc hay sạch bốc theo mã thư và hạt giống ván chứ không theo người
## đọc: cùng một lá thư thì với ai nó cũng độc hoặc cũng sạch như nhau, nên hai
## người chơi so thư với nhau là ra. Ai muốn biết trước thì mang tới Trung tâm An
## toàn Mạng mà soi.
##
## Lời báo trả về giống hệt nhau trong cả hai trường hợp. Trang mở ra, và không
## có gì để thấy — người vừa dính COS không được báo gì cả.
func _open_link(player_id: String, letter_id: String) -> Dictionary:
	var actor: Player = players[player_id]
	var letter := Inbox.find(actor, letter_id)
	if letter.is_empty() or letter.get("link_opened", false):
		return {
			"player": player_id,
			"kind": "phone",
			"ok": false,
			"text": "Đường dẫn không mở được.",
		}
	letter["link_opened"] = true
	if Cos.link_is_hostile(letter_id):
		Cos.infect(actor, round_number)
	return {
		"player": player_id,
		"kind": "phone",
		"ok": true,
		"order": ORDER_LINK,
		"text": "Bạn mở đường dẫn trong thư \"%s\". Trang tải xong rồi để đó."
			% letter.get("subject", ""),
	}


## Lượt này người chơi có bấm gọi cấp cứu không. Gọi rồi thì họ không "đứng yên
## hết lượt" — họ được chở đi.
static func _called_sos(intent: TurnIntent) -> bool:
	for entry: Dictionary in intent.orders:
		if entry.get("kind", "") == ORDER_SOS:
			return true
	return false


## Xe cấp cứu tới chở người chơi thẳng vào bệnh viện.
##
## Đây là cách duy nhất trong ván dời chỗ mà không phải đi từng ô: đúng ra thì
## nó vẫn là một nước đi, chỉ khác là người chơi nằm trên cáng chứ không tự bước,
## nên không tốn sức và không tốn tiền xe.
func _apply_sos(player_id: String) -> Dictionary:
	var actor: Player = players[player_id]
	var to := board.coord_of_building(HospitalEvent.BUILDING_ID)
	var from := actor.coord
	# Xe cấp cứu chở đi thì cũng là ra khỏi căn phòng đang trú, y như tự bước ra.
	RentHouseEvent.step_out(actor)
	if from != to:
		board.tile_at(from).remove_occupant(player_id)
		actor.coord = to
		actor.discover(to)
		board.tile_at(to).add_occupant(player_id)
		_log_departure(actor, from)
	actor.remember({
		"date": world.date_text(),
		"time": personal_stamp(player_id, "capcuu"),
		"coord": to,
		"kind": LOG_MOVE,
		"text": "Gọi xe cấp cứu, tỉnh dậy ở bệnh viện",
	})
	# Cấp cứu không chỉ thả người bệnh trước cửa. Đây là đường nhập viện khẩn:
	# sau khi xe đưa tới nơi, bệnh viện lập tức nhận điều trị theo đúng thời gian
	# của trạng thái nặng nhất; phí vẫn chỉ thu lúc xuất viện như nhập viện thường.
	var admission := HospitalEvent.resolve_admit(actor)
	var arrived_text := HospitalEvent.say("sos_arrived")
	if admission.get("ok", false):
		arrived_text += "\n\n" + String(admission.get("text", ""))
	return {
		"player": player_id,
		"kind": "sos",
		"ok": true,
		"order": ORDER_SOS,
		"from": from,
		"to": to,
		"text": arrived_text,
		"admitted": admission.get("ok", false),
		"treatment_turns": admission.get("turns", 0),
		"fee": HospitalEvent.treat_fee(actor),
	}


## Trả lời một bức thư trong hộp thư INBOX. Nhận việc, từ chối hay lấy thưởng
## đều đi qua đây, vì cả ba đều đổi trạng thái nhân vật nên phải xảy ra ở Giai
## đoạn Thực thi như mọi thứ khác.
func _reply_mail(player_id: String, entry: Dictionary) -> Dictionary:
	var actor: Player = players[player_id]
	var letter_id: String = entry.get("id", "")
	var act: String = entry.get("act", "")
	var check := Inbox.check(actor, letter_id, act)
	if not check["ok"]:
		return {
			"player": player_id,
			"kind": "mail",
			"ok": false,
			"text": check["reason"],
		}

	if letter_id == "cos_invite":
		var text := ""
		if act == Inbox.ACT_DECLINE:
			text = "Bạn đã từ chối lời mời từ tổ chức ẩn danh."
		elif act == Inbox.ACT_ACCEPT:
			if Cos.state_of(actor) == Cos.STATE_GRAY:
				actor.add_flag(Cos.FLAG_COLLABORATOR)
				text = "Bạn đã gia nhập COS. Kể từ lúc này, bạn là một thành viên phe Đen và sẽ nhận trợ cấp 120$/lượt."
			else:
				actor.add_flag("FLAG_COS_RECRUITING")
				CosRecruitment.start_propaganda_mission(
					actor, board, round_number,
					event_rng("cos:recruitment", actor.id),
					world.date_text(),
					personal_stamp(actor.id, "mail:cos_doc")
				)
				text = "Lời mời đã được chấp nhận. COS đã gửi tài liệu mật giao nhiệm vụ đầu tiên vào hộp thư của bạn."
		var letter := Inbox.find(actor, letter_id)
		if not letter.is_empty():
			letter["read"] = true
			letter["state"] = Inbox.STATE_DECLINED if act == Inbox.ACT_DECLINE else Inbox.STATE_ACCEPTED
			letter["reply"] = text
		return {
			"player": player_id,
			"kind": "mail",
			"ok": true,
			"order": ORDER_MAIL,
			"text": text,
		}

	var linked_letter := Inbox.find(actor, letter_id)
	var linked_mission := Inbox.mission_of(actor, linked_letter)
	var text := Inbox.answer(actor, letter_id, act, round_number)
	if act == Inbox.ACT_CLAIM and linked_mission != null \
			and linked_mission.source == "cos_trap" \
			and linked_mission.status == Mission.Status.CLAIMED:
		if _start_cos_loyalty_after_trap_claim(actor):
			text += " Tổ chức đã gửi Nhiệm vụ 4: Kiểm tra lòng trung thành vào FLOW."
	return {
		"player": player_id,
		"kind": "mail",
		"ok": true,
		"order": ORDER_MAIL,
		"text": text,
	}


## Trả lời một việc trên bảng nhiệm vụ: nhận việc, bỏ qua hay lấy thưởng.
##
## Cả ba đều đổi trạng thái nhân vật nên phải xảy ra ở Giai đoạn Thực thi như
## mọi thứ khác — giao diện chỉ đặt việc này vào quyết định của lượt chứ không
## tự cộng tiền hay tự đổi trạng thái nhiệm vụ.
func _answer_mission(player_id: String, entry: Dictionary) -> Dictionary:
	var actor: Player = players[player_id]
	var mission_id: String = entry.get("id", "")
	var act: String = entry.get("act", "")
	var check := check_mission_act(actor, mission_id, act)
	if not check["ok"]:
		return {"player": player_id, "kind": "mission", "ok": false, "text": check["reason"]}

	var mission := Missions.find(actor, mission_id)
	var title := mission.title
	var text := ""
	if act == MISSION_LOYALTY:
		var loyalty := CosRecruitment.execute_loyalty_check(actor)
		if not loyalty.get("ok", false):
			return {"player": player_id, "kind": "mission", "ok": false,
				"text": loyalty.get("reason", "Không thể hoàn thành kiểm tra lòng trung thành.")}
		actor.remember({
			"date": world.date_text(),
			"time": personal_stamp(player_id, "viec:cos_loyalty"),
			"coord": actor.coord,
			"kind": LOG_MISSION,
			"text": "Hoàn thành nhiệm vụ COS: Kiểm tra lòng trung thành; đã trao %d điểm Uy tín công dân." % loyalty.get("transferred", 0),
			"bubble_shareable": false,
		})
		return {
			"player": player_id,
			"kind": "mission",
			"ok": true,
			"order": ORDER_MISSION,
			"mission": mission_id,
			"loyalty_completed": true,
			"reputation_transferred": loyalty.get("transferred", 0),
			"text": loyalty.get("text", ""),
		}
	# Nếu thẻ do INBOX giao, xử lý qua chính lá thư để trạng thái/reply của cả hai
	# giao diện đổi cùng lúc. Nhiệm vụ giao trực tiếp vẫn đi lối Missions bên dưới.
	var source_letter := Inbox.find(actor, mission.source_id)
	if not source_letter.is_empty():
		var inbox_act := Inbox.ACT_ACCEPT
		match act:
			MISSION_ABANDON:
				inbox_act = Inbox.ACT_DECLINE
			MISSION_CLAIM:
				inbox_act = Inbox.ACT_CLAIM
		text = Inbox.answer(actor, source_letter.get("id", ""), inbox_act, round_number)
	else:
		match act:
			MISSION_ACCEPT:
				Missions.accept(actor, mission_id, round_number)
				text = "Bạn đã nhận nhiệm vụ: %s." % title
			MISSION_ABANDON:
				Missions.remove(actor, mission_id)
				text = "Bạn đã bỏ qua nhiệm vụ: %s." % title
			MISSION_CLAIM:
				var paid := Missions.claim(actor, mission_id)
				if not paid["ok"]:
					return {"player": player_id, "kind": "mission", "ok": false,
						"text": paid["reason"]}
				text = "Đã xong: %s.%s" % [title,
					"" if String(paid["text"]).is_empty() else " %s" % paid["text"]]
	# Việc này có thể là việc một bức thư đã nhờ, nên hộp thư phải nghe ngóng theo.
	Inbox.sync(actor)
	if act == MISSION_CLAIM and mission.source == "cos_trap" \
			and mission.status == Mission.Status.CLAIMED:
		if _start_cos_loyalty_after_trap_claim(actor):
			text += " Tổ chức đã gửi Nhiệm vụ 4: Kiểm tra lòng trung thành vào FLOW."
	return {
		"player": player_id,
		"kind": "mission",
		"ok": true,
		"order": ORDER_MISSION,
		"mission": mission_id,
		"text": text,
	}


## Ghi những gì vừa xảy ra trong lượt lên bảng nhiệm vụ của một người, rồi chốt
## xem việc nào vừa đủ điều kiện.
##
## Đây là chỗ duy nhất biến kết quả của một lượt thành tiến độ nhiệm vụ. Từng
## nút bấm trong giao diện KHÔNG tự đi báo là mình vừa làm xong việc gì: nó chỉ
## sinh ra một kết quả ở Giai đoạn Thực thi, rồi hàm này đọc kết quả ấy.
##
## Gọi sau khi cả bàn đã dời quân xong, nên "có mặt tại công trình" tính theo
## chỗ người chơi đứng lúc lượt khép lại. Mọi máy chạy hàm này với cùng một bộ
## kết quả nên bảng nhiệm vụ của ai cũng giống nhau.
func _advance_missions(player_id: String, results: Array) -> Array:
	var actor: Player = players[player_id]
	if Missions.active(actor).is_empty():
		return []

	for result: Dictionary in results:
		if result.get("player", "") != player_id or not result.get("ok", false):
			continue
		match result.get("kind", ""):
			"move":
				Missions.record(actor, Missions.EV_WALK, (result.get("path", []) as Array).size())
				# Nhiệm vụ tới nơi hoàn thành ngay cả khi công trình chỉ nằm giữa
				# lộ trình; không bắt người chơi kết thúc lượt đúng trên ô đó.
				for coord: Vector2i in result.get("path", []):
					var passed := board.tile_at(coord)
					if passed == null:
						continue
					for building_id: String in passed.buildings:
						Missions.record(actor, Missions.EV_VISIT, 1, building_id)
			"phone":
				if result.get("order", "") == ORDER_BUY:
					Missions.record(actor, Missions.EV_BUY)
				elif result.get("order", "") == ORDER_POST:
					Missions.record(actor, Missions.EV_POST, 1,
						Missions.TAG_ANON if result.get("anon", false) else "")
			"action", "school", "sports", "eatery":
				# Việc làm tại một công trình: nghề nghiệp và công trình giao việc gì
				# thì nghe đúng mã hành động ấy.
				var action_id: String = result.get("action", "")
				if not action_id.is_empty():
					Missions.record(actor, Missions.EV_ACTION, 1, action_id)
			"road_event_action":
				if result.get("resolved", true):
					Missions.record(actor, Missions.EV_EVENT, 1, result.get("event_id", ""))

	var tile := board.tile_at(actor.coord)
	if tile != null:
		for building_id: String in tile.buildings:
			Missions.record(actor, Missions.EV_VISIT, 1, building_id)

	var done: Array = []
	for mission: Mission in Missions.settle(actor):
		# Vừa đủ điều kiện là đã thành một thành tích, nên vào nhật ký ngay chứ
		# không đợi tới lúc lấy thưởng — người chơi kể lại được lên BUBBLE.
		var reward_note := Missions.reward_text(mission)
		actor.remember({
			"date": world.date_text(),
			"time": personal_stamp(player_id, "nhiemvu:%s" % mission.id),
			"coord": actor.coord,
			"kind": LOG_MISSION,
			"text": "Hoàn thành nhiệm vụ: %s%s" % [mission.title,
				"" if reward_note.is_empty() else ". Phần thưởng: %s" % reward_note],
		})
		done.append({
			"player": player_id,
			"kind": "mission",
			"ok": true,
			"mission": mission.id,
			"text": "Nhiệm vụ hoàn thành: %s. Mở bảng nhiệm vụ để nhận thưởng."
				% mission.title,
		})
	# Hộp thư là một trong những nơi giao việc, nên thư phải kể lại đúng chuyện mà
	# bảng nhiệm vụ vừa chốt.
	Inbox.sync(actor)
	return done


## Giao một việc mới cho một người chơi. Đây là cửa ngõ mà mọi hệ thống trong
## ván — nghề nghiệp, biến cố, công trình, NPC — dùng để đưa nhiệm vụ lên bảng.
##
## Chỉ gọi ở Giai đoạn Thực thi hoặc lúc mở lượt, và gọi trên mọi máy với cùng
## một bản mô tả: bảng nhiệm vụ không đi qua mạng, mỗi máy tự dựng lại.
##
## Xem `Missions.create()` để biết bản mô tả gồm những gì. Trả về nhiệm vụ vừa
## dựng, hoặc null nếu bản mô tả không dùng được.
func give_mission(player_id: String, spec: Dictionary) -> Mission:
	var actor := player(player_id)
	if actor == null:
		push_warning("Không giao được nhiệm vụ: không có người chơi %s." % player_id)
		return null
	var mission := Missions.create(actor, spec, round_number)
	if mission != null:
		mission_arrivals[player_id] = int(mission_arrivals.get(player_id, 0)) + 1
	return mission


## Khép sổ bảng nhiệm vụ của lượt vừa mở: việc nào quá hạn thì hỏng, và hình
## phạt của nó giáng xuống đúng một lần.
##
## Gọi ngay sau khi `round_number` đã nhảy, trước hộp thư — bức thư nào đã nhờ
## một việc vừa hỏng thì `Inbox.expire()` mới có cái để báo lại.
func _advance_mission_turn() -> void:
	for id: String in player_order:
		var actor: Player = players[id]
		for mission: Mission in Missions.advance_turn(actor, round_number):
			# Việc nhận qua hộp thư thì để chính người gửi nói lời cuối của họ.
			if not Inbox.find(actor, mission.source_id).is_empty():
				continue
			if round_notices.has(id):
				continue
			var fined := Missions.penalty_text(mission)
			round_notices[id] = {
				"title": "Nhiệm vụ thất bại",
				"text": "%s đã quá hạn.%s" % [mission.title,
					"" if fined.is_empty() else "\n\nBạn chịu: %s" % fined],
				"label": "Đóng",
			}
		Inbox.sync(actor)
	_check_discredited_eliminations()


## Gửi thư của lượt mới tới hộp thư của từng người, và khép lại những bức đã quá
## hạn. Thư bốc theo hạt giống ván nên máy nào cũng dựng ra đúng bấy nhiêu bức.
func _deliver_mail() -> void:
	mail_arrivals.clear()
	for id: String in living():
		var actor: Player = players[id]
		for letter: Dictionary in Inbox.expire(actor, round_number):
			# Lời báo của nghề nghiệp quan trọng hơn, có rồi thì nhường chỗ cho nó.
			if round_notices.has(id):
				continue
			round_notices[id] = {
				"title": "Hết hạn: %s" % letter.get("subject", ""),
				"text": "%s vừa khép lại bức thư gửi cho bạn.\n\n%s" % [
					letter.get("from", ""), letter.get("reply", "")],
				"label": "Đóng",
			}
		var arrived := Inbox.deliver(actor, round_number,
			event_rng(MAIL_PURPOSE, id), board)
		for letter: Dictionary in arrived:
			letter["date"] = world.date_text()
			letter["time"] = personal_stamp(id, "%s:%s" % [MAIL_PURPOSE, letter.get("id", "")])
			actor.receive_letter(letter)
		if not arrived.is_empty():
			mail_arrivals[id] = arrived.size()

		# Gửi thư kết quả Quầy sổ số nếu đến hạn sau 4 lượt
		var lottery_delivered := LotteryStall.process_deliveries(actor, round_number, world.date_text(), personal_stamp(id, "lottery:kq"))
		if not lottery_delivered.is_empty():
			mail_arrivals[id] = int(mail_arrivals.get(id, 0)) + lottery_delivered.size()

		Inbox.trim(actor)


## Mở thưởng nhiệm vụ 1 và giao nhiệm vụ 2 cùng đầu lượt n+1.
func _deliver_cos_sabotage_missions() -> void:
	for id: String in living():
		var actor: Player = players[id]
		if not CosRecruitment.sabotage_delivery_due(actor, round_number):
			continue
		CosRecruitment.unlock_propaganda_reward(actor, round_number)
		var delivered := CosRecruitment.start_sabotage_mission(
			actor,
			round_number,
			event_rng("cos:sabotage:mission", id),
			world.date_text(),
			personal_stamp(id, "viec:cos_sabotage")
		)
		if delivered.is_empty():
			continue
		mail_arrivals[id] = int(mail_arrivals.get(id, 0)) + 1
		Inbox.trim(actor)


## Nhiệm vụ 3 chỉ được giao khi lượt kế sau nhiệm vụ 2 đã thật sự mở. Chạy sau
## `_deliver_mail()` để số thư mới do FLOW vừa dọn không xóa mất lượt giao COS.
func _deliver_cos_trap_missions() -> void:
	for id: String in living():
		var actor: Player = players[id]
		if not CosRecruitment.trap_delivery_due(actor, round_number):
			continue
		# Nhiệm vụ 2 chỉ mở khóa nút nhận 150$ tại đây; người chơi phải tự nhận.
		# Không tạo round_notice riêng vì FLOW/Bảng nhiệm vụ đã phản ánh trạng thái.
		CosRecruitment.unlock_sabotage_reward(actor, round_number)
		var delivered := CosRecruitment.start_trap_mission(
			actor,
			round_number,
			event_rng("cos:trap:mission", id),
			world.date_text(),
			personal_stamp(id, "viec:cos_trap"),
			cos_trap_drawn_ids
		)
		if delivered.is_empty():
			continue
		mail_arrivals[id] = int(mail_arrivals.get(id, 0)) + 1
		Inbox.trim(actor)


## Việc đặt bẫy là hành động cuối cùng, nhưng nút nhận 170$ chỉ được mở khi lượt
## sau bắt đầu. Không tạo popup riêng: FLOW và Bảng nhiệm vụ đã hiển thị nút
## nhận thưởng; người chơi vẫn phải tự nhận tiền.
func _unlock_cos_trap_rewards() -> void:
	for id: String in player_order:
		var actor: Player = players.get(id, null)
		if actor == null or not CosRecruitment.trap_reward_due(actor, round_number):
			continue
		CosRecruitment.unlock_trap_reward(actor, round_number)


## Cả nút nhận 170$ trong FLOW và nút ở Bảng nhiệm vụ đều hội tụ tại đây. Chỉ
## khi Missions đã đánh dấu khoản thưởng là CLAIMED thì nhiệm vụ cuối mới tới.
func _start_cos_loyalty_after_trap_claim(actor: Player) -> bool:
	if actor == null:
		return false
	var delivered := CosRecruitment.start_loyalty_mission(
		actor,
		round_number,
		world.date_text(),
		personal_stamp(actor.id, "viec:cos_loyalty_delivery")
	)
	if delivered.is_empty():
		return false
	mail_arrivals[actor.id] = int(mail_arrivals.get(actor.id, 0)) + 1
	mission_arrivals[actor.id] = int(mission_arrivals.get(actor.id, 0)) + 1
	Inbox.trim(actor)
	return true


## Bản lưu cũ có thể đã nhận 170$ trước khi nhiệm vụ 4 tồn tại. Quét đầu lượt
## giúp trường hợp ấy được nối lại mà vẫn không giao sớm cho người chưa nhận tiền.
func _deliver_cos_loyalty_missions() -> void:
	for id: String in living():
		_start_cos_loyalty_after_trap_claim(players[id])


## Hoàn thành nhiệm vụ cuối ở Giai đoạn Thực thi; lúc `begin_next_round()` chạy
## mới đổi Trắng → Đen và từ lượt vừa mở này bắt đầu hưởng 120$/lượt.
func _promote_completed_cos_recruits() -> void:
	for id: String in living():
		var actor: Player = players[id]
		if not CosRecruitment.promotion_due(actor):
			continue
		Cos.mark_collaborator(actor)
		CosRecruitment.finish_promotion(actor)
		_append_cos_round_notice(id, "Chính thức gia nhập tổ chức",
			"Bạn đã vượt qua kiểm tra lòng trung thành. Kể từ lượt này, bạn là thành viên phe Đen và nhận 120$/lượt.")


## Bẫy nổ trong Giai đoạn Thực thi nhưng thông báo riêng chỉ hiện cho người đặt
## khi lượt mới mở. Gỡ metadata khỏi kết quả công khai sau khi đã cất vào hàng đợi.
func _queue_cos_trap_notice(road_result: Dictionary) -> void:
	if road_result.get("event_id", "") != "cos_trap":
		return
	var planter_id: String = road_result.get("planter_id", "")
	if planter_id.is_empty():
		return
	if not cos_trap_trigger_notices.has(planter_id):
		cos_trap_trigger_notices[planter_id] = []
	var notices: Array = cos_trap_trigger_notices[planter_id]
	notices.append("Một người chơi vừa đi vào %s và kích hoạt %s bạn đã thiết lập." % [
		road_result.get("place_name", "vị trí được chỉ định"),
		road_result.get("trap_title", "cái bẫy"),
	])
	road_result.erase("planter_id")
	road_result.erase("trap_title")
	road_result.erase("place_name")


## Nạn nhân thấy hậu quả ngay ở lượt bước vào bẫy. Dòng này cố ý không cho đăng
## lên BUBBLE; cả UI lẫn validator đều đọc `bubble_shareable` để khóa đường đó.
func _record_cos_trap_history(player_id: String, road_result: Dictionary) -> void:
	if road_result.get("event_id", "") != "cos_trap":
		return
	var actor: Player = players.get(player_id, null)
	if actor == null:
		return
	var title: String = road_result.get("popup_title", "Dính bẫy")
	var effects: String = road_result.get("effect_text", "")
	actor.remember({
		"date": world.date_text(),
		"time": personal_stamp(player_id, "biencco:cos_trap"),
		"coord": road_result.get("tile", actor.coord),
		"kind": LOG_EVENT,
		"text": "%s%s" % [title, "" if effects.is_empty() else ": %s" % effects],
		"bubble_shareable": false,
	})


func _flush_cos_trap_notices() -> void:
	for id: String in cos_trap_trigger_notices:
		var lines: Array = cos_trap_trigger_notices[id]
		if lines.is_empty():
			continue
		_append_cos_round_notice(id, "Bẫy COS đã được kích hoạt", "\n".join(lines))
	cos_trap_trigger_notices.clear()


func _append_cos_round_notice(player_id: String, title: String, message: String) -> void:
	if message.is_empty():
		return
	if round_notices.has(player_id):
		var current: Dictionary = round_notices[player_id]
		var old_text: String = current.get("text", "")
		current["text"] = message if old_text.is_empty() else "%s\n\n%s" % [old_text, message]
		round_notices[player_id] = current
		return
	round_notices[player_id] = {
		"title": title,
		"text": message,
		"label": "Đã hiểu",
	}


## Lấy một món trong túi ra dùng. Đây là việc duy nhất trong ván có tác dụng
## ngay tại chỗ chứ không chờ Giai đoạn Thực thi.
##
## Sở dĩ nó được đứng ngoài luật chung vì miếng ăn ngụm nước không đụng tới ai
## khác: nó chỉ hạ đói khát của chính người ăn, không tranh giành gì với người
## chơi khác nên bấm sớm hay muộn cũng không đem lại lợi thế nào. Bù lại, việc
## này phải được gửi thẳng tới mọi máy ngay khi xảy ra (`Lobby.use_item`) chứ
## không đi ké quyết định của lượt như đơn hàng hay bài đăng.
##
## Chỉ dùng được trong lúc còn suy nghĩ. Giai đoạn Thực thi đang chạy thì thôi:
## lúc ấy đói khát còn đang bị chính nước đi của lượt cộng trừ, chen ngang vào
## là mỗi máy ra một con số khác nhau.
func consume_item(player_id: String, item_id: String) -> Dictionary:
	var actor := player(player_id)
	if actor == null:
		return {"ok": false, "reason": "Không có người chơi %s." % player_id}
	if phase != Phase.PLANNING:
		return {"ok": false, "reason": "Lượt đang được thực thi, chờ xong đã."}
	var stock := actor.find_item(item_id)
	if stock.is_empty():
		return {"ok": false, "reason": "Trong túi không còn món này để dùng."}

	# Giờ giấc bốc theo món và theo số món còn lại, nên dùng liền mấy phần trong
	# cùng một lượt thì mỗi lần một giờ, mà máy nào cũng chép ra đúng bấy nhiêu.
	var stamp := personal_stamp(player_id, "dung:%s:%d" % [item_id, int(stock.get("count", 1))])
	var item := actor.take_item(item_id)
	var hunger := int(item.get("hunger", 0))
	var thirst := int(item.get("thirst", 0))
	# Ăn trước uống sau, đúng thứ tự cũ: thanh đói không hạ xuống dưới mức khát
	# đang có, nên phần ăn vượt quá mức ấy coi như bỏ phí.
	actor.relieve_hunger(hunger)
	actor.relieve_thirst(thirst)
	actor.remember({
		"date": world.date_text(),
		"time": stamp,
		"coord": actor.coord,
		"kind": LOG_BAG,
		"text": "Lấy %s trong túi ra dùng" % item.get("name", ""),
	})

	var eased: PackedStringArray = []
	if hunger != 0:
		eased.append(PhoneData.vital_note("đói", hunger))
	if thirst != 0:
		eased.append(PhoneData.vital_note("khát", thirst))
	return {
		"ok": true,
		"reason": "",
		"name": item.get("name", ""),
		"hunger": hunger,
		"thirst": thirst,
		"text": "Bạn vừa dùng %s%s." % [item.get("name", ""),
			"" if eased.is_empty() else " (%s)" % " · ".join(eased)],
	}


## Mở lượt suy nghĩ tiếp theo. Gọi sau khi hoạt ảnh của Giai đoạn Thực thi đã
## chạy xong.
func begin_next_round() -> void:
	if phase != Phase.EXECUTING:
		return
	# Ai còn đang làm nốt ca ở quán thì tới đây là hết giờ. Phải khép trước khi số
	# vòng nhảy lên, vì đơn hàng của ca bốc theo đúng số vòng ấy.
	_close_open_shifts()
	shifts_done.clear()
	shift_overtime.clear()
	# Lượt vừa khép lại kéo theo vài ngày trên lịch thành phố.
	world.advance_after_round(round_number)
	round_number += 1
	for id: String in player_order:
		road_events.tick_temporary_effects(players[id], round_number)
	round_notices.clear()
	life_notices.clear()
	_promote_completed_cos_recruits()
	# Cái giá của một lượt trôi qua mà không lo cho thân mình: đồng hồ của mọi
	# trạng thái bất lợi nhích một nấc, và ai để cả hai thanh cạn thì mất tim.
	_settle_life()
	# COS đi tìm máy mới trước khi Trung tâm trả kết quả. Nếu đúng lúc chờ quét mà
	# tài khoản vừa chuyển Xám thì lần quét đã đăng ký vẫn phát hiện và loại bỏ nó.
	_spread_cos()
	_resolve_self_scans()
	# Pin của lượt vừa khép lại: ai qua đêm trong phòng trọ thì máy được cắm sạc,
	# còn lại thì hao như thường. Phải đọc trạng thái trú TRƯỚC `_settle_rent()`,
	# vì chính hàm ấy có thể vừa kết thúc hợp đồng của họ.
	for id: String in player_order:
		if RentHouseEvent.is_sheltered(players[id]):
			players[id].phone.charge(RentHouseEvent.battery_gain())
		else:
			players[id].phone.drain()
	# Rồi hợp đồng thuê phòng mới nhích một lượt. Chạy sau `_settle_life()` để
	# người vừa bị loại không còn nằm trong danh sách.
	_settle_rent()
	# Đơn nào nhân viên chưa kịp gửi thì hệ thống gửi hộ, đơn nào bị huỷ thì hoàn
	# tiền và báo cho khách. Phải chạy sau khi dọn bảng lời báo, nếu không lời báo
	# huỷ đơn vừa ghi ra đã bị xoá ngay.
	_settle_restaurant_orders()
	_settle_fastfood_orders()
	_settle_tea_stall_orders()
	# Người đang đi làm có thêm một lượt thâm niên, rồi mới xét xem lượt này họ
	# còn giữ được việc hay không — mất việc thì cũng mất luôn lương lượt đó.
	for id: String in living():
		if players[id].has_job():
			players[id].job_turns += 1
	_settle_careers()
	if is_subsidy_round(round_number):
		pay_subsidy()
	pay_wages()
	_flush_cos_trap_notices()
	_unlock_cos_trap_rewards()
	# Bảng nhiệm vụ khép sổ trước hộp thư: việc quá hạn phải hỏng xong thì bức thư
	# đã nhờ nó mới biết đường mà báo là người gửi đã thôi chờ.
	_advance_mission_turn()
	_deliver_mail()
	_deliver_cos_sabotage_missions()
	_deliver_cos_trap_missions()
	_deliver_cos_loyalty_missions()
	_process_cos_invitation()
	# Hàng đặt hai lượt trước giờ mới tới tay, rồi máy đặt món của quán nạp hàng
	# đơn cho lượt mới.
	_arrive_deliveries()
	# Quán không có ai làm thì tự đổi menu theo đúng nhịp hai lượt một lần, y như
	# lúc có nhân viên — người ngồi đặt món không phân biệt được hai đằng.
	if restaurant_staff() == null \
			and round_number - _shop_menu_round >= RestaurantEvent.menu_every():
		_rotate_shop_menu()
	_build_restaurant_orders()
	_build_fastfood_orders()
	_build_tea_stall_orders()
	_build_cafe_orders()
	_collect_cos_order_changes()
	intents.clear()
	drafts.clear()
	confirmed.clear()
	execution_seconds = 0.0
	execution_base_seconds = 0.0
	phase = Phase.PLANNING
	round_started.emit(round_number)
	# Lượt vừa mở ra không còn ai để chơi nó. Báo sau `round_started` để giao diện
	# kịp vẽ lại hàng trái tim đã cạn rồi mới đóng ván lại.
	if is_over():
		match_over.emit()


## Người này đã tới được Bệnh viện chưa — đứng đúng ô ấy, hoặc đang nằm trên
## giường bệnh trong đó.
##
## Cái hạn của mỗi trạng thái là hạn ĐỂ TỚI ĐƯỢC BỆNH VIỆN, nên tới nơi rồi là
## đồng hồ đứng lại, chưa cần kịp làm thủ tục nhập viện. Nhờ vậy nút gọi cấp cứu
## mới có nghĩa: bấm ở lượt n thì lượt n+1 tỉnh dậy ở đây, và không mất trái tim
## nào cho quãng thời gian nằm trên cáng.
func reached_hospital(actor: Player) -> bool:
	if actor == null:
		return false
	if actor.busy_kind == Player.BUSY_TREATMENT:
		return true
	return actor.coord == board.coord_of_building(HospitalEvent.BUILDING_ID)


## Khép lại chuyện thân thể của lượt: trạng thái nào tới hạn thì lấy điểm mạng,
## ai để cả đói lẫn khát chạm trần thì mất trọn một trái tim, và ai mất trái tim
## cuối cùng thì rời ván tại đây.
##
## Hai nguồn tổn thất này CỘNG DỒN vào cùng một thang điểm mạng: mang hai vết
## thương cùng tới hạn trong một lượt thì mất cả hai phần, không có ai được che
## chở vì "một lượt chỉ mất một lần".
##
## Trạng thái không biến mất sau khi đã lấy điểm mạng — đồng hồ chỉ lên dây lại.
## Nhờ vậy không ai chọn được đường "chịu mất một trái tim cho rẻ hơn tiền viện
## phí": lượt sau nó lại đòi, và đòi mãi cho tới khi có người chữa.
func _settle_life() -> void:
	LifeRentSystem.settle_life(player_order, players, reached_hospital, _eliminate, life_notices)


## Mất trái tim cuối cùng: người này rời ván ngay tại đây.
##
## Quân cờ được nhấc khỏi bàn nên từ lượt sau không ai còn thấy họ ở ô nào cả, và
## mọi thứ thế giới còn giữ của họ — nghề nghiệp, ca làm, việc đang dở — đều được
## trả lại. Quyết định đã chốt cho lượt tới cũng bỏ, vì lượt tới họ không còn nước
## đi nào.
func _eliminate(player_id: String) -> void:
	var actor: Player = players[player_id]
	var tile := board.tile_at(actor.coord)
	if tile != null:
		tile.remove_occupant(player_id)
	actor.eliminate()
	clear_intent(player_id)
	if actor.reputation < 0:
		round_notices[player_id] = {
			"title": "Bạn đã bị loại",
			"text": "Điểm uy tín công dân của bạn đã rơi xuống dưới 0.\n\n"
				+ "Uy tín xã hội của bạn đã hoàn toàn sụp đổ. Bạn bị trục xuất khỏi thành phố "
				+ "và không thể tiếp tục tham gia ván chơi.\n\n"
				+ "Bạn vẫn xem được thành phố này, nhưng không còn đi hay làm gì được nữa.",
			"label": "Đành vậy",
		}
	else:
		round_notices[player_id] = {
			"title": "Bạn đã bị loại",
			"text": "Trái tim cuối cùng của bạn đã mất.\n\nVán chơi của bạn dừng lại ở đây: "
				+ "quân cờ được nhấc khỏi bàn, và điểm mạng thì không có cách nào lấy lại.\n\n"
				+ "Bạn vẫn xem được thành phố này, nhưng không còn đi hay làm gì được nữa.",
			"label": "Đành vậy",
		}
	player_eliminated.emit(player_id)


## COS đi tìm máy mới trong lượt vừa khép lại.
##
## Bốc theo hạt giống ván nên máy nào cũng gieo trúng đúng những người ấy, không
## phải gửi gì qua mạng. Người vừa dính KHÔNG được báo gì: không lời nhắn, không
## dấu trên thanh trạng thái. Họ chỉ mở điện thoại ra và đọc phải một con số mà
## người bên cạnh đọc ra khác.
func _spread_cos() -> void:
	LifeRentSystem.spread_cos(living(), players, round_number, match_seed, event_rng)


## Khép lại chuyện thuê trọ của lượt: mỗi hợp đồng nhích một lượt, ai hết hạn
## thì phải trả phòng.
##
## Hết hạn kéo theo ba việc cùng lúc, và cả ba đều phải xảy ra tại đây chứ không
## chờ người chơi bấm gì:
##
##   * quyền lợi của việc trú tắt — hết ẩn thân, hết miễn đói khát, hết sạc pin;
##   * quân cờ được đặt lại lên bàn ô, vì từ giờ ai đi ngang cũng thấy họ;
##   * vùng nhìn nhờ qua cửa sổ tối trở lại, trừ những ô họ đã tự đi tới.
func _settle_rent() -> void:
	LifeRentSystem.settle_rent(living(), players, board, round_notices)


## Khép lại chuyện nghề nghiệp của lượt: ai cạn uy tín nghề thì nhận quyết định
## thôi việc, ai đi hết nhiệm kỳ thì tự rời đi. Lời báo để dành cho họ đọc ở đầu
## lượt mới.
func _settle_careers() -> void:
	LifeRentSystem.settle_careers(player_order, players, round_notices)
	_check_discredited_eliminations()


func _check_discredited_eliminations() -> void:
	for id: String in living():
		var actor: Player = players.get(id, null)
		if actor != null and actor.reputation < 0:
			_eliminate(id)


## Đi hết đường đã chọn, khám phá từng ô đi qua.
##
## Đi xe thì trả bằng tiền, đi bộ thì trả bằng sức: ngồi trên xe không ai đói
## khát thêm vì quãng đường đó, nhưng tiền xe thì mất ngay khi xe lăn bánh.
func _apply_move(player_id: String, path: Array, by_car: bool = false) -> Dictionary:
	var actor: Player = players[player_id]
	var from := actor.coord
	# Bước chân ra khỏi ô cũng là bước ra khỏi căn phòng đang trú: quyền lợi của
	# nhà trọ tắt ngay tại đây, còn hợp đồng thì vẫn nằm trong túi. Quân cờ không
	# phải đặt lại lên bàn ô cũ — nó sẽ được đặt thẳng vào ô đích ngay dưới đây.
	RentHouseEvent.step_out(actor)
	board.tile_at(from).remove_occupant(player_id)
	for step: Vector2i in path:
		if not CosRecruitment.is_in_recruitment(actor):
			actor.discover(step)
	actor.coord = path[-1]
	board.tile_at(actor.coord).add_occupant(player_id)
	if FreeSkillCourse.has_keen_eye(actor):
		FreeSkillCourse.refresh_keen_eye_glimpses(actor, board)

	var cost := 0
	var fare := 0
	if by_car:
		fare = EconomyRules.ride_fare(path.size(), actor)
		actor.spend(fare)
	else:
		# Mỗi ô đi bộ ngốn một khoản đói khát bốc riêng, cộng vào cả hai thanh.
		# Cái giá của riêng người này: ai rèn được sải chân dài thì đi rẻ hơn hẳn.
		cost = actor.travel_cost(path.size(), _walk_rng(player_id))
		actor.spend_vitals(cost)

	# Đã bước khỏi ô cũ thì mọi chuyện gặp ở đó mới thành chuyện đã qua, giờ mới
	# chép được vào nhật ký. Rồi tới lượt chính lộ trình này thành một dòng.
	_log_departure(actor, from)
	actor.remember({
		"date": world.date_text(),
		"time": personal_stamp(player_id, "dichuyen"),
		"coord": actor.coord,
		"kind": LOG_MOVE,
		"text": "%s %d ô, từ %s tới %s" % [
			"Gọi xe đi" if by_car else "Đi bộ", path.size(),
			Board.coord_label(from), Board.coord_label(actor.coord)],
	})

	var where := board.tile_at(actor.coord).display_name
	return {
		"player": player_id,
		"kind": "move",
		"ok": true,
		"from": from,
		"path": path,
		"to": actor.coord,
		"by_car": by_car,
		"fare": fare,
		"cost": cost,
		"hunger": actor.hunger,
		"thirst": actor.thirst,
		"text": "%s gọi xe đi %d ô tới %s, trả %d $." % [actor.display_name, path.size(), where, fare]
			if by_car else "%s đi %d ô tới %s." % [actor.display_name, path.size(), where],
	}


## Bộ sinh ngẫu nhiên cho một lần đi bộ. Hạt giống dựng từ hạt giống ván, số
## vòng và người đang đi nên máy nào cũng bốc ra đúng bấy nhiêu điểm, không phụ
## thuộc vào thứ tự gọi.
func _walk_rng(player_id: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:di:%d:%s" % [match_seed, round_number, player_id])
	return rng


## Một lượt của người đang bận: buổi học hoặc ca làm tự trôi qua, quyết định
## duy nhất của người chơi là cách cư xử trong tình huống gặp phải.
func _apply_busy_turn(player_id: String, intent: TurnIntent) -> Dictionary:
	var actor: Player = players[player_id]
	# Lượt bị khoá tại sân vận động thuộc về trung tâm thể thao, không dính gì tới
	# trường học nên tách ra trước.
	if actor.busy_kind == Player.BUSY_TRAINING:
		return _sports_result(player_id, SportsEvent.ACT_SESSION,
			SportsEvent.resolve_session(actor, event_rng(SPORTS_PURPOSE, player_id)))
	# Một lượt nằm viện trôi qua. Lượt cuối thì chữa xong, thu tiền, cho ra viện.
	if actor.busy_kind == Player.BUSY_TREATMENT:
		return _hospital_result(player_id, HospitalEvent.ACT_TREAT,
			HospitalEvent.resolve_day(actor))
	# Lượt bị khoá tại quán ăn cũng là BUSY_WORK như ca dạy, nên phải nhìn vào nghề
	# mới biết ca này thuộc về đâu.
	#
	# Ca ở quán không được chấm ở đây: nó chỉ khép lại khi máy của người làm gửi
	# bản báo cáo về. Chưa gửi thì người ấy được làm nốt trong Giai đoạn Thực thi,
	# và giai đoạn ấy phải đủ dài cho hai mươi giây làm nốt.
	if has_work_screen(actor):
		if shifts_done.has(player_id):
			return {"player": player_id, "kind": "eatery", "ok": true, "text": ""}
		shift_overtime[player_id] = true
		var spare := RestaurantEvent.overtime_seconds()
		if FastfoodEvent.is_staff(actor):
			spare = FastfoodEvent.overtime_seconds()
		elif TeaStallEvent.is_staff(actor):
			spare = TeaStallEvent.overtime_seconds()
		elif CafeEvent.is_staff(actor):
			spare = CafeEvent.overtime_seconds()
		execution_seconds = maxf(execution_seconds, spare + EXECUTION_TAIL_SECONDS)
		return {
			"player": player_id,
			"kind": "eatery",
			"ok": true,
			"overtime": true,
			"text": "",
		}
	var rng := event_rng(SCHOOL_PURPOSE, player_id)
	if actor.busy_kind == Player.BUSY_COURSE:
		return _school_result(player_id, ACT_CLASS, SchoolEvent.resolve_class_turn(actor, rng))
	var choice := -1
	if intent.kind == TurnIntent.Kind.ACTION and intent.action_id == SchoolEvent.ACT_TEACH:
		choice = intent.choice
	return _school_result(player_id, SchoolEvent.ACT_TEACH,
		SchoolEvent.resolve_teaching_turn(actor, rng, choice))


## Kiểm tra lại điều kiện ngay lúc thực thi: trạng thái có thể đã đổi kể từ
## lúc người chơi chốt quyết định.
func _apply_action(player_id: String, action_id: String, choice: int = -1,
		picks: Array = [], orders: Array = []) -> Dictionary:
	var actor: Player = players[player_id]
	var recheck_intent := TurnIntent.interact(action_id, choice)
	for pick: int in picks:
		recheck_intent.picks.append(pick)
	for order: Dictionary in orders:
		recheck_intent.orders.append(order.duplicate(true))
	var recheck := check_legality(player_id, recheck_intent)
	if not recheck["ok"]:
		return {
			"player": player_id,
			"kind": "action",
			"ok": false,
			"text": "%s không thực hiện được: %s" % [actor.display_name, recheck["reason"]],
		}
	if road_events.is_road_action(action_id) or action_id.begins_with("cos_choice_"):
		var road_result := road_events.resolve_action(actor, action_id, board, feed,
			round_number, match_seed)
		if road_result.get("task_created", false):
			mission_arrivals[player_id] = int(mission_arrivals.get(player_id, 0)) + 1
		var planter_id: String = road_result.get("planter_id", "")
		if not planter_id.is_empty() and planter_id != player_id:
			var place_name: String = road_result.get("place_name", "Khu vực")
			round_notices[planter_id] = {
				"title": "Chiến dịch Tuyên truyền",
				"text": "Có người vừa tiếp nhận tin đồn bạn đã phát tán tại %s!" % place_name,
				"label": "Đã hiểu",
			}
		# Lựa chọn giữa các hành động đề xuất của biến cố cũng là một chuyện đã
		# trải qua, nên phải vào nhật ký để người chơi kể lại được lên BUBBLE.
		if road_result.get("ok", false):
			var event_name: String = road_events.event_definition(
				road_result.get("event_id", "")).get("name", "Biến cố")
			if road_result.get("event_id", "") == "cos_rumor":
				event_name = "Tin đồn"
			actor.remember({
				"date": world.date_text(),
				"time": personal_stamp(player_id, "biencco:%s" % action_id),
				"coord": actor.coord,
				"kind": LOG_EVENT,
				"text": "%s: %s" % [event_name, road_result.get("text", "")],
			})
		return road_result
	var tile := board.tile_at(actor.coord)
	if action_id == "cos_spread":
		var spread_res := CosRecruitment.execute_spread(
			actor, tile, round_number, board, event_rng("cos:sabotage", player_id), world.date_text(), personal_stamp(player_id, "viec:cos_spread")
		)
		if spread_res.get("ok", false):
			actor.remember({
				"date": world.date_text(),
				"time": personal_stamp(player_id, "viec:cos_spread"),
				"coord": actor.coord,
				"kind": LOG_EVENT,
				"text": spread_res.get("text", ""),
			})
		return {
			"player": player_id,
			"kind": "action",
			"ok": spread_res.get("ok", false),
			"action": action_id,
			"text": spread_res.get("text", spread_res.get("reason", "")),
		}
	if action_id == "cos_set_trap":
		var trap_res := CosRecruitment.execute_place_trap(actor, tile, round_number)
		if trap_res.get("ok", false):
			actor.remember({
				"date": world.date_text(),
				"time": personal_stamp(player_id, "viec:cos_set_trap"),
				"coord": actor.coord,
				"kind": LOG_EVENT,
				"text": trap_res.get("text", ""),
			})
		return {
			"player": player_id,
			"kind": "action",
			"ok": trap_res.get("ok", false),
			"action": action_id,
			"text": trap_res.get("text", trap_res.get("reason", "")),
		}
	# Việc đã làm ở đây thành một mẩu ký ức của ô này, chờ lúc rời đi mới chép
	# vào nhật ký cùng với toạ độ.
	actor.note_here({
		"text": catalog.action_label(action_id),
		"kind": LOG_PLACE,
		"date": world.date_text(),
		"time": personal_stamp(player_id, "viec:%s" % action_id),
	})
	var dispatched := BuildingActionDispatcher.apply_building_action(
		tile.building_id(), player_id, action_id, choice, picks, actor, board, event_rng
	)
	if not dispatched.is_empty():
		return dispatched
	return {
		"player": player_id,
		"kind": "action",
		"ok": true,
		"action": action_id,
		"building": tile.building_id(),
		"text": "%s: %s tại %s." % [
			actor.display_name, catalog.action_label(action_id), tile.display_name
		],
	}


# --- Ca làm ở quán ăn & minigame công trình ---------------------------------

func restaurant_order_queue(player_id: String) -> Array:
	return commerce.restaurant_order_queue(player(player_id))


func restaurant_menu_task(player_id: String) -> Array:
	var actor := player(player_id)
	if not RestaurantEvent.is_staff(actor) or not RestaurantEvent.menu_due(actor):
		return []
	return RestaurantEvent.pick_dishes([], RestaurantEvent.menu_size(),
		event_rng("%s:menu" % RESTAURANT_PURPOSE, player_id))


func has_work_screen(actor: Player) -> bool:
	return shifts.has_work_screen(actor)


func shift_pending(player_id: String) -> bool:
	return shifts.shift_pending(player_id, players)


func apply_shift(player_id: String, report: Dictionary) -> void:
	shifts.apply_shift(player_id, report, players, commerce, world, round_number, personal_stamp, shift_resolved.emit)


func apply_extend(player_id: String, accept: bool) -> void:
	shifts.apply_extend(player_id, accept, players, shift_resolved.emit)


func _close_open_shifts() -> void:
	shifts.close_open_shifts(player_order, players, commerce, apply_shift, apply_extend)


func shop_menu() -> Array:
	return commerce.shop_menu()


func shop_price(dish_id: String) -> int:
	return commerce.shop_price(dish_id)


func set_shop_menu(board_dishes: Array) -> void:
	commerce.set_shop_menu(board_dishes, round_number)


func _rotate_shop_menu() -> void:
	commerce.rotate_shop_menu(event_rng("%s:board" % RESTAURANT_PURPOSE, ""), round_number)


func restaurant_staff() -> Player:
	return commerce.restaurant_staff(player_order, players)


func _queue_delivery(player_id: String, goods: Dictionary, count: int,
		goods_id: String, unit_paid: int) -> void:
	commerce.queue_delivery(player_id, goods, count, goods_id, unit_paid, round_number)


func shop_order_cap() -> int:
	return commerce.shop_order_cap()


func shop_slots_left() -> int:
	return commerce.shop_slots_left()


func deliveries_for(player_id: String) -> Array:
	return commerce.deliveries_for(player_id, round_number)


func _build_restaurant_orders() -> void:
	commerce.build_restaurant_orders(restaurant_staff(), event_rng("%s:don" % RESTAURANT_PURPOSE, ""))


func tea_stall_staff() -> Player:
	return commerce.tea_stall_staff(player_order, players)


func tea_stall_order_queue(player_id: String) -> Array:
	return commerce.tea_stall_order_queue(player(player_id))


func _build_tea_stall_orders() -> void:
	commerce.build_tea_stall_orders(tea_stall_staff(), event_rng("%s:don" % TEA_STALL_PURPOSE, ""))


func cafe_staff() -> Player:
	return commerce.cafe_staff(player_order, players)


func cafe_order_queue(player_id: String) -> Array:
	return commerce.cafe_order_queue(player(player_id))


func _build_cafe_orders() -> void:
	commerce.build_cafe_orders(cafe_staff(), event_rng("%s:don" % CAFE_PURPOSE, ""))


func fastfood_staff() -> Player:
	return commerce.fastfood_staff(player_order, players)


func fastfood_order_queue(player_id: String) -> Array:
	return commerce.fastfood_order_queue(player(player_id))


func _build_fastfood_orders() -> void:
	commerce.build_fastfood_orders(fastfood_staff(), event_rng("fastfood:don", ""))


func _collect_cos_order_changes() -> void:
	commerce.collect_cos_order_changes(player_order, players, catalog)


func _settle_fastfood_orders() -> void:
	commerce.settle_fastfood_orders(fastfood_staff(), players, round_number, round_notices)


func _settle_tea_stall_orders() -> void:
	commerce.settle_tea_stall_orders(tea_stall_staff(), players, round_number, round_notices)


func _settle_restaurant_orders() -> void:
	commerce.settle_restaurant_orders(restaurant_staff(), players, round_number, round_notices)


func _arrive_deliveries() -> void:
	commerce.arrive_deliveries(players, round_number)


func request_self_scan(player_id: String) -> Dictionary:
	var actor := player(player_id)
	if actor == null or not actor.is_playing():
		return {"ok": false, "text": "Tài khoản không còn hoạt động trong ván."}
	var phone := actor.phone
	if phone.cos_self_scan_result_round > 0:
		return {"ok": false, "text": "Một yêu cầu tự kiểm tra đang chờ kết quả."}
	if round_number < phone.cos_self_scan_available_round:
		return {"ok": false, "text": "Tính năng sẽ khả dụng lại sau %d lượt."
			% (phone.cos_self_scan_available_round - round_number)}
	if actor.money < SELF_SCAN_COST:
		return {"ok": false, "text": "Bạn cần %d $ để tự kiểm tra COS, nhưng hiện chỉ có %d $."
			% [SELF_SCAN_COST, actor.money]}
	actor.spend(SELF_SCAN_COST)
	phone.cos_self_scan_result_round = round_number + 1
	phone.cos_self_scan_available_round = round_number + SELF_SCAN_COOLDOWN_ROUNDS
	return {"ok": true, "title": "Đã tiếp nhận yêu cầu",
		"text": "Đã thanh toán %d $. ReportCOS sẽ trả kết quả tự kiểm tra vào lượt tiếp theo."
			% SELF_SCAN_COST, "money": actor.money}


func _resolve_self_scans() -> void:
	for id: String in player_order:
		var actor: Player = players[id]
		var phone := actor.phone
		if phone.cos_self_scan_result_round <= 0 \
				or round_number < phone.cos_self_scan_result_round:
			continue
		var detected := Cos.reportable(actor)
		var message := "Quá trình tự kiểm tra đã hoàn tất. Không phát hiện dấu hiệu COS; tài khoản của bạn hiện an toàn."
		if detected:
			Cos.restore_white(actor)
			message = "Hệ thống đã phát hiện dấu hiệu COS trong tài khoản. Quy trình cô lập và loại bỏ đã hoàn tất; tài khoản của bạn hiện đã trở về trạng thái an toàn."
		phone.cos_self_scan_result = {
			"detected": detected,
			"round": round_number,
			"title": "Kết quả tự kiểm tra COS",
			"text": message,
		}
		phone.cos_self_scan_result_round = 0
		round_notices[id] = {"title": "Kết quả tự kiểm tra COS",
			"text": message, "label": "Đã hiểu"}
func _process_cos_invitation() -> void:
	if round_number < 5:
		return

	# Kiểm tra người đang giữ thư mời hiện tại
	if cos_invite_target != "":
		var target: Player = players.get(cos_invite_target, null)
		var answered := false
		if target != null:
			for letter: Dictionary in target.mail:
				if letter.get("id", "") == "cos_invite":
					if letter.get("state", "") != Inbox.STATE_NEW:
						answered = true
					break
		if answered:
			cos_invite_target = ""
		elif round_number - cos_invite_round_sent >= 10:
			cos_invite_target = ""

	# Nếu đã xử lý xong người trước hoặc chưa có ai giữ, gửi cho người tiếp theo
	if cos_invite_target == "" and not cos_invite_queue.is_empty():
		cos_invite_target = cos_invite_queue.pop_front()
		var next_actor: Player = players.get(cos_invite_target, null)
		if next_actor != null and next_actor.is_playing():
			var template: Dictionary = Inbox.data().get("cos_invite", {})
			if not template.is_empty():
				var cloned := {
					"id": template.get("id", "cos_invite"),
					"kind": Inbox.KIND_STORY,
					"from": template.get("from", "Tổ chức ẩn danh"),
					"subject": template.get("subject", "Thư mời"),
					"body": template.get("body", ""),
					"state": Inbox.STATE_NEW,
					"round": round_number,
					"date": world.date_text(),
					"time": personal_stamp(cos_invite_target, "%s:cos_invite" % MAIL_PURPOSE),
					"read": false,
					"mission": "",
					"reward": {},
					"flag": "",
					"accept_label": template.get("accept_label", "Chấp nhận lời mời"),
					"decline_label": template.get("decline_label", "Từ chối lời mời"),
					"accept_text": "",
					"decline_text": "",
					"reply": "",
					"link": "",
					"link_opened": false,
					"link_checked": false,
					"link_hostile": false,
				}
				next_actor.receive_letter(cloned)
				mail_arrivals[cos_invite_target] = int(mail_arrivals.get(cos_invite_target, 0)) + 1
				cos_invite_round_sent = round_number
		else:
			# Gọi đệ quy nếu người này đã chết
			cos_invite_target = ""
			_process_cos_invitation()




func _rent_result(player_id: String, action_id: String, outcome: Dictionary) -> Dictionary:
	return BuildingActionDispatcher.rent_result(player_id, action_id, outcome)


func _hospital_result(player_id: String, action_id: String, outcome: Dictionary) -> Dictionary:
	return BuildingActionDispatcher.hospital_result(player_id, action_id, outcome)


func _restaurant_result(player_id: String, action_id: String, outcome: Dictionary) -> Dictionary:
	return BuildingActionDispatcher.restaurant_result(player_id, action_id, outcome, players[player_id].career)


func _sports_result(player_id: String, action_id: String, outcome: Dictionary) -> Dictionary:
	return BuildingActionDispatcher.sports_result(player_id, action_id, outcome)


func _school_result(player_id: String, action_id: String, outcome: Dictionary) -> Dictionary:
	return BuildingActionDispatcher.school_result(player_id, action_id, outcome, players[player_id].career)


func _is_action_open(action: Dictionary, actor: Player) -> bool:
	return BuildingActionRules.is_open(action, actor)


## Lý do cụ thể khiến một hành động chưa mở, để giải thích cho người chơi.
func _blocking_reason(action: Dictionary, actor: Player) -> String:
	return BuildingActionRules.blocking_reason(action, actor, catalog)


## Lời dẫn dạng văn bản cho ô hiện tại, dựng từ đúng phần observe() trả về.
func narrate(player_id: String) -> String:
	var info := observe(player_id)
	if info.is_empty():
		return ""

	var lines: PackedStringArray = []
	lines.append("%s · đã chơi %s" % [info["time"], info["elapsed"]])
	lines.append(info["self"]["name"])
	lines.append("Đói %d/%d · Khát %d/%d · %d♥ (%d%%)" % [
		info["self"]["hunger"], info["self"]["vital_max"],
		info["self"]["thirst"], info["self"]["vital_max"],
		info["self"]["hearts"], info["self"]["life"],
	])
	lines.append("%d $ · uy tín %d/%d" % [
		info["self"]["money"], info["self"]["reputation"], info["self"]["reputation_max"],
	])
	lines.append("")
	if not info["empty"]:
		lines.append(info["place_name"])
	lines.append(info["scene"])

	for building: Dictionary in info["buildings"]:
		lines.append("Tại đây có %s. %s" % [building["name"], building["description"]])

	var people: Array = info["people"]
	if not people.is_empty():
		var names: PackedStringArray = []
		for person: Dictionary in people:
			names.append(person["name"])
		lines.append("Cùng ô với bạn: %s." % ", ".join(names))

	var actions: Array = info["actions"]
	if not actions.is_empty():
		lines.append("Bạn có thể:")
		for action: Dictionary in actions:
			lines.append("- %s: %s" % [action.get("label", ""), action.get("description", "")])
	elif not info["buildings"].is_empty():
		lines.append("Bạn không có việc gì cần làm ở đây lúc này.")
	else:
		lines.append("Chỗ này chỉ để đi qua hoặc dừng chân.")

	var exit_names: PackedStringArray = []
	for exit_info: Dictionary in info["exits"]:
		exit_names.append(exit_info["name"])
	lines.append("Hướng đi được: %s." % ", ".join(exit_names))

	var alerts: Array = info["self"]["status_alerts"]
	if not alerts.is_empty():
		lines.append("Đang mang:")
		for alert: Dictionary in alerts:
			lines.append("- %s (%s) — %s." % [alert["name"], alert["level"], alert["text"]])

	return "\n".join(lines)
