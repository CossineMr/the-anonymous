extends Control

## Bàn đấu. Mỗi lượt: đọc lại trạng thái, mô tả ô đang đứng, chờ người chơi
## chốt đúng một quyết định, rồi khoá lại cho tới khi cả bàn cùng thực thi.
##
## Toàn bộ nội dung hiển thị lấy từ Game.observe() của người chơi cục bộ, nên
## màn hình không lộ bản đồ toàn cục, công trình chưa khám phá hay vị trí
## người chơi khác.

const MENU_SCENE := "res://scenes/menu.tscn"

## Ô trống không có tên để in đậm, lời dẫn của nó viết nghiêng và nhạt hơn hẳn
## khung cảnh có thật, nhìn là biết ngay chỗ đó chẳng có gì.
const EMPTY_TEXT := "[i][color=#8a8d94]%s[/color][/i]"

## Ô trống không để lại ký ức nào rõ ràng, nên thay cho "Bạn nhớ về nơi này" là
## một câu nói thẳng rằng chính trí nhớ mới là thứ mờ đi.
const EMPTY_HEAD := "[color=#8a8d94]%s[/color]"
const EMPTY_LINE := "Bạn thấy tâm trí mình như làn sương che phủ..."

## Ảnh khung cảnh chỉ hiện rất mờ: nó là phông cho bàn cờ chứ không được át
## màu ô hay làm chữ trong bảng bên khó đọc.
const SCENERY_ALPHA := 0.22

## Thời gian mờ đi rồi hiện lại, tính cho mỗi nửa. Cả hai nửa cộng lại phải
## ngắn hơn một bước đi để phông kịp theo hoạt ảnh di chuyển.
const SCENERY_FADE_SECONDS := 0.22

## Bấm sang ô khác thì không mờ dần: bấm vào một ô là muốn thấy ngay nơi đó,
## chờ hết một nhịp chuyển cảnh sẽ thành ì ạch.
const SCENERY_SNAP_SECONDS := 0.0

## Hai trang hỏi đăng bài, dùng chung cửa sổ sự kiện.
const PAGE_POST_TILE := "post_tile"
const PAGE_POST_LOG := "post_log"

## Bốn cách chốt một bài đăng: tên thật hay ẩn danh, kèm vị trí hay không.
const PICK_POST_OPEN := "post_open"
const PICK_POST_ANON := "post_anon"
const PICK_POST_OPEN_WHERE := "post_open_where"
const PICK_POST_ANON_WHERE := "post_anon_where"

@onready var _board_view: BoardView = %BoardView
@onready var _work: RestaurantWork = %Work
@onready var _scenery: TextureRect = %Scenery
@onready var _time: Label = %Time
@onready var _self: Label = %Self
@onready var _vitals: VitalBars = %Vitals
@onready var _wallet: WalletRow = %Wallet
@onready var _job: JobRow = %Job
@onready var _skills: SkillRow = %Skills
@onready var _phase: Label = %Phase
@onready var _info: RichTextLabel = %Info
@onready var _actions: VBoxContainer = %Actions
@onready var _players_box: HFlowContainer = %Players
@onready var _bottom: HBoxContainer = %Bottom
@onready var _event: EventWindow = %EventWindow
@onready var _phone: PhoneUI = %Phone
@onready var _pocket: PocketBar = %Pocket

## Bảng nhiệm vụ, dựng bằng mã và đặt lên trên cùng: nó là một cửa sổ bật ra,
## không phải một mảng của bàn đấu, nên nó phải nằm trên cả điện thoại lẫn hàng
## vật dụng.
var _missions: MissionBoard

## Tấm bảng nhiệm vụ trong cột vật dụng ở góc dưới bên trái. Nút do PocketBar
## dựng và xếp chỗ, còn chấm báo với màu cảnh báo trên nó thì bàn đấu vẽ, vì chỉ
## bàn đấu mới biết trong ván đang có việc gì gấp.
var _board_button: ArtButton

## Số việc đang chờ trên bảng nhiệm vụ lúc lần đổi mới nhất, để biết vừa có
## thêm việc mới hay chỉ là con số tụt xuống vì đã trả lời xong.
var _last_mission_attention: int = 0

var _viewer: Player

## Lời nhắc ở cuối bảng thông tin. Nó luôn nói về lượt đang chơi: bấm nhầm, đặt
## hàng, vừa nhận lương... nên mở lượt mới là xoá đi, chứ tin của lượt trước còn
## nằm đó thì người chơi tưởng vừa có chuyện xảy ra lần nữa.
var _notice: String = ""

## Lời báo kết quả mà Giai đoạn Thực thi vừa để lại. Đây là thứ duy nhất được
## bước sang lượt sau: nó kể chuyện lượt vừa rồi khép lại thế nào, mà lúc hiện
## ra thì hoạt ảnh còn đang chạy, chưa kịp đọc đã sang lượt mới.
var _carried_notice: String = ""

## Trang sự kiện đang mở, chuỗi rỗng nếu cửa sổ đang đóng.
var _event_page: String = ""
var _road_action_pending: String = ""

## Hành động biến cố đang được chọn nhưng chưa chốt lượt, chuỗi rỗng nếu chưa
## chọn gì. Đây là một bản nháp: người chơi bấm lại quân cờ của mình để mở
## cửa sổ ra và đổi ý bất cứ lúc nào, miễn là lượt chưa thật sự chốt.
var _road_event_choice: String = ""

## Lượt này người chơi đã bấm "Không quan tâm" trước cổng trường chưa. Bấm rồi
## thì thôi mời nữa cho tới lượt sau.
var _event_dismissed: bool = false

## Đường đi đang chọn trong lượt này, chưa xác nhận.
var _path: Array[Vector2i] = []

## Đang vẽ lộ trình cho một chuyến xe chứ không phải đường đi bộ. Bật lên khi
## người chơi gọi xe trong điện thoại, tắt khi huỷ chuyến hoặc sang lượt mới.
var _ride: bool = false

## Những việc đã bấm trong điện thoại của lượt này: đặt hàng, lấy đồ trong túi
## ra dùng. Chúng đi kèm quyết định của lượt, tới Giai đoạn Thực thi mới thành
## sự thật, nên bấm xong vẫn huỷ được bằng cách bỏ luôn cả lượt.
var _orders: Array[Dictionary] = []

## Ô và mẩu nhật ký đang chờ người chơi chốt xem có đăng lên không.
var _post_coord: Vector2i = Vector2i(-1, -1)
var _post_entry: Dictionary = {}


## Ô bảng thông tin đang tả, đổi khi bấm chuột. Con trỏ rê ngang qua bản đồ thì
## không đụng tới nó: ảnh và lời dẫn của một ô chỉ hiện khi người chơi bấm hẳn
## vào ô đó, nên đưa chuột đi ngang không làm trôi mất nơi đang đọc dở.
var _pinned: Vector2i = Vector2i(-1, -1)

## Ảnh nền đang hiện, giữ lại để không dựng hoạt ảnh mờ dần khi chẳng có gì đổi.
var _scenery_path: String = ""
var _scenery_tween: Tween


func _ready() -> void:
	# Chạy thẳng scene này (F6) mà chưa qua sảnh chờ thì dựng tạm một ván bốn
	# người trên bản đồ 15x15 để xem thử. Hạt giống bốc theo đồng hồ giống hệt
	# lúc chủ phòng mở ván thật, nếu không thì chạy thử lần nào cũng ra đúng một
	# bản đồ và đúng một ngày mở màn.
	if Game.board == null:
		var trial_seed := int(Time.get_unix_time_from_system() * 1000.0) & 0x7FFFFFFF
		Game.start_game([{"id": "1", "name": "Bạn"}], trial_seed, 15)
		Lobby.in_match = true
		Lobby.planning_left = Lobby.PLANNING_SECONDS

	_viewer = Game.player(Lobby.local_player_id())
	if _viewer == null:
		_viewer = Game.players[Game.player_order[0]]

	_vitals.setup(_viewer)
	_wallet.setup(_viewer)
	_job.setup(_viewer)
	_skills.setup(_viewer)
	_phone.setup(_viewer)
	_board_view.setup(Game.board, _viewer)
	_board_view.tile_clicked.connect(_on_tile_clicked)
	_board_view.tile_reported.connect(_on_tile_reported)
	_board_view.tile_activated.connect(_on_tile_activated)
	_board_view.path_drawn.connect(_on_path_drawn)
	_board_view.walk_stepped.connect(_on_walk_stepped)
	# Hướng dẫn dùng bản đồ nằm trong chú thích chứ không chiếm chỗ trên màn hình.
	# Mỗi dòng dịch riêng: cả khối ghép lại thì không có mục nào trong bảng dịch
	# khớp được với nó.
	_board_view.tooltip_text = "\n".join([
		tr("Bấm vào một ô đã đi qua để xem lại ảnh và lời dẫn của nơi đó."),
		tr("Đi bộ mỗi lượt được nhiều nhất %d ô; muốn đi xa hơn thì gọi xe trong ViVu.")
			% _viewer.walk_limit(),
		tr("Giữ chuột trái từ ô mình đang đứng rồi kéo lần lượt qua các ô để vẽ đường đi."),
		tr("Hoặc bấm đúp vào ô liền kề để nối thêm từng ô một."),
		tr("Bấm đúp lại ô đã chọn để cắt bớt, bấm đúp ô mình đang đứng để bỏ hết."),
	])

	_event.chose.connect(_on_event_choice)
	_phone.ride_requested.connect(_on_ride_requested)
	_phone.ordered.connect(_on_ordered)
	_phone.claimed.connect(_on_claim)
	_phone.mail_answered.connect(_on_mail_answered)
	_phone.disliked.connect(_on_disliked)
	_pocket.setup(_viewer, _phone)
	_pocket.use_item.connect(_on_use_item)
	_pocket.post_entry.connect(_on_post_log)
	_pocket.toggle_missions.connect(_toggle_missions)

	_missions = MissionBoard.new()
	_missions.setup(_viewer)
	_missions.answered.connect(_on_mission_answered)
	_missions.closed.connect(_refresh)
	add_child(_missions)

	_work.shift_reported.connect(_on_shift_reported)
	_work.changed.connect(_refresh_side)

	Game.round_started.connect(_on_round_started)
	Game.intent_recorded.connect(_on_intent_recorded)
	Game.round_executed.connect(_on_round_executed)
	Game.shift_resolved.connect(_on_shift_resolved)
	Lobby.intent_rejected.connect(_on_intent_rejected)
	Lobby.disconnected.connect(_on_leave_pressed)
	Lobby.roster_changed.connect(_on_roster_changed)

	_build_player_avatars()
	_bind_board_button()
	_build_bottom_row()
	_pin(_viewer.coord)
	_refresh()

	# Gắn sau cùng để không sót nút nào dựng ngay trong _ready(); nút dựng
	# thêm sau đó (hàng nút hành động của lượt...) vẫn được Sfx tự theo dõi.
	Sfx.attach_presses(self)


