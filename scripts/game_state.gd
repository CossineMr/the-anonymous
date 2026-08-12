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

## Ô Trung tâm An toàn Mạng — chỗ duy nhất nói thật về COS.
const CYBER_PURPOSE := "antoanmang"

## Việc bốc thư gửi tới hộp thư INBOX của một người.
const MAIL_PURPOSE := "thu"

## Giá một chuyến xe của dịch vụ tài xế online: cứ thêm một ô vào lộ trình là
## cộng thêm chừng này tiền, không có giá mở cửa. Tính thẳng như vậy thì người
## chơi nhìn lộ trình đang vẽ là nhẩm ra tiền, không phải đoán.
const RIDE_FARE_PER_TILE := 12

## Buổi học của khóa cộng đồng — không phải một lựa chọn, chỉ là lượt học trôi
## qua, nên nó không nằm trong danh mục hành động của công trình.
const ACT_CLASS := "school_class"

## Những việc làm được qua điện thoại trong một lượt.
##
## Lấy đồ trong túi ra dùng thì không nằm ở đây: miếng ăn ngụm nước có tác dụng
## ngay lúc đưa lên miệng, xem `consume_item()`.
const ORDER_BUY := "buy"
const ORDER_POST := "post"
const ORDER_MAIL := "mail"         ## trả lời một bức thư trong hộp thư INBOX
const ORDER_DISLIKE := "dislike"   ## phản đối một bài trên BUBBLE
const ORDER_MISSION := "mission"   ## trả lời một việc trên bảng nhiệm vụ
const ORDER_LIKE := "like"         ## tán thành một bài trên BUBBLE
const ORDER_SOS := "sos"           ## gọi xe cấp cứu, tỉnh dậy ở bệnh viện
const ORDER_LINK := "link"         ## mở một đường dẫn kèm trong thư INBOX

## Nút kiểm thử ở khung quản lí COS: chủ phòng tự gieo COS vào máy của chính
## mình để xem cơ chế chạy ra sao, khỏi phải chờ máy tự gieo theo `SEED_CHANCE`.
## Chỉ chủ phòng (mã người chơi "1", xem `Lobby.local_player_id()`) mới bấm
## được — soát cả ở `check_orders()` lẫn ở đây, phòng khi có bộ quyết định dựng
## bằng tay.
const ORDER_COS_INFECT := "cos_infect"
const HOST_PLAYER_ID := "1"

## Ba cách trả lời một việc trên bảng nhiệm vụ. Chúng đi kèm quyết định của lượt
## chứ không chiếm chỗ của nó, và chỉ thành sự thật ở Giai đoạn Thực thi.
const MISSION_ACCEPT := "accept"    ## nhận việc
const MISSION_CLAIM := "claim"      ## tới lấy thưởng
const MISSION_ABANDON := "abandon"  ## bỏ một việc chưa nhận

## Một lượt tán thành hay phản đối đổi bấy nhiêu uy tín của người đăng. Nhà
## truyền thông phản đối thì nặng hơn hẳn: cả bàn biết họ là ai và biết họ có
## nghề nhìn ra tin thật tin giả, nên tiếng nói của họ có sức nặng khác.
const LIKE_WEIGHT := 5
const DISLIKE_WEIGHT := 5
## Giữ đúng tỉ lệ gấp ba của bản trước (1 và 3) sau khi mức nền lên 5.
const DISLIKE_WEIGHT_COMMUNICATOR := 15

## Hai kiểu bài người chơi đăng lên mục BUBBLE.
const POST_TILE := "tile"   ## vị trí và những gì thấy được ở một ô
const POST_LOG := "log"     ## một chuyện mình đã trải qua, chép từ nhật ký

## Một lượt chỉ đăng được chừng này bài lên BUBBLE. Tiếng nói trên mạng phải là
## thứ có giá: đăng bao nhiêu cũng được thì một người dư thời gian có thể lấp kín
## bảng tin bằng chuyện của riêng mình, và bài của người khác trôi mất trước khi
## ai kịp đọc.
const POST_LIMIT := 2

## Tên hiện lên thay cho tên thật khi người chơi đăng ẩn danh.
const ANONYMOUS_NAME := "Người ẩn danh"

## Bảng tin giữ lại chừng này mẩu gần nhất. Ván dài thì phần đuôi chẳng ai đọc,
## mà giữ hết thì mỗi máy phải ôm một danh sách lớn dần mãi.
const FEED_LIMIT := 200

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

## Ca làm ở quán ăn của lượt này đã được chấm cho ai: player_id -> true.
##
## Ca làm là thứ duy nhất trong ván không dựng lại được từ hạt giống — kết quả
## của nó nằm ở tay người chơi trên thanh gia tốc, không phải ở một con số bốc
## ra. Vì vậy máy của chính người làm tính ra bản báo cáo rồi phát cho cả bàn
## (`Lobby.send_shift`), và mọi máy chạy `apply_shift()` với đúng bản đó. Bảng
## này là chỗ chặn để một ca không bị chấm hai lần.
var shifts_done: Dictionary = {}

## Ai đang được làm nốt ca trong Giai đoạn Thực thi: player_id -> true. Đặt ra ở
## `execute_round()`, dọn khi mở lượt mới.
var shift_overtime: Dictionary = {}

## Đơn đang nằm trên máy đặt món của quán trong lượt này. Đây là thứ nhân viên
## quán nhìn thấy ở khu 4 màn hình làm việc.
##
## Đơn tới từ hai nguồn: người chơi khác bấm đặt trong Ngon Go ở lượt trước, hoặc
## — nếu lượt trước chẳng ai đặt gì — máy tự dựng khách cho quán khỏi ế. Cả hai
## đều dựng lại được y hệt trên mọi máy: đơn của người chơi nằm trong bộ quyết
## định đã phát đi, còn khách của máy bốc theo hạt giống ván.
var restaurant_orders: Array[Dictionary] = []

## Hàng đơn đang chờ trên màn hình của nhân viên Fast Food.
##
## Khác Quán ăn ở đúng một chỗ: KHÔNG có trần. Lượt trước bao nhiêu người bấm đặt
## thì lượt này bấy nhiêu đơn nằm chờ, và tất cả đều là trách nhiệm của nhân viên.
var fastfood_orders: Array[Dictionary] = []

## Đơn đang chờ trên quầy pha chế của quán nước.
##
## Đơn tới từ hai nguồn, giống hệt Quán ăn: người chơi khác bấm đặt trong Ngon
## Go ở lượt trước, hoặc — nếu lượt trước chẳng ai đặt gì — máy tự dựng khách
## vãng lai cho quán khỏi ế. Không có trần: một người gọi tới hai món khác nhau
## thì quầy thấy hai thẻ đơn tách biệt của cùng một khách.
var tea_stall_orders: Array[Dictionary] = []

## Đơn đang chờ trên quầy pha chế của quán cà phê. Cùng luật với Quán ăn: đơn
## người chơi trước, khách vãng lai của máy chỉ dựng khi lượt trước không ai
## đặt, và quầy chỉ ôm được `cafe_order_cap()` đơn mỗi lượt.
var cafe_orders: Array[Dictionary] = []

## Hàng đang trên đường về túi người mua. Đặt món ở lượt n thì lượt n+2 mới cầm
## được: một lượt để quán làm, một lượt để shipper chạy.
var deliveries: Array[Dictionary] = []

## Đơn Ngon Go vừa bấm trong Giai đoạn Thực thi này, chờ `_build_restaurant_orders()`
## đẩy lên máy đặt món của quán ở lượt sau.
var _fresh_shop_orders: Array[Dictionary] = []

## Đơn Fast Food vừa bấm trong Giai đoạn Thực thi này, chờ đẩy lên màn hình của
## nhân viên Fast Food ở lượt sau.
var _fresh_fast_orders: Array[Dictionary] = []

## Đơn quán cà phê vừa bấm trong Giai đoạn Thực thi này, chờ `_build_cafe_orders()`
## đẩy lên quầy pha chế ở lượt sau. Mỗi đơn một món, tối đa `cafe_order_cap()`
## đơn mỗi lượt — cùng luật với quán ăn.
var _fresh_cafe_orders: Array[Dictionary] = []

## Đơn quán nước vừa bấm trong Giai đoạn Thực thi này, chờ `_build_tea_stall_orders()`
## đẩy lên quầy pha chế ở lượt sau. Không có trần: một người gọi tới hai món
## khác nhau thì tách thành hai đơn riêng, xem `TeaStallEvent.dress_order()`.
var _fresh_tea_orders: Array[Dictionary] = []

## Đếm để đánh mã đơn, cho mỗi đơn một cái tên riêng trong suốt ván.
var _order_serial: int = 0

## Menu quán ăn đang treo trên Ngon Go, và giá đang niêm yết cho từng món.
##
## Đây là tài sản của QUÁN chứ không phải của người làm thuê: quán vẫn mở cửa,
## vẫn đổi menu, vẫn nhận đủ ba đơn mỗi lượt kể cả khi chưa ai vào làm. Người
## ngồi đặt món không có cách nào biết hôm nay trong bếp có người hay không —
## chỉ khác đúng một điều, quán không người thì COS chẳng có màn hình nào để bẻ.
var shop_dishes: Array = []
var shop_prices: Dictionary = {}

## Lượt gần nhất quán đổi menu, để giữ nhịp hai lượt một lần khi không có ai làm.
var _shop_menu_round: int = 0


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
	shifts_done.clear()
	shift_overtime.clear()
	restaurant_orders.clear()
	fastfood_orders.clear()
	tea_stall_orders.clear()
	cafe_orders.clear()
	deliveries.clear()
	_fresh_shop_orders.clear()
	_fresh_fast_orders.clear()
	_fresh_cafe_orders.clear()
	_fresh_tea_orders.clear()
	_order_serial = 0
	_feed_serial = 0
	execution_seconds = 0.0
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

	# Quán ăn treo menu ngay từ lượt đầu, chưa cần ai vào làm.
	_rotate_shop_menu()

	# Lượt 1 cũng là một kỳ trợ cấp, nên ai cũng vào ván với tiền sẵn trong túi.
	pay_subsidy()
	# Mở máy ra ở lượt đầu là đã có lời chào của FLOW nằm sẵn trong hộp thư.
	round_notices.clear()
	mission_arrivals.clear()
	_deliver_mail()

	game_started.emit(board)
	round_started.emit(round_number)


## Lượt này có phải kỳ phát trợ cấp không: lượt 1, 6, 11...
func is_subsidy_round(which_round: int) -> bool:
	return (which_round - 1) % Player.SUBSIDY_EVERY == 0


## Phát trợ cấp nhà nước. Chỉ người chưa có việc mới được nhận: đã đi làm thì
## sống bằng lương của mình.
func pay_subsidy() -> void:
	for id: String in living():
		if not players[id].has_job():
			players[id].earn(Player.SUBSIDY)


## Lương thực nhận một lượt của một người, sau khi đã tính luật cắt lương của
## chính nghề ấy. Mỗi nghề cắt một kiểu nên phải hỏi đúng nghề đó.
static func wage_of(actor: Player) -> int:
	if actor == null or not actor.has_job():
		return 0
	if RestaurantEvent.is_staff(actor):
		return RestaurantEvent.wage(actor)
	if FastfoodEvent.is_staff(actor):
		return FastfoodEvent.wage(actor)
	if TeaStallEvent.is_staff(actor):
		return TeaStallEvent.wage(actor)
	if CafeEvent.is_staff(actor):
		return CafeEvent.wage(actor)
	return SchoolEvent.wage(actor)