func _exit_tree() -> void:
	Game.round_started.disconnect(_on_round_started)
	Game.intent_recorded.disconnect(_on_intent_recorded)
	Game.round_executed.disconnect(_on_round_executed)
	Game.shift_resolved.disconnect(_on_shift_resolved)
	Lobby.intent_rejected.disconnect(_on_intent_rejected)
	Lobby.disconnected.disconnect(_on_leave_pressed)
	Lobby.roster_changed.disconnect(_on_roster_changed)


func _process(_delta: float) -> void:
	_refresh_phase()
	_refresh_clock()


## Còn một biến cố trên đường chưa xử lý thì lượt chỉ còn đúng một việc được
## làm: chọn hành động cho nó. Mọi lối khác của lượt — vẽ đường đi, gọi xe, đặt
## hàng — phải khoá lại, nếu không bản nháp của lượt sẽ bị đè mất lựa chọn cho
## biến cố.
func _is_locked() -> bool:
	return Game.phase != Game.Phase.PLANNING or Game.has_confirmed(_viewer.id) \
		or not _viewer.pending_road_event.is_empty()


## Lời giải thích khi một thao tác bị khoá: đã chốt lượt hẳn, hay chỉ đang chờ
## biến cố được xử lý xong.
func _locked_reason() -> String:
	if not _viewer.pending_road_event.is_empty():
		return "Bạn cần xử lý biến cố đang diễn ra trước khi làm việc khác."
	return "Bạn đã chốt lượt rồi, không đổi được nữa."


# --- Bấm lên bản đồ: xem là xem, chọn đường là chọn đường -----------------

## Bấm một cái thì bảng thông tin chuyển sang tả ô đó: ảnh, lời dẫn và những gì
## còn nhớ về nơi ấy. Không đổi đường đi.
##
## Hàng nút cũng dựng lại theo: lời mời của công trình chỉ hiện khi bảng thông
## tin đang tả đúng ô mình đứng, bấm sang ô khác là mất, bấm lại thì có lại.
func _on_tile_clicked(coord: Vector2i) -> void:
	_notice = ""
	_pin(coord)
	_refresh_info()
	_rebuild_actions()
	# Dấu chấm than của biến cố nằm ngay trên quân cờ của mình, nên bấm đúng ô
	# mình đang đứng lúc còn biến cố chưa xong là mở lại cửa sổ để xem hoặc đổi
	# lựa chọn — kể cả khi đã chọn một lần rồi, miễn là lượt chưa thật sự chốt.
	if coord == _viewer.coord and not _viewer.pending_road_event.is_empty() \
			and not Game.has_confirmed(_viewer.id) and not _event.is_open():
		_reopen_road_event()


## Bấm đúp ô kề ô cuối của đường đang chọn thì nối thêm; bấm đúp lại một ô đã
## chọn thì cắt bớt từ đó; bấm đúp ô mình đang đứng thì bỏ hết.
func _on_tile_activated(coord: Vector2i) -> void:
	_notice = ""
	_pin(coord)
	if not _is_locked():
		_update_path(coord)
	_refresh_info()


## Nét vẽ kéo trên bản đồ đã liền mạch sẵn, chỉ cần nhận lấy. Đang kéo dở thì
## mới chỉ vẽ ra xem, nhấc tay rồi mới gửi bản nháp đi.
func _on_path_drawn(path: Array, done: bool) -> void:
	if _is_locked():
		return
	_notice = ""
	if done:
		_set_path(path)
	else:
		_preview_path(path)


## Ghim ô đang xem, đồng thời đánh dấu ô đó trên bản đồ.
func _pin(coord: Vector2i) -> void:
	_pinned = coord
	_board_view.select(coord)


func _update_path(coord: Vector2i) -> void:
	if coord == _viewer.coord:
		_set_path([])
		return

	var existing := _path.find(coord)
	if existing >= 0:
		_set_path(_path.slice(0, existing))
		return

	if _board_view.is_full():
		if _ride:
			_notice = "Chuyến xe %d ô đã hết %d $, thêm một ô nữa là quá số tiền bạn có." % [
				_path.size(), Game.ride_fare(_path.size())]
		else:
			_notice = "Đi bộ mỗi lượt được nhiều nhất %d ô. Muốn đi xa hơn thì mở ViVu gọi xe." \
				% _viewer.walk_limit()
		return

	var last: Vector2i = _path[-1] if not _path.is_empty() else _viewer.coord
	if not Game.board.is_adjacent(last, coord):
		_notice = "Chỉ nối được ô liền kề ô cuối của đường đi. Kéo chuột từ ô bạn đang " \
			+ "đứng để vẽ đường dài."
		return

	var next := _path.duplicate()
	next.append(coord)
	_set_path(next)


## Vẽ đường đang chọn ra bản đồ và cập nhật hàng nút, chưa đụng tới bản nháp.
func _preview_path(new_path: Array) -> void:
	_apply_ride_limit()
	_path.clear()
	for step: Vector2i in new_path:
		_path.append(step)
	_board_view.show_path(_path)
	# Tiền xe bám ngay cuối lộ trình đang vẽ, để vừa kéo đường vừa nhìn được giá.
	_board_view.route_note = "%d $" % Game.ride_fare(_path.size()) if _ride else ""
	_rebuild_actions()


## Cập nhật đường đang chọn và gửi lên làm bản nháp, để hết giờ mà chưa kịp
## xác nhận thì nước đi này vẫn được thực thi.
func _set_path(new_path: Array) -> void:
	_preview_path(new_path)
	Lobby.set_draft(_travel_intent() if not _path.is_empty()
		else _with_orders(TurnIntent.wait_turn()))


## Quyết định của lượt, đã gắn sẵn những việc đã bấm trong điện thoại.
func _with_orders(intent: TurnIntent) -> TurnIntent:
	intent.orders = _orders.duplicate(true)
	return intent


## Nước đi của lộ trình đang vẽ: chuyến xe nếu đang gọi xe, không thì đi bộ.
func _travel_intent() -> TurnIntent:
	return _with_orders(TurnIntent.ride_along(_path) if _ride
		else TurnIntent.move_along(_path))


# --- Điện thoại và túi đồ --------------------------------------------------

## Bấm đặt cả giỏ trong ứng dụng đồ ăn: ghi vào lượt chứ chưa trừ tiền. Tiền trừ
## ở Giai đoạn Thực thi, còn hàng thì hai lượt nữa mới về tới túi — món của quán
## ăn còn phải qua tay nhân viên quán trước đã.
func _on_ordered(lines: Array) -> void:
	var total := 0
	var count := 0
	for line: Dictionary in lines:
		var goods := PhoneData.goods(line.get("id", ""))
		if goods.is_empty():
			continue
		var qty := maxi(int(line.get("qty", 1)), 1)
		if not _queue_order(Game.ORDER_BUY, line.get("id", ""), qty):
			_refresh()
			return
		total += int(goods["price"]) * qty
		count += qty
	if count == 0:
		return
	_phone.clear_cart()
	_notice = "Đã đặt %d món, hết %d $. Hàng về túi sau hai lượt nữa." % [count, total]
	_refresh()


## Báo một đơn đã nhận là quán gửi sai món. Việc này ăn thua ngay chứ không chờ
## cuối lượt: nó chỉ động tới ví của chính mình và uy tín nghề của người đã gửi,
## nên bấm sớm hay muộn cũng vậy — giống như lấy đồ trong túi ra dùng.
func _on_claim(order_id: String) -> void:
	var result := Lobby.claim_delivery(order_id)
	_notice = result.get("text", result.get("reason", ""))
	_refresh()


## Lấy một món trong túi ra dùng. Đây là việc duy nhất không phải chờ tới cuối
## lượt: ăn là no ngay, uống là đỡ khát ngay, và hai thanh ở bảng bên tụt dần
## xuống cho thấy điều đó.
func _on_use_item(item_id: String) -> void:
	var result := Lobby.use_item(item_id)
	_notice = result["text"] if result["ok"] else result["reason"]
	_refresh()


## Trả lời một bức thư trong hộp thư INBOX. Nhận việc hay lấy thưởng cũng là một
## việc của lượt: bấm xong chưa có gì đổi, tới Giai đoạn Thực thi thư mới thật sự
## được trả lời.
func _on_mail_answered(letter_id: String, act: String) -> void:
	var letter := Inbox.find(_viewer, letter_id)
	if letter.is_empty():
		return
	if not _queue_order_entry({"kind": Game.ORDER_MAIL, "id": letter_id, "act": act}):
		return
	match act:
		Inbox.ACT_ACCEPT:
			_notice = "Cuối lượt bạn sẽ trả lời %s: nhận việc." % letter.get("from", "")
		Inbox.ACT_DECLINE:
			_notice = "Cuối lượt bạn sẽ từ chối thư của %s." % letter.get("from", "")
		_:
			_notice = "Cuối lượt bạn sẽ nhận thưởng của %s." % letter.get("from", "")
	_refresh()


## Trả lời một việc trên bảng nhiệm vụ. Cũng là một việc của lượt: bấm xong chưa
## có gì đổi, tới Giai đoạn Thực thi bảng mới thật sự ghi lại.
##
## Bảng nhiệm vụ không tự cộng tiền hay tự đổi trạng thái việc: nó chỉ nói ra
## người chơi muốn gì, còn xử lý là chuyện của Game.
func _on_mission_answered(mission_id: String, act: String) -> void:
	var mission := Missions.find(_viewer, mission_id)
	if mission == null:
		return
	if not _queue_order_entry({"kind": Game.ORDER_MISSION, "id": mission_id, "act": act}):
		_missions.refresh()
		return
	match act:
		Game.MISSION_ACCEPT:
			_notice = "Cuối lượt bạn sẽ nhận nhiệm vụ: %s." % mission.title
		Game.MISSION_ABANDON:
			_notice = "Cuối lượt bạn sẽ bỏ qua nhiệm vụ: %s." % mission.title
		_:
			_notice = "Cuối lượt bạn sẽ nhận thưởng của: %s." % mission.title
	_refresh()