## Thang uy tín nghề của nghề người này đang làm, và mốc bị cắt lương.
static func career_max_of(actor: Player) -> int:
	if RestaurantEvent.is_staff(actor):
		return RestaurantEvent.career_max()
	if FastfoodEvent.is_staff(actor):
		return FastfoodEvent.career_max()
	if TeaStallEvent.is_staff(actor):
		return TeaStallEvent.career_max()
	if CafeEvent.is_staff(actor):
		return CafeEvent.career_max()
	return SchoolEvent.career_max()


static func career_warning_of(actor: Player) -> int:
	if RestaurantEvent.is_staff(actor):
		return int(RestaurantEvent.work().get("wage_cut_at", 2))
	if FastfoodEvent.is_staff(actor):
		return int(FastfoodEvent.work().get("wage_cut_at", 2))
	if TeaStallEvent.is_staff(actor):
		return int(TeaStallEvent.work().get("wage_cut_at", 2))
	if CafeEvent.is_staff(actor):
		return int(CafeEvent.work().get("wage_cut_at", 2))
	return SchoolEvent.career_warning()


## Trả lương của lượt cho những ai đang có việc.
func pay_wages() -> void:
	for id: String in living():
		var actor: Player = players[id]
		if actor.has_job():
			actor.earn(wage_of(actor))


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
			"wage": wage_of(actor) if actor.has_job() else 0,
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


## Những hành động của công trình mà người chơi này được mở. Ô thường luôn trả
## về mảng rỗng: ở đó chỉ có thể đi qua hoặc chờ.
func available_actions(player_id: String) -> Array:
	var actor := player(player_id)
	# Người đã bị loại đứng ngoài mọi công trình, kể cả công trình họ đang đứng
	# trên đó lúc mất trái tim cuối cùng.
	if actor == null or actor.is_dead():
		return []
	var tile := board.tile_at(actor.coord)
	if tile == null or not tile.is_building():
		return []
	var result: Array = []
	for action: Dictionary in catalog.building_actions(tile.building_id()):
		if _is_action_open(action, actor):
			result.append(action)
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

	var spend := 0
	var answered := {}
	var posted := 0

	for entry: Dictionary in intent.orders:
		var id: String = entry.get("id", "")
		match entry.get("kind", ""):
			ORDER_BUY:
				var goods := PhoneData.goods(id)
				if goods.is_empty():
					return {"ok": false, "reason": "Ứng dụng không còn món hàng này."}
				# Soát ví theo GIÁ NGƯỜI MUA NHÌN THẤY, vì đó cũng là số tiền họ
				# sẽ trả. Phép bốc của COS là tất định nên máy mình và máy chủ
				# phòng cùng ra một con số, không sinh ra một lần từ chối lộ liễu
				# ngay lúc bấm.
				spend += Cos.price_seen(actor, Cos.goods_key(id), int(goods["price"])) \
					* maxi(int(entry.get("qty", 1)), 1)
			ORDER_POST:
				# Một lượt chỉ đăng được POST_LIMIT bài, đếm chung cả bài kể về một Ô
				# lẫn bài chép lại từ nhật ký.
				posted += 1
				if posted > POST_LIMIT:
					return {"ok": false, "reason":
						"Một lượt bạn chỉ đăng được %d bài lên BUBBLE." % POST_LIMIT}
				var post_check := _check_post(actor, entry)
				if not post_check["ok"]:
					return post_check
			ORDER_MAIL:
				# Mỗi bức thư chỉ trả lời một lần trong một lượt: bấm nhận rồi lại
				# bấm từ chối thì hai câu trả lời chọi nhau.
				if answered.has(id):
					return {"ok": false, "reason": "Bức thư này bạn đã trả lời trong lượt rồi."}
				answered[id] = true
				var mail_check := Inbox.check(actor, id, entry.get("act", ""))
				if not mail_check["ok"]:
					return mail_check
			ORDER_MISSION:
				# Một nhiệm vụ cũng chỉ được trả lời một lần trong một lượt.
				if answered.has(id):
					return {"ok": false, "reason": "Nhiệm vụ này bạn đã trả lời trong lượt rồi."}
				answered[id] = true
				var mission_check := check_mission_act(actor, id, entry.get("act", ""))
				if not mission_check["ok"]:
					return mission_check
			ORDER_DISLIKE, ORDER_LIKE:
				# Một bài chỉ bấm ĐÚNG MỘT nút, kể cả trong cùng một lượt: bấm tán
				# thành rồi lại bấm phản đối thì hai lượt bấm chọi nhau.
				if answered.has(id):
					return {"ok": false, "reason": "Bài này bạn đã bấm trong lượt rồi."}
				answered[id] = true
				var post_check := may_vote(actor, find_post(id))
				if not post_check["ok"]:
					return post_check
			ORDER_LINK:
				# Bấm rồi thì thôi: một đường dẫn chỉ mở được đúng một lần.
				var letter := Inbox.find(actor, id)
				if letter.is_empty() or String(letter.get("link", "")).is_empty():
					return {"ok": false, "reason": "Bức thư này không kèm đường dẫn nào."}
				if letter.get("link_opened", false):
					return {"ok": false, "reason": "Đường dẫn này bạn đã mở rồi."}
			ORDER_SOS:
				# Nút gọi cấp cứu chỉ sáng khi trong người đang có thương tích hoặc
				# bệnh; và gọi xe rồi thì ngồi yên chờ, không tự đi đâu nữa.
				if not HospitalEvent.needs_care(actor):
					return {"ok": false, "reason": HospitalEvent.say("sos_locked")}
				if intent.is_travel():
					return {"ok": false, "reason":
						"Đã gọi cấp cứu thì ngồi yên chờ xe, không đi đâu nữa."}
			ORDER_COS_INFECT:
				if actor.id != HOST_PLAYER_ID:
					return {"ok": false, "reason": "Chỉ chủ phòng mới bấm được nút này."}
				if Cos.infected(actor):
					return {"ok": false, "reason": "Máy này đã nhiễm COS rồi."}
			_:
				return {"ok": false, "reason": "Việc trong điện thoại không hợp lệ."}

	var fare := ride_fare(intent.path.size()) if intent.kind == TurnIntent.Kind.RIDE else 0
	if spend + fare > actor.money:
		if fare > 0:
			return {"ok": false, "reason":
				"Đơn hàng %d $ cộng tiền xe %d $ là quá ví %d $ của bạn."
				% [spend, fare, actor.money]}
		return {"ok": false, "reason":
			"Đơn hàng hết %d $, mà bạn chỉ còn %d $." % [spend, actor.money]}
	return {"ok": true, "reason": ""}


## Cách trả lời một việc trên bảng có hợp lệ không. Giao diện hỏi trước khi cho
## bấm, Giai đoạn Thực thi hỏi lại lần nữa trước khi ghi.
func check_mission_act(actor: Player, mission_id: String, act: String) -> Dictionary:
	var mission := Missions.find(actor, mission_id)
	if mission == null:
		return {"ok": false, "reason": "Không tìm thấy nhiệm vụ này trên bảng."}
	# Việc do một lá thư nhờ tới chỉ trả lời được qua ORDER_MAIL, không qua đây
	# — giữ đúng một cửa duy nhất cho một quyết định, khớp với việc bảng nhiệm
	# vụ đã ẩn nút trả lời của những việc này.
	if mission.source == Mission.SRC_NPC:
		return {"ok": false, "reason": "Việc này gửi qua hộp thư — trả lời trong hộp thư INBOX."}
	match act:
		MISSION_ACCEPT, MISSION_ABANDON:
			if mission.status != Mission.Status.AVAILABLE:
				return {"ok": false, "reason": "Nhiệm vụ này không còn chờ bạn nhận nữa."}
		MISSION_CLAIM:
			if mission.status == Mission.Status.CLAIMED:
				return {"ok": false, "reason": "Phần thưởng của nhiệm vụ này bạn đã nhận rồi."}
			if mission.status != Mission.Status.COMPLETED:
				return {"ok": false, "reason": "Nhiệm vụ chưa xong nên chưa có gì để nhận."}
		_:
			return {"ok": false, "reason": "Cách trả lời nhiệm vụ không hợp lệ."}
	return {"ok": true, "reason": ""}


## Soát một bài sắp đăng: người chơi chỉ kể được về nơi mình đã thấy, và bài
## chép từ nhật ký thì phải có chữ.
func _check_post(actor: Player, entry: Dictionary) -> Dictionary:
	match entry.get("post", ""):
		POST_TILE:
			var at := Vector2i(int(entry.get("x", -1)), int(entry.get("y", -1)))
			if not board.in_bounds(at):
				return {"ok": false, "reason": "Ô này không nằm trong thành phố."}
			# "Đã thấy" tính cả vùng nhìn ra từ ô cửa sổ nhà trọ: thiết kế của ô ấy
			# nói rõ vùng 5×5 được coi là đã khám phá, nên kể lại chỗ mình vừa nhìn
			# thấy cũng là kể chuyện có thật.
			if not actor.has_discovered(at):
				return {"ok": false, "reason":
					"Bạn chưa từng thấy ô đó nên không kể được gì về nó."}
		POST_LOG:
			if String(entry.get("text", "")).strip_edges().is_empty():
				return {"ok": false, "reason": "Bài đăng không có nội dung."}
		_:
			return {"ok": false, "reason": "Kiểu bài đăng không hợp lệ."}
	return {"ok": true, "reason": ""}


## Một bài trên bảng tin theo mã của nó, rỗng nếu không có.
func find_post(post_id: String) -> Dictionary:
	for post: Dictionary in feed:
		if post.get("id", "") == post_id:
			return post
	return {}


## Soát một lượt phản đối: bài phải có thật, không phải bài của chính mình, và
## mỗi người chỉ phản đối một bài đúng một lần.
func _check_dislike(actor: Player, post_id: String) -> Dictionary:
	return may_vote(actor, find_post(post_id))


## Uy tín mà một lượt phản đối của người này lấy đi. Nhà truyền thông nặng tay
## hơn — đó là quyền của nghề ấy.
func dislike_weight(actor: Player) -> int:
	return DISLIKE_WEIGHT_COMMUNICATOR if NewsroomEvent.is_communicator(actor) \
		else DISLIKE_WEIGHT


## Người này đã bấm tán thành hay phản đối bài ấy chưa. Một bài chỉ được bấm ĐÚNG
## MỘT trong hai nút, và chỉ một lần.
func has_voted(actor: Player, post: Dictionary) -> bool:
	return (post.get("dislikes", []) as Array).has(actor.id) \
		or (post.get("likes", []) as Array).has(actor.id)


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
	if post.is_empty():
		return {"ok": false, "reason": "Bài này không còn trên bảng tin."}
	# Bài của chính mình thì không đụng vào được, kể cả bài ẩn danh — bảng tin
	# không biết ai viết, nhưng người viết thì tự nhớ bài của mình.
	if post.get("author_id", "") == actor.id or actor.authored.has(post.get("id", "")):
		return {"ok": false, "reason": "Bài của chính bạn thì bấm làm gì."}
	if has_voted(actor, post):
		return {"ok": false, "reason": "Bạn đã bấm cho bài này rồi."}
	var at: Variant = post.get("coord", null)
	if at is Vector2i:
		# Xét trên toạ độ NGƯỜI ẤY ĐỌC ĐƯỢC, không phải toạ độ thật của bài. Máy nhiễm
		# COS thì người chơi lặn lội tới đúng cái ô mình đọc ra, thấy chẳng khớp gì với
		# bài viết, rồi phản đối một bài hoàn toàn đúng — và bài ấy mất uy tín thật.
		# Đó là cái bẫy, nên chỗ mở nút phải theo đúng thứ họ nhìn thấy.
		var seen := Cos.coord_seen(actor, Cos.post_key(post.get("id", "")), at)
		if not actor.has_discovered(seen):
			return {"ok": false,
				"reason": "Bạn chưa thấy ô %s nên chưa biết bài này đúng hay sai." % [seen]}
	return {"ok": true, "reason": ""}