## Phản đối một bài trên BUBBLE. Cũng là một việc của lượt: bấm xong chưa có gì
## đổi, tới Giai đoạn Thực thi uy tín của người đăng mới thật sự vơi đi.
func _on_disliked(post_id: String) -> void:
	if not _queue_order_entry({"kind": Game.ORDER_DISLIKE, "id": post_id}):
		return
	_notice = "Cuối lượt bạn sẽ phản đối bài đó (−%d uy tín của người đăng)." \
		% Game.dislike_weight(_viewer)
	_refresh()


## Xếp thêm một việc vào lượt, nhưng chỉ khi nó vẫn hợp lệ khi đứng cùng những
## việc đã bấm trước đó — hết tiền hay hết đồ thì báo ngay chứ không để tới lúc
## thực thi mới hỏng cả đơn.
func _queue_order(kind: String, item_id: String, qty: int = 1) -> bool:
	return _queue_order_entry({"kind": kind, "id": item_id, "qty": maxi(qty, 1)})


func _queue_order_entry(order: Dictionary) -> bool:
	if _is_locked():
		_notice = _locked_reason()
		_refresh()
		return false

	var wanted := _orders.duplicate(true)
	wanted.append(order)
	var probe := _travel_intent()
	probe.orders = wanted
	var check := Game.check_orders(_viewer, probe)
	if not check["ok"]:
		_notice = check["reason"]
		_refresh()
		return false

	_orders = wanted
	Lobby.set_draft(_travel_intent() if not _path.is_empty()
		else _with_orders(TurnIntent.wait_turn()))
	return true


# --- Đăng bài lên BUBBLE ---------------------------------------------------

## Bấm chuột phải lên một ô đã đi qua: hỏi xem muốn kể về nơi đó dưới tên mình
## hay giấu tên. Chỉ hỏi, chưa đăng — bài chỉ lên mạng ở cuối lượt.
func _on_tile_reported(coord: Vector2i) -> void:
	if _is_locked() or _event.is_open():
		return
	var tile := Game.board.tile_at(coord)
	if tile == null:
		return
	_post_coord = coord
	_event_page = PAGE_POST_TILE
	var where := "(%d, %d)" % [coord.x, coord.y]
	if not tile.is_empty_place():
		where += " · %s" % tile.display_name
	_event.show_page({
		"title": "Đăng lên BUBBLE",
		"body": "%s\n\n%s\n\n%s" % [where, tile.description,
			"Bài lên mạng vào cuối lượt, cả bàn đều đọc được. Đăng công khai thì "
			+ "kèm tên bạn, đăng ẩn danh thì không ai biết ai viết."],
		"typing": false,
		"choices": [
			{"id": PICK_POST_OPEN, "label": "Đăng công khai"},
			{"id": PICK_POST_ANON, "label": "Đăng ẩn danh"},
			{"id": SchoolEvent.PICK_CLOSE, "label": "Thôi"},
		],
	})


## Đăng lại một chuyện đã ghi trong nhật ký. Chuyện của mình nên còn được chọn
## có kèm chỗ xảy ra hay không.
func _on_post_log(entry: Dictionary) -> void:
	if _is_locked():
		_notice = _locked_reason()
		_refresh()
		return
	_post_entry = entry
	_event_page = PAGE_POST_LOG
	var coord: Variant = entry.get("coord", null)
	var body: String = entry.get("text", "")
	var choices: Array = []
	if coord is Vector2i:
		var at: Vector2i = coord
		body += "\n\n[color=#e0b877](%d, %d)[/color]" % [at.x, at.y]
		choices.append({"id": PICK_POST_OPEN_WHERE, "label": "Công khai · kèm vị trí"})
		choices.append({"id": PICK_POST_ANON_WHERE, "label": "Ẩn danh · kèm vị trí"})
	choices.append({"id": PICK_POST_OPEN, "label": "Công khai · giấu vị trí"})
	choices.append({"id": PICK_POST_ANON, "label": "Ẩn danh · giấu vị trí"})
	choices.append({"id": SchoolEvent.PICK_CLOSE, "label": "Thôi"})
	_event.show_page({
		"title": "Đăng lên BUBBLE",
		"body": body,
		"typing": false,
		"choices": choices,
	})


## Chốt một lựa chọn trong cửa sổ hỏi đăng bài.
func _submit_post(pick: String) -> void:
	var anonymous := pick == PICK_POST_ANON or pick == PICK_POST_ANON_WHERE
	var with_place := pick == PICK_POST_OPEN_WHERE or pick == PICK_POST_ANON_WHERE
	var order := {"kind": Game.ORDER_POST, "id": "", "anon": anonymous}

	if _event_page == PAGE_POST_TILE:
		order["post"] = Game.POST_TILE
		order["x"] = _post_coord.x
		order["y"] = _post_coord.y
	else:
		order["post"] = Game.POST_LOG
		order["text"] = _post_entry.get("text", "")
		order["where"] = with_place
		var coord: Variant = _post_entry.get("coord", null)
		if with_place and coord is Vector2i:
			order["x"] = (coord as Vector2i).x
			order["y"] = (coord as Vector2i).y

	_close_event()
	if not _queue_order_entry(order):
		return
	_notice = "Cuối lượt bài sẽ lên BUBBLE %s." % [
		"dưới tên Người ẩn danh" if anonymous else "dưới tên bạn"]
	_refresh()


## Tiền của những món đã đặt trong lượt này.
func _goods_cost() -> int:
	var total := 0
	for entry: Dictionary in _orders:
		if entry.get("kind", "") == Game.ORDER_BUY:
			total += int(PhoneData.goods(entry.get("id", "")).get("price", 0)) \
				* maxi(int(entry.get("qty", 1)), 1)
	return total


## Tiền đã hứa cho lượt này: đơn hàng đã đặt cộng với chuyến xe đang vẽ dở.
func _pending_cost() -> int:
	return _goods_cost() + (Game.ride_fare(_path.size()) if _ride else 0)


## Những việc trên BUBBLE và trong hộp thư đã bấm trong lượt này nhưng chưa tới
## Giai đoạn Thực thi: mã thư hoặc mã bài -> việc đã chọn.
func _pending_mail() -> Dictionary:
	var waiting := {}
	for entry: Dictionary in _orders:
		if entry.get("kind", "") == Game.ORDER_MAIL:
			waiting[entry.get("id", "")] = entry.get("act", "")
		elif entry.get("kind", "") == Game.ORDER_DISLIKE:
			waiting[entry.get("id", "")] = Game.ORDER_DISLIKE
	return waiting


## Những việc trên bảng nhiệm vụ đã trả lời trong lượt này nhưng chưa tới Giai
## đoạn Thực thi: mã nhiệm vụ -> cách trả lời.
func _pending_missions() -> Dictionary:
	var waiting := {}
	for entry: Dictionary in _orders:
		if entry.get("kind", "") == Game.ORDER_MISSION:
			waiting[entry.get("id", "")] = entry.get("act", "")
	return waiting


# --- Gọi xe ---------------------------------------------------------------

## Bấm gọi xe trong điện thoại: gập máy lại rồi chuyển bàn ô sang chế độ vẽ lộ
## trình. Người chơi tự vẽ đường đi và điểm đến, ứng dụng không chọn thay.
func _on_ride_requested() -> void:
	if _is_locked() or _viewer.is_busy():
		return
	_phone.close()
	_ride = true
	# Lộ trình cũ là đường đi bộ, giá khác hẳn, nên bắt đầu lại từ đầu.
	_set_path([])


## Thôi gọi xe, quay về đi bộ như thường.
func _cancel_ride() -> void:
	_ride = false
	# Bút quay về mức của đôi chân; _set_path() gọi lại _apply_ride_limit() nên
	# không phải tự đặt con số ở đây.
	_set_path([])


## Bút dừng lại ở đúng chỗ không đi tiếp được nữa.
##
## Đi bộ thì chỗ ấy là sức của đôi chân; đi xe thì là chỗ ví hết kham nổi, và
## tiền hàng đã đặt trong lượt cũng bị trừ ra trước — đặt đồ ăn xong thì quãng
## đường đi xe được ngắn lại đúng chừng ấy.
func _apply_ride_limit() -> void:
	if not _ride:
		_board_view.max_steps = _viewer.walk_limit() \
			+ Game.road_events.free_movement_tiles(_viewer, Game.round_number)
		return
	_board_view.max_steps = maxi(_viewer.money - _goods_cost(), 0) / Game.RIDE_FARE_PER_TILE


# --- Sự kiện tại công trình ------------------------------------------------

## Bộ sinh ngẫu nhiên của sự kiện trường học trong lượt này. Giao diện bốc nội
## dung bằng đúng hạt giống mà Giai đoạn Thực thi sẽ dùng lại, nên thứ người
## chơi đọc được và thứ hệ thống ghi nhận luôn khớp nhau.
func _school_rng() -> RandomNumberGenerator:
	return Game.event_rng(Game.SCHOOL_PURPOSE, _viewer.id)


## Bộ sinh ngẫu nhiên của sự kiện tòa soạn, cũng dựng từ đúng hạt giống mà Giai
## đoạn Thực thi sẽ dùng lại.
func _newsroom_rng() -> RandomNumberGenerator:
	return Game.event_rng(Game.NEWSROOM_PURPOSE, _viewer.id)


## Người chơi có đang đứng trên ô trường học không.
func _at_school() -> bool:
	var tile := Game.board.tile_at(_viewer.coord)
	return tile != null and tile.building_id() == SchoolEvent.BUILDING_ID


## Người chơi có đang đứng trên ô tòa soạn không.
func _at_newsroom() -> bool:
	var tile := Game.board.tile_at(_viewer.coord)
	return tile != null and tile.building_id() == NewsroomEvent.BUILDING_ID


## Người chơi có đang đứng trên ô trung tâm thể thao không.
func _at_sports() -> bool:
	var tile := Game.board.tile_at(_viewer.coord)
	return tile != null and tile.building_id() == SportsEvent.BUILDING_ID