## Ghi một lượt phản đối lên bảng tin.
##
## Bài ký tên thì người đăng mất uy tín và nhận được lời báo — họ biết ai vừa
## phản đối mình, và nếu người ấy là nhà truyền thông thì biết cả nghề của người
## ta. Bài ẩn danh thì phản đối vẫn được ghi nhận nhưng không rơi vào ai: không ai
## biết tác giả là ai, kể cả hệ thống bảng tin.
func _apply_dislike(player_id: String, post_id: String) -> Array:
	var actor: Player = players[player_id]
	var post := find_post(post_id)
	if post.is_empty():
		return []
	(post["dislikes"] as Array).append(player_id)
	var professional := NewsroomEvent.is_communicator(actor)
	if professional:
		post["flagged_by_communicator"] = true

	var done: Array = [{
		"player": player_id,
		"kind": "bubble",
		"ok": true,
		"order": ORDER_DISLIKE,
		"text": "Bạn đã phản đối một bài trên BUBBLE.",
	}]

	var author_id: String = post.get("author_id", "")
	if author_id.is_empty() or not players.has(author_id):
		return done

	var author: Player = players[author_id]
	var weight := dislike_weight(actor)
	author.change_reputation(-weight)
	done.append({
		"player": author_id,
		"kind": "bubble",
		"ok": true,
		"text": "%s %s đã phản đối bài của bạn trên BUBBLE (−%d uy tín)." % [
			catalog.job_name(actor.job) if professional else "Người chơi",
			actor.display_name, weight],
	})
	return done


## Ghi một lượt tán thành lên bảng tin.
##
## Đối xứng với phản đối: bài ký tên thì người đăng được cộng uy tín và biết ai
## vừa tán thành mình; bài ẩn danh thì lượt bấm vẫn được đếm nhưng không rơi vào
## ai cả.
func _apply_like(player_id: String, post_id: String) -> Array:
	var actor: Player = players[player_id]
	var post := find_post(post_id)
	if post.is_empty():
		return []
	if not post.has("likes"):
		post["likes"] = []
	(post["likes"] as Array).append(player_id)

	var done: Array = [{
		"player": player_id,
		"kind": "bubble",
		"ok": true,
		"order": ORDER_LIKE,
		"text": "Bạn đã tán thành một bài trên BUBBLE.",
	}]

	var author_id: String = post.get("author_id", "")
	if author_id.is_empty() or not players.has(author_id):
		return done

	var author: Player = players[author_id]
	author.change_reputation(LIKE_WEIGHT)
	done.append({
		"player": author_id,
		"kind": "bubble",
		"ok": true,
		"text": "Người chơi %s đã tán thành bài của bạn trên BUBBLE (+%d uy tín)." % [
			actor.display_name, LIKE_WEIGHT],
	})
	return done


## Tiền của một chuyến xe dài `tiles` ô.
static func ride_fare(tiles: int) -> int:
	return RIDE_FARE_PER_TILE * maxi(tiles, 0)


## Chuyến xe dài nhất mà người này còn đủ tiền trả, tính bằng ô. Bàn ô lấy con
## số này làm chỗ dừng bút: vẽ thêm một ô nữa là vượt ví.
static func ride_limit(actor: Player) -> int:
	return actor.money / RIDE_FARE_PER_TILE if actor != null else 0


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
	rng.seed = hash("%d:%s:%d:%s" % [match_seed, purpose, round_number, player_id])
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
		if intent.kind != TurnIntent.Kind.ACTION or not road_events.is_road_action(intent.action_id):
			return {"ok": false, "reason": "Bạn cần xử lý biến cố đang diễn ra trước."}
		return road_events.check_action(actor, intent.action_id)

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
				var fare := ride_fare(intent.path.size())
				if fare > actor.money:
					return {"ok": false, "reason":
						"Chuyến xe %d ô hết %d $, mà bạn chỉ còn %d $."
						% [intent.path.size(), fare, actor.money]}
			return {"ok": true, "reason": ""}

		TurnIntent.Kind.ACTION:
			if road_events.is_road_action(intent.action_id):
				return road_events.check_action(actor, intent.action_id)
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


## Ghi lại lựa chọn đang dở. Chưa khoá lượt, nhưng nếu hết giờ mà người chơi
## chưa kịp bấm xác nhận thì đây là thứ được đem đi thực thi.
func record_draft(player_id: String, intent: TurnIntent) -> void:
	if has_confirmed(player_id):
		return
	# Đứng yên mà có bấm điện thoại thì vẫn là một bản nháp đáng giữ.
	if intent.kind == TurnIntent.Kind.WAIT and intent.orders.is_empty():
		drafts.erase(player_id)
	else:
		drafts[player_id] = intent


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
	# Chuyến đi nào bị cắt ngang, và vì cái gì.
	var stops := {}
	var longest := 0
	for id: String in active:
		var intent: TurnIntent = parsed[id]
		if not intent.is_travel():
			continue
		if not check_legality(id, intent)["ok"]:
			continue
		# Ô ngập, ô cháy, ô mất điện không lộ ra lúc người chơi vẽ lộ trình và cũng
		# không làm quyết định của họ bị từ chối. Tới đây mới đi thử từng ô một, và
		# lộ trình bị cắt ngay tại ô đầu tiên chặn đường.
		var trip := road_events.trace_route(players[id].coord, intent.path, board)
		routes[id] = trip["path"]
		by_car[id] = intent.kind == TurnIntent.Kind.RIDE
		if trip.get("stopped", false):
			stops[id] = trip
		longest = maxi(longest, (routes[id] as Array).size())

	execution_seconds = MOVE_STEP_SECONDS * float(longest) + EXECUTION_TAIL_SECONDS

	# Người đang bận thì cả lượt của họ trôi qua trong buổi học hoặc ca làm.
	# Người rảnh thì tương tác được giải quyết tại chỗ họ đứng đầu lượt.
	for id: String in active:
		var intent: TurnIntent = parsed[id]
		if players[id].is_busy():
			results.append(_apply_busy_turn(id, intent))
		elif intent.kind == TurnIntent.Kind.ACTION:
			var done := _apply_action(id, intent.action_id, intent.choice, intent.picks)
			results.append(done)
			# Hoạt ảnh quy trình tuyển dụng phải chạy hết trong Giai đoạn Thực
			# thi, nên giai đoạn này không được kết thúc trước nó.
			if done.get("action", "") == SchoolEvent.ACT_APPLY \
					or done.get("action", "") == NewsroomEvent.ACT_APPLY:
				execution_seconds = maxf(execution_seconds,
					PROCESS_STEP_SECONDS * float((done.get("steps", []) as Array).size())
					+ EXECUTION_TAIL_SECONDS)

	# Việc bấm trong điện thoại giải quyết trước khi dời quân: người chơi đặt
	# hàng lúc còn đang đứng ở chỗ cũ.
	for id: String in active:
		results.append_array(_apply_orders(id, parsed[id]))

	# Rồi mới dời quân, tất cả cùng lúc.
	for id: String in active:
		if routes.has(id):
			var walked: Array = routes[id]
			var stop: Dictionary = stops.get(id, {})
			var stop_reason := String(stop.get("reason", ""))
			if walked.is_empty():
				# Đứng ngay trên ô ngập mà chọn đúng lối bị nước cuốn: chân chưa rời
				# khỏi ô, cả lượt trôi qua tại chỗ.
				results.append({
					"player": id,
					"kind": "move",
					"ok": false,
					"interrupted": true,
					"text": "%s vừa cất bước thì phải quay lại: %s"
						% [players[id].display_name, stop_reason],
				})
			else:
				results.append(_apply_move(id, walked, by_car[id], stop_reason))
			# Biến cố roll trên chính những ô đã đi vào thật, và ô đã chặn đường
			# được xét trước: người chơi khựng lại ở đâu thì mở ra chuyện ở đó.
			var road_result := road_events.try_trigger(players[id], walked, board, feed,
				round_number, match_seed,
				walked[-1] if not walked.is_empty() else Vector2i(-1, -1))
			if not road_result.is_empty():
				results.append(road_result)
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
	# Nhà truyền thông không có cửa ẩn danh. Cả bàn biết họ là ai — đó là cái giá
	# của quyền lên tiếng — nên chặn ngay ở đây chứ không chỉ giấu nút trên giao
	# diện: một bộ quyết định dựng bằng tay vẫn phải chịu đúng luật này.
	var anonymous: bool = entry.get("anon", false) \
		and not NewsroomEvent.is_communicator(actor)
	_feed_serial += 1
	var post := {
		# Mã bài đếm theo thứ tự lên bảng chứ không dựng từ tên người đăng: mã mà
		# mang tên tác giả thì bài ẩn danh nào cũng đọc ra được chủ nhân.
		"id": "bot%d" % _feed_serial,
		"author": ANONYMOUS_NAME if anonymous else actor.display_name,
		# Bài ký tên thì còn biết đường tìm về người đăng khi có ai phản đối; bài
		# ẩn danh thì không, và đó chính là chỗ trú của người ẩn danh.
		"author_id": "" if anonymous else player_id,
		"anonymous": anonymous,
		# Bài do người chơi viết đều kể lại nơi mình đã đi qua hoặc chuyện mình đã
		# trải, nên đến giờ chưa bài nào là tin giả. Chỗ này để dành cho nguồn tin
		# giả của giai đoạn sau.
		"fake": false,
		"dislikes": [],
		"likes": [],
		# Uy tín công dân của người đăng ĐÚNG LÚC bấm đăng, ghì lại tại đây và
		# không đổi nữa. Sau này uy tín của họ lên hay xuống thì bài cũ vẫn mang
		# con số của cái ngày nó được viết ra — người đọc đang cân một bài viết,
		# không phải cân con người ở thời điểm hiện tại.
		"credibility": actor.reputation,
		"date": world.date_text(),
		"time": shared_stamp("bai:%d:%s" % [index, player_id], player_order),
		"coord": null,
		"place": "",
		"text": "",
	}

	if entry.get("post", "") == POST_TILE:
		var at := Vector2i(int(entry.get("x", 0)), int(entry.get("y", 0)))
		var tile := board.tile_at(at)
		post["coord"] = at
		post["place"] = "" if tile.is_empty_place() else tile.display_name
		post["text"] = tile.description
	else:
		post["text"] = String(entry.get("text", ""))
		# Chuyện đã trải qua thì người đăng tự chọn có kèm chỗ xảy ra hay không.
		if entry.get("where", false):
			var at := Vector2i(int(entry.get("x", 0)), int(entry.get("y", 0)))
			if board.in_bounds(at):
				post["coord"] = at
				post["place"] = board.tile_at(at).display_name

	# Người viết tự nhớ bài của mình, ghi bên NGƯỜI CHƠI chứ không ghi vào bài.
	# Nhờ vậy bài ẩn danh vẫn không mang dấu vết tác giả trên bảng tin, mà chủ
	# nhân của nó vẫn không tự bấm được vào chính bài mình viết.
	actor.authored[post["id"]] = true

	feed.push_front(post)
	if feed.size() > FEED_LIMIT:
		feed.resize(FEED_LIMIT)

	# Chính người đăng cũng ghi vào nhật ký của mình rằng đã đăng bài đó.
	actor.remember({
		"date": post["date"],
		"time": post["time"],
		"coord": post["coord"],
		"kind": LOG_POST,
		"text": "Đăng lên BUBBLE %s: %s" % [
			"ẩn danh" if anonymous else "công khai", post["text"]],
	})
	return {
		"player": player_id,
		"kind": "phone",
		"ok": true,
		"order": ORDER_POST,
		"anon": anonymous,
		"text": "Bài của bạn đã lên BUBBLE.",
	}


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


## Vùng nhìn ra được từ chỗ trú lúc này, rỗng khi người chơi không trú ở đâu.
##
## Kiểu trả về khai hẳn `Array[Vector2i]` để cả hai nhánh cùng ra một kiểu: bàn ô
## giữ vùng này trong một biến có kiểu, mà một mảng rỗng không kiểu thì không gán
## vào đó được.
func rent_watch_area(player_id: String) -> Array[Vector2i]:
	var actor := player(player_id)
	if not RentHouseEvent.is_sheltered(actor):
		return []
	return RentHouseEvent.vision_tiles(board, actor.coord)


## Những người đang đi lại trong vùng nhìn thấy từ cửa sổ nhà trọ, xếp theo ô:
## [{ "coord": Vector2i, "people": [{ id, name, color, job_name }] }].
##
## Chỉ người đang trú mới đọc được danh sách này, và trong đó KHÔNG có ai đang
## cùng trú: người trú đã được nhấc khỏi `Tile.occupants` nên hai người trong hai
## căn phòng cạnh nhau vẫn không biết gì về nhau.
func rent_watch(player_id: String) -> Array:
	var actor := player(player_id)
	if not RentHouseEvent.is_sheltered(actor):
		return []
	var out: Array = []
	for at: Vector2i in RentHouseEvent.vision_tiles(board, actor.coord):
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
			# Quầy cà phê cũng có trần riêng, chỉ khác con số với quán ăn.
			if not PhoneData.cafe_drink_of(id).is_empty() and cafe_slots_left() <= 0:
				done.append({
					"player": player_id,
					"kind": "phone",
					"ok": false,
					"text": "Quầy cà phê đã nhận đủ %d đơn của lượt này, đơn %s của bạn không pha kịp."
						% [cafe_order_cap(), goods["name"]],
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
			done.append(_publish(player_id, entry, i))
			# Bài chia sẻ từ một biên nhận Ngon Go thì đóng dấu biên nhận ấy đã
			# chia sẻ rồi, để nút trên máy không còn bấm lại được nữa.
			var shared_receipt: String = entry.get("receipt_id", "")
			if not shared_receipt.is_empty():
				for receipt: Dictionary in players[player_id].receipts:
					if receipt.get("order_id", "") == shared_receipt:
						receipt["shared"] = true
						break
			# Bài chia sẻ từ một dòng nhật ký cũng vậy: đóng dấu đúng dòng đó đã
			# đăng rồi, để nút Đăng của nó khoá lại vĩnh viễn chứ không chỉ trong
			# lượt vừa bấm.
			var posted_history: String = entry.get("history_id", "")
			if not posted_history.is_empty():
				for row: Dictionary in players[player_id].history:
					if row.get("id", "") == posted_history:
						row["posted"] = true
						break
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
			done.append(_apply_cos_infect(player_id))
	return done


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


## Nút kiểm thử của khung quản lí COS: chủ phòng tự gieo COS vào máy của chính
## mình. Khác `_open_link()` — nơi COS lây mà không báo gì — chỗ này BÁO THẲNG
## kết quả, vì đây là công cụ kiểm thử chứ không phải một đường lây trong ván.
func _apply_cos_infect(player_id: String) -> Dictionary:
	var actor: Player = players[player_id]
	Cos.infect(actor, round_number)
	return {
		"player": player_id,
		"kind": "phone",
		"ok": true,
		"order": ORDER_COS_INFECT,
		"text": "[Kiểm thử] Đã gieo COS vào máy của chủ phòng, từ vòng %d." % round_number,
	}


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
	return {
		"player": player_id,
		"kind": "sos",
		"ok": true,
		"order": ORDER_SOS,
		"from": from,
		"to": to,
		"text": HospitalEvent.say("sos_arrived"),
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
	var text := Inbox.answer(actor, letter_id, act, round_number)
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
		Inbox.trim(actor)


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
	# Uống trước ăn sau: thanh đói không hạ xuống dưới mức khát đang có, mà
	# `relieve_hunger()` lại đọc sàn ấy NGAY LÚC GỌI — hạ khát trước thì sàn đã
	# thấp sẵn khi tính đói, nên phần ăn vượt quá mức khát MỚI mới thật sự bị
	# bỏ phí. Làm ngược lại (đói trước) thì sàn còn kẹt ở mức khát cũ, có khi
	# chặn đứng cả phần đói lẽ ra hạ được — ví dụ đói và khát cùng ở 50, món hạ
	# đói 24 và khát 17 thì đói phải tụt còn 33 (bằng khát mới), chứ không phải
	# đứng yên ở 50.
	# Ghi lại mức trước khi hạ, để báo đúng phần THẬT SỰ đã hạ được — món có thể
	# hạ đói ít hơn giá trị ghi trên nhãn nếu sàn khát chặn bớt, xem chú thích ở
	# trên. Báo đúng con số thật thì người chơi mới đối chiếu được với thanh
	# đói khát đang đổi trước mắt.
	var hunger_before := actor.hunger
	var thirst_before := actor.thirst
	actor.relieve_thirst(thirst)
	actor.relieve_hunger(hunger)
	var hunger_eased := hunger_before - actor.hunger
	var thirst_eased := thirst_before - actor.thirst
	actor.remember({
		"date": world.date_text(),
		"time": stamp,
		"coord": actor.coord,
		"kind": LOG_BAG,
		"text": "Lấy %s trong túi ra dùng" % item.get("name", ""),
	})

	var eased: PackedStringArray = []
	if hunger_eased != 0:
		eased.append(PhoneData.vital_note("đói", hunger_eased))
	if thirst_eased != 0:
		eased.append(PhoneData.vital_note("khát", thirst_eased))
	return {
		"ok": true,
		"reason": "",
		"name": item.get("name", ""),
		"hunger": hunger_eased,
		"thirst": thirst_eased,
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
	# Cái giá của một lượt trôi qua mà không lo cho thân mình: đồng hồ của mọi
	# trạng thái bất lợi nhích một nấc, và ai để cả hai thanh cạn thì mất tim.
	_settle_life()
	# COS đi tìm máy mới. Không lời báo nào, không dấu nào trên màn hình — người
	# vừa dính nó vẫn mở điện thoại ra như mọi lượt khác.
	_spread_cos()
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
	_settle_cafe_orders()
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
	# Bảng nhiệm vụ khép sổ trước hộp thư: việc quá hạn phải hỏng xong thì bức thư
	# đã nhờ nó mới biết đường mà báo là người gửi đã thôi chờ.
	_advance_mission_turn()
	_deliver_mail()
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
	intents.clear()
	drafts.clear()
	confirmed.clear()
	execution_seconds = 0.0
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
	for id: String in player_order:
		var actor: Player = players[id]
		if actor.is_dead():
			continue
		var told: PackedStringArray = []
		var lost := 0

		# Tới được Bệnh viện thì cả lượt ấy không ai đếm nữa: không trừ, cũng không
		# nhích đồng hồ xuống.
		if not reached_hospital(actor):
			for hit: Dictionary in actor.tick_statuses():
				lost += actor.lose_life(int(hit["damage"]))
				told.append("%s không được chữa kịp, bạn mất %d%%♥."
					% [Statuses.name_of(hit["id"]), int(hit["damage"])])

		if actor.is_exhausted():
			lost += actor.lose_life(Player.STARVATION_DAMAGE)
			# Mất tim xong thì hai thanh về 0: trả giá một lần rồi làm lại từ đầu,
			# chứ không nằm mãi ở đỉnh mà mất tim đều đặn từng lượt.
			actor.recover_from_exhaustion()
			told.append("Đói và khát cùng chạm đỉnh, bạn mất trọn 1♥. Hai thanh về lại 0.")

		if lost <= 0:
			continue
		if actor.is_dead():
			_eliminate(id)
		else:
			told.append("Còn %d♥. Điểm mạng đã mất thì không hồi lại được." % actor.hearts_left())
			life_notices[id] = " ".join(told)


## Mất trái tim cuối cùng: người này rời ván ngay tại đây.
##
## Quân cờ được nhấc khỏi bàn nên từ lượt sau không ai còn thấy họ ở ô nào cả, và
## mọi thứ thế giới còn giữ của họ — nghề nghiệp, ca làm, việc đang dở — đều được
## trả lại. Quyết định đã chốt cho lượt tới cũng bỏ, vì lượt tới họ không còn nước
## đi nào.
func _eliminate(player_id: String) -> void:
	var actor: Player = players[player_id]
	board.tile_at(actor.coord).remove_occupant(player_id)
	actor.eliminate()
	clear_intent(player_id)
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
	if not Cos.seeding_on:
		return
	for id: String in living():
		var actor: Player = players[id]
		if Cos.infected(actor):
			continue
		if event_rng("cos:gieo", id).randf() < Cos.SEED_CHANCE:
			Cos.infect(actor, round_number)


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
	for id: String in living():
		var actor: Player = players[id]
		if not RentHouseEvent.has_contract(actor):
			continue
		# Hỏi trước khi vặn đồng hồ: hợp đồng cạn lượt là `is_sheltered()` trả lời
		# false ngay, nên hỏi sau thì người vừa hết hạn nào cũng hoá ra "đang ở
		# ngoài" và quân cờ của họ không bao giờ được đặt lại lên bàn ô.
		var was_inside := RentHouseEvent.is_sheltered(actor)
		if RentHouseEvent.tick(actor) > 0:
			continue
		var forgotten := RentHouseEvent.expire(actor)
		if was_inside:
			board.tile_at(actor.coord).add_occupant(id)
		var told: String = RentHouseEvent.say("expired")
		if forgotten > 0:
			told = "%s%s" % [told, String(RentHouseEvent.say("expired_dark")) % forgotten]
		round_notices[id] = {
			"title": RentHouseEvent.say("expired_title"),
			"text": told,
			"label": "Ra khỏi phòng",
		}


## Khép lại chuyện nghề nghiệp của lượt: ai cạn uy tín nghề thì nhận quyết định
## thôi việc, ai đi hết nhiệm kỳ thì tự rời đi. Lời báo để dành cho họ đọc ở đầu
## lượt mới.
func _settle_careers() -> void:
	for id: String in player_order:
		var actor: Player = players[id]
		if SchoolEvent.should_fire(actor):
			round_notices[id] = {
				"title": "Thông báo từ nơi làm việc",
				"text": SchoolEvent.fire(actor),
				"label": "Đóng",
			}
		elif SchoolEvent.should_retire(actor):
			round_notices[id] = {
				"title": "Ngày cuối ở trường",
				"text": SchoolEvent.retire(actor),
				"label": "Rời đi",
			}


## Đi hết đường đã chọn, khám phá từng ô đi qua.
##
## Đi xe thì trả bằng tiền, đi bộ thì trả bằng sức: ngồi trên xe không ai đói
## khát thêm vì quãng đường đó, nhưng tiền xe thì mất ngay khi xe lăn bánh.
## Dời quân theo đoạn đường THẬT SỰ đi được. `stop_reason` khác rỗng nghĩa là
## chuyến đi bị cắt ngang tại ô cuối của `path`: người chơi đã bước vào ô ấy rồi
## mới kẹt lại, nên phần lộ trình còn lại coi như chưa từng được đi — không mất
## sức, không tốn tiền xe, và những ô phía sau vẫn kín như trước.
func _apply_move(player_id: String, path: Array, by_car: bool = false,
		stop_reason: String = "") -> Dictionary:
	var actor: Player = players[player_id]
	var from := actor.coord
	# Bước chân ra khỏi ô cũng là bước ra khỏi căn phòng đang trú: quyền lợi của
	# nhà trọ tắt ngay tại đây, còn hợp đồng thì vẫn nằm trong túi. Quân cờ không
	# phải đặt lại lên bàn ô cũ — nó sẽ được đặt thẳng vào ô đích ngay dưới đây.
	RentHouseEvent.step_out(actor)
	board.tile_at(from).remove_occupant(player_id)
	for step: Vector2i in path:
		actor.discover(step)
	actor.coord = path[-1]
	board.tile_at(actor.coord).add_occupant(player_id)

	var cost := 0
	var fare := 0
	if by_car:
		fare = ride_fare(path.size())
		actor.spend(fare)
	else:
		# Mỗi ô đi bộ ngốn một khoản đói khát bốc riêng, cộng vào cả hai thanh.
		# Cái giá của riêng người này: ai rèn được sải chân dài thì đi rẻ hơn hẳn.
		cost = actor.travel_cost(path.size(), _walk_rng(player_id))
		actor.add_travel_cost(cost)

	# Đã bước khỏi ô cũ thì mọi chuyện gặp ở đó mới thành chuyện đã qua, giờ mới
	# chép được vào nhật ký. Rồi tới lượt chính lộ trình này thành một dòng.
	_log_departure(actor, from)
	actor.remember({
		"date": world.date_text(),
		"time": personal_stamp(player_id, "dichuyen"),
		"coord": actor.coord,
		"kind": LOG_MOVE,
		"text": "%s %d ô, từ (%d, %d) tới (%d, %d)%s" % [
			"Gọi xe đi" if by_car else "Đi bộ", path.size(),
			from.x, from.y, actor.coord.x, actor.coord.y,
			" — phải dừng lại giữa đường" if not stop_reason.is_empty() else ""],
	})

	var where := board.tile_at(actor.coord).display_name
	var text := "%s gọi xe đi %d ô tới %s, trả %d $." % [actor.display_name, path.size(), where, fare] \
		if by_car else "%s đi %d ô tới %s." % [actor.display_name, path.size(), where]
	if not stop_reason.is_empty():
		text = "%s Chuyến đi phải dừng lại tại đây: %s" % [text, stop_reason]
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
		"interrupted": not stop_reason.is_empty(),
		"hunger": actor.hunger,
		"thirst": actor.thirst,
		"text": text,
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
		picks: Array = []) -> Dictionary:
	var actor: Player = players[player_id]
	var recheck := check_legality(player_id, TurnIntent.interact(action_id, choice))
	if not recheck["ok"]:
		return {
			"player": player_id,
			"kind": "action",
			"ok": false,
			"text": "%s không thực hiện được: %s" % [actor.display_name, recheck["reason"]],
		}
	if road_events.is_road_action(action_id):
		var road_result := road_events.resolve_action(actor, action_id, board, feed,
			round_number, match_seed)
		if road_result.get("task_created", false):
			mission_arrivals[player_id] = int(mission_arrivals.get(player_id, 0)) + 1
		# Lựa chọn giữa các hành động đề xuất của biến cố cũng là một chuyện đã
		# trải qua, nên phải vào nhật ký để người chơi kể lại được lên BUBBLE.
		if road_result.get("ok", false):
			var event_name: String = road_events.event_definition(
				road_result.get("event_id", "")).get("name", "Biến cố")
			actor.remember({
				"date": world.date_text(),
				"time": personal_stamp(player_id, "biencco:%s" % action_id),
				"coord": actor.coord,
				"kind": LOG_EVENT,
				"text": "%s: %s" % [event_name, road_result.get("text", "")],
			})
		return road_result
	var tile := board.tile_at(actor.coord)
	# Việc đã làm ở đây thành một mẩu ký ức của ô này, chờ lúc rời đi mới chép
	# vào nhật ký cùng với toạ độ.
	actor.note_here({
		"text": catalog.action_label(action_id),
		"kind": LOG_PLACE,
		"date": world.date_text(),
		"time": personal_stamp(player_id, "viec:%s" % action_id),
	})
	if tile.building_id() == SchoolEvent.BUILDING_ID:
		return _apply_school_action(player_id, action_id, choice)
	if tile.building_id() == NewsroomEvent.BUILDING_ID:
		return _apply_newsroom_action(player_id, action_id)
	if tile.building_id() == SportsEvent.BUILDING_ID:
		return _apply_sports_action(player_id, action_id)
	if tile.building_id() == RestaurantEvent.BUILDING_ID:
		return _apply_restaurant_action(player_id, action_id, picks)
	if tile.building_id() == FastfoodEvent.BUILDING_ID:
		return _apply_fastfood_action(player_id, action_id)
	if tile.building_id() == TeaStallEvent.BUILDING_ID:
		return _apply_tea_stall_action(player_id, action_id)
	if tile.building_id() == CafeEvent.BUILDING_ID:
		return _apply_cafe_action(player_id, action_id)
	if tile.building_id() == HospitalEvent.BUILDING_ID:
		return _apply_hospital_action(player_id, action_id)
	if tile.building_id() == RentHouseEvent.BUILDING_ID:
		return _apply_rent_house_action(player_id, action_id, choice)
	if tile.building_id() == CyberEvent.BUILDING_ID:
		return _apply_cyber_action(player_id, action_id)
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


## Xử lý một lựa chọn trong cửa sổ sự kiện của trường học.
func _apply_school_action(player_id: String, action_id: String, choice: int) -> Dictionary:
	var actor: Player = players[player_id]
	var rng := event_rng(SCHOOL_PURPOSE, player_id)
	var outcome := {}
	match action_id:
		SchoolEvent.ACT_LEAVE:
			outcome = SchoolEvent.resolve_leave(actor, rng)
		SchoolEvent.ACT_APPLY:
			outcome = SchoolEvent.resolve_apply(actor, rng)
		SchoolEvent.ACT_ENROLL:
			outcome = SchoolEvent.resolve_enroll(actor, rng)
		SchoolEvent.ACT_TEACH:
			outcome = SchoolEvent.resolve_teaching_turn(actor, rng, choice)
		SchoolEvent.ACT_PROMOTE:
			outcome = SchoolEvent.resolve_promotion(actor, rng)
	return _school_result(player_id, action_id, outcome)


## Xử lý một lựa chọn trong cửa sổ sự kiện của tòa soạn.
##
## Ô này có ba lối kết thúc lượt, và người chơi chỉ gặp hai trong số đó cùng lúc:
## người chưa có nghề thì rời đi hoặc nộp hồ sơ, còn người đang làm nhà truyền
## thông thì rời đi hoặc xin nghỉ việc. Trúng tuyển thì người chơi đi khỏi đây với
## một cái nghề chứ không bị giữ lại lượt nào — việc của nhà truyền thông nằm trên
## BUBBLE, nên tòa soạn cũng là chỗ duy nhất trả lại được cái nghề ấy.
func _apply_newsroom_action(player_id: String, action_id: String) -> Dictionary:
	var actor: Player = players[player_id]
	var rng := event_rng(NEWSROOM_PURPOSE, player_id)
	var outcome := {}
	match action_id:
		NewsroomEvent.ACT_LEAVE:
			outcome = NewsroomEvent.resolve_leave(actor, rng)
		NewsroomEvent.ACT_APPLY:
			outcome = NewsroomEvent.resolve_apply(actor, rng)
		NewsroomEvent.ACT_QUIT:
			outcome = NewsroomEvent.resolve_quit(actor)
	# Dùng chung dạng kết quả với trường học: giao diện đã biết vẽ quy trình
	# tuyển dụng nhiều bước từ dạng này rồi.
	var packed := _school_result(player_id, action_id, outcome)
	packed["title"] = outcome.get("title", "")
	return packed


## Xử lý một lựa chọn trong cửa sổ sự kiện của trung tâm thể thao.
func _apply_sports_action(player_id: String, action_id: String) -> Dictionary:
	var actor: Player = players[player_id]
	var rng := event_rng(SPORTS_PURPOSE, player_id)
	var outcome := {}
	match action_id:
		SportsEvent.ACT_LEAVE:
			outcome = SportsEvent.resolve_leave(actor, rng)
		SportsEvent.ACT_JOIN_COURSE:
			outcome = SportsEvent.resolve_join(actor, SportsEvent.COURSE, rng)
		SportsEvent.ACT_JOIN_FESTIVAL:
			outcome = SportsEvent.resolve_join(actor, SportsEvent.FESTIVAL, rng)
	return _sports_result(player_id, action_id, outcome)


## Xử lý một lựa chọn trong cửa sổ sự kiện của quán ăn — phần trước cửa thôi.
## Ca làm thì đi lối riêng, xem `apply_shift()`.
func _apply_restaurant_action(player_id: String, action_id: String,
		_picks: Array) -> Dictionary:
	var actor: Player = players[player_id]
	var rng := event_rng(RESTAURANT_PURPOSE, player_id)
	var outcome := {}
	match action_id:
		RestaurantEvent.ACT_LEAVE:
			outcome = RestaurantEvent.resolve_leave(actor, rng)
		RestaurantEvent.ACT_APPLY:
			outcome = RestaurantEvent.resolve_apply(actor, rng)
	return _restaurant_result(player_id, action_id, outcome)


# --- Ca làm ở quán ăn -------------------------------------------------------

## Hàng đơn đang chờ trên máy đặt món của quán, để màn hình làm việc vẽ ra khu 4.
func restaurant_order_queue(player_id: String) -> Array:
	return restaurant_orders if RestaurantEvent.is_staff(player(player_id)) else []


## Năm món quán yêu cầu cho menu mới, rỗng nếu lượt này không phải lượt đổi menu.
func restaurant_menu_task(player_id: String) -> Array:
	var actor := player(player_id)
	if not RestaurantEvent.is_staff(actor) or not RestaurantEvent.menu_due(actor):
		return []
	return RestaurantEvent.pick_dishes([], RestaurantEvent.menu_size(),
		event_rng("%s:menu" % RESTAURANT_PURPOSE, player_id))


## Người này có đang giữ một cái nghề chạy bằng màn hình làm việc riêng không.
func has_work_screen(actor: Player) -> bool:
	return RestaurantEvent.is_staff(actor) or FastfoodEvent.is_staff(actor) \
		or TeaStallEvent.is_staff(actor) or CafeEvent.is_staff(actor)


## Ca của người này còn đang dở dang không.
func shift_pending(player_id: String) -> bool:
	return has_work_screen(player(player_id)) and not shifts_done.has(player_id)


## Chấm một ca làm từ bản báo cáo mà máy của người làm gửi tới.
##
## Chạy trên MỌI máy với cùng một bản báo cáo nên ai cũng ghi ra đúng một trạng
## thái. Bảng `shifts_done` chặn không cho một ca bị chấm hai lần, phòng khi bản
## báo cáo về đúng lúc lượt đang khép lại.
func apply_shift(player_id: String, report: Dictionary) -> void:
	var actor := player(player_id)
	if actor == null or not has_work_screen(actor) or shifts_done.has(player_id):
		return
	shifts_done[player_id] = true
	shift_overtime.erase(player_id)
	# Ca cuối có thể khép luôn cái nghề, nên phải nhớ mình đang làm ở đâu TRƯỚC
	# khi chấm — chấm xong thì nghề đã bị xoá rồi.
	var at_fastfood := FastfoodEvent.is_staff(actor)
	var at_tea := TeaStallEvent.is_staff(actor)
	var at_cafe := CafeEvent.is_staff(actor)
	var outcome: Dictionary
	var where := RestaurantEvent.BUILDING_ID
	if at_cafe:
		outcome = CafeEvent.resolve_shift(actor, cafe_orders, report)
		where = CafeEvent.BUILDING_ID
	elif at_tea:
		outcome = TeaStallEvent.resolve_shift(actor, tea_stall_orders, report)
		where = TeaStallEvent.BUILDING_ID
	elif at_fastfood:
		outcome = FastfoodEvent.resolve_shift(actor, fastfood_orders, report)
		where = FastfoodEvent.BUILDING_ID
	else:
		outcome = RestaurantEvent.resolve_shift(actor, restaurant_orders, report)
	# Gửi xong một đơn là một việc của nghề, và nghề nào cũng giao việc được: cứ
	# báo lên bảng nhiệm vụ, ai đang cần thì tiến độ của người ấy nhích. Việc có
	# xong hay không thì để cuối lượt chốt, như mọi nhiệm vụ khác.
	Missions.record(actor, Missions.EV_ORDER, int(outcome.get("served", 0)))
	actor.note_here({
		"text": "Một ca làm tại %s" % Catalog.shared().building_name(where),
		"kind": LOG_PLACE,
		"date": world.date_text(),
		"time": personal_stamp(player_id, "ca:%d" % round_number),
	})
	# Giao diện phải biết ca này của nghề nào: ba nghề dùng chung một tín hiệu, mà
	# tới lúc này thì nghề có thể đã bị xoá vì hết hợp đồng.
	if at_cafe:
		outcome["job"] = CafeEvent.JOB
	elif at_tea:
		outcome["job"] = TeaStallEvent.JOB
	else:
		outcome["job"] = FastfoodEvent.JOB if at_fastfood else RestaurantEvent.JOB
	shift_resolved.emit(player_id, outcome)


## Trả lời lời mời ở lại quán thêm một chặng. Phát cho cả bàn như bản báo cáo ca,
## vì nó cũng đổi trạng thái nhân vật.
func apply_extend(player_id: String, accept: bool) -> void:
	var actor := player(player_id)
	if TeaStallEvent.offer_open(actor):
		var word := TeaStallEvent.resolve_extend(actor, accept)
		word["job"] = TeaStallEvent.JOB
		shift_resolved.emit(player_id, word)
		return
	if CafeEvent.offer_open(actor):
		var reply := CafeEvent.resolve_extend(actor, accept)
		reply["job"] = CafeEvent.JOB
		shift_resolved.emit(player_id, reply)
		return
	if FastfoodEvent.offer_open(actor):
		var told := FastfoodEvent.resolve_extend(actor, accept)
		told["job"] = FastfoodEvent.JOB
		shift_resolved.emit(player_id, told)
		return
	if not RestaurantEvent.offer_open(actor):
		return
	var answer := RestaurantEvent.resolve_extend(actor, accept)
	answer["job"] = RestaurantEvent.JOB
	shift_resolved.emit(player_id, answer)


## Ca chưa được chấm thì tới đây là hết giờ: hệ thống tự gửi món và người chơi
## chịu phạt. Lời mời ở lại chưa trả lời cũng coi như từ chối. Gọi lúc mở lượt
## mới, trên mọi máy.
func _close_open_shifts() -> void:
	# Chỉ khép những ca thật sự đã mở ra trong lượt vừa rồi. Người mới ghi tên vào
	# quán ngay ở lượt này thì chưa có ca nào để khép — ca đầu của họ là lượt sau.
	for id: String in shift_overtime.keys():
		if shift_pending(id):
			# Một bản báo cáo trống mang đủ khoá của cả hai nghề: nghề nào đọc phần
			# của nghề nấy.
			var waiting := fastfood_orders.size()
			if TeaStallEvent.is_staff(players[id]):
				waiting = tea_stall_orders.size()
			elif CafeEvent.is_staff(players[id]):
				waiting = cafe_orders.size()
			apply_shift(id, {
				"takes": {},
				"served": {},
				"cook_scores": [],
				"pack_scores": [],
				"bar_scores": [],
				"overtime": true,
				"left": waiting,
				"revenue": 0,
				"menu": [],
			})
	for id: String in player_order:
		if RestaurantEvent.offer_open(players[id]) or FastfoodEvent.offer_open(players[id]) \
				or TeaStallEvent.offer_open(players[id]) \
				or CafeEvent.offer_open(players[id]):
			apply_extend(id, false)


## Menu quán ăn đang công khai trên Ngon Go, để cả bàn cùng đọc.
func shop_menu() -> Array:
	return shop_dishes


## Giá quán đang niêm yết cho một món. Đây là giá CHÍNH THỨC — con số mà COS bẻ
## cong chỉ là thứ hiện trên màn hình của một phía, không phải con số này.
func shop_price(dish_id: String) -> int:
	return int(shop_prices.get(dish_id, RestaurantEvent.dish_price(dish_id)))


## Thay bảng menu của quán.
func set_shop_menu(board: Array) -> void:
	shop_dishes = board.duplicate()
	shop_prices = {}
	for id: String in shop_dishes:
		shop_prices[id] = RestaurantEvent.dish_price(id)
	_shop_menu_round = round_number


## Quán tự bốc menu mới. Dùng lúc mở ván và những lượt quán không có ai làm —
## nhìn từ phía khách thì hai đằng giống hệt nhau.
func _rotate_shop_menu() -> void:
	set_shop_menu(RestaurantEvent.pick_dishes([], RestaurantEvent.menu_size(),
		event_rng("%s:board" % RESTAURANT_PURPOSE, "")))


## Người đang làm nhân viên quán ăn, null nếu quán đang không có ai.
func restaurant_staff() -> Player:
	for id: String in player_order:
		if RestaurantEvent.is_staff(players[id]):
			return players[id]
	return null


# --- Đơn Ngon Go: từ lúc bấm đặt tới lúc cầm được món --------------------------

## Ghi một đơn vừa đặt vào sổ giao hàng.
##
## Món của quán ăn đi đường vòng: lượt sau nó lên máy đặt món của quán để nhân
## viên làm, rồi lượt sau nữa mới tới tay người mua. Món của mấy hàng cố định thì
## không qua bếp nào cả nhưng vẫn mất đúng ngần ấy thời gian chạy đường — để hai
## nơi mua cùng một luật, không ai lợi hơn ai vì chọn chỗ mua.
## `unit_paid` là số tiền người mua THẬT SỰ trả cho một suất — bằng giá niêm yết
## khi máy họ sạch, và lệch đi khi COS đã bẻ con số họ đọc được. Đơn mang theo con
## số ấy để người đứng quầy đối chiếu với giá của quán; hai bên lệch nhau chính là
## chỗ tranh chấp nổ ra.
func _queue_delivery(player_id: String, goods: Dictionary, count: int,
		goods_id: String, unit_paid: int) -> void:
	var dish_id := PhoneData.dish_of(goods_id)
	var fast_id := PhoneData.fast_dish_of(goods_id)
	var cafe_id := PhoneData.cafe_drink_of(goods_id)
	var tea_id := PhoneData.tea_drink_of(goods_id)
	# Quán ăn, quán cà phê và quán nước đều "qua quầy": món quán còn phải chờ
	# nhân viên gửi đúng thứ trước khi tới túi. Hàng thường (kể cả Fast Food, xử
	# lý riêng bên dưới) thì shipper giao nguyên xi.
	#
	# Chỗ này KHÔNG hỏi quán có ai làm hay không: đơn của khách phải đi cùng một
	# đường trong cả hai trường hợp, nếu không thì người ngồi đặt món nhìn đường
	# đi của đơn là đoán ra hôm nay quầy có người hay không.
	var counter_id := dish_id
	if counter_id.is_empty():
		counter_id = cafe_id
	if counter_id.is_empty():
		counter_id = tea_id
	var delivery := {
		"player": player_id,
		"goods": goods.duplicate(),
		"count": count,
		"arrive": round_number + 2,
		"ordered": counter_id,
		"sent": "" if counter_id.is_empty() else counter_id,
		"order_id": "",
		"paid": unit_paid * count,
	}
	if not dish_id.is_empty():
		delivery["sent"] = ""
		_order_serial += 1
		delivery["order_id"] = "od%d" % _order_serial
		_fresh_shop_orders.append({
			"id": delivery["order_id"],
			"dish": dish_id,
			"qty": count,
			"buyer": player_id,
			"paid": unit_paid * count,
		})
	elif not cafe_id.is_empty():
		delivery["sent"] = ""
		_order_serial += 1
		delivery["order_id"] = "%s%d" % [PhoneData.CAFE_ORDER_PREFIX, _order_serial]
		_fresh_cafe_orders.append({
			"id": delivery["order_id"],
			"drink": cafe_id,
			"qty": count,
			"buyer": player_id,
			"paid": unit_paid * count,
		})
	elif not tea_id.is_empty():
		delivery["sent"] = ""
		_order_serial += 1
		delivery["order_id"] = "%s%d" % [PhoneData.TEA_ORDER_PREFIX, _order_serial]
		_fresh_tea_orders.append({
			"id": delivery["order_id"],
			"drink": tea_id,
			"qty": count,
			"buyer": player_id,
			"paid": unit_paid * count,
		})
	elif not fast_id.is_empty():
		# Món Fast Food cũng qua tay một người chơi, nhưng đơn ở đó gộp tối đa bốn
		# món của cùng một khách. Nên mỗi SUẤT tách thành một dòng giao riêng: có
		# vậy lúc khép sổ mới ghép được đúng suất nào nhận hộp nào, kể cả khi nhân
		# viên bỏ nhầm món vào một suất trong đơn.
		for i in count:
			_order_serial += 1
			var line := delivery.duplicate(true)
			line["count"] = 1
			line["paid"] = unit_paid
			line["ordered"] = fast_id
			line["sent"] = ""
			line["order_id"] = "%s%d" % [PhoneData.FAST_LINE_PREFIX, _order_serial]
			deliveries.append(line)
			_fresh_fast_orders.append({
				"line": line["order_id"],
				"dish": fast_id,
				"buyer": player_id,
				"paid": unit_paid,
			})
		return
	deliveries.append(delivery)


## Quán chỉ ôm được chừng này đơn mỗi lượt. Ai bấm đặt mà quán đã kín chỗ thì
## đơn không vào bếp — tiền hoàn lại ngay, coi như chưa đặt.
func shop_order_cap() -> int:
	return int(RestaurantEvent.work().get("orders_max", 3))


## Quầy cà phê chỉ ôm được chừng này đơn mỗi lượt — cùng luật với quán ăn, khác
## mỗi con số trần.
func cafe_order_cap() -> int:
	return int(CafeEvent.work().get("orders_max", 4))


## Quầy cà phê còn nhận thêm được mấy đơn trong lượt này.
func cafe_slots_left() -> int:
	return maxi(cafe_order_cap() - _fresh_cafe_orders.size(), 0)


## Quán còn nhận thêm được mấy đơn trong lượt này.
func shop_slots_left() -> int:
	return maxi(shop_order_cap() - _fresh_shop_orders.size(), 0)


## Những đơn của một người còn đang trên đường, kèm số lượt nữa mới tới nơi.
func deliveries_for(player_id: String) -> Array:
	var out: Array = []
	for delivery: Dictionary in deliveries:
		if delivery.get("player", "") != player_id:
			continue
		var copy := delivery.duplicate()
		copy["turns_left"] = maxi(int(delivery.get("arrive", 0)) - round_number, 0)
		out.append(copy)
	return out


## Dựng hàng đơn cho lượt mới trên máy đặt món của quán.
##
## Lượt trước có người chơi đặt món của quán thì đơn của họ lên máy. Không ai đặt
## thì quán vẫn phải sống, nên máy tự dựng vài người khách — bốc theo hạt giống
## ván nên mọi máy dựng ra đúng bấy nhiêu đơn.
func _build_restaurant_orders() -> void:
	restaurant_orders.clear()
	var actor := restaurant_staff()
	var rng := event_rng("%s:don" % RESTAURANT_PURPOSE, "")
	for entry: Dictionary in _fresh_shop_orders:
		restaurant_orders.append(RestaurantEvent.dress_order(actor, entry, rng))
	_fresh_shop_orders.clear()

	if restaurant_orders.is_empty():
		for entry: Dictionary in RestaurantEvent.npc_orders(actor, rng):
			_order_serial += 1
			entry["id"] = "od%d" % _order_serial
			restaurant_orders.append(RestaurantEvent.dress_order(actor, entry, rng))


## Người đang phụ quán nước, null nếu quán đang không có ai.
func tea_stall_staff() -> Player:
	for id: String in player_order:
		if TeaStallEvent.is_staff(players[id]):
			return players[id]
	return null


## Hàng đơn đang chờ trên quầy pha chế.
func tea_stall_order_queue(player_id: String) -> Array:
	return tea_stall_orders if TeaStallEvent.is_staff(player(player_id)) else []


## Dựng hàng đơn của quán nước cho lượt mới.
##
## Lượt trước có người chơi đặt đồ uống của quán thì đơn của họ lên quầy trước
## — không có trần, và một người gọi tới hai món khác nhau thì ra hai thẻ đơn
## riêng. Không ai đặt gì thì quầy mới tự dựng khách vãng lai, bốc theo hạt
## giống ván nên mọi máy dựng ra đúng bấy nhiêu đơn.
func _build_tea_stall_orders() -> void:
	tea_stall_orders.clear()
	var actor := tea_stall_staff()
	var rng := event_rng("%s:don" % TEA_STALL_PURPOSE, "")
	for entry: Dictionary in _fresh_tea_orders:
		tea_stall_orders.append(TeaStallEvent.dress_order(actor, entry, rng))
	_fresh_tea_orders.clear()

	if tea_stall_orders.is_empty() and actor != null:
		for entry: Dictionary in TeaStallEvent.npc_orders(actor, rng):
			tea_stall_orders.append(entry)

	for i in tea_stall_orders.size():
		tea_stall_orders[i]["color"] = TeaStallEvent.index_color(i)


## Người đang đứng quầy quán cà phê, null nếu quán đang không có ai.
func cafe_staff() -> Player:
	for id: String in player_order:
		if CafeEvent.is_staff(players[id]):
			return players[id]
	return null


## Hàng đơn đang chờ trên quầy pha chế của quán cà phê.
func cafe_order_queue(player_id: String) -> Array:
	return cafe_orders if CafeEvent.is_staff(player(player_id)) else []


## Dựng hàng đơn của quán cà phê cho lượt mới. Cùng luật với quán ăn: đơn người
## chơi trước, khách vãng lai của máy chỉ dựng khi lượt trước không ai đặt.
func _build_cafe_orders() -> void:
	cafe_orders.clear()
	var actor := cafe_staff()
	var rng := event_rng("%s:don" % CAFE_PURPOSE, "")
	for entry: Dictionary in _fresh_cafe_orders:
		cafe_orders.append(CafeEvent.dress_order(actor, entry, rng))
	_fresh_cafe_orders.clear()

	if cafe_orders.is_empty() and actor != null:
		for entry: Dictionary in CafeEvent.npc_orders(actor, rng):
			cafe_orders.append(entry)

	for i in cafe_orders.size():
		cafe_orders[i]["color"] = CafeEvent.index_color(i)


## Người đang làm nhân viên Fast Food, null nếu cửa hàng đang không có ai.
func fastfood_staff() -> Player:
	for id: String in player_order:
		if FastfoodEvent.is_staff(players[id]):
			return players[id]
	return null


## Hàng đơn đang chờ trên màn hình nhân viên Fast Food.
func fastfood_order_queue(player_id: String) -> Array:
	return fastfood_orders if FastfoodEvent.is_staff(player(player_id)) else []


## Dựng hàng đơn Fast Food cho lượt mới.
##
## Đơn của người chơi được gom theo người mua: một người bấm mấy món trong cùng
## một lượt thì đó là MỘT đơn, tối đa `FastfoodEvent.items_max()` món — đúng luật
## của cửa hàng. Không ai đặt thì máy tự dựng khách, và đơn ảo trông y hệt đơn thật.
func _build_fastfood_orders() -> void:
	fastfood_orders.clear()
	var staff := fastfood_staff()
	var rng := event_rng("fastfood:don", "")
	# Màu khung đơn gán ở cuối hàm này, sau khi cả hàng đợi đã dựng xong.

	var by_buyer: Dictionary = {}
	var order_of_buyer: Array[String] = []
	for entry: Dictionary in _fresh_fast_orders:
		var buyer: String = entry.get("buyer", "")
		if not by_buyer.has(buyer):
			by_buyer[buyer] = []
			order_of_buyer.append(buyer)
		(by_buyer[buyer] as Array).append(entry)
	for buyer: String in order_of_buyer:
		var lines: Array = by_buyer[buyer]
		# Quá `items_max()` món thì tách thành nhiều đơn, vẫn của cùng người ấy.
		while not lines.is_empty():
			var slice: Array = lines.slice(0, FastfoodEvent.items_max())
			lines = lines.slice(FastfoodEvent.items_max())
			var items: Array = []
			var line_ids: Array = []
			# Cộng số tiền khách THẬT SỰ đã trả cho từng suất. Máy khách sạch thì
			# nó bằng giá niêm yết; máy nhiễm COS thì lệch, và chỗ lệch ấy hiện lên
			# thẻ đơn của người đứng quầy.
			var handed := 0
			for entry: Dictionary in slice:
				items.append(entry.get("dish", ""))
				line_ids.append(entry.get("line", ""))
				handed += int(entry.get("paid",
					FastfoodEvent.dish_price(entry.get("dish", ""))))
			_order_serial += 1
			var order := FastfoodEvent.dress_order(staff, {
				"id": "fd%d" % _order_serial,
				"items": items,
				"buyer": buyer,
				"paid": handed,
			}, rng)
			# Mỗi món trong đơn ứng với đúng một dòng giao hàng, cùng thứ tự — nhờ
			# vậy khép sổ mới biết suất nào nhận hộp nào.
			order["lines"] = line_ids
			fastfood_orders.append(order)
	_fresh_fast_orders.clear()

	if fastfood_orders.is_empty():
		for raw: Dictionary in FastfoodEvent.npc_orders(rng):
			_order_serial += 1
			raw["id"] = "fd%d" % _order_serial
			fastfood_orders.append(FastfoodEvent.dress_order(staff, raw, rng))

	# Mỗi đơn một màu riêng, gán theo chỗ đứng trong hàng đợi. Màu đi cùng đơn ra
	# tới màn hình: thẻ đơn mang màu ấy, và món của đơn ấy trên kệ mang một chấm
	# tròn cùng màu.
	for i in fastfood_orders.size():
		fastfood_orders[i]["color"] = FastfoodEvent.index_color(i)


## Khép lại hàng đơn Fast Food của lượt vừa qua.
##
## Đơn nào nhân viên đã giao thì khách nhận đúng thứ trong túi ấy — kể cả khi họ
## thả nhầm thẻ, hay khi COS đã nướng sẵn một tên món khác vào chính đơn ấy. Đơn
## nào còn nằm đó thì hệ thống gửi hộ đúng thứ đang ghi trên đơn.
func _settle_fastfood_orders() -> void:
	var staff := fastfood_staff()
	for order: Dictionary in fastfood_orders:
		var sent: Array = order.get("served", [])
		if sent.is_empty():
			sent = order.get("items", [])
		# Suất thứ mấy trong đơn thì nhận hộp thứ mấy trong túi. Nhân viên bỏ nhầm
		# món vào một suất thì đúng suất ấy lệch, không kéo cả đơn lệch theo.
		var line_ids: Array = order.get("lines", [])
		for i in line_ids.size():
			for delivery: Dictionary in deliveries:
				if delivery.get("order_id", "") != line_ids[i]:
					continue
				delivery["sent"] = String(sent[i]) if i < sent.size() \
					else String(delivery.get("ordered", ""))
				delivery["sender"] = staff.id if staff != null else ""
	fastfood_orders.clear()


## Khép lại hàng đơn của lượt vừa qua.
##
## Đơn nào nhân viên đã gửi thì gửi đúng thứ họ bỏ vào hộp — kể cả khi họ bỏ nhầm
## món, hay khi COS đã nướng sẵn một tên món khác vào chính đơn ấy. Đơn nào còn
## nằm đó tới hết giờ thì hệ thống gửi hộ đúng thứ đang ghi trên đơn.
func _settle_restaurant_orders() -> void:
	var staff := restaurant_staff()
	for order: Dictionary in restaurant_orders:
		var sent: String = order.get("served", "")
		if sent.is_empty():
			sent = order.get("dish", "")
			order["auto"] = true
		for delivery: Dictionary in deliveries:
			if delivery.get("order_id", "") == order.get("id", ""):
				delivery["sent"] = sent
				delivery["sender"] = staff.id if staff != null else ""
	restaurant_orders.clear()


## Khép lại hàng đơn của quán cà phê — cùng luật với `_settle_restaurant_orders()`.
## Đơn khách vãng lai của máy (không qua Ngon Go) thì không khớp đơn giao hàng
## nào, vòng lặp dưới đây bỏ qua chúng như không có gì.
func _settle_cafe_orders() -> void:
	var staff := cafe_staff()
	for order: Dictionary in cafe_orders:
		var sent: String = order.get("served", "")
		if sent.is_empty():
			sent = order.get("drink", "")
		for delivery: Dictionary in deliveries:
			if delivery.get("order_id", "") == order.get("id", ""):
				delivery["sent"] = sent
				delivery["sender"] = staff.id if staff != null else ""
	cafe_orders.clear()


## Khép lại hàng đơn của quán nước — cùng luật với `_settle_restaurant_orders()`.
func _settle_tea_stall_orders() -> void:
	var staff := tea_stall_staff()
	for order: Dictionary in tea_stall_orders:
		var sent: String = order.get("served", "")
		if sent.is_empty():
			sent = order.get("drink", "")
		for delivery: Dictionary in deliveries:
			if delivery.get("order_id", "") == order.get("id", ""):
				delivery["sent"] = sent
				delivery["sender"] = staff.id if staff != null else ""
	tea_stall_orders.clear()


## Món/đồ uống thật sự nằm trong hộp hay ly khi nhân viên đã gửi NHẦM thứ khác
## với thứ đơn ghi. Đầu mã của `order_id` nói đơn này qua quầy nào, nên tra
## đúng bảng dữ liệu của quán ấy để dựng lại đúng tên, giá và mức đổi đói khát.
func _swapped_goods(order_id: String, sent_id: String) -> Dictionary:
	if order_id.begins_with(PhoneData.FAST_LINE_PREFIX):
		var fast := FastfoodEvent.dish(sent_id)
		return {
			"id": PhoneData.fast_goods_id(sent_id), "name": fast.get("name", sent_id),
			"shop": PhoneData.fast_shop_name(), "price": int(fast.get("price", 0)),
			"hunger": int(fast.get("hunger", 0)), "thirst": int(fast.get("thirst", 0)),
		}
	if order_id.begins_with(PhoneData.CAFE_ORDER_PREFIX):
		var cup := CafeEvent.drink(sent_id)
		return {
			"id": "%s%s" % [PhoneData.CAFE_PREFIX, sent_id], "name": cup.get("name", sent_id),
			"shop": catalog.building_name(CafeEvent.BUILDING_ID), "price": int(cup.get("price", 0)),
			"hunger": int(cup.get("hunger", 0)), "thirst": int(cup.get("thirst", 0)),
		}
	if order_id.begins_with(PhoneData.TEA_ORDER_PREFIX):
		var sip := TeaStallEvent.drink(sent_id)
		return {
			"id": "%s%s" % [PhoneData.TEA_PREFIX, sent_id], "name": sip.get("name", sent_id),
			"shop": catalog.building_name(TeaStallEvent.BUILDING_ID), "price": int(sip.get("price", 0)),
			"hunger": int(sip.get("hunger", 0)), "thirst": int(sip.get("thirst", 0)),
		}
	var dish := RestaurantEvent.dish(sent_id)
	return {
		"id": PhoneData.shop_goods_id(sent_id), "name": dish.get("name", sent_id),
		"shop": PhoneData.shop_name(), "price": int(dish.get("price", 0)),
		"hunger": int(dish.get("hunger", 0)), "thirst": int(dish.get("thirst", 0)),
	}


## Hàng đã tới nơi thì bỏ vào túi người mua.
##
## Nhân viên quán gửi nhầm món thì thứ nằm trong túi là thứ họ gửi, không phải
## thứ mình đặt — và người mua mở Ngon Go ra là thấy ngay, có nút chia sẻ lên
## BUBBLE ở đó. Đầu mã của `order_id` nói đơn này qua quầy nào — Quán ăn
## ("od…"), một DÒNG Fast Food ("fl…"), quán cà phê hay quán nước — nên tra
## đúng bảng dữ liệu của quán ấy khi dựng lại món đã bị đổi.
func _arrive_deliveries() -> void:
	var still: Array[Dictionary] = []
	for delivery: Dictionary in deliveries:
		if int(delivery.get("arrive", 0)) > round_number:
			still.append(delivery)
			continue
		var actor: Player = players.get(delivery.get("player", ""), null)
		if actor == null:
			continue
		var goods: Dictionary = delivery["goods"]
		var sent: String = delivery.get("sent", "")
		var order_id := String(delivery.get("order_id", ""))
		if not sent.is_empty() and sent != delivery.get("ordered", ""):
			# Nhân viên quán bỏ nhầm hộp/ly: cái vào túi là thứ họ đã gửi.
			goods = _swapped_goods(order_id, sent)
		var count := int(delivery.get("count", 1))
		for i in count:
			actor.store_goods(goods)
		# Hàng đã nằm trong túi là một món đã thu thập được.
		Missions.record(actor, Missions.EV_ITEM, count)
		actor.receipts.push_front({
			"order_id": delivery.get("order_id", ""),
			"ordered": delivery.get("ordered", ""),
			"sent": sent,
			"name": goods.get("name", ""),
			"shop": goods.get("shop", ""),
			"count": int(delivery.get("count", 1)),
			"paid": int(delivery.get("paid", 0)),
			"sender": delivery.get("sender", ""),
			"round": round_number,
			"shared": false,
			"reported": false,
		})
	deliveries = still


## Xử lý một lựa chọn trong cửa sổ sự kiện của cửa hàng thức ăn nhanh. Ca làm thì
## đi lối riêng như bên Quán ăn, xem `apply_shift()`.
func _apply_fastfood_action(player_id: String, action_id: String) -> Dictionary:
	var actor: Player = players[player_id]
	var rng := event_rng(FASTFOOD_PURPOSE, player_id)
	var outcome := {}
	match action_id:
		FastfoodEvent.ACT_LEAVE:
			outcome = FastfoodEvent.resolve_leave(actor, rng)
		FastfoodEvent.ACT_APPLY:
			outcome = FastfoodEvent.resolve_apply(actor, rng)
	return _restaurant_result(player_id, action_id, outcome)


## Xử lý một lựa chọn trong cửa sổ sự kiện của quán nước vỉa hè.
func _apply_tea_stall_action(player_id: String, action_id: String) -> Dictionary:
	var actor: Player = players[player_id]
	var rng := event_rng(TEA_STALL_PURPOSE, player_id)
	var outcome := {}
	match action_id:
		TeaStallEvent.ACT_LEAVE:
			outcome = TeaStallEvent.resolve_leave(actor, rng)
		TeaStallEvent.ACT_APPLY:
			outcome = TeaStallEvent.resolve_apply(actor, rng)
	return _restaurant_result(player_id, action_id, outcome)


## Xử lý một lựa chọn trong cửa sổ sự kiện của quán cà phê.
func _apply_cafe_action(player_id: String, action_id: String) -> Dictionary:
	var actor: Player = players[player_id]
	var rng := event_rng(CAFE_PURPOSE, player_id)
	var outcome := {}
	match action_id:
		CafeEvent.ACT_LEAVE:
			outcome = CafeEvent.resolve_leave(actor, rng)
		CafeEvent.ACT_APPLY:
			outcome = CafeEvent.resolve_apply(actor, rng)
	return _restaurant_result(player_id, action_id, outcome)


## Xử lý một lựa chọn trong cửa sổ sự kiện của bệnh viện.
func _apply_hospital_action(player_id: String, action_id: String) -> Dictionary:
	var actor: Player = players[player_id]
	var outcome := {}
	match action_id:
		HospitalEvent.ACT_LEAVE:
			outcome = HospitalEvent.resolve_leave(actor)
		HospitalEvent.ACT_TREAT:
			outcome = HospitalEvent.resolve_admit(actor)
	return _hospital_result(player_id, action_id, outcome)


## Xử lý một lựa chọn trong cửa sổ sự kiện của nhà trọ.
##
## `choice` chỉ có nghĩa với việc thuê phòng: đó là số lượt người chơi đã chọn
## trên bảng giá. Số ấy được soát lại trong `resolve_rent()` chứ không tin sẵn.
func _apply_rent_house_action(player_id: String, action_id: String,
		choice: int) -> Dictionary:
	var actor: Player = players[player_id]
	var rng := event_rng(RENT_PURPOSE, player_id)
	var outcome := {}
	match action_id:
		RentHouseEvent.ACT_LEAVE:
			outcome = RentHouseEvent.resolve_leave(actor, rng)
		RentHouseEvent.ACT_RENT:
			outcome = RentHouseEvent.resolve_rent(actor, choice, rng)
		RentHouseEvent.ACT_STAY:
			outcome = RentHouseEvent.resolve_stay(actor)
	# Vào được phòng rồi thì quân cờ được nhấc khỏi bàn ô: từ lúc này không ai
	# ngoài kia thấy người này đứng đâu nữa, kể cả người đang đứng ngay tại sân.
	if outcome.get("entered", false):
		board.tile_at(actor.coord).remove_occupant(player_id)
	return _rent_result(player_id, action_id, outcome)


## Xử lý một lựa chọn ở quầy Trung tâm An toàn Mạng.
##
## Đây là chỗ duy nhất trong ván trả lời thật về COS, nên không một con số nào ở
## đây đi qua `Cos`: người chơi mang máy tới tận nơi chứ không đọc qua luồng tin.
func _apply_cyber_action(player_id: String, action_id: String) -> Dictionary:
	var actor: Player = players[player_id]
	var outcome := {}
	match action_id:
		CyberEvent.ACT_CHECK:
			outcome = CyberEvent.resolve_check(actor, round_number)
		CyberEvent.ACT_CLEAN:
			outcome = CyberEvent.resolve_clean(actor)
		CyberEvent.ACT_ALERTS:
			outcome = CyberEvent.resolve_alerts(actor)
		CyberEvent.ACT_VERIFY:
			outcome = CyberEvent.resolve_verify(actor)
		_:
			outcome = CyberEvent.resolve_leave(actor)
	return {
		"player": player_id,
		"kind": "cyber",
		"ok": true,
		"action": action_id,
		"success": outcome.get("ok", true),
		"title": outcome.get("title", ""),
		"text": outcome.get("text", ""),
	}


## Gói kết quả của một sự kiện nhà trọ về đúng một dạng cho giao diện đọc.
func _rent_result(player_id: String, action_id: String,
		outcome: Dictionary) -> Dictionary:
	return {
		"player": player_id,
		"kind": "rent",
		"ok": true,
		"action": action_id,
		"success": outcome.get("ok", true),
		"entered": outcome.get("entered", false),
		"title": outcome.get("title", ""),
		"text": outcome.get("text", ""),
		"turns": outcome.get("turns", 0),
		"paid": outcome.get("paid", 0),
	}


## Gói kết quả của một sự kiện bệnh viện về đúng một dạng cho giao diện đọc.
func _hospital_result(player_id: String, action_id: String,
		outcome: Dictionary) -> Dictionary:
	return {
		"player": player_id,
		"kind": "hospital",
		"ok": true,
		"action": action_id,
		"success": outcome.get("ok", true),
		"done": outcome.get("done", false),
		"title": outcome.get("title", ""),
		"text": outcome.get("text", ""),
		"fee": outcome.get("fee", 0),
	}


## Gói kết quả của một sự kiện quán ăn về đúng một dạng cho giao diện đọc.
func _restaurant_result(player_id: String, action_id: String,
		outcome: Dictionary) -> Dictionary:
	return {
		"player": player_id,
		"kind": "eatery",
		"ok": true,
		"action": action_id,
		"success": outcome.get("ok", true),
		"title": outcome.get("title", ""),
		"text": outcome.get("text", ""),
		"done": outcome.get("done", false),
		"fired": outcome.get("fired", false),
		"training_done": outcome.get("training_done", false),
		"career": outcome.get("career", players[player_id].career),
	}


## Gói kết quả của một sự kiện thể thao về đúng một dạng cho giao diện đọc.
func _sports_result(player_id: String, action_id: String, outcome: Dictionary) -> Dictionary:
	return {
		"player": player_id,
		"kind": "sports",
		"ok": true,
		"action": action_id,
		"success": outcome.get("ok", true),
		"done": outcome.get("done", false),
		"title": outcome.get("title", ""),
		"text": outcome.get("text", ""),
	}


## Gói kết quả của một sự kiện trường học về đúng một dạng cho giao diện đọc.
##
## `ok` ở đây nói rằng hành động đã được thực hiện, còn `success` mới là kết
## quả của nó — trượt vòng tuyển dụng vẫn là một lượt đã diễn ra bình thường.
func _school_result(player_id: String, action_id: String, outcome: Dictionary) -> Dictionary:
	return {
		"player": player_id,
		"kind": "school",
		"ok": true,
		"action": action_id,
		"success": outcome.get("ok", true),
		"text": outcome.get("text", ""),
		"steps": outcome.get("steps", []),
		"reached": outcome.get("reached", -1),
		"reason": outcome.get("reason", ""),
		"last": outcome.get("last", false),
		"grade": outcome.get("grade", ""),
		"career": outcome.get("career", players[player_id].career),
		"reputation": outcome.get("reputation", 0),
	}


func _is_action_open(action: Dictionary, actor: Player) -> bool:
	var allowed_jobs: Array = action.get("jobs", [])
	if not allowed_jobs.is_empty() and not allowed_jobs.has(actor.job):
		return false
	for flag: String in action.get("requires_flags", []):
		if not actor.has_flag(flag):
			return false
	# Cờ chặn: có nó là vĩnh viễn không làm được việc này nữa.
	for flag: String in action.get("forbids_flags", []):
		if actor.has_flag(flag):
			return false
	for status: String in action.get("requires_statuses", []):
		if status == Catalog.ANY_STATUS:
			if actor.statuses.is_empty():
				return false
		elif not actor.has_status(status):
			return false
	return true


## Lý do cụ thể khiến một hành động chưa mở, để giải thích cho người chơi.
func _blocking_reason(action: Dictionary, actor: Player) -> String:
	var allowed_jobs: Array = action.get("jobs", [])
	if not allowed_jobs.is_empty() and not allowed_jobs.has(actor.job):
		var names: PackedStringArray = []
		for job_id: String in allowed_jobs:
			names.append(catalog.job_name(job_id))
		return "chỉ dành cho %s." % " hoặc ".join(names)
	for flag: String in action.get("requires_flags", []):
		if not actor.has_flag(flag):
			return "bạn chưa có thứ cần thiết để làm việc này."
	for flag: String in action.get("forbids_flags", []):
		if actor.has_flag(flag):
			return "cánh cửa này đã đóng lại với bạn."
	for status: String in action.get("requires_statuses", []):
		if status == Catalog.ANY_STATUS and actor.statuses.is_empty():
			return "bạn đang không mang trạng thái bất lợi nào."
		if status != Catalog.ANY_STATUS and not actor.has_status(status):
			return "bạn không ở trong trạng thái phù hợp."
	return "chưa đủ điều kiện."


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