func _sports_rng() -> RandomNumberGenerator:
	return Game.event_rng(Game.SPORTS_PURPOSE, _viewer.id)


## Người chơi có đang đứng trên ô quán ăn không.
func _at_restaurant() -> bool:
	var tile := Game.board.tile_at(_viewer.coord)
	return tile != null and tile.building_id() == RestaurantEvent.BUILDING_ID


func _restaurant_rng() -> RandomNumberGenerator:
	return Game.event_rng(Game.RESTAURANT_PURPOSE, _viewer.id)


## Lượt này có lời mời nào của công trình dưới chân để hiện ra hàng nút không.
##
## Lời mời chỉ hiện khi bảng thông tin đang tả đúng ô mình đứng: bấm sang ô khác
## để xem là mất, bấm lại thì có lại.
func _building_offer() -> bool:
	if _event_dismissed or _viewer.is_busy():
		return false
	return (_at_school() or _at_newsroom() or _at_sports() or _at_restaurant()) \
		and _pinned == _viewer.coord


## Lời dẫn của công trình dưới chân, hiện ở cuối bảng thông tin.
func _building_intro() -> String:
	if _at_newsroom():
		return NewsroomEvent.data().get("intro", "")
	if _at_sports():
		return SportsEvent.data().get("intro", "")
	if _at_restaurant():
		return RestaurantEvent.data().get("intro", "")
	return SchoolEvent.data().get("intro", "")


func _open_event(page_id: String) -> void:
	_event_page = page_id
	if page_id.begins_with("news_"):
		_event.show_page(NewsroomEvent.page(page_id, _viewer, _newsroom_rng()))
		return
	if page_id.begins_with("sports_"):
		_event.show_page(SportsEvent.page(page_id, _viewer, _sports_rng()))
		return
	if page_id.begins_with("eatery_"):
		_event.show_page(RestaurantEvent.page(page_id, _viewer, _restaurant_rng()))
		return
	_event.show_page(SchoolEvent.page(page_id, _viewer, _school_rng()))


func _close_event() -> void:
	_event_page = ""
	_event.close()


## Lựa chọn trong cửa sổ sự kiện. Lựa chọn nào kết thúc lượt thì gửi đi thành
## quyết định của lượt; lựa chọn chỉ để xem tiếp thì đổi trang tại chỗ.
func _on_event_choice(pick: String) -> void:
	if _event_page == "road_event":
		if Game.road_events.action_creates_task(_viewer, pick):
			_road_action_pending = pick
			_event_page = "road_event_confirm"
			_event.show_page({
				"title": "Nhận nhiệm vụ từ biến cố?",
				"body": "Lựa chọn này sẽ tạo một nhiệm vụ có mục tiêu, thời hạn, phần thưởng và hình phạt riêng.",
				"typing": false,
				"choices": [
					{"id": "confirm", "label": "Xác nhận"},
					{"id": "cancel", "label": "Chọn lại"},
				],
			})
			return
		_draft_road_event(pick)
		return
	if _event_page == "road_event_confirm":
		if pick == "confirm":
			_draft_road_event(_road_action_pending)
		else:
			_road_action_pending = ""
			_event_page = "road_event"
			_event.show_page(Game.road_events.pending_page(_viewer))
		return
	# Cửa sổ hỏi đăng bài dùng chung khung với sự kiện, nhưng lựa chọn của nó
	# không dính gì tới trường học nên tách ra xử lý trước.
	if _event_page == PAGE_POST_TILE or _event_page == PAGE_POST_LOG:
		if pick == SchoolEvent.PICK_CLOSE:
			_close_event()
		else:
			_submit_post(pick)
		return

	# Tòa soạn và trung tâm thể thao có bộ trang riêng, tách hẳn khỏi trường học.
	if _event_page.begins_with("news_"):
		_on_newsroom_choice(pick)
		return
	if _event_page.begins_with("sports_"):
		_on_sports_choice(pick)
		return
	if _event_page.begins_with("eatery_"):
		_on_restaurant_choice(pick)
		return

	if pick.begins_with(SchoolEvent.PICK_TEACH_PREFIX):
		_submit_event(TurnIntent.interact(SchoolEvent.ACT_TEACH,
			int(pick.trim_prefix(SchoolEvent.PICK_TEACH_PREFIX))))
		return

	match _event_page:
		SchoolEvent.PAGE_SITUATION:
			if pick == SchoolEvent.PICK_LEARN:
				var next: String = SchoolEvent.situation(_viewer, _school_rng()).get("enter", "")
				if not next.is_empty():
					_open_event(next)
			else:
				_submit_event(TurnIntent.interact(SchoolEvent.ACT_LEAVE))

		SchoolEvent.PAGE_RECRUIT, SchoolEvent.PAGE_GOSSIP:
			match pick:
				SchoolEvent.PICK_APPLY:
					_open_event(SchoolEvent.PAGE_RECRUIT_CONFIRM)
				SchoolEvent.PICK_GOSSIP:
					_open_event(SchoolEvent.PAGE_GOSSIP)
				_:
					_submit_event(TurnIntent.interact(SchoolEvent.ACT_LEAVE))

		SchoolEvent.PAGE_RECRUIT_CONFIRM:
			if pick == SchoolEvent.PICK_YES:
				_submit_event(TurnIntent.interact(SchoolEvent.ACT_APPLY))
			else:
				# Huỷ bỏ thì quay lại đúng bảng thông báo vừa đọc.
				_open_event(SchoolEvent.PAGE_RECRUIT)

		SchoolEvent.PAGE_COURSE:
			if pick == SchoolEvent.PICK_ENROLL:
				_open_event(SchoolEvent.PAGE_COURSE_CONFIRM)
			else:
				_submit_event(TurnIntent.interact(SchoolEvent.ACT_LEAVE))

		SchoolEvent.PAGE_COURSE_CONFIRM:
			if pick == SchoolEvent.PICK_YES:
				_submit_event(TurnIntent.interact(SchoolEvent.ACT_ENROLL))
			else:
				_open_event(SchoolEvent.PAGE_COURSE)

		SchoolEvent.PAGE_CLASS:
			# Buổi học chiếm trọn lượt, đọc xong là hết lượt.
			_submit_event(TurnIntent.wait_turn())

		SchoolEvent.PAGE_PROMOTION:
			if pick == SchoolEvent.PICK_PROMOTE:
				_submit_event(TurnIntent.interact(SchoolEvent.ACT_PROMOTE))
			else:
				_close_event()

		_:
			_close_event()


## Lựa chọn trong cửa sổ sự kiện của tòa soạn.
##
## Ba trang nối nhau: lời dẫn trước cửa, tình huống của lượt, rồi bảng tuyển dụng
## với hai lối rẽ — hỏi chuyện người xung quanh, hoặc nộp hồ sơ. Mọi nhánh đều
## kết thúc ở "Rời đi", và rời đi là hết lượt.
func _on_newsroom_choice(pick: String) -> void:
	match _event_page:
		NewsroomEvent.PAGE_INTRO:
			if pick == NewsroomEvent.PICK_ENTER:
				_open_event(NewsroomEvent.PAGE_SITUATION)
			else:
				_close_event()
				_event_dismissed = true
				_rebuild_actions()

		NewsroomEvent.PAGE_SITUATION, NewsroomEvent.PAGE_GOSSIP:
			match pick:
				NewsroomEvent.PICK_APPLY:
					_open_event(NewsroomEvent.PAGE_APPLY_CONFIRM)
				NewsroomEvent.PICK_GOSSIP:
					_open_event(NewsroomEvent.PAGE_GOSSIP)
				_:
					_submit_event(TurnIntent.interact(NewsroomEvent.ACT_LEAVE))

		NewsroomEvent.PAGE_APPLY_CONFIRM:
			if pick == NewsroomEvent.PICK_YES:
				_submit_event(TurnIntent.interact(NewsroomEvent.ACT_APPLY))
			else:
				# Huỷ bỏ thì quay lại đúng tình huống vừa đọc.
				_open_event(NewsroomEvent.PAGE_SITUATION)

		_:
			_close_event()


## Lựa chọn trong cửa sổ sự kiện của trung tâm thể thao.
##
## Hai tình huống có chương trình thì dẫn tới bảng xác nhận riêng của chương
## trình ấy; hai tình huống còn lại chỉ có đường rời đi. Lượt đang bị khoá thì cửa
## sổ là buổi tập của lượt, đọc xong là hết lượt.
func _on_sports_choice(pick: String) -> void:
	match _event_page:
		SportsEvent.PAGE_INTRO:
			if pick == SportsEvent.PICK_ENTER:
				_open_event(SportsEvent.PAGE_SITUATION)
			else:
				_close_event()
				_event_dismissed = true
				_rebuild_actions()

		SportsEvent.PAGE_SITUATION:
			if pick != SportsEvent.PICK_JOIN:
				_submit_event(TurnIntent.interact(SportsEvent.ACT_LEAVE))
				return
			var offer: String = SportsEvent.situation(_viewer, _sports_rng()).get("offer", "")
			_open_event(SportsEvent.PAGE_FESTIVAL_CONFIRM if offer == SportsEvent.FESTIVAL
				else SportsEvent.PAGE_COURSE_CONFIRM)

		SportsEvent.PAGE_COURSE_CONFIRM:
			if pick == SportsEvent.PICK_YES:
				_submit_event(TurnIntent.interact(SportsEvent.ACT_JOIN_COURSE))
			else:
				_open_event(SportsEvent.PAGE_SITUATION)

		SportsEvent.PAGE_FESTIVAL_CONFIRM:
			if pick == SportsEvent.PICK_YES:
				_submit_event(TurnIntent.interact(SportsEvent.ACT_JOIN_FESTIVAL))
			else:
				_open_event(SportsEvent.PAGE_SITUATION)

		SportsEvent.PAGE_SESSION:
			# Buổi tập chiếm trọn lượt, đọc xong là hết lượt.
			_submit_event(TurnIntent.wait_turn())

		_:
			_close_event()


## Lựa chọn trong cửa sổ sự kiện của quán ăn.
##
## Phần trước cửa giống hai ô kia: lời dẫn, tình huống của lượt, rồi bảng tuyển
## dụng dẫn tới trang tìm hiểu công việc và bảng xác nhận.
##
## Người đã vào làm thì không đi qua cửa sổ nào nữa: ca của họ nằm trên màn hình
## riêng. Ở đây chỉ còn đúng một trang dành cho họ — lời mời ở lại quán thêm một
## chặng, hiện ra sau ca cuối của hợp đồng.
func _on_restaurant_choice(pick: String) -> void:
	match _event_page:
		RestaurantEvent.PAGE_INTRO:
			if pick == RestaurantEvent.PICK_ENTER:
				_open_event(RestaurantEvent.PAGE_SITUATION)
			else:
				_close_event()
				_event_dismissed = true
				_rebuild_actions()

		RestaurantEvent.PAGE_SITUATION:
			if pick == RestaurantEvent.PICK_JOB:
				_open_event(RestaurantEvent.PAGE_JOB)
			else:
				_submit_event(TurnIntent.interact(RestaurantEvent.ACT_LEAVE))

		RestaurantEvent.PAGE_JOB:
			if pick == RestaurantEvent.PICK_APPLY:
				_open_event(RestaurantEvent.PAGE_APPLY_CONFIRM)
			else:
				_submit_event(TurnIntent.interact(RestaurantEvent.ACT_LEAVE))

		RestaurantEvent.PAGE_APPLY_CONFIRM:
			if pick == RestaurantEvent.PICK_YES:
				_submit_event(TurnIntent.interact(RestaurantEvent.ACT_APPLY))
			else:
				# Huỷ bỏ thì quay lại đúng trang giới thiệu công việc vừa đọc.
				_open_event(RestaurantEvent.PAGE_JOB)

		RestaurantEvent.PAGE_EXTEND:
			_close_event()
			Lobby.send_extend(pick == RestaurantEvent.PICK_YES)

		_:
			_close_event()


# --- Ca làm ở quán ăn -------------------------------------------------------

## Mở màn hình làm việc của quán ăn. Nó chiếm hẳn chỗ của bàn ô: người đang trong
## hợp đồng với quán thì cả lượt của họ diễn ra trong bếp, không có nước đi nào
## trên bản đồ để mà nhìn.
func _open_work() -> void:
	if not RestaurantEvent.is_staff(_viewer) or not Game.shift_pending(_viewer.id):
		return
	_close_event()
	_phone.close()
	if not _work.visible:
		_work.begin(_viewer, Game.restaurant_order_queue(_viewer.id),
			Game.restaurant_menu_task(_viewer.id))
	_board_view.visible = false
	_work.visible = true
	# Ba biểu tượng ở góc dưới bên trái đè đúng lên kệ kho nguyên liệu, nên chúng
	# lui đi; đường vào túi, nhật ký và điện thoại chuyển sang cột bên phải.
	_pocket.set_bar_visible(false)
	_refresh()


## Đóng màn hình làm việc, trả chỗ lại cho bàn ô.
func _close_work() -> void:
	_work.visible = false
	_board_view.visible = true
	_pocket.set_bar_visible(true)
	_refresh()


## Ca đã khép lại ở phía người chơi: gửi bản báo cáo cho cả bàn rồi chốt lượt.
##
## Chốt lượt ở đây chỉ có nghĩa khi còn đang suy nghĩ. Nếu ca kéo dài sang Giai
## đoạn Thực thi thì lượt đã chốt từ trước rồi, và bản báo cáo được đem chấm ngay
## lúc nó về tới — đó chính là chỗ nghề này thoát khỏi cái đồng hồ chung.
func _on_shift_reported(report: Dictionary) -> void:
	Lobby.send_shift(report)
	if Game.phase == Game.Phase.PLANNING and not Game.has_confirmed(_viewer.id):
		_submit(_with_orders(TurnIntent.interact(RestaurantEvent.ACT_SHIFT)))


## Một ca vừa được chấm xong trên mọi máy. Chỉ ca của chính mình mới cần mở cửa sổ.
func _on_shift_resolved(player_id: String, result: Dictionary) -> void:
	if player_id != _viewer.id:
		_refresh()
		return
	_close_work()
	if result.get("offer", false):
		_open_event(RestaurantEvent.PAGE_EXTEND)
		return
	var told: String = result.get("text", "")
	if told.is_empty():
		return
	if not result.get("done", false) and not result.get("fired", false):
		told += "\n\n[color=#8a8d94]Uy tín nghề nghiệp: %d/%d[/color]" % [
			result.get("career", _viewer.career), RestaurantEvent.career_max()]
	_open_result(result.get("title", "Sau ca làm"), told, false)


## Chốt lượt bằng một lựa chọn trong cửa sổ sự kiện: bỏ luôn đường đi đang vẽ
## dở, vì lượt này người chơi ở lại đây chứ không đi đâu nữa.
func _submit_event(intent: TurnIntent) -> void:
	_close_event()
	_path.clear()
	_board_view.show_path([])
	_submit(_with_orders(intent))


## Chọn một hành động cho biến cố đang chờ, nhưng CHƯA chốt lượt: chỉ ghi làm
## bản nháp rồi đóng cửa sổ, quay lại bản đồ. Dấu chấm than trên quân cờ vẫn
## còn đó — bấm lại vào quân cờ là mở đúng cửa sổ này ra để đổi ý, cho tới khi
## người chơi bấm "Xác nhận" hoặc hết giờ suy nghĩ.
func _draft_road_event(action_id: String) -> void:
	_road_event_choice = action_id
	_road_action_pending = ""
	_close_event()
	Lobby.set_draft(_with_orders(TurnIntent.interact(Game.road_events.encode_action(action_id))))
	_refresh()


## Mở lại đúng cửa sổ của biến cố đang chờ, dù người chơi đã chọn một lần rồi
## hay chưa chọn gì cả.
func _reopen_road_event() -> void:
	_event_page = "road_event"
	_event.show_page(Game.road_events.pending_page(_viewer))


## Tên của lựa chọn đang được chọn dở cho biến cố, để nhắc lại ở hàng nút của
## lượt. Rỗng nếu chưa chọn gì.
func _road_choice_label() -> String:
	if _road_event_choice.is_empty():
		return ""
	for choice: Dictionary in Game.road_events.pending_page(_viewer).get("choices", []):
		if choice.get("id", "") == _road_event_choice:
			return choice.get("label", "")
	return ""


## Cửa sổ kết quả sau khi Giai đoạn Thực thi đã xử lý xong lựa chọn.
func _show_event_result(result: Dictionary) -> void:
	var action: String = result.get("action", "")
	match action:
		SchoolEvent.ACT_APPLY:
			_event_page = "result"
			_event.show_process("Quy trình tuyển dụng giáo viên",
				result.get("steps", []), int(result.get("reached", -1)),
				result.get("reason", ""), Game.PROCESS_STEP_SECONDS,
				SchoolEvent.recruit().get("hired", ""), SchoolEvent.PICK_CLOSE)

		NewsroomEvent.ACT_APPLY:
			_event_page = "result"
			_event.show_process("Quy trình tuyển dụng nhà truyền thông",
				result.get("steps", []), int(result.get("reached", -1)),
				result.get("reason", ""), Game.PROCESS_STEP_SECONDS,
				NewsroomEvent.recruit().get("hired", ""), SchoolEvent.PICK_CLOSE)

		NewsroomEvent.ACT_LEAVE:
			_add_notice(result.get("text", ""))

		SchoolEvent.ACT_ENROLL:
			_open_result("Đăng kí học", result.get("text", ""), true)

		SchoolEvent.ACT_TEACH:
			var told: String = result.get("text", "")
			if told.is_empty():
				told = "Bạn để tình huống trôi qua mà không xử lý gì."
			_open_result("Sau giờ dạy", "%s\n\n[color=#8a8d94]Uy tín nghề nghiệp: %d/%d[/color]"
				% [told, result.get("career", _viewer.career),
					SchoolEvent.career_max()], false)

		SchoolEvent.ACT_PROMOTE:
			_open_result("Kết quả thăng chức", result.get("text", ""), false)

		Game.ACT_CLASS:
			# Buổi học đã đọc trong lượt rồi, giờ chỉ cần biết được bao nhiêu điểm.
			_add_notice(result.get("text", ""))


## Kết quả một lượt ở trung tâm thể thao. Ghi danh hỏng thì báo một câu; xong cả
## chương trình thì mở hẳn một cửa sổ tổng kết vì đó là lúc nhận thưởng.
func _show_sports_result(result: Dictionary) -> void:
	if not result.get("success", true):
		_add_notice(result.get("text", ""))
		return
	if result.get("done", false):
		_open_result(result.get("title", "Hoàn thành"), result.get("text", ""), true)
		return
	_add_notice(result.get("text", ""))


## Kết quả một lượt ở quán ăn.
##
## Ghi tên vào làm, hết ca, xong học việc, hết hợp đồng hay bị cho thôi việc —
## mỗi cái đều là chuyện đáng mở hẳn một cửa sổ, vì đó là lúc người chơi biết
## mình vừa làm đúng hay sai bao nhiêu.
func _show_restaurant_result(result: Dictionary) -> void:
	match result.get("action", ""):
		RestaurantEvent.ACT_LEAVE:
			_add_notice(result.get("text", ""))
		RestaurantEvent.ACT_APPLY:
			_open_result("Đăng kí làm việc", result.get("text", ""), true, "VÀO CA ĐẦU TIÊN")


func _open_result(title: String, body: String, typing: bool, label: String = "Đóng") -> void:
	_event_page = "result"
	_event.show_page({
		"title": title,
		"body": body,
		"typing": typing,
		"choices": [{"id": SchoolEvent.PICK_CLOSE, "label": label}],
	})


# --- Bước 4 & 5: nhận lựa chọn rồi kiểm tra -------------------------------

func _submit(intent: TurnIntent) -> void:
	_notice = ""
	var result := Lobby.submit_intent(intent)
	if not result["ok"]:
		# Hành động không hợp lệ: không đổi dữ liệu nào, giải thích và cho
		# người chơi chọn lại.
		_notice = result["reason"]
	_refresh()


func _on_intent_rejected(reason: String) -> void:
	_notice = reason
	_refresh()


func _on_intent_recorded(_player_id: String) -> void:
	_refresh_phase()
	_refresh_players()
	_rebuild_actions()


# --- Bước 6: thực thi xong thì quay lại bước 1 ----------------------------

func _on_round_executed(results: Array) -> void:
	# Kết quả của người khác là thông tin về vị trí của họ nên không hiển thị;
	# nước đi của chính mình thì cho chạy hoạt ảnh trên bản đồ.
	#
	# Lời nhắc của lượt vừa khép lại thì hết chuyện: từ đây chỗ đó chỉ dành cho
	# những gì Giai đoạn Thực thi vừa xử lý xong.
	_notice = ""
	_path.clear()
	_board_view.show_path([])
	_board_view.route_note = ""
	# Đã sang ô khác thì bảng thông tin quay về tả nơi mình vừa tới.
	_pin(_viewer.coord)
	for result: Dictionary in results:
		if result.get("player", "") != _viewer.id:
			continue
		if not result.get("ok", false):
			_add_notice(result.get("text", ""))
		elif result.get("kind", "") == "bubble":
			# Bảng tin nằm trong điện thoại, không tự mở ra, nên ai vừa bị phản đối
			# phải được nhắc ngay ở bảng thông tin.
			_add_notice(result.get("text", ""))
		elif result.get("kind", "") == "mail":
			# Thư nằm trong điện thoại, không tự mở ra, nên chuyện của hộp thư phải
			# được nhắc lại ở bảng thông tin.
			_add_notice(result.get("text", ""))
		elif result.get("kind", "") == "mission":
			# Bảng nhiệm vụ cũng nằm sau một cái nút, nên việc vừa xong hay vừa nhận
			# được phải nhắc ra tận đây.
			_add_notice(result.get("text", ""))
		elif result.get("kind", "") == "road_event":
			_add_notice(result.get("text", ""))
		elif result.get("kind", "") == "road_event_action":
			_open_result("Kết quả biến cố", result.get("text", ""), false)
		elif result.get("kind", "") == "school":
			_show_event_result(result)
		elif result.get("kind", "") == "sports":
			_show_sports_result(result)
		elif result.get("kind", "") == "eatery":
			# Ca chưa xong lúc hết giờ suy nghĩ: người chơi được làm nốt ngay trong
			# Giai đoạn Thực thi, chỉ khác là giờ có đồng hồ 20 giây trên đầu.
			if result.get("overtime", false):
				_open_work()
				_work.start_overtime()
			else:
				_show_restaurant_result(result)
		elif result.get("kind", "") == "move":
			# Ghim lại ô xuất phát rồi mới chạy hoạt ảnh: bảng thông tin đi
			# cùng quân cờ qua từng ô chứ không tả sẵn nơi chưa tới.
			_pin(result["from"])
			_board_view.play_walk(result["from"], result["path"],
				result.get("by_car", false))
	_carried_notice = _notice
	_refresh()


func _on_round_started(round_number: int) -> void:
	# Chuyến xe và mấy đơn hàng của lượt trước đã xong, lượt mới bắt đầu lại từ
	# đôi chân và một cái điện thoại chưa bấm gì.
	_ride = false
	_orders.clear()
	_close_work()
	_set_path([])
	_pin(_viewer.coord)
	_event_dismissed = false
	_road_event_choice = ""
	# Lượt mới thì bảng thông tin sạch lời nhắc, chỉ giữ lại lời báo kết quả của
	# Giai đoạn Thực thi vừa rồi. Tin của lượt trước không được ở lại: đọc "bạn
	# vừa nhận trợ cấp" ở lượt 8 thì tưởng lượt nào cũng có tiền.
	_notice = _carried_notice
	_carried_notice = ""
	# Kỳ trợ cấp thì báo một câu, nếu không người chơi chỉ thấy con số tự nhảy.
	# Người đã có việc thì sống bằng lương chứ không còn nhận trợ cấp nữa.
	var earned := ""
	if Game.is_subsidy_round(round_number) and not _viewer.has_job():
		earned = "Bạn vừa nhận %d $ tiền trợ cấp nhà nước." % Player.SUBSIDY
	elif _viewer.has_job():
		earned = "Bạn vừa nhận %d $ tiền lương." % Game.wage_of(_viewer)
	_add_notice(earned)
	# Thư nằm im trong điện thoại, không tự mở ra, nên phải nhắc một câu.
	_add_notice(Inbox.arrival_notice(int(Game.mail_arrivals.get(_viewer.id, 0))))
	# Việc giao thẳng tay cũng vậy: bảng nhiệm vụ nằm sau một cái nút.
	_add_notice(Missions.arrival_notice(int(Game.mission_arrivals.get(_viewer.id, 0))))
	# Còn ít lượt quá thì nhắc, đừng để người chơi lỡ hạn vì không mở bảng ra xem.
	var pressing := Missions.urgent(_viewer, round_number)
	if not pressing.is_empty():
		_add_notice("Nhiệm vụ sắp hết hạn: %s (còn %d lượt)." % [pressing[0].title,
			pressing[0].remaining_turns(round_number)])
	# Quyết định thôi việc, ngày cuối ở trường... chờ sẵn ở đầu lượt.
	var notice: Dictionary = Game.round_notices.get(_viewer.id, {})
	if not _viewer.pending_road_event.is_empty():
		_event_page = "road_event"
		_event.show_page(Game.road_events.pending_page(_viewer))
	elif not notice.is_empty():
		_open_result(notice.get("title", ""), notice.get("text", ""), false,
			notice.get("label", "Đóng"))
	elif RestaurantEvent.is_staff(_viewer) and not _event.is_open():
		# Còn hợp đồng với quán thì lượt này là của căn bếp: mở thẳng màn hình làm
		# việc thay cho bàn ô, khỏi phải bấm thêm nút nào.
		_open_work()
	elif _viewer.is_busy() and not _event.is_open():
		# Đang trong buổi học hay buổi tập thì lượt này là của việc đó, mở luôn.
		_open_event(_busy_page())
	_refresh()


# --- Hiển thị -------------------------------------------------------------

## Vẽ lại riêng cột bên phải. Màn hình làm việc gọi tới sau mỗi thao tác trong
## bếp — thanh uy tín nghề và ví tiền phải theo kịp, nhưng dựng lại cả bàn ô thì
## thừa vì lúc ấy bàn ô đang bị che.
func _refresh_side() -> void:
	_refresh_phase()
	_refresh_info()
	_rebuild_actions()
	_job.refresh()
	_wallet.refresh()


func _refresh() -> void:
	_refresh_phase()
	_refresh_info()
	_refresh_players()
	_rebuild_actions()
	_board_view.refresh()
	# Điện thoại chỉ đọc lại ở đây chứ không theo bảng thông tin: nội dung trong
	# máy đổi theo lượt, không đổi theo việc đang xem ô nào.
	_phone.pending_cost = _pending_cost()
	_phone.pending_mail = _pending_mail()
	_phone.refresh()
	_pocket.refresh()
	# Bảng nhiệm vụ phải kể đúng trạng thái ván ngay khi có gì đó đổi: tiến độ
	# nhích một nấc là con số trên bảng đổi theo, không chờ mở lại mới thấy.
	_missions.pending = _pending_missions()
	_missions.locked = _is_locked()
	_missions.refresh()
	_refresh_board_button()


## Quân cờ vừa đặt chân sang một ô mới trong lúc chạy hoạt ảnh. Ô đó giờ mới
## được mở ra, nên bảng thông tin và phông nền cùng dời theo bước chân thay vì
## nhảy thẳng tới đích.
func _on_walk_stepped(coord: Vector2i) -> void:
	_pin(coord)
	_show_scenery(coord, SCENERY_FADE_SECONDS)
	_refresh_info()


## Đổi phông nền sang khung cảnh của một ô. Ô chưa được mở ra thì để phông
## trống — tranh của ô lạ mà hiện lên là lộ mất nơi chưa đặt chân tới.
func _show_scenery(coord: Vector2i, fade: float) -> void:
	var tile := Game.board.tile_at(coord)
	var path := ""
	if tile != null and _board_view.is_revealed(coord):
		path = tile.image_path
	if path == _scenery_path:
		return
	_scenery_path = path

	if _scenery_tween != null:
		_scenery_tween.kill()
	var next := Game.catalog.texture_at(path)

	# Đổi thẳng thì gán luôn, khỏi dựng tween cho một khung hình.
	if is_zero_approx(fade):
		_scenery.texture = next
		_scenery.modulate.a = SCENERY_ALPHA if next != null else 0.0
		return

	# Ảnh cũ phải mờ hẳn đi rồi mới đổi ảnh: phông vốn đã rất nhạt nên hai tấm
	# chồng lên nhau sẽ thành một mảng nhoè chứ không ra hiệu ứng chuyển cảnh.
	_scenery_tween = create_tween()
	if _scenery.texture != null:
		_scenery_tween.tween_property(_scenery, "modulate:a", 0.0, fade)
	_scenery_tween.tween_callback(func() -> void: _scenery.texture = next)
	# Ô chưa có tranh riêng thì dừng ở đây, phông để trống.
	if next != null:
		_scenery_tween.tween_property(_scenery, "modulate:a", SCENERY_ALPHA, fade)


## Đồng hồ ở góc trên bên phải bảng điều khiển: ngày trong thành phố ở dòng
## trên, thời gian ván đã chạy ngoài đời ở dòng dưới. Dòng dưới nhích từng giây
## nên phải vẽ lại mỗi khung hình chứ không chờ tới lượt sau.
##
## Chỉ có ngày tháng năm, không có giờ: một lượt là vài ngày trôi qua nên giờ
## giấc của thành phố không đứng yên ở 07:00 được. Giờ giấc từng việc cụ thể
## nằm trong nhật ký hoạt động.
func _refresh_clock() -> void:
	_time.text = "%s\n%s %s" % [Game.world.date_text(), tr("Đã chơi"), Game.world.elapsed_text()]


func _refresh_phase() -> void:
	if Game.phase == Game.Phase.EXECUTING:
		_phase.text = tr("Đang thực thi lượt...")
		return
	var seconds := int(ceil(Lobby.planning_left))
	if Game.has_confirmed(_viewer.id):
		var pending := Game.pending_count()
		if pending > 0:
			_phase.text = tr("Vòng %d · đã chốt, chờ %d người (%ds)") % [
				Game.round_number, pending, seconds
			]
		else:
			_phase.text = tr("Vòng %d · đang tổng hợp lượt...") % Game.round_number
	else:
		_phase.text = tr("Vòng %d · còn %d giây để quyết định") % [Game.round_number, seconds]


## Bảng thông tin luôn tả đúng một ô: ô đã bấm ghim. Ô đang đứng thì tả hiện
## tại, ô đã đi qua thì tả theo trí nhớ, ô chưa tới thì nói thẳng là chưa biết gì.
func _refresh_info() -> void:
	var view := Game.observe(_viewer.id)
	if view.is_empty():
		return
	# Nghề nghiệp của người khác vẫn là chuyện riêng của họ; nghề của chính mình
	# thì nằm ở hàng công việc ngay dưới ví tiền.
	_self.text = view["self"]["name"]
	_vitals.refresh()
	_wallet.refresh()
	_job.refresh()
	_skills.refresh()

	var coord := _pinned

	# Phông nền bám theo đúng ô mà bảng thông tin đang tả, đổi ngay chứ không
	# chờ chuyển cảnh — bấm vào ô nào là muốn thấy ngay nơi đó. Lúc đang chạy
	# hoạt ảnh thì để bước chân dẫn phông, mỗi ô đi qua một nhịp chuyển cảnh.
	if not _board_view.is_walking():
		_show_scenery(coord, SCENERY_SNAP_SECONDS)

	if not _board_view.is_revealed(coord):
		_show_unknown()
	elif coord == _viewer.coord:
		_show_here(view)
	else:
		_show_remembered(coord)


## Ô đang đứng: thấy được cả người cùng ô, sự kiện và nhiệm vụ tại đây.
func _show_here(view: Dictionary) -> void:
	var lines: PackedStringArray = []
	if view["empty"]:
		# Ô trống không có tên nơi chốn để nêu: chỉ còn lời dẫn của người đi qua.
		lines.append(EMPTY_HEAD % tr(EMPTY_LINE))
		lines.append(EMPTY_TEXT % view["scene"])
	else:
		lines.append("[b]%s[/b]" % view["place_name"])
		lines.append(view["scene"])

	# Với ô công trình thì tên ô và mô tả ô đã chính là của công trình, chỉ nêu
	# thêm khi có công trình nào khác với tên ô.
	for building: Dictionary in view["buildings"]:
		if building["name"] == view["place_name"]:
			continue
		lines.append("")
		lines.append("[color=#8a8d94]%s[/color] [b]%s[/b]"
			% [tr("Công trình tại đây:"), building["name"]])
		lines.append(building["description"])

	var people: Array = view["people"]
	if not people.is_empty():
		var names: PackedStringArray = []
		for person: Dictionary in people:
			# Nghề chỉ hiện với những ai mang nghề công khai; người khác vẫn chỉ là
			# một cái tên.
			var job: String = person.get("job_name", "")
			names.append("[color=#%s]%s[/color]%s" % [
				(person["color"] as Color).to_html(false), person["name"],
				"" if job.is_empty() else " [color=#8a8d94](%s)[/color]" % job
			])
		lines.append("")
		lines.append("[color=#8a8d94]%s[/color] %s" % [tr("Cùng ô với bạn:"), ", ".join(names)])

	var events: Array = view["events"]
	if not events.is_empty():
		lines.append("")
		lines.append("[color=#8a8d94]%s[/color]" % tr("Đang diễn ra tại đây:"))
		for event: Dictionary in events:
			lines.append("• %s" % event.get("title", event.get("id", "")))

	var quests: Array = view["quests_here"]
	if not quests.is_empty():
		lines.append("")
		lines.append("[color=#8a8d94]%s[/color]" % tr("Nhiệm vụ tại đây:"))
		for quest: Dictionary in quests:
			# Tên việc và nơi giao việc mới là thứ người chơi nhớ, không phải mã
			# nhiệm vụ.
			lines.append("• %s — %s" % [quest.get("title", ""), quest.get("source", "")])

	if _building_offer():
		lines.append("")
		lines.append("[color=#8a8d94]%s[/color]" % _building_intro())

	var statuses: Array = view["self"]["statuses"]
	if not statuses.is_empty():
		lines.append("")
		lines.append("[color=#d99a9a]%s[/color] %s" % [tr("Đang mang:"), ", ".join(statuses)])

	_render(lines)


## Ô chưa từng đặt chân tới: không được để lộ gì, kể cả tên ô.
func _show_unknown() -> void:
	var lines: PackedStringArray = []
	lines.append("[color=#8a8d94]%s[/color]" % tr("Vùng chưa khám phá"))
	lines.append(tr("Bạn chưa từng đặt chân tới ô này nên chưa biết ở đó có gì."))
	_render(lines)


## Ghép thêm một câu vào lời nhắc của lượt. Nhiều chuyện cùng xảy ra ở đầu một
## lượt — vừa có lương vừa có thư — nên chúng xếp chồng lên nhau chứ không cái
## nào đè mất cái nào.
func _add_notice(text: String) -> void:
	if text.is_empty():
		return
	_notice = text if _notice.is_empty() else "%s\n%s" % [_notice, text]


## Lời nhắc của lượt luôn nằm cuối bảng, dù đang tả ô nào.
##
## Việc đang giữ chân người chơi thì ngược lại: nó nói về chính người chơi chứ
## không phải về ô đang xem, nên nằm hẳn trên đầu bảng và hiện dù đang xem ô nào.
func _render(lines: PackedStringArray) -> void:
	var full: PackedStringArray = []
	if _viewer.is_busy():
		full.append("[color=#f0c674]%s[/color]" % Game.busy_reason(_viewer))
		full.append("")
	full.append_array(lines)
	if not _notice.is_empty():
		full.append("")
		full.append("[color=#e0a0a0]%s[/color]" % _notice)
	_info.text = "\n".join(full)


## Dựng lại hàng nút của lượt. Mỗi lựa chọn là một biểu tượng; ý nghĩa nằm
## trong chú thích hiện ra khi rê chuột và giữ yên một chút. Khi đã chốt thì
## không còn nút nào — người chơi không được đổi quyết định hay làm gì thêm.
func _rebuild_actions() -> void:
	# Gỡ khỏi cây ngay chứ không chỉ queue_free(), nếu không thì hàng nút cũ
	# vẫn còn nằm đó tới hết khung hình và chồng lên hàng vừa dựng.
	for child in _actions.get_children():
		_actions.remove_child(child)
		child.queue_free()

	if Game.phase != Game.Phase.PLANNING:
		return

	if Game.has_confirmed(_viewer.id):
		var chosen: TurnIntent = Game.my_intent(_viewer.id)
		var label := Label.new()
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_color_override("font_color", Color("#9fd39f"))
		label.text = tr("Đã chốt: %s") % (chosen.summary(Game.catalog) if chosen != null
			else tr("lượt này"))
		_actions.add_child(label)
		return

	if not _viewer.pending_road_event.is_empty():
		_add_road_event_row()
		return

	if _ride:
		_add_ride_row()
		return

	# Cột dọc chứ không phải hàng ngang: mỗi việc một nút hình chữ nhật có tiêu
	# đề và màu riêng, xếp chồng lên nhau cho dễ nhắm hơn ba biểu tượng nhỏ.
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_actions.add_child(column)

	if not _path.is_empty():
		var confirm := ActionButton.make("flag", "Xác nhận",
			"Xác nhận đi theo đường đã chọn (%d ô).\nHết giờ mà chưa bấm thì vẫn đi theo đường này."
				% _path.size(), ActionButton.CONFIRM)
		confirm.pressed.connect(func() -> void: _submit(_travel_intent()))
		column.add_child(confirm)

		var clear := ActionButton.make("cancel", "Huỷ bỏ", "Bỏ đường đi đang chọn.",
			ActionButton.CANCEL)
		clear.pressed.connect(func() -> void: _set_path([]))
		column.add_child(clear)

	# Hàng nút tương tác của công trình tạm thời chưa dựng: phần hành động tại
	# công trình còn đang chờ thiết kế. Dữ liệu và khâu kiểm tra hợp lệ vẫn giữ
	# nguyên trong Game.observe()/validate(), chỉ chưa có nút để bấm.

	var end_button := ActionButton.make("hourglass", "Đứng yên",
		"Kết thúc lượt và đứng yên tại chỗ." if _path.is_empty()
		else "Kết thúc lượt và đứng yên, bỏ đường đi đang chọn.", ActionButton.WAIT)
	end_button.pressed.connect(func() -> void:
		_board_view.show_path([])
		_path.clear()
		_submit(_with_orders(TurnIntent.wait_turn()))
	)
	column.add_child(end_button)

	_add_event_buttons()


## Hàng nút của lượt khi còn một biến cố trên đường chưa xử lý xong. Đường đi,
## gọi xe hay việc bấm trong điện thoại đều nhường chỗ cho nó — biến cố phải
## được trả lời trước khi làm bất cứ việc gì khác trong lượt.
func _add_road_event_row() -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_actions.add_child(column)

	var choice_label := _road_choice_label()
	var head := Label.new()
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.add_theme_color_override("font_color", Color("#f0c674"))
	head.text = tr("Đã chọn: %s") % choice_label if not choice_label.is_empty() \
		else tr("Có một biến cố trên đường đang chờ bạn xử lý.")
	column.add_child(head)

	if not choice_label.is_empty():
		var confirm := ActionButton.make("flag", "Xác nhận", "Chốt lựa chọn này cho biến cố "
			+ "và kết thúc lượt.", ActionButton.CONFIRM)
		confirm.pressed.connect(func() -> void:
			_submit(_with_orders(TurnIntent.interact(
				Game.road_events.encode_action(_road_event_choice))))
		)
		column.add_child(confirm)

	var reopen := ActionButton.make("alert",
		"Chọn lại" if not choice_label.is_empty() else "Xử lý biến cố",
		"Mở lại cửa sổ biến cố để xem hoặc đổi lựa chọn.", ActionButton.WAIT)
	reopen.pressed.connect(_reopen_road_event)
	column.add_child(reopen)


## Hàng lựa chọn khi đang gọi xe. Cả lượt lúc này chỉ còn hai đường: chốt chuyến
## hoặc bỏ chuyến, nên hàng nút của lượt nhường chỗ hẳn cho nó.
##
## Tiền chuyến xe hiện ngay đây và đổi theo từng ô vừa vẽ, còn tiền ở cuối lộ
## trình trên bản đồ thì bám theo nét vẽ — nhìn chỗ nào cũng biết giá.
func _add_ride_row() -> void:
	var fare := Game.ride_fare(_path.size())
	var head := Label.new()
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.add_theme_color_override("font_color", Color("#e8c96a"))
	head.text = tr("Chuyến xe: %d ô · %d $") % [_path.size(), fare]
	_actions.add_child(head)
	var spare := _viewer.money - _pending_cost()

	var note := Label.new()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_color_override("font_color", Color("#8a8d94"))
	note.add_theme_font_size_override("font_size", 12)
	if _path.is_empty():
		note.text = tr("Kéo chuột từ ô bạn đang đứng để vẽ lộ trình và điểm đến. Bạn tiêu được %d $.") \
			% spare
	elif _board_view.is_full():
		note.text = tr("Còn lại %d $, không đủ cho thêm một ô nào nữa.") % spare
	else:
		note.text = tr("Còn lại %d $ sau chuyến này, đi thêm được %d ô nữa.") % [
			spare, spare / Game.RIDE_FARE_PER_TILE]
	_actions.add_child(note)

	# Hai nút xếp dọc như hàng nút của sự kiện, không gói vào hàng ngang: nút ở
	# đây có bật tự xuống dòng nên nằm ngang cạnh nhau là bị bóp lại còn một sợi.
	if not _path.is_empty():
		_actions.add_child(_text_button(tr("Gọi xe · %d $") % fare,
			func() -> void: _submit(_travel_intent())))
	_actions.add_child(_text_button("Huỷ chuyến", _cancel_ride))


## Hàng lựa chọn của sự kiện tại chỗ: lời mời trước cổng trường, hoặc lối vào
## buổi học và ca làm đang dở. Đây là những lựa chọn có chữ hẳn hoi, không gói
## vào biểu tượng như hàng nút của lượt.
##
## Nút nào cũng là nút của công trình dưới chân người chơi, nên chỉ hiện khi bảng
## thông tin đang tả đúng ô ấy. Bấm sang ô khác để xem là mất, bấm lại ô mình
## đứng thì có lại — chứ không để nút của nơi này còn nằm đó lúc đang đọc nơi kia.
func _add_event_buttons() -> void:
	# Nhân viên quán ăn không mở cửa sổ nào cả: cả ca của họ nằm trên một màn hình
	# riêng chiếm chỗ bàn ô, và đây là cái nút bước vào đó. Nút này không theo ô
	# đang xem như những nút khác — người trong ca thì lúc nào cũng phải quay lại
	# bếp được, kể cả khi đang bấm xem một ô khác trên bản đồ.
	if RestaurantEvent.is_staff(_viewer):
		if not Game.shift_pending(_viewer.id):
			_actions.add_child(PhoneData.line(
				tr("Ca hôm nay đã xong. Chờ lượt sau."), Color("#8a8d94"), 12, true))
			return
		_actions.add_child(_text_button(
			"Quay lại ca làm" if not _work.takes.is_empty() else "Vào ca làm hôm nay",
			_open_work))
		if _work.visible:
			_actions.add_child(_text_button("Tạm rời bếp (xem bản đồ)", _close_work))
			# Hàng biểu tượng ở góc màn hình đang phải lui, nên mấy đường vào ấy
			# chuyển hẳn sang đây.
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			for entry: Array in [
					["Điện thoại", Callable(_pocket, "toggle_phone")],
					["Túi đồ", Callable(_pocket, "open_bag")],
					["Nhật ký", Callable(_pocket, "open_history")],
					["Nhiệm vụ", Callable(self, "_toggle_missions")]]:
				var button := _text_button(entry[0], entry[1])
				button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				row.add_child(button)
			_actions.add_child(row)
		return

	if _pinned != _viewer.coord:
		return

	if _viewer.is_busy():
		_actions.add_child(_text_button(_busy_label(),
			func() -> void: _open_event(_busy_page())))
		return

	if not _building_offer():
		return

	# Tòa soạn, trung tâm thể thao và quán ăn đều chỉ có một lối vào: lời dẫn trước
	# cửa rồi tình huống của lượt.
	if _at_newsroom() or _at_sports() or _at_restaurant():
		var enter := NewsroomEvent.PAGE_SITUATION if _at_newsroom() \
			else (SportsEvent.PAGE_SITUATION if _at_sports()
				else RestaurantEvent.PAGE_SITUATION)
		_actions.add_child(_text_button("Vào tìm hiểu",
			func() -> void: _open_event(enter)))
		_actions.add_child(_text_button("Không quan tâm", func() -> void:
			_event_dismissed = true
			_rebuild_actions()
		))
		return

	var opening := SchoolEvent.opening_page(_viewer)
	if opening == SchoolEvent.PAGE_INTRO:
		_actions.add_child(_text_button("Vào tìm hiểu",
			func() -> void: _open_event(SchoolEvent.PAGE_SITUATION)))
		_actions.add_child(_text_button("Không quan tâm", func() -> void:
			_event_dismissed = true
			_rebuild_actions()
		))
		return

	# Còn lại là lời mời thăng chức đang chờ giáo viên của trường.
	_actions.add_child(_text_button("Xem thông báo của trường",
		func() -> void: _open_event(opening)))


## Cửa sổ của việc đang giữ chân người chơi lượt này.
##
## Ca làm ở quán ăn gồm nhiều bước nối nhau, mà người chơi đóng cửa sổ giữa chừng
## là chuyện thường — mở lại thì phải rơi đúng vào bước đang dở chứ không bắt làm
## lại từ đầu, vì mấy bước đã bấm đều đã nằm trong `_shift_picks` rồi.
func _busy_page() -> String:
	if _viewer.busy_kind == Player.BUSY_TRAINING:
		return SportsEvent.PAGE_SESSION
	return SchoolEvent.opening_page(_viewer)


func _busy_label() -> String:
	if _viewer.busy_kind == Player.BUSY_TRAINING:
		return "Vào buổi tập hôm nay"
	return "Vào buổi học hôm nay" if _viewer.busy_kind == Player.BUSY_COURSE \
		else "Xem tình huống trên lớp"


func _text_button(label: String, on_press: Callable) -> Button:
	var button := Button.new()
	button.text = label
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.pressed.connect(on_press)
	return button


## Avatar của cả bàn, gồm cả chính mình. Dựng một lần vì số người chơi cố định
## suốt ván; ai rời phòng giữa chừng thì đổi trạng thái chứ không biến mất.
func _build_player_avatars() -> void:
	for id: String in Game.player_order:
		var avatar := PlayerAvatar.new()
		avatar.setup(Game.players[id], id == _viewer.id)
		_players_box.add_child(avatar)
	_refresh_players()


## Đổi màu viền avatar theo trạng thái lượt. Ai đã chốt thì cả bàn đều thấy,
## nhưng nội dung quyết định của họ thì không.
func _refresh_players() -> void:
	var still_here := {}
	for entry: Dictionary in Lobby.roster:
		still_here[entry.get("id", "")] = true

	for avatar: PlayerAvatar in _players_box.get_children():
		var id: String = avatar.player.id
		if Lobby.is_online() and not still_here.has(id):
			avatar.set_state(PlayerAvatar.State.GONE)
		elif Game.has_confirmed(id):
			avatar.set_state(PlayerAvatar.State.CONFIRMED)
		else:
			avatar.set_state(PlayerAvatar.State.THINKING)


func _on_roster_changed(_roster: Array) -> void:
	_refresh_players()


func _bind_board_button() -> void:
	_board_button = _pocket.task_button()
	# Việc đã nằm sẵn trên bảng lúc vào ván không phải là tin mới: lấy con số ấy
	# làm mốc để tiếng báo chỉ kêu cho những gì tới sau này.
	_last_mission_attention = Missions.attention_count(_viewer)


func _build_bottom_row() -> void:
	var leave := IconButton.make("exit", "Rời ván và quay lại màn hình chính.", 34.0)
	leave.pressed.connect(_on_leave_pressed)
	_bottom.add_child(leave)


## Mở bảng nhiệm vụ, bấm lần nữa thì đóng. Điện thoại và túi phải gập lại trước
## — hai cửa sổ cùng bung ra thì chẳng đọc được cái nào.
func _toggle_missions() -> void:
	if _missions.is_open():
		_missions.close()
		return
	_pocket.fold()
	_missions.show_board()
	_refresh()


## Chấm báo trên tấm bảng nhiệm vụ đếm những việc đang chờ người chơi động tay,
## và cả tấm bảng đổi sang màu cảnh báo khi có việc sắp hết hạn — bảng nằm im
## một chỗ trong cột vật dụng, không có dấu hiệu nào thì chẳng ai nhớ mà mở ra.
func _refresh_board_button() -> void:
	if not is_instance_valid(_board_button):
		return
	# Bảng đang mở thì tấm ảnh sáng lên, đúng như cái túi hay chiếc điện thoại.
	_board_button.active = _missions.is_open()
	# Có thêm việc mới thì chấm báo nhích lên và máy kêu; trả lời xong một việc
	# thì con số tụt xuống mà không có tiếng gì.
	var attention := Missions.attention_count(_viewer)
	if attention > _last_mission_attention:
		Sfx.play_notify()
	_last_mission_attention = attention
	_board_button.badge_count = attention
	# Có việc sắp hết hạn thì cả cái nút chuyển sang màu cảnh báo.
	_board_button.modulate = Color("#e0b877") \
		if not Missions.urgent(_viewer, Game.round_number).is_empty() else Color.WHITE


## Ô đã đi qua nhưng giờ không đứng ở đó: chỉ còn nhớ khung cảnh và công
## trình, không biết hiện giờ ai đang ở đấy.
func _show_remembered(coord: Vector2i) -> void:
	var tile := Game.board.tile_at(coord)
	if tile == null or not _board_view.is_revealed(coord):
		return

	var lines: PackedStringArray = []
	if tile.is_empty_place():
		lines.append(EMPTY_HEAD % tr(EMPTY_LINE))
		lines.append(EMPTY_TEXT % tile.description)
	else:
		lines.append("[color=#8a8d94]%s[/color]" % tr("Bạn nhớ về nơi này"))
		lines.append("[b]%s[/b]" % tile.display_name)
		lines.append(tile.description)
	for building_id: String in tile.buildings:
		if Game.catalog.building_name(building_id) == tile.display_name:
			continue
		lines.append("")
		lines.append("[color=#8a8d94]%s[/color] [b]%s[/b]"
			% [tr("Công trình tại đây:"), Game.catalog.building_name(building_id)])
	_render(lines)


func _on_leave_pressed() -> void:
	Lobby.leave()
	get_tree().change_scene_to_file(MENU_SCENE)
