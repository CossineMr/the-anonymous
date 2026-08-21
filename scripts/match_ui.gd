extends Control

## Bàn đấu. Mỗi lượt: đọc lại trạng thái, mô tả ô đang đứng, chờ người chơi
## chốt đúng một quyết định, rồi khoá lại cho tới khi cả bàn cùng thực thi.
##
## Toàn bộ nội dung hiển thị lấy từ Game.observe() của người chơi cục bộ, nên
## màn hình không lộ bản đồ toàn cục, công trình chưa khám phá hay vị trí
## người chơi khác.

const MENU_SCENE := "res://scenes/menu.tscn"
const FreeSkillCourse = preload("res://scripts/modules/free_skill_course.gd")
const FreeSkillCourseWindow = preload("res://scripts/free_skill_course_window.gd")
const UndergroundTrustExchange = preload("res://scripts/modules/underground_trust_exchange.gd")
const UndergroundTrustExchangeWindowScript = preload(
	"res://scripts/underground_trust_exchange_window.gd")
const SpecialEventPostsModule = preload("res://scripts/modules/special_event_posts.gd")
const SupplyStation = preload("res://scripts/modules/supply_station.gd")
const SupplyStationWindowScript = preload("res://scripts/supply_station_window.gd")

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

## Gọi cấp cứu: màn hình tối dần chừng này giây, đứng yên trong bóng tối chừng
## này, rồi sáng trở lại. Đủ chậm để cảm được là mình đã ngất đi một lúc.
const BLACKOUT_SECONDS := 0.7
const BLACKOUT_HOLD := 0.5

## Bản đếm ngược bắt đầu đúng lúc đồng hồ suy nghĩ còn 20 giây.
const COUNTDOWN_SECONDS := 20.0

## Bốn trang hỏi đăng bài, dùng chung cửa sổ sự kiện.
const PAGE_POST_TILE := "post_tile"
const PAGE_POST_LOG := "post_log"
const PAGE_POST_RECEIPT := "post_receipt"
const PAGE_POST_ORDER := "post_order"
const PAGE_POST_MISSION := "post_mission"

## Bốn cách chốt một bài đăng: tên thật hay ẩn danh, kèm vị trí hay không.
const PICK_POST_OPEN := "post_open"
const PICK_POST_ANON := "post_anon"
const PICK_POST_OPEN_WHERE := "post_open_where"
const PICK_POST_ANON_WHERE := "post_anon_where"

## Hai cách chốt một bài than phiền giao sai hàng: công khai hay ẩn danh, không
## có vị trí nào để chọn giấu.
const PICK_SHARE_OPEN := "share_open"
const PICK_SHARE_ANON := "share_anon"

## Ảnh của ba lựa chọn cờ. Thứ tự khớp với ba trạng thái mà thiết kế giao diện
## cung cấp: công trình, sự kiện thường, sự kiện nguy hiểm.
const TILE_FLAG_OPTIONS: Array[Dictionary] = [
	{"kind": Player.TILE_FLAG_BUILDING, "label": "Công trình",
		"art": "res://art/UTILITIES/FLAG1.png"},
	{"kind": Player.TILE_FLAG_NEUTRAL_EVENT, "label": "Sự kiện không nguy hiểm",
		"art": "res://art/UTILITIES/FLAG2.png"},
	{"kind": Player.TILE_FLAG_HAZARD_EVENT, "label": "Sự kiện nguy hiểm",
		"art": "res://art/UTILITIES/FLAG3.png"},
]

@onready var _board_view: BoardView = %BoardView
@onready var _work: RestaurantWork = %Work
@onready var _fast_work: FastfoodWork = %FastWork
@onready var _tea_work: TeaStallWork = %TeaWork
@onready var _cafe_work: CafeWork = %CafeWork

## Vòng của lần gần nhất mỗi màn hình làm việc gọi `begin()`, -1 nghĩa là chưa
## từng mở. "Tạm rời bếp" chỉ ẩn màn hình đi chứ không kết ca, nên `begin()` chỉ
## được gọi lại khi bước sang một vòng mới — bằng không, mở ra đóng lại giữa
## lượt là xoá sạch mọi việc đã làm trong ca.
var _work_shift_round: int = -1
var _fast_work_shift_round: int = -1
var _tea_work_shift_round: int = -1
var _cafe_work_shift_round: int = -1

## Nút tạm dừng ở góc dưới, chỉ dựng khi ván chơi một mình.
var _pause_button: Button

## Cửa sổ hỏi lại trước khi rời ván. Luôn có mặt, chỉ ẩn đi khi không hỏi.
var _leave_confirm: ConfirmWindow
@onready var _scenery: TextureRect = %Scenery
@onready var _time: Label = %Time
@onready var _self: Label = %Self
@onready var _vitals: VitalBars = %Vitals
@onready var _wallet: WalletRow = %Wallet
@onready var _job: JobRow = %Job
@onready var _skills: SkillRow = %Skills
@onready var _cos_admin: CosAdminPanel = %CosAdmin
@onready var _phase: Label = %Phase
@onready var _info: RichTextLabel = %Info
@onready var _actions: VBoxContainer = %Actions
@onready var _players_box: HFlowContainer = %Players
@onready var _bottom: HBoxContainer = %Bottom
@onready var _event: EventWindow = %EventWindow
@onready var _phone: PhoneUI = %Phone
@onready var _pocket: PocketBar = %Pocket
@onready var _countdown_overlay: Control = %CountdownOverlay
@onready var _countdown_dim: ColorRect = %CountdownDim
@onready var _countdown_label: Label = %CountdownLabel
@onready var _countdown_subtitle: Label = %CountdownSubtitle


## Bảng nhiệm vụ, dựng bằng mã và đặt lên trên cùng: nó là một cửa sổ bật ra,
## không phải một mảng của bàn đấu, nên nó phải nằm trên cả điện thoại lẫn hàng
## vật dụng.
var _missions: MissionBoard

## Cửa sổ Quầy sổ số
var _lottery_window: LotteryWindow

## Cửa sổ Chương trình phần thưởng giới hạn
var _limited_reward_window: LimitedRewardWindow

## Cửa sổ Khóa học kỹ năng miễn phí
var _free_skill_course_window: FreeSkillCourseWindow

## Cửa sổ Sàn Tín Nhiệm Ngầm
var _underground_trust_exchange_window

## Cửa sổ Trạm Tiếp Tế
var _supply_station_window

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

## Lời báo dành riêng cho một chuyến đi bị cắt ngang, giữ lại cho tới lúc quân cờ
## thật sự khựng lại. Nói sớm hơn là nói trước cả bước chân: người chơi sẽ biết
## đoạn đường phía trước có chuyện trong khi quân cờ còn chưa tới nơi.
var _walk_notice: String = ""
var _walk_popup: Dictionary = {}

## Trang sự kiện đang mở, chuỗi rỗng nếu cửa sổ đang đóng.
var _event_page: String = ""
const PICK_ROAD_LATER := "__road_event_later"
var _road_action_pending: String = ""

## Hành động biến cố đang được chọn nhưng chưa chốt lượt, chuỗi rỗng nếu chưa
## chọn gì. Đây là một bản nháp: người chơi bấm lại quân cờ của mình để mở
## cửa sổ ra và đổi ý bất cứ lúc nào, miễn là lượt chưa thật sự chốt.
var _road_event_choice: String = ""

## Xác nhận ở bảng quản lý thông tin chỉ duyệt lựa chọn, không chốt lượt. Người
## chơi phải bấm nút Kết thúc lượt riêng sau bước này.
var _road_event_choice_confirmed: bool = false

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

## Biên nhận Ngon Go đang chờ chốt xem có chia sẻ lên BUBBLE không.
var _share_receipt_id: String = ""

## Nội dung của một bài than phiền về thẻ đơn — chốt xong ngay lúc bấm chia sẻ,
## chứ không tra lại đơn lúc chọn công khai/ẩn danh: đơn hàng của quán có thể
## đã đổi khác nếu người chơi ngồi nhìn cửa sổ chọn quá lâu.
var _share_order_text: String = ""
var _share_order_scope: String = ""
var _share_order_id: String = ""

## Nội dung của một bài kể lại việc trên bảng nhiệm vụ — cùng lý do chốt sẵn
## với `_share_order_text`.
var _share_mission_text: String = ""
var _share_mission_id: String = ""

## Gói lượt thuê vừa bấm trên bảng giá nhà trọ, để bảng xác nhận biết đang hỏi
## về gói nào. Chỉ sống giữa hai trang cửa sổ ấy; con số thật đi theo quyết định
## của lượt (`TurnIntent.choice`) và được soát lại ở Giai đoạn Thực thi.
var _rent_turns: int = 0


## Ô bảng thông tin đang tả, đổi khi bấm chuột. Con trỏ rê ngang qua bản đồ thì
## không đụng tới nó: ảnh và lời dẫn của một ô chỉ hiện khi người chơi bấm hẳn
## vào ô đó, nên đưa chuột đi ngang không làm trôi mất nơi đang đọc dở.
var _pinned: Vector2i = Vector2i(-1, -1)

## Ô đang mở bộ chọn cờ. Gắn cờ là thao tác ghi nhớ cục bộ, không đi vào
## TurnIntent và không bị tính là hành động của lượt.
var _flag_picker_at: Vector2i = Vector2i(-1, -1)

## Ảnh nền đang hiện, giữ lại để không dựng hoạt ảnh mờ dần khi chẳng có gì đổi.
var _scenery_path: String = ""
var _scenery_tween: Tween
var _countdown_round: int = -1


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
	_event.setup_avatar(_viewer)

	# Máy này là máy của ai thì COS bẻ màn hình của người ấy. Phải chạy trước mọi
	# `setup()` bên dưới, vì chúng vẽ ngay lập tức.
	Cos.rebend(_viewer)

	_vitals.setup(_viewer)
	_wallet.setup(_viewer)
	_job.setup(_viewer)
	_skills.setup(_viewer)
	_cos_admin.setup(_viewer)
	_cos_admin.infect_requested.connect(_on_cos_infect_requested)
	_cos_admin.cleanse_requested.connect(_on_cos_cleanse_requested)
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
		tr("Bấm vào một ô chưa khám phá để mở hoặc đóng bộ chọn cờ ghi nhớ."),
		tr("Đi bộ mỗi lượt được nhiều nhất %d ô; muốn đi xa hơn thì gọi xe trong ViVu.")
			% _viewer.walk_limit(),
		tr("Giữ chuột trái từ ô mình đang đứng rồi kéo lần lượt qua các ô để vẽ đường đi."),
		tr("Hoặc bấm đúp vào ô liền kề để nối thêm từng ô một."),
		tr("Bấm đúp lại ô đã chọn để cắt bớt, bấm đúp ô mình đang đứng để bỏ hết."),
	])

	_event.chose.connect(_on_event_choice)
	_phone.ride_requested.connect(_on_ride_requested)
	_phone.ordered.connect(_on_ordered)
	_phone.emergency_called.connect(_on_emergency)
	_phone.mail_answered.connect(_on_mail_answered)
	_phone.mission_answered.connect(_on_mission_answered)
	_phone.disliked.connect(_on_disliked)
	_phone.liked.connect(_on_liked)
	_phone.show_place.connect(_on_show_place)
	_phone.cos_sabotage_publish_requested.connect(_on_cos_sabotage_publish_requested)
	_phone.shared_wrong_order.connect(_on_shared_wrong_order)
	_phone.player_report_requested.connect(_on_player_report_requested)
	_phone.self_scan_requested.connect(_on_self_scan_requested)
	_pocket.setup(_viewer, _phone)
	_pocket.use_item.connect(_on_use_item)
	_pocket.post_entry.connect(_on_post_log)
	_pocket.toggle_missions.connect(_toggle_missions)

	_missions = MissionBoard.new()
	_missions.setup(_viewer)
	_missions.answered.connect(_on_mission_answered)
	_missions.shared.connect(_on_mission_shared)
	_missions.cos_sabotage_publish_requested.connect(_on_cos_sabotage_publish_requested)
	_missions.closed.connect(_refresh)
	_missions.seen_changed.connect(_refresh_board_button)
	add_child(_missions)

	_lottery_window = LotteryWindow.new()
	_lottery_window.submitted.connect(func(_codes: Array, _sess: Dictionary) -> void:
		_refresh()
		if _phone != null:
			_phone.refresh()
	)
	_lottery_window.closed.connect(_refresh)
	add_child(_lottery_window)

	_limited_reward_window = LimitedRewardWindow.new()
	_limited_reward_window.joined.connect(func() -> void:
		_board_view.queue_redraw()
		_refresh()
		if _phone != null:
			_phone.refresh()
		if _missions != null and _missions.is_open():
			_missions.refresh()
	)
	_limited_reward_window.closed.connect(_refresh)
	add_child(_limited_reward_window)

	_free_skill_course_window = FreeSkillCourseWindow.new()
	_free_skill_course_window.skill_chosen.connect(func() -> void:
		if _viewer != null and FreeSkillCourse.has_keen_eye(_viewer) and Game != null and Game.board != null:
			FreeSkillCourse.refresh_keen_eye_glimpses(_viewer, Game.board)
			_board_view.watch_area = Game.rent_watch_area(_viewer.id)
		_board_view.queue_redraw()
		_refresh()
		if _phone != null:
			_phone.refresh()
	)
	_free_skill_course_window.closed.connect(_refresh)
	add_child(_free_skill_course_window)

	_underground_trust_exchange_window = UndergroundTrustExchangeWindowScript.new()
	_underground_trust_exchange_window.traded.connect(func(_result: Dictionary) -> void:
		_refresh()
		_refresh_side()
		if _phone != null:
			_phone.refresh()
	)
	_underground_trust_exchange_window.closed.connect(_refresh)
	add_child(_underground_trust_exchange_window)

	_supply_station_window = SupplyStationWindowScript.new()
	_supply_station_window.claimed.connect(func(_result: Dictionary) -> void:
		_refresh()
		_refresh_side()
		if _pocket != null:
			_pocket.refresh()
		if _phone != null:
			_phone.refresh()
	)
	_supply_station_window.closed.connect(_refresh)
	add_child(_supply_station_window)

	_work.shift_reported.connect(_on_shift_reported)
	_work.changed.connect(_refresh_side)
	_work.shared_order.connect(func(id: String) -> void: _on_order_shared(Readout.SCOPE_RESTAURANT, id))
	_fast_work.shift_reported.connect(_on_shift_reported)
	_fast_work.changed.connect(_refresh_side)
	_fast_work.shared_order.connect(func(id: String) -> void: _on_order_shared(Readout.SCOPE_FASTFOOD, id))
	_tea_work.shift_reported.connect(_on_shift_reported)
	_tea_work.changed.connect(_refresh_side)
	_tea_work.shared_order.connect(func(id: String) -> void: _on_order_shared(Readout.SCOPE_TEA_STALL, id))
	_cafe_work.shift_reported.connect(_on_shift_reported)
	_cafe_work.changed.connect(_refresh_side)
	_cafe_work.shared_order.connect(func(id: String) -> void: _on_order_shared(Readout.SCOPE_CAFE, id))

	Game.round_started.connect(_on_round_started)
	Game.intent_recorded.connect(_on_intent_recorded)
	Game.round_executed.connect(_on_round_executed)
	Game.shift_resolved.connect(_on_shift_resolved)
	Lobby.intent_rejected.connect(_on_intent_rejected)
	Lobby.purchase_amendment_rejected.connect(_on_purchase_amendment_rejected)
	Lobby.disconnected.connect(_leave_match)
	Lobby.roster_changed.connect(_on_roster_changed)
	Lobby.departed_changed.connect(_on_roster_changed)
	Lobby.player_report_resolved.connect(_on_player_report_resolved)
	Lobby.self_scan_registered.connect(_on_self_scan_registered)
	I18n.language_changed.connect(_on_language_changed)
	# Khi dựng lại giao diện giữa một lượt đã chốt (chẳng hạn vừa nối lại phòng),
	# lấy luôn các lệnh máy chủ đang giữ để NgonGo biết số tiền và đơn đã đặt.
	if Game.has_confirmed(_viewer.id):
		var recorded := Game.my_intent(_viewer.id)
		if recorded != null:
			_orders = recorded.orders.duplicate(true)

	_build_player_avatars()
	_bind_board_button()
	_build_bottom_row()
	_build_leave_confirm()
	_pin(_viewer.coord)
	_refresh()

	# Gắn sau cùng để không sót nút nào dựng ngay trong _ready(); nút dựng
	# thêm sau đó (hàng nút hành động của lượt...) vẫn được Sfx tự theo dõi.
	Sfx.attach_presses(self)

	_start_game_countdown()


func _start_game_countdown() -> void:
	if _countdown_overlay == null:
		Music.play_match()
		return

	# Tạm dừng đồng hồ suy nghĩ và giữ nguyên planning_left ở 60s
	Lobby.in_match = false
	Lobby.planning_left = Lobby.PLANNING_SECONDS

	_countdown_overlay.show()
	_countdown_overlay.modulate.a = 1.0
	_countdown_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_countdown_dim.color = Color(0.04, 0.04, 0.05, 0.82)
	_countdown_subtitle.text = tr("TRÒ CHƠI SẮP BẮT ĐẦU")
	_countdown_subtitle.show()

	# Đếm 3 -> 2 -> 1
	for count in [3, 2, 1]:
		_countdown_label.text = str(count)
		_countdown_label.add_theme_color_override("font_color", Color("#f0c773"))
		_countdown_label.pivot_offset = _countdown_label.size / 2.0
		_countdown_label.scale = Vector2(1.35, 1.35)
		var tween := create_tween()
		tween.tween_property(_countdown_label, "scale", Vector2(1.0, 1.0), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		Sfx.play_press()
		await get_tree().create_timer(1.0).timeout

	# BẮT ĐẦU!
	_countdown_label.text = tr("BẮT ĐẦU!")
	_countdown_label.add_theme_color_override("font_color", Color("#a6e3a1"))
	_countdown_subtitle.hide()
	_countdown_label.pivot_offset = _countdown_label.size / 2.0
	_countdown_label.scale = Vector2(1.45, 1.45)
	var tween_start := create_tween()
	tween_start.tween_property(_countdown_label, "scale", Vector2(1.0, 1.0), 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sfx.play_notify()
	await get_tree().create_timer(0.6).timeout

	# Mờ dần lớp phủ
	var fade_tween := create_tween()
	fade_tween.tween_property(_countdown_overlay, "modulate:a", 0.0, 0.4)
	await fade_tween.finished

	_countdown_overlay.hide()
	_countdown_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Mở lượt và phát nhạc
	Lobby.in_match = true
	Lobby.planning_left = Lobby.PLANNING_SECONDS
	Music.play_match()


func _exit_tree() -> void:
	Sfx.stop_clock()
	Game.round_started.disconnect(_on_round_started)
	Game.intent_recorded.disconnect(_on_intent_recorded)
	Game.round_executed.disconnect(_on_round_executed)
	Game.shift_resolved.disconnect(_on_shift_resolved)
	Lobby.intent_rejected.disconnect(_on_intent_rejected)
	Lobby.purchase_amendment_rejected.disconnect(_on_purchase_amendment_rejected)
	Lobby.disconnected.disconnect(_leave_match)
	Lobby.roster_changed.disconnect(_on_roster_changed)
	Lobby.departed_changed.disconnect(_on_roster_changed)
	I18n.language_changed.disconnect(_on_language_changed)


func _on_language_changed(_locale: String) -> void:
	# Control trong scene tự dịch thuộc tính tĩnh; toàn bộ phần dưới đây là nội
	# dung ghép từ trạng thái ván nên phải dựng lại trong cùng khung hình.
	_board_view.tooltip_text = "\n".join([
		tr("Bấm vào một ô đã đi qua để xem lại ảnh và lời dẫn của nơi đó."),
		tr("Bấm vào một ô chưa khám phá để mở hoặc đóng bộ chọn cờ ghi nhớ."),
		tr("Đi bộ mỗi lượt được nhiều nhất %d ô; muốn đi xa hơn thì gọi xe trong ViVu.")
			% _viewer.walk_limit(),
		tr("Giữ chuột trái từ ô mình đang đứng rồi kéo lần lượt qua các ô để vẽ đường đi."),
		tr("Hoặc bấm đúp vào ô liền kề để nối thêm từng ô một."),
		tr("Bấm đúp lại ô đã chọn để cắt bớt, bấm đúp ô mình đang đứng để bỏ hết."),
	])
	_work.refresh()
	_fast_work.refresh()
	_tea_work.refresh()
	_cafe_work.refresh()
	_refresh()


func _process(_delta: float) -> void:
	_refresh_phase()
	_refresh_clock()
	_update_countdown_sound()


func _update_countdown_sound() -> void:
	var active := Game.phase == Game.Phase.PLANNING and not Game.is_over() \
		and Lobby.planning_left > 0.0 and Lobby.planning_left <= COUNTDOWN_SECONDS
	if not active:
		Sfx.stop_clock()
		_countdown_round = -1
		return
	if _countdown_round != Game.round_number:
		_countdown_round = Game.round_number
		Sfx.play_clock(COUNTDOWN_SECONDS - Lobby.planning_left)
	Sfx.pause_clock(Lobby.paused)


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
	# Một cú bấm vào ô kín mở bộ chọn; bấm lại đúng ô ấy thì đóng mà không đổi
	# cờ. Bấm sang ô kín khác chuyển thẳng bộ chọn sang ô mới.
	if not _board_view.is_revealed(coord):
		_flag_picker_at = Vector2i(-1, -1) if _flag_picker_at == coord else coord
	else:
		_flag_picker_at = Vector2i(-1, -1)
	_pin(coord)
	_refresh_info()
	_rebuild_actions()
	# Pending event chỉ được tạo khi người chơi đã dừng tại ô phát sinh. Bấm lại
	# ô mình đang đứng sẽ mở khung sau khi họ đã chọn "Quyết định sau".
	var pending_tile: Variant = _viewer.pending_road_event.get("tile", null)
	var clicked_pending: bool = coord == _viewer.coord or (pending_tile is Vector2i \
		and coord == pending_tile)
	if clicked_pending and not _viewer.pending_road_event.is_empty() \
			and not Game.has_confirmed(_viewer.id) and not _event.is_open():
		_reopen_road_event()


## Bấm đúp ô kề ô cuối của đường đang chọn thì nối thêm; bấm đúp lại một ô đã
## chọn thì cắt bớt từ đó; bấm đúp ô mình đang đứng thì bỏ hết.
func _on_tile_activated(coord: Vector2i) -> void:
	_notice = ""
	_flag_picker_at = Vector2i(-1, -1)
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
	_notice = ""
	if coord == _viewer.coord:
		_set_path([])
		return

	var existing := _path.find(coord)
	if existing >= 0:
		_set_path(_path.slice(0, existing))
		return

	if _board_view.is_full():
		if _ride:
			if CosRecruitment.is_in_recruitment(_viewer):
				_notice = "Đang trong nhiệm vụ COS: bạn có thể gọi xe đi khắp bản đồ."
			else:
				_notice = "Chuyến xe %d ô đã hết %d $, thêm một ô nữa là quá số tiền bạn có." % [
					_path.size(), Game.ride_fare(_path.size(), _viewer)]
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
	var fare := Game.ride_fare(_path.size(), _viewer)
	_board_view.route_note = ("%d $" % fare if fare > 0 else tr("Miễn phí")) if _ride else ""
	_rebuild_actions()
	_refresh_info()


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
	var purchase_orders: Array[Dictionary] = []
	for line: Dictionary in lines:
		var goods := PhoneData.goods(line.get("id", ""))
		if goods.is_empty():
			continue
		var qty := maxi(int(line.get("qty", 1)), 1)
		purchase_orders.append({"kind": Game.ORDER_BUY,
			"id": line.get("id", ""), "qty": qty})
		total += int(goods["price"]) * qty
		count += qty
	if count == 0:
		return
	if Game.has_confirmed(_viewer.id):
		var wanted := _orders.duplicate(true)
		wanted.append_array(purchase_orders)
		var amended := Lobby.amend_confirmed_purchases(wanted)
		if not amended.get("ok", false):
			_notice = amended.get("reason", "")
			_refresh()
			return
		_orders = wanted
	else:
		for order: Dictionary in purchase_orders:
			if not _queue_order_entry(order):
				_refresh()
				return
	_phone.clear_cart()
	_notice = "Đã đặt %d món, hết %d $. Hàng về túi sau hai lượt nữa." % [count, total]
	_refresh()


## Bấm nút gọi cấp cứu trong điện thoại.
##
## Xe tới thì người chơi ở bệnh viện, mà dời chỗ là chuyện cả bàn cùng thấy nên
## nó phải chờ Giai đoạn Thực thi như mọi nước đi khác. Bấm xong là chốt luôn
## lượt: đã nằm chờ xe thì còn tính toán gì nữa.
func _on_emergency() -> void:
	if not HospitalEvent.needs_care(_viewer):
		_notice = HospitalEvent.say("sos_locked")
		_refresh()
		return
	if not _queue_order_entry({"kind": Game.ORDER_SOS, "id": ""}):
		return
	_phone.close()
	_path.clear()
	_board_view.show_path([])
	_open_result(HospitalEvent.say("sos_title"), HospitalEvent.say("sos"), true, "Chờ xe")
	_submit(_with_orders(TurnIntent.wait_turn()))


## Bấm nút "Kích hoạt nhiễm COS" trong khung kiểm thử — chỉ chủ phòng thấy được
## nút này. Chỉ XẾP LỆNH: có hiệu lực khi chốt lượt, như mọi việc khác bấm qua
## điện thoại, để mọi máy mô phỏng ra đúng cùng một kết quả.
func _on_cos_infect_requested() -> void:
	if Cos.infected(_viewer):
		_notice = "Máy này đã nhiễm COS rồi."
		_refresh()
		return
	if not _queue_order_entry({"kind": Game.ORDER_COS_INFECT, "id": ""}):
		return
	_notice = "[Kiểm thử] Đã xếp lệnh gieo COS — có hiệu lực khi chốt lượt này."
	_refresh()


func _on_cos_cleanse_requested() -> void:
	if not Cos.infected(_viewer):
		_notice = "Máy này đang sạch."
		_refresh()
		return
	if not _queue_order_entry({"kind": Game.ORDER_COS_CLEANSE, "id": ""}):
		return
	_notice = "[Kiểm thử] Đã xếp lệnh gỡ COS — có hiệu lực khi chốt lượt này."
	_refresh()


func _on_player_report_requested(target_id: String) -> void:
	Lobby.report_player(target_id)


func _on_self_scan_requested() -> void:
	Lobby.request_self_scan()


func _on_self_scan_registered(player_id: String, result: Dictionary) -> void:
	if player_id == _viewer.id:
		_phone.show_scan_registration(result)
	_refresh()


func _on_player_report_resolved(reporter_id: String, _target_id: String,
		result: Dictionary) -> void:
	# Mọi máy đều áp dụng loại người và điểm uy tín; chỉ máy của người gửi mới
	# chuyển điện thoại sang trang kết quả.
	if reporter_id == _viewer.id:
		_phone.show_report_result(result)
	_refresh()


## Màn hình tối dần rồi sáng trở lại, và người chơi tỉnh dậy ở bệnh viện.
func _play_blackout() -> void:
	var veil := ColorRect.new()
	veil.color = Color(0.0, 0.0, 0.0, 0.0)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(veil)
	var fade := create_tween()
	fade.tween_property(veil, "color:a", 1.0, BLACKOUT_SECONDS)
	fade.tween_interval(BLACKOUT_HOLD)
	# Màn hình còn đen thì dời bảng thông tin sang bệnh viện, để lúc sáng lại là
	# người chơi đã thấy mình nằm trong đó rồi.
	fade.tween_callback(func() -> void:
		_pin(_viewer.coord)
		_show_scenery(_viewer.coord, SCENERY_SNAP_SECONDS)
		_refresh()
	)
	fade.tween_property(veil, "color:a", 0.0, BLACKOUT_SECONDS)
	fade.tween_callback(veil.queue_free)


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
	# Mở đường dẫn không phải là trả lời thư, nên nó đi lối riêng và không đụng
	# tới trạng thái lá thư.
	if act == Inbox.ACT_LINK:
		if not _queue_order_entry({"kind": Game.ORDER_LINK, "id": letter_id}):
			return
		_notice = "Cuối lượt trang trong thư \"%s\" sẽ được mở." % letter.get("subject", "")
		_refresh()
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
		Game.MISSION_LOYALTY:
			_notice = "Cuối lượt bạn sẽ trao %d điểm Uy tín công dân để hoàn thành kiểm tra lòng trung thành." % CosRecruitment.loyalty_reputation_due(_viewer)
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


## Tán thành một bài trên BUBBLE. Cũng là một việc của lượt như phản đối.
func _on_liked(post_id: String) -> void:
	if not _queue_order_entry({"kind": Game.ORDER_LIKE, "id": post_id}):
		return
	_notice = "Cuối lượt bạn sẽ tán thành bài đó (+%d uy tín của người đăng)." \
		% Game.LIKE_WEIGHT
	_refresh()


## Bấm vào toạ độ trong một bài BUBBLE: máy đã tự gập lại, giờ ghim ô ấy trên
## bảng thông tin và cho nó nháy lên để người đọc nhìn ra chỗ đó nằm đâu.
func _on_show_place(at: Vector2i) -> void:
	_flag_picker_at = Vector2i(-1, -1)
	_pin(at)
	_board_view.flash(at)
	_refresh_info()
	_rebuild_actions()


func _on_cos_sabotage_publish_requested(at: Vector2i) -> void:
	_queue_cos_sabotage_publish(at)


func _queue_cos_sabotage_publish(at: Vector2i) -> bool:
	var order := {
		"kind": Game.ORDER_POST,
		"id": "",
		"post": Game.POST_LOG,
		"anon": true,
		"cos_action": TurnOrderKinds.COS_SABOTAGE_POST,
		"x": at.x,
		"y": at.y,
	}
	if not _queue_order_entry(order):
		return false
	_notice = "Cuối lượt bài phá hoại thông tin sẽ được đăng ẩn danh lên BUBBLE."
	_refresh()
	return true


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

## Số bài đã bấm đăng trong lượt này nhưng chưa tới Giai đoạn Thực thi.
func _posts_queued() -> int:
	return MatchDraftQueries.posts_queued(_orders)


## Lượt này còn đăng thêm được mấy bài nữa.
func _posts_left() -> int:
	return MatchDraftQueries.posts_left(_orders, Game.POST_LIMIT)


## Hết lượt đăng thì nói ngay lúc bấm, đừng để người chơi đọc xong bài, chọn
## xong công khai hay ẩn danh rồi mới bị chặn.
func _post_quota_spent() -> bool:
	if _posts_left() > 0:
		return false
	_notice = "Một lượt bạn chỉ đăng được %d bài lên BUBBLE." % Game.POST_LIMIT
	_refresh()
	return true


## Bấm chuột phải lên một ô đã đi qua: hỏi xem muốn kể về nơi đó dưới tên mình
## hay giấu tên. Chỉ hỏi, chưa đăng — bài chỉ lên mạng ở cuối lượt.
func _on_tile_reported(coord: Vector2i) -> void:
	if _is_locked() or _event.is_open():
		return
	var tile := Game.board.tile_at(coord)
	if tile == null:
		return
	if _post_quota_spent():
		return
	_post_coord = coord
	_event_page = PAGE_POST_TILE
	var where := Board.coord_label(coord)
	if not tile.is_empty_place():
		where += " · %s" % I18n.text(tile.display_name)
	_event.show_page({
		"title": "Đăng lên BUBBLE",
		# `body` là chuỗi đã ghép nên EventWindow không thể tra nguyên khối trong
		# TranslationServer. Dịch từng phần trước khi ghép để mô tả địa điểm dùng
		# đúng locale đang chọn.
		"body": "%s\n\n%s\n\n%s" % [where, I18n.text(tile.description), _post_note()],
		"typing": false,
		# Bài kể về một ô thì toạ độ luôn đi kèm, không có đường giấu.
		"choices": _post_choices(false),
	})


## Đăng lại một chuyện đã ghi trong nhật ký. Chuyện của mình nên còn được chọn
## có kèm chỗ xảy ra hay không.
func _on_post_log(entry: Dictionary) -> void:
	if _is_locked():
		_notice = _locked_reason()
		_refresh()
		return
	if _post_quota_spent():
		return
	_post_entry = entry
	_event_page = PAGE_POST_LOG
	var coord: Variant = entry.get("coord", null)
	var body: String = entry.get("text", "")
	if coord is Vector2i:
		var at: Vector2i = coord
		body += "\n\n[color=#e0b877]%s[/color]" % Board.coord_label(at)
	body += "\n\n%s" % _post_note()
	_event.show_page({
		"title": "Đăng lên BUBBLE",
		"body": body,
		"typing": false,
		"choices": _post_choices(coord is Vector2i),
	})


## Nhà truyền thông đăng bài thì không có gì để chọn.
##
## Cả bàn đã biết họ là ai — đó là cái giá của quyền lên tiếng — nên bài của họ
## không ẩn danh được, và tin của một người làm nghề đưa tin thì phải có chỗ để
## người đọc tới tận nơi mà đối chiếu. Còn lại đúng một câu hỏi: đăng hay không.
## `may_hide_place` là người đăng có được chọn giấu chỗ đi hay không. Bài kể về
## một Ô thì toạ độ luôn đi kèm, chẳng có gì để giấu; bài chép từ nhật ký mà có
## kèm chỗ thì mới có hai đường.
func _post_choices(may_hide_place: bool) -> Array:
	if NewsroomEvent.is_communicator(_viewer):
		return [
			{"id": PICK_POST_OPEN_WHERE if may_hide_place else PICK_POST_OPEN,
				"label": "Đăng tin"},
			{"id": SchoolEvent.PICK_CLOSE, "label": "Thôi"},
		]
	var choices: Array = []
	if may_hide_place:
		# Có vị trí để kèm thì không còn đường giấu nữa: chỉ hỏi công khai hay ẩn
		# danh, vị trí luôn đi theo bài.
		choices.append({"id": PICK_POST_OPEN_WHERE, "label": "Công khai · kèm vị trí"})
		choices.append({"id": PICK_POST_ANON_WHERE, "label": "Ẩn danh · kèm vị trí"})
	else:
		choices.append({"id": PICK_POST_OPEN, "label": "Công khai hiện vị trí"})
		choices.append({"id": PICK_POST_ANON, "label": "Ẩn danh hiện vị trí"})
	choices.append({"id": SchoolEvent.PICK_CLOSE, "label": "Thôi"})
	return choices


## Bấm chia sẻ một biên nhận Ngon Go bị giao sai: hỏi công khai hay ẩn danh, rồi
## đăng lên BUBBLE ở cuối lượt. Không có vị trí nào để chọn giấu — đây là một lời
## than phiền về QUÁN, không phải một chuyện xảy ra ở một ô cụ thể.
func _on_shared_wrong_order(receipt_id: String) -> void:
	if _is_locked():
		_notice = _locked_reason()
		_refresh()
		return
	if MatchDraftQueries.pending_receipt_shares(_orders).has(receipt_id):
		_notice = "Đơn giao sai này đã được xếp chia sẻ trong lượt."
		_refresh()
		return
	var receipt := _receipt_for_share(receipt_id)
	if receipt.is_empty():
		_notice = "Chỉ đơn giao sai món và chưa chia sẻ mới có thể đăng lên BUBBLE."
		_refresh()
		return
	_share_receipt_id = receipt_id
	_event_page = PAGE_POST_RECEIPT
	_event.show_page({
		"title": "Chia sẻ lên BUBBLE",
		"body": "Đăng lời than phiền về đơn hàng giao sai này lên BUBBLE, cả bàn đều đọc "
			+ "được. Bài lên vào cuối lượt.",
		"typing": false,
		"choices": [
			{"id": PICK_SHARE_OPEN, "label": "Công khai"},
			{"id": PICK_SHARE_ANON, "label": "Ẩn danh"},
			{"id": SchoolEvent.PICK_CLOSE, "label": "Từ bỏ"},
		],
	})
## Chốt lựa chọn trong cửa sổ hỏi chia sẻ một biên nhận giao sai.
func _submit_share(pick: String) -> void:
	var receipt_id := _share_receipt_id
	_share_receipt_id = ""
	_close_event()
	if receipt_id.is_empty():
		return
	if MatchDraftQueries.pending_receipt_shares(_orders).has(receipt_id):
		_notice = "Đơn giao sai này đã được xếp chia sẻ trong lượt."
		_refresh()
		return
	var receipt := _receipt_for_share(receipt_id)
	if receipt.is_empty():
		return
	var shop: String = receipt.get("shop", "quán")
	var from_fastfood := receipt_id.begins_with("fl")
	var ordered_name := FastfoodEvent.dish_name(receipt.get("ordered", "")) if from_fastfood \
		else RestaurantEvent.dish_name(receipt.get("ordered", ""))
	var sent_name := FastfoodEvent.dish_name(receipt.get("sent", "")) if from_fastfood \
		else RestaurantEvent.dish_name(receipt.get("sent", ""))
	var order := {
		"kind": Game.ORDER_POST,
		"id": "",
		"post": Game.POST_LOG,
		"anon": pick == PICK_SHARE_ANON,
		"where": false,
		"receipt_id": receipt_id,
		"text": "%s giao sai đơn hàng của tôi: đặt %s mà nhận được %s." % [
			shop, ordered_name, sent_name],
	}
	if not _queue_order_entry(order):
		return
	_notice = "Cuối lượt lời than phiền sẽ lên BUBBLE %s." % [
		"dưới tên Người ẩn danh" if pick == PICK_SHARE_ANON else "dưới tên bạn"]
	_refresh()


func _receipt_for_share(receipt_id: String) -> Dictionary:
	return SocialDraftController.receipt_for_share(receipt_id, _viewer)


## Người đứng quầy bấm chia sẻ thông tin một thẻ đơn đang nằm trên bàn của
## chính họ. Chỉ đơn có thông tin sai mới được đăng; người đứng quầy luôn ký tên
## công khai, còn danh tính khách không bao giờ được đưa vào nội dung.
func _on_order_shared(scope: String, order_id: String) -> void:
	if _is_locked():
		_notice = _locked_reason()
		_refresh()
		return
	if MatchDraftQueries.pending_staff_order_shares(_orders, scope).has(order_id):
		_notice = "Thông tin đơn này đã được xếp chia sẻ trong lượt."
		_refresh()
		return
	var staff_order: Dictionary = Game.staff_order_for(_viewer, scope, order_id)
	if staff_order.get("bubble_shared", false):
		_notice = "Thông tin đơn này đã được chia sẻ lên BUBBLE."
		_refresh()
		return
	var text := _order_share_text(scope, order_id)
	if text.is_empty():
		_notice = "Chỉ thẻ đơn có thông tin bị sai mới có thể đăng lên BUBBLE."
		_refresh()
		return
	_share_order_text = text
	_share_order_scope = scope
	_share_order_id = order_id
	_event_page = PAGE_POST_ORDER
	_event.show_page({
		"title": "Chia sẻ lên BUBBLE",
		"body": ("%s\n\nBài sẽ đăng công khai dưới tên bạn; danh tính khách hàng luôn "
			+ "được ẩn. Bài lên vào cuối lượt.") % text,
		"typing": false,
		"choices": [
			{"id": PICK_SHARE_OPEN, "label": "Công khai"},
			{"id": SchoolEvent.PICK_CLOSE, "label": "Từ bỏ"},
		],
	})


## Câu kể lại một thẻ đơn đang nằm trên quầy, theo đúng những gì người đứng
## quầy ĐỌC ĐƯỢC — nếu COS đã nướng lệch giá hay tên món vào đơn thì câu này
## kể đúng cái lệch ấy, không phải sự thật đằng sau nó.
func _order_share_text(scope: String, order_id: String) -> String:
	return SocialDraftController.order_share_text(scope, order_id, _viewer)


## Chốt lựa chọn trong cửa sổ hỏi chia sẻ một thẻ đơn.
func _submit_order_share(_pick: String) -> void:
	var text := _share_order_text
	var scope := _share_order_scope
	var order_id := _share_order_id
	_share_order_text = ""
	_share_order_scope = ""
	_share_order_id = ""
	_close_event()
	if text.is_empty() or order_id.is_empty():
		return
	if MatchDraftQueries.pending_staff_order_shares(_orders, scope).has(order_id):
		_notice = "Thông tin đơn này đã được xếp chia sẻ trong lượt."
		_refresh()
		return
	var staff_order: Dictionary = Game.staff_order_for(_viewer, scope, order_id)
	if staff_order.get("bubble_shared", false):
		_notice = "Thông tin đơn này đã được chia sẻ lên BUBBLE."
		_refresh()
		return
	var order := {
		"kind": Game.ORDER_POST,
		"id": "",
		"post": Game.POST_LOG,
		"anon": false,
		"where": false,
		"text": text,
		"staff_order_scope": scope,
		"staff_order_id": order_id,
	}
	if not _queue_order_entry(order):
		return
	_notice = "Cuối lượt bài sẽ lên BUBBLE công khai dưới tên bạn; khách hàng vẫn ẩn danh."
	_refresh()


## Bấm chia sẻ một việc trên bảng nhiệm vụ: hỏi công khai hay ẩn danh, rồi đăng
## lên BUBBLE ở cuối lượt — cùng khuôn với chia sẻ thẻ đơn.
func _on_mission_shared(mission_id: String) -> void:
	if _is_locked():
		_notice = _locked_reason()
		_refresh()
		return
	if _post_quota_spent():
		return
	var mission := Missions.find(_viewer, mission_id)
	if mission == null:
		return
	if mission.bubble_shared or MatchDraftQueries.pending_mission_shares(_orders).has(mission_id):
		_notice = "Nhiệm vụ này đã được chia sẻ lên BUBBLE."
		_refresh()
		return
	_share_mission_id = mission_id
	_share_mission_text = Missions.share_text(mission, Game.round_number)
	_event_page = PAGE_POST_MISSION
	_event.show_page({
		"title": "Chia sẻ lên BUBBLE",
		"body": "%s\n\nĐăng lên BUBBLE, cả bàn đều đọc được. Bài lên vào cuối lượt."
			% _share_mission_text,
		"typing": false,
		"choices": [
			{"id": PICK_SHARE_OPEN, "label": "Công khai"},
			{"id": PICK_SHARE_ANON, "label": "Ẩn danh"},
			{"id": SchoolEvent.PICK_CLOSE, "label": "Thôi"},
		],
	})
	# MissionBoard được dựng bằng mã sau EventWindow nên mặc định nằm trên và che
	# mất câu hỏi này. Chỉ đưa khung xác nhận lên trước; bảng vẫn mở nguyên trang
	# nhiệm vụ ở phía sau để bấm "Thôi" là quay lại đúng chỗ đang đọc.
	_event.move_to_front()


## Chốt lựa chọn trong cửa sổ hỏi chia sẻ một việc trên bảng nhiệm vụ.
func _submit_mission_share(pick: String) -> void:
	var text := _share_mission_text
	var mission_id := _share_mission_id
	_share_mission_text = ""
	_share_mission_id = ""
	_close_event()
	if text.is_empty() or mission_id.is_empty():
		return
	var mission := Missions.find(_viewer, mission_id)
	if mission == null or mission.bubble_shared \
			or MatchDraftQueries.pending_mission_shares(_orders).has(mission_id):
		_notice = "Nhiệm vụ này đã được chia sẻ lên BUBBLE."
		_refresh()
		return
	var order := {
		"kind": Game.ORDER_POST,
		"id": "",
		"post": Game.POST_LOG,
		"anon": pick == PICK_SHARE_ANON,
		"where": false,
		"text": text,
		"mission_id": mission_id,
	}
	if not _queue_order_entry(order):
		return
	_notice = "Cuối lượt bài sẽ lên BUBBLE %s." % [
		"dưới tên Người ẩn danh" if pick == PICK_SHARE_ANON else "dưới tên bạn"]
	_refresh()


## Lời dặn dưới bài, khác nhau giữa người thường và nhà truyền thông. Cuối lời
## dặn luôn là số bài lượt này còn đăng được, để người chơi cân nhắc trước khi
## tiêu mất lượt đăng cuối cùng vào một chuyện vặt.
func _post_note() -> String:
	var quota := tr("Lượt này bạn còn %d bài (mỗi lượt tối đa %d).") % [
		_posts_left(), Game.POST_LIMIT]
	if NewsroomEvent.is_communicator(_viewer):
		return tr("Bạn là nhà truyền thông: tin lên mạng dưới tên bạn và kèm chỗ đã ghi, không đăng ẩn danh được. Bài lên vào cuối lượt. ") + quota
	return tr("Bài lên mạng vào cuối lượt, cả bàn đều đọc được. Đăng công khai thì kèm tên bạn, đăng ẩn danh thì không ai biết ai viết. ") + quota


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
		order["history_id"] = _post_entry.get("id", "")
		var coord: Variant = _post_entry.get("coord", null)
		if with_place and coord is Vector2i:
			order["x"] = (coord as Vector2i).x
			order["y"] = (coord as Vector2i).y

	_close_event()
	if not _queue_order_entry(order):
		return
	_notice = "Cuối lượt bài sẽ lên BUBBLE %s. Lượt này còn %d bài." % [
		"dưới tên Người ẩn danh" if anonymous else "dưới tên bạn", _posts_left()]
	_refresh()


## Những dòng nhật ký đã bấm đăng trong lượt này nhưng chưa tới Giai đoạn Thực
## thi: mã dòng -> true. Nhật ký đọc để khoá nút đăng của đúng dòng đó ngay,
## không chờ tới lượt sau mới thấy khoá.
func _pending_history_posts() -> Dictionary:
	return MatchDraftQueries.pending_history_posts(_orders)


## Tiền của những món đã đặt trong lượt này.
func _goods_cost() -> int:
	return MatchDraftQueries.goods_cost(_orders, _viewer)


## Tiền đã hứa cho lượt này: đơn hàng đã đặt cộng với chuyến xe đang vẽ dở.
func _pending_cost() -> int:
	return _goods_cost() + (Game.ride_fare(_path.size(), _viewer) if _ride else 0)


## Những đơn đã bấm đặt trong lượt này. Ứng dụng đồ ăn hiện chúng ở mục Đơn đã
## đặt ngay khi bấm, chứ không bắt người chơi chờ hết lượt mới thấy đơn của mình.
func _placed_lines() -> Array:
	return MatchDraftQueries.placed_lines(_orders)


## Những việc trên BUBBLE và trong hộp thư đã bấm trong lượt này nhưng chưa tới
## Giai đoạn Thực thi: mã thư hoặc mã bài -> việc đã chọn.
func _pending_mail() -> Dictionary:
	return MatchDraftQueries.pending_mail(_orders, _viewer)


## Những việc trên bảng nhiệm vụ đã trả lời trong lượt này nhưng chưa tới Giai
## đoạn Thực thi: mã nhiệm vụ -> cách trả lời.
##
## Việc do một lá thư nhờ tới chỉ trả lời được qua hộp thư (ORDER_MAIL), không
## qua bảng (ORDER_MISSION) — nên câu trả lời cho nhóm việc này phải quy đổi
## ngược từ thư đã bấm trong lượt, để bảng biết mà hiện ngay "chờ hết lượt"
## thay vì để nguyên nút Nhận/Bỏ qua như chưa ai đụng tới.
func _pending_missions() -> Dictionary:
	return MatchDraftQueries.pending_missions(_orders, _viewer)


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
	if CosRecruitment.is_in_recruitment(_viewer):
		_board_view.max_steps = 999
	else:
		_board_view.max_steps = floori(float(maxi(_viewer.money - _goods_cost(), 0)) / float(Game.RIDE_FARE_PER_TILE))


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
	return BuildingDialogController.at_school(_viewer)


## Người chơi có đang đứng trên ô tòa soạn không.
func _at_newsroom() -> bool:
	return BuildingDialogController.at_newsroom(_viewer)


## Người chơi có đang đứng trên ô trung tâm thể thao không.
func _at_sports() -> bool:
	return BuildingDialogController.at_sports(_viewer)


func _sports_rng() -> RandomNumberGenerator:
	return Game.event_rng(Game.SPORTS_PURPOSE, _viewer.id)


## Người chơi có đang đứng trên ô quán ăn không.
func _at_restaurant() -> bool:
	return BuildingDialogController.at_restaurant(_viewer)


func _restaurant_rng() -> RandomNumberGenerator:
	return Game.event_rng(Game.RESTAURANT_PURPOSE, _viewer.id)


## Người chơi có đang đứng trên ô nhà hàng thức ăn nhanh không.
func _at_fastfood() -> bool:
	return BuildingDialogController.at_fastfood(_viewer)


func _fastfood_rng() -> RandomNumberGenerator:
	return Game.event_rng(Game.FASTFOOD_PURPOSE, _viewer.id)


## Người chơi có đang đứng trên ô quán nước vỉa hè không.
func _at_tea_stall() -> bool:
	return BuildingDialogController.at_tea_stall(_viewer)


func _tea_stall_rng() -> RandomNumberGenerator:
	return Game.event_rng(Game.TEA_STALL_PURPOSE, _viewer.id)


## Người chơi có đang đứng trên ô quán cà phê không.
func _at_cafe() -> bool:
	return BuildingDialogController.at_cafe(_viewer)


func _cafe_rng() -> RandomNumberGenerator:
	return Game.event_rng(Game.CAFE_PURPOSE, _viewer.id)


## Người chơi có đang đứng trên ô bệnh viện không.
func _at_hospital() -> bool:
	return BuildingDialogController.at_hospital(_viewer)


func _hospital_rng() -> RandomNumberGenerator:
	return Game.event_rng(Game.HOSPITAL_PURPOSE, _viewer.id)


## Người chơi có đang đứng trên ô nhà trọ không.
func _at_rent_house() -> bool:
	return BuildingDialogController.at_rent_house(_viewer)


func _rent_rng() -> RandomNumberGenerator:
	return Game.event_rng(Game.RENT_PURPOSE, _viewer.id)


## Lượt này có lời mời nào của công trình dưới chân để hiện ra hàng nút không.
func _building_offer() -> bool:
	return BuildingDialogController.building_offer(_viewer, _pinned, _event_dismissed)


## Lời dẫn của công trình dưới chân, hiện ở cuối bảng thông tin.
func _building_intro() -> String:
	return BuildingDialogController.building_intro(_viewer)


func _open_event(page_id: String) -> void:
	_event_page = page_id
	var rngs := {
		"newsroom": _newsroom_rng,
		"sports": _sports_rng,
		"restaurant": _restaurant_rng,
		"fastfood": _fastfood_rng,
		"tea_stall": _tea_stall_rng,
		"cafe": _cafe_rng,
		"hospital": _hospital_rng,
		"rent": _rent_rng,
		"school": _school_rng,
	}
	BuildingDialogController.open_building_event(page_id, _viewer, _event, _rent_turns, rngs)


func _close_event() -> void:
	_event_page = ""
	_event.close()


## Lựa chọn trong cửa sổ sự kiện. Lựa chọn nào kết thúc lượt thì gửi đi thành
## quyết định của lượt; lựa chọn chỉ để xem tiếp thì đổi trang tại chỗ.
func _on_event_choice(pick: String) -> void:
	if _event_page == "road_event":
		if pick == PICK_ROAD_LATER:
			_close_event()
			_refresh()
			return
		# Sơ cứu nhanh là quyết định cuối cùng của thẻ: bấm một lần sẽ chốt luôn
		# hành động và kết thúc lượt, không đi qua luồng chọn/Xác nhận riêng.
		if Game.road_events.is_quick_first_aid_action(pick):
			_submit_event(TurnIntent.interact(Game.road_events.encode_action(pick)))
			return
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
			_event.show_page(_road_event_page())
		return
	# Cửa sổ hỏi đăng bài dùng chung khung với sự kiện, nhưng lựa chọn của nó
	# không dính gì tới trường học nên tách ra xử lý trước.
	if _event_page == PAGE_POST_TILE or _event_page == PAGE_POST_LOG:
		if pick == SchoolEvent.PICK_CLOSE:
			_close_event()
		else:
			_submit_post(pick)
		return
	if _event_page == PAGE_POST_RECEIPT:
		if pick == SchoolEvent.PICK_CLOSE:
			_close_event()
		else:
			_submit_share(pick)
		return
	if _event_page == PAGE_POST_ORDER:
		if pick == SchoolEvent.PICK_CLOSE:
			_close_event()
		else:
			_submit_order_share(pick)
		return
	if _event_page == PAGE_POST_MISSION:
		if pick == SchoolEvent.PICK_CLOSE:
			_close_event()
		else:
			_submit_mission_share(pick)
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
	if _event_page.begins_with("fast_"):
		_on_fastfood_choice(pick)
		return
	if _event_page.begins_with("tea_"):
		_on_tea_stall_choice(pick)
		return
	if _event_page.begins_with("cafe_"):
		_on_cafe_choice(pick)
		return
	if _event_page.begins_with("hosp_"):
		_on_hospital_choice(pick)
		return
	if _event_page.begins_with("rent_"):
		_on_rent_house_choice(pick)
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
				NewsroomEvent.PICK_QUIT:
					_open_event(NewsroomEvent.PAGE_QUIT_CONFIRM)
				_:
					_submit_event(TurnIntent.interact(NewsroomEvent.ACT_LEAVE))

		NewsroomEvent.PAGE_APPLY_CONFIRM:
			if pick == NewsroomEvent.PICK_YES:
				_submit_event(TurnIntent.interact(NewsroomEvent.ACT_APPLY))
			else:
				# Huỷ bỏ thì quay lại đúng tình huống vừa đọc.
				_open_event(NewsroomEvent.PAGE_SITUATION)

		NewsroomEvent.PAGE_QUIT_CONFIRM:
			if pick == NewsroomEvent.PICK_YES:
				_submit_event(TurnIntent.interact(NewsroomEvent.ACT_QUIT))
			else:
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


## Lựa chọn trong cửa sổ sự kiện của bệnh viện.
##
## Người đang khoẻ thì chỉ có lối rời đi; người đang mang bệnh thì có thêm lối
## nhập viện. Đang nằm viện rồi thì cửa sổ của lượt là một ngày nằm viện, đọc
## xong là hết lượt.
func _on_hospital_choice(pick: String) -> void:
	match _event_page:
		HospitalEvent.PAGE_INTRO:
			if pick == HospitalEvent.PICK_ENTER:
				_open_event(HospitalEvent.PAGE_SITUATION)
			else:
				_close_event()
				_event_dismissed = true
				_rebuild_actions()

		HospitalEvent.PAGE_SITUATION:
			if pick == HospitalEvent.PICK_TREAT:
				_open_event(HospitalEvent.PAGE_TREAT_CONFIRM)
			else:
				_submit_event(TurnIntent.interact(HospitalEvent.ACT_LEAVE))

		HospitalEvent.PAGE_TREAT_CONFIRM:
			if pick == HospitalEvent.PICK_YES:
				_submit_event(TurnIntent.interact(HospitalEvent.ACT_TREAT))
			else:
				_submit_event(TurnIntent.interact(HospitalEvent.ACT_LEAVE))

		HospitalEvent.PAGE_DAY:
			# Một ngày nằm viện chiếm trọn lượt, đọc xong là hết lượt.
			_submit_event(TurnIntent.wait_turn())

		_:
			_close_event()


## Lựa chọn trong cửa sổ sự kiện của cửa hàng thức ăn nhanh. Cùng khuôn với ô
## Quán ăn: vào làm rồi thì mọi thứ diễn ra trên màn hình làm việc, ở đây chỉ còn
## Lựa chọn trong cửa sổ của ô quán nước vỉa hè: lời dẫn, tình huống của lượt,
## rồi bảng tuyển dụng. Không có lời mời ở lại — hợp đồng ở đây đúng mười lượt.
func _on_tea_stall_choice(pick: String) -> void:
	match _event_page:
		TeaStallEvent.PAGE_INTRO:
			if pick == TeaStallEvent.PICK_ENTER:
				_open_event(TeaStallEvent.PAGE_SITUATION)
			else:
				_close_event()
				_event_dismissed = true
				_rebuild_actions()

		TeaStallEvent.PAGE_SITUATION:
			if pick == TeaStallEvent.PICK_JOB:
				_open_event(TeaStallEvent.PAGE_JOB)
			else:
				_submit_event(TurnIntent.interact(TeaStallEvent.ACT_LEAVE))

		TeaStallEvent.PAGE_JOB:
			if pick == TeaStallEvent.PICK_APPLY:
				_open_event(TeaStallEvent.PAGE_APPLY_CONFIRM)
			else:
				_submit_event(TurnIntent.interact(TeaStallEvent.ACT_LEAVE))

		TeaStallEvent.PAGE_APPLY_CONFIRM:
			if pick == TeaStallEvent.PICK_YES:
				_submit_event(TurnIntent.interact(TeaStallEvent.ACT_APPLY))
			else:
				_open_event(TeaStallEvent.PAGE_JOB)

		TeaStallEvent.PAGE_EXTEND:
			_close_event()
			Lobby.send_extend(pick == TeaStallEvent.PICK_YES)


## Lựa chọn trong cửa sổ của ô quán cà phê.
func _on_cafe_choice(pick: String) -> void:
	match _event_page:
		CafeEvent.PAGE_INTRO:
			if pick == CafeEvent.PICK_ENTER:
				_open_event(CafeEvent.PAGE_SITUATION)
			else:
				_close_event()
				_event_dismissed = true
				_rebuild_actions()

		CafeEvent.PAGE_SITUATION:
			if pick == CafeEvent.PICK_JOB:
				_open_event(CafeEvent.PAGE_JOB)
			else:
				_submit_event(TurnIntent.interact(CafeEvent.ACT_LEAVE))

		CafeEvent.PAGE_JOB:
			if pick == CafeEvent.PICK_APPLY:
				_open_event(CafeEvent.PAGE_APPLY_CONFIRM)
			else:
				_submit_event(TurnIntent.interact(CafeEvent.ACT_LEAVE))

		CafeEvent.PAGE_APPLY_CONFIRM:
			if pick == CafeEvent.PICK_YES:
				_submit_event(TurnIntent.interact(CafeEvent.ACT_APPLY))
			else:
				_open_event(CafeEvent.PAGE_JOB)

		CafeEvent.PAGE_EXTEND:
			_close_event()
			Lobby.send_extend(pick == CafeEvent.PICK_YES)


## phần trước cửa và lời mời ở lại sau ca thứ tám.
func _on_fastfood_choice(pick: String) -> void:
	match _event_page:
		FastfoodEvent.PAGE_INTRO:
			if pick == FastfoodEvent.PICK_ENTER:
				_open_event(FastfoodEvent.PAGE_SITUATION)
			else:
				_close_event()
				_event_dismissed = true
				_rebuild_actions()

		FastfoodEvent.PAGE_SITUATION:
			if pick == FastfoodEvent.PICK_JOB:
				_open_event(FastfoodEvent.PAGE_JOB)
			else:
				_submit_event(TurnIntent.interact(FastfoodEvent.ACT_LEAVE))

		FastfoodEvent.PAGE_JOB:
			if pick == FastfoodEvent.PICK_APPLY:
				_open_event(FastfoodEvent.PAGE_APPLY_CONFIRM)
			else:
				_submit_event(TurnIntent.interact(FastfoodEvent.ACT_LEAVE))

		FastfoodEvent.PAGE_APPLY_CONFIRM:
			if pick == FastfoodEvent.PICK_YES:
				_submit_event(TurnIntent.interact(FastfoodEvent.ACT_APPLY))
			else:
				_open_event(FastfoodEvent.PAGE_JOB)

		FastfoodEvent.PAGE_EXTEND:
			_close_event()
			Lobby.send_extend(pick == FastfoodEvent.PICK_YES)

		_:
			_close_event()


# --- Ca làm ở quán ăn -------------------------------------------------------

## Mở màn hình làm việc của quán ăn. Nó chiếm hẳn chỗ của bàn ô: người đang trong
## hợp đồng với quán thì cả lượt của họ diễn ra trong bếp, không có nước đi nào
## trên bản đồ để mà nhìn.
func _open_work() -> void:
	if not Game.shift_pending(_viewer.id):
		return
	_close_event()
	_phone.close()
	# `begin()` chỉ chạy một lần cho mỗi vòng: đây là chỗ ca của lượt được nạp
	# lại, còn "Tạm rời bếp" chỉ ẩn màn hình, không kết ca — mở lại giữa lượt
	# phải thấy đúng cái mình vừa làm dở, không phải một ca trắng tinh.
	if CafeEvent.is_staff(_viewer):
		_cafe_work.pending_shared = MatchDraftQueries.pending_staff_order_shares(_orders, Readout.SCOPE_CAFE)
		if _cafe_work_shift_round != Game.round_number:
			_cafe_work.begin(_viewer, Game.cafe_order_queue(_viewer.id))
			_cafe_work_shift_round = Game.round_number
		else:
			_cafe_work.refresh()
		_cafe_work.visible = true
	elif TeaStallEvent.is_staff(_viewer):
		_tea_work.pending_shared = MatchDraftQueries.pending_staff_order_shares(_orders, Readout.SCOPE_TEA_STALL)
		if _tea_work_shift_round != Game.round_number:
			_tea_work.begin(_viewer, Game.tea_stall_order_queue(_viewer.id))
			_tea_work_shift_round = Game.round_number
		else:
			_tea_work.refresh()
		_tea_work.visible = true
	elif FastfoodEvent.is_staff(_viewer):
		_fast_work.pending_shared = MatchDraftQueries.pending_staff_order_shares(_orders, Readout.SCOPE_FASTFOOD)
		if _fast_work_shift_round != Game.round_number:
			_fast_work.begin(_viewer, Game.fastfood_order_queue(_viewer.id))
			_fast_work_shift_round = Game.round_number
		else:
			_fast_work.refresh()
		_fast_work.visible = true
	else:
		_work.pending_shared = MatchDraftQueries.pending_staff_order_shares(_orders, Readout.SCOPE_RESTAURANT)
		if _work_shift_round != Game.round_number:
			_work.begin(_viewer, Game.restaurant_order_queue(_viewer.id),
				Game.restaurant_menu_task(_viewer.id))
			_work_shift_round = Game.round_number
		else:
			_work.refresh()
		_work.visible = true
	_board_view.visible = false
	# Ba biểu tượng ở góc dưới bên trái đè đúng lên kệ kho nguyên liệu, nên chúng
	# lui đi; đường vào túi, nhật ký và điện thoại chuyển sang cột bên phải.
	_pocket.set_bar_visible(false)
	_refresh()


## Màn hình làm việc có đang chiếm chỗ bàn ô không.
func _work_open() -> bool:
	return _work.visible or _fast_work.visible or _tea_work.visible or _cafe_work.visible


## Đóng màn hình làm việc, trả chỗ lại cho bàn ô.
func _close_work() -> void:
	_work.visible = false
	_fast_work.visible = false
	_tea_work.visible = false
	_cafe_work.visible = false
	_board_view.visible = true
	_pocket.set_bar_visible(true)
	_refresh()


## Ca đã khép lại ở phía người chơi: gửi bản báo cáo cho cả bàn rồi chốt lượt.
##
## Chốt lượt ở đây chỉ có nghĩa khi còn đang suy nghĩ. Nếu ca kéo dài sang Giai
func _shift_action_id() -> String:
	if CafeEvent.is_staff(_viewer):
		return CafeEvent.ACT_SHIFT
	if TeaStallEvent.is_staff(_viewer):
		return TeaStallEvent.ACT_SHIFT
	if FastfoodEvent.is_staff(_viewer):
		return FastfoodEvent.ACT_SHIFT
	return RestaurantEvent.ACT_SHIFT


## Ca đã khép lại ở phía người chơi: gửi bản báo cáo cho cả bàn rồi chốt lượt.
##
## Chốt lượt ở đây chỉ có nghĩa khi còn đang suy nghĩ. Nếu ca kéo dài sang Giai
## đoạn Thực thi thì lượt đã chốt từ trước rồi, và bản báo cáo được đem chấm ngay
## lúc nó về tới — đó chính là chỗ nghề này thoát khỏi cái đồng hồ chung.
func _on_shift_reported(report: Dictionary) -> void:
	Lobby.send_shift(report)
	if Game.phase == Game.Phase.PLANNING and not Game.has_confirmed(_viewer.id):
		_submit(_with_orders(TurnIntent.interact(_shift_action_id())))


func _finish_current_work_shift() -> void:
	if FastfoodEvent.is_staff(_viewer):
		if not _fast_work.reported:
			_fast_work.finish()
		else:
			_submit(_with_orders(TurnIntent.interact(FastfoodEvent.ACT_SHIFT)))
	elif TeaStallEvent.is_staff(_viewer):
		if not _tea_work.reported:
			_tea_work.finish()
		else:
			_submit(_with_orders(TurnIntent.interact(TeaStallEvent.ACT_SHIFT)))
	elif CafeEvent.is_staff(_viewer):
		if not _cafe_work.reported:
			_cafe_work.finish()
		else:
			_submit(_with_orders(TurnIntent.interact(CafeEvent.ACT_SHIFT)))
	elif RestaurantEvent.is_staff(_viewer):
		if not _work.reported:
			_work.finish()
		else:
			_submit(_with_orders(TurnIntent.interact(RestaurantEvent.ACT_SHIFT)))
	else:
		_submit(_with_orders(TurnIntent.wait_turn()))


## Một ca vừa được chấm xong trên mọi máy. Chỉ ca của chính mình mới cần đọc kết
## quả.
##
## Ca làm bình thường giữ nguyên màn hình làm việc để người chơi xem lại đơn đã làm,
## không tự động đóng lại. Chỉ khi hết hợp đồng hoặc bị đuổi mới mở cửa sổ kết quả.
func _on_shift_resolved(player_id: String, result: Dictionary) -> void:
	if player_id != _viewer.id:
		_refresh()
		return
	var at_fastfood: bool = result.get("job", "") == FastfoodEvent.JOB
	var at_tea: bool = result.get("job", "") == TeaStallEvent.JOB
	var at_cafe: bool = result.get("job", "") == CafeEvent.JOB
	if result.get("offer", false):
		_close_work()
		if at_cafe:
			_open_event(CafeEvent.PAGE_EXTEND)
		elif at_tea:
			_open_event(TeaStallEvent.PAGE_EXTEND)
		else:
			_open_event(FastfoodEvent.PAGE_EXTEND if at_fastfood
				else RestaurantEvent.PAGE_EXTEND)
		return
	var told: String = result.get("text", "")
	if told.is_empty():
		_refresh()
		return
	if result.get("done", false) or result.get("fired", false):
		_close_work()
		_open_result(result.get("title", "Sau ca làm"), told, false)
		return
	var top := RestaurantEvent.career_max()
	if at_cafe:
		top = CafeEvent.career_max()
	elif at_tea:
		top = TeaStallEvent.career_max()
	elif at_fastfood:
		top = FastfoodEvent.career_max()
	_add_notice(_shift_notice_text(result, top))
	_refresh()


## Câu thông báo thụ động cho một ca làm bình thường: làm tốt hay dở, cộng hay
## trừ bao nhiêu điểm uy tín nghề, và mức uy tín hiện tại.
func _shift_notice_text(result: Dictionary, career_top: int) -> String:
	var delta := int(result.get("career_delta", 0))
	var verdict := "Ca làm tốt" if delta > 0 else ("Ca làm chưa tốt" if delta < 0
		else "Ca làm bình thường")
	var sign := "+%d" % delta if delta > 0 else str(delta)
	return "%s: uy tín nghề %s (nay %d/%d)." % [
		verdict, sign, int(result.get("career", _viewer.career)), career_top]


## Chốt lượt bằng một lựa chọn trong cửa sổ sự kiện: bỏ luôn đường đi đang vẽ
## dở, vì lượt này người chơi ở lại đây chứ không đi đâu nữa.
func _submit_event(intent: TurnIntent) -> void:
	_close_event()
	_path.clear()
	_board_view.show_path([])
	_submit(_with_orders(intent))


## Chọn một hành động cho biến cố đang chờ, nhưng CHƯA chốt lượt: chỉ ghi làm
## bản nháp rồi đóng cửa sổ, quay lại bản đồ. Bong bóng cạnh quân cờ chuyển từ
## dấu chấm than sang dấu ba chấm; bấm lại ô đang đứng để mở cửa sổ và đổi ý,
## cho tới khi người chơi bấm "Xác nhận" hoặc hết giờ suy nghĩ.
func _draft_road_event(action_id: String) -> void:
	var intent := _road_event_intent(action_id)
	var legality: Dictionary = Game.check_legality(_viewer.id, intent)
	if not legality.get("ok", false):
		_road_event_choice = ""
		_road_event_choice_confirmed = false
		_road_action_pending = ""
		Lobby.clear_draft()
		_notice = str(legality.get("reason", tr("Hành động không hợp lệ.")))
		_reopen_road_event()
		_refresh()
		return
	_road_event_choice = action_id
	_road_event_choice_confirmed = false
	_road_action_pending = ""
	_close_event()
	Lobby.set_draft(intent)
	_refresh()


## Dựng quyết định biến cố. Riêng lựa chọn Gọi cấp cứu gắn đúng cùng ORDER_SOS
## mà app Cấp cứu trong điện thoại sử dụng, nên kiểm tra và thực thi phía Game
## không có một lối dịch chuyển đặc biệt thứ hai.
func _road_event_intent(action_id: String) -> TurnIntent:
	var intent := _with_orders(TurnIntent.interact(Game.road_events.encode_action(action_id)))
	if Game.road_events.action_calls_sos(_viewer, action_id):
		var already_queued := false
		for entry: Dictionary in intent.orders:
			if entry.get("kind", "") == Game.ORDER_SOS:
				already_queued = true
				break
		if not already_queued:
			intent.orders.append({"kind": Game.ORDER_SOS, "id": ""})
	return intent


func _confirm_road_event_choice() -> void:
	if _road_event_choice.is_empty():
		return
	var intent := _road_event_intent(_road_event_choice)
	var legality: Dictionary = Game.check_legality(_viewer.id, intent)
	if not legality.get("ok", false):
		_on_intent_rejected(str(legality.get("reason", tr("Hành động không hợp lệ."))))
		return
	_road_event_choice_confirmed = true
	Lobby.set_draft(intent)
	_rebuild_actions()


func _finish_road_event_turn() -> void:
	if _road_event_choice.is_empty() or not _road_event_choice_confirmed:
		return
	_submit(_road_event_intent(_road_event_choice))


## Mở lại đúng cửa sổ của biến cố đang chờ, dù người chơi đã chọn một lần rồi
## hay chưa chọn gì cả.
func _reopen_road_event() -> void:
	_event_page = "road_event"
	_event.show_page(_road_event_page())


## Trang trình bày thêm một lựa chọn thuần UI. "Quyết định sau" không phải action
## gameplay: nó chỉ đóng khung, không xóa pending event và không chốt lượt.
func _road_event_page() -> Dictionary:
	return RoadEventPresenter.with_decide_later(
		Game.road_events.pending_page(_viewer), PICK_ROAD_LATER)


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

		NewsroomEvent.ACT_QUIT:
			# Trả thẻ tác nghiệp là mất hẳn một cái nghề và một kĩ năng, nên nó đáng
			# một cửa sổ chứ không phải một dòng nhắc ở bảng thông tin. Bị tòa soạn
			# từ chối — chưa hết kì cam kết — thì chỉ là một câu nhắc.
			if result.get("success", true):
				_open_result(result.get("title", "Đã thôi việc"), result.get("text", ""), true)
			else:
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


## Lựa chọn trong cửa sổ sự kiện của nhà trọ.
##
## Bốn trang nối nhau: lời dẫn ngoài sân, tình huống của lượt, bảng giá với từng
## gói lượt thuê, rồi bảng xác nhận. Người đang còn hợp đồng thì tình huống mở
## thẳng đường về phòng, không đi qua bảng giá lần nào nữa.
##
## Trang trong phòng thì khác hẳn: nó KHÔNG kết thúc lượt. Trú trong nhà trọ
## không phải một việc giữ chân người chơi — đọc xong đóng lại, rồi vẫn còn
## nguyên quyền vẽ đường đi ra khỏi đây.
func _on_rent_house_choice(pick: String) -> void:
	if pick.begins_with(RentHouseEvent.PICK_TURNS_PREFIX):
		_rent_turns = int(pick.trim_prefix(RentHouseEvent.PICK_TURNS_PREFIX))
		_open_event(RentHouseEvent.PAGE_CONFIRM)
		return

	match _event_page:
		RentHouseEvent.PAGE_INTRO:
			if pick == RentHouseEvent.PICK_ENTER:
				_open_event(RentHouseEvent.PAGE_SITUATION)
			else:
				_close_event()
				_event_dismissed = true
				_rebuild_actions()

		RentHouseEvent.PAGE_SITUATION:
			match pick:
				RentHouseEvent.PICK_TERMS:
					_open_event(RentHouseEvent.PAGE_TERMS)
				RentHouseEvent.PICK_STAY:
					_submit_event(TurnIntent.interact(RentHouseEvent.ACT_STAY))
				_:
					_submit_event(TurnIntent.interact(RentHouseEvent.ACT_LEAVE))

		RentHouseEvent.PAGE_TERMS:
			# Mọi nút chọn số lượt đã được bắt ở đầu hàm; tới đây chỉ còn "Rời đi".
			_submit_event(TurnIntent.interact(RentHouseEvent.ACT_LEAVE))

		RentHouseEvent.PAGE_CONFIRM:
			if pick == RentHouseEvent.PICK_YES:
				_submit_event(TurnIntent.interact(RentHouseEvent.ACT_RENT, _rent_turns))
			else:
				# Huỷ bỏ thì quay lại bảng giá để chọn gói khác.
				_open_event(RentHouseEvent.PAGE_TERMS)

		_:
			_close_event()


## Kết quả một lượt ở nhà trọ. Vào được phòng — thuê mới hay quay về — là chuyện
## đáng mở hẳn một cửa sổ, vì đó là lúc người chơi biến mất khỏi bàn ô.
func _show_rent_result(result: Dictionary) -> void:
	if not result.get("success", true):
		_add_notice(result.get("text", ""))
		return
	if result.get("entered", false):
		_open_result(result.get("title", "Nhà trọ"), result.get("text", ""), true,
			"VÀO PHÒNG")
		return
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
		RestaurantEvent.ACT_LEAVE, FastfoodEvent.ACT_LEAVE, TeaStallEvent.ACT_LEAVE, \
		CafeEvent.ACT_LEAVE:
			_add_notice(result.get("text", ""))
		RestaurantEvent.ACT_APPLY:
			_open_result("Đăng kí làm việc", result.get("text", ""), true, "VÀO CA ĐẦU TIÊN")
		FastfoodEvent.ACT_APPLY:
			_open_result("Đăng ký làm việc", result.get("text", ""), true,
				"BẮT ĐẦU TẬP SỰ")
		TeaStallEvent.ACT_APPLY:
			_open_result("Đăng ký phụ quán", result.get("text", ""), true,
				"BẮT ĐẦU HỌC VIỆC")
		CafeEvent.ACT_APPLY:
			_open_result("Ứng tuyển pha chế", result.get("text", ""), true,
				"BẮT ĐẦU HỌC VIỆC")


## Kết quả một lượt ở bệnh viện: nhập viện, một ngày nằm viện trôi qua, hay lúc
## xuất viện và trả tiền.
func _show_hospital_result(result: Dictionary) -> void:
	if not result.get("success", true):
		_add_notice(result.get("text", ""))
		return
	if result.get("done", false):
		_open_result(result.get("title", "Xuất viện"), result.get("text", ""), true)
		return
	_add_notice(result.get("text", ""))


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
	if Game.road_events.has_pending(_viewer):
		_road_event_choice = ""
		_road_event_choice_confirmed = false
		_road_action_pending = ""
		Lobby.clear_draft()
		_reopen_road_event()
	_refresh()


func _on_purchase_amendment_rejected(reason: String) -> void:
	_notice = reason
	_refresh()


func _on_intent_recorded(player_id: String) -> void:
	# Phản hồi của máy chủ cho một đơn đặt sau khi chốt có thể sửa lại bản lạc
	# quan ở máy khách. Đồng bộ danh sách lệnh để chi phí và mục Đơn đã đặt đọc
	# đúng quyết định thật sự đang được giữ.
	if player_id == _viewer.id and Game.has_confirmed(player_id):
		var recorded := Game.my_intent(player_id)
		if recorded != null:
			_orders = recorded.orders.duplicate(true)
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
			# Với hiểm họa cắt ngang hành trình, kết quả move ngay trước đó đang giữ
			# lời báo cho tới khi quân cờ thật sự dừng. Hiện tên biến cố tại đây sẽ
			# làm người chơi biết trước khi hoạt ảnh kịp bước tới ô nguy hiểm.
			if result.get("event_id", "") == "cos_trap":
				_walk_notice = ""
				_walk_popup = {
					"title": result.get("popup_title", "Bạn đã dính bẫy"),
					"body": result.get("popup_body", result.get("text", "")),
				}
			elif not result.get("defer_notice_until_stopped", false):
				_add_notice(result.get("text", ""))
		elif result.get("kind", "") == "road_event_action":
			# Kết quả biến cố chỉ được ghi ở bảng thông tin. Không mở modal
			# "Incident results" chặn toàn bộ bàn ô sau mỗi lựa chọn nữa.
			_add_notice(result.get("text", ""))
		elif result.get("kind", "") == "school":
			_show_event_result(result)
		elif result.get("kind", "") == "sports":
			_show_sports_result(result)
		elif result.get("kind", "") == "sos":
			# Xe cấp cứu tới: tối đen rồi sáng lại, và người chơi đã nằm trong
			# bệnh viện. Không chạy hoạt ảnh đi từng ô — họ có tự bước đâu.
			_play_blackout()
			_add_notice(result.get("text", ""))
		elif result.get("kind", "") == "hospital":
			_show_hospital_result(result)
		elif result.get("kind", "") == "rent":
			_show_rent_result(result)
		elif result.get("kind", "") == "eatery":
			# Ca chưa xong lúc hết giờ suy nghĩ: người chơi được làm nốt ngay trong
			# Giai đoạn Thực thi, chỉ khác là giờ có đồng hồ 20 giây trên đầu.
			if result.get("overtime", false):
				_open_work()
				# Ba nghề ba màn hình khác nhau, đồng hồ làm bù phải chạy trên đúng
				# cái đang mở.
				if CafeEvent.is_staff(_viewer):
					_cafe_work.start_overtime()
				elif TeaStallEvent.is_staff(_viewer):
					_tea_work.start_overtime()
				elif FastfoodEvent.is_staff(_viewer):
					_fast_work.start_overtime()
				else:
					_work.start_overtime()
			else:
				_show_restaurant_result(result)
		elif result.get("kind", "") == "move":
			# Ghim lại ô xuất phát rồi mới chạy hoạt ảnh: bảng thông tin đi
			# cùng quân cờ qua từng ô chứ không tả sẵn nơi chưa tới.
			_pin(result["from"])
			_board_view.play_walk(result["from"], result["path"],
				result.get("by_car", false))
			# Chuyến đi bị cắt ngang thì lý do phải chờ tới lúc quân cờ dừng lại
			# mới được nói ra, xem `_on_walk_stepped()`.
			if result.get("interrupted", false):
				_walk_notice = result.get("text", "")
	_carried_notice = _notice
	_refresh()


func _on_round_started(round_number: int) -> void:
	# Lượt mới là một lần truyền tin mới, nên COS bốc lại từ đầu: dựng lại toàn bộ
	# lệnh bẻ màn hình của máy này trước khi bất cứ thứ gì được vẽ ra. Máy sạch thì
	# hàm này chỉ dọn chứ không ghi gì.
	Cos.rebend(_viewer)
	# Cập nhật tầm nhìn Tinh mắt ở đầu lượt
	if _viewer != null and FreeSkillCourse.has_keen_eye(_viewer) and Game != null and Game.board != null:
		FreeSkillCourse.refresh_keen_eye_glimpses(_viewer, Game.board)
	# Chuyến xe và mấy đơn hàng của lượt trước đã xong, lượt mới bắt đầu lại từ
	# đôi chân và một cái điện thoại chưa bấm gì.
	_ride = false
	_orders.clear()
	_close_work()
	_set_path([])
	_pin(_viewer.coord)
	_event_dismissed = false
	_road_event_choice = ""
	_road_event_choice_confirmed = false
	# Lượt mới mở ra trước khi quân cờ kịp dừng hẳn thì lời báo vẫn còn treo ở đây.
	# Nó nói vì sao chuyến đi vừa rồi đứt gánh, nên không được rơi mất: gộp nốt vào
	# tin mang sang lượt này.
	if not _walk_notice.is_empty():
		_carried_notice = _walk_notice if _carried_notice.is_empty() \
			else "%s\n%s" % [_carried_notice, _walk_notice]
		_walk_notice = ""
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
	# Hàng trái tim vừa vơi đi ngay trước mắt, nhưng nó không nói vì cái gì — câu
	# này nói.
	_add_notice(String(Game.life_notices.get(_viewer.id, "")))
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
		_event.show_page(_road_event_page())
	elif not notice.is_empty():
		_open_result(notice.get("title", ""), notice.get("text", ""), false,
			notice.get("label", "Đóng"))
	elif Game.has_work_screen(_viewer) and not _event.is_open():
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
	_apply_lockout()
	_refresh_phase()
	_refresh_info()
	_refresh_players()
	_rebuild_actions()
	_board_view.road_event_action_selected = not _road_event_choice.is_empty()
	_board_view.refresh()
	# Điện thoại chỉ đọc lại ở đây chứ không theo bảng thông tin: nội dung trong
	# máy đổi theo lượt, không đổi theo việc đang xem ô nào.
	_phone.pending_cost = _pending_cost()
	_phone.pending_mail = _pending_mail()
	_phone.placed_lines = _placed_lines()
	_phone.pending_receipt_shares = MatchDraftQueries.pending_receipt_shares(_orders)
	_phone.cos_sabotage_post_pending = MatchDraftQueries.cos_sabotage_post_queued(_orders)
	_phone.refresh()
	_pocket.set_posted(_pending_history_posts())
	_pocket.refresh()
	# Bảng nhiệm vụ phải kể đúng trạng thái ván ngay khi có gì đó đổi: tiến độ
	# nhích một nấc là con số trên bảng đổi theo, không chờ mở lại mới thấy.
	_missions.pending = _pending_missions()
	var pending_mission_shares := MatchDraftQueries.pending_mission_shares(_orders)
	if MatchDraftQueries.cos_sabotage_post_queued(_orders):
		var sabotage_mission := CosRecruitment.active_sabotage_mission(_viewer)
		if sabotage_mission != null:
			pending_mission_shares[sabotage_mission.id] = true
	_missions.pending_shared = pending_mission_shares
	_missions.locked = _is_locked()
	_missions.refresh()
	_work.pending_shared = MatchDraftQueries.pending_staff_order_shares(_orders, Readout.SCOPE_RESTAURANT)
	_fast_work.pending_shared = MatchDraftQueries.pending_staff_order_shares(_orders, Readout.SCOPE_FASTFOOD)
	_tea_work.pending_shared = MatchDraftQueries.pending_staff_order_shares(_orders, Readout.SCOPE_TEA_STALL)
	_cafe_work.pending_shared = MatchDraftQueries.pending_staff_order_shares(_orders, Readout.SCOPE_CAFE)
	if _work.visible:
		_work.refresh()
	if _fast_work.visible:
		_fast_work.refresh()
	if _tea_work.visible:
		_tea_work.refresh()
	if _cafe_work.visible:
		_cafe_work.refresh()
	_refresh_board_button()


## Người này còn tham gia ván được không. Mất trái tim cuối cùng là hết.
func _locked_out() -> bool:
	return _viewer != null and _viewer.is_dead()


## Khoá cả bàn lại với người đã bị loại.
##
## Họ vẫn được ngồi xem bản đồ mình từng đi, nhưng không còn chạm được vào bất cứ
## thứ gì của ván: không vẽ đường, không mở điện thoại, không mở túi, không mở
## cửa sổ sự kiện. Đúng một nút còn sống là nút rời ván ở góc dưới.
func _apply_lockout() -> void:
	var out := _locked_out()
	# Bản đồ thôi nhận chuột: không bấm xem ô, không kéo vẽ đường.
	_board_view.mouse_filter = Control.MOUSE_FILTER_IGNORE if out \
		else Control.MOUSE_FILTER_STOP
	if not out:
		return
	_path.clear()
	_ride = false
	if _work_open():
		_close_work()
	if _event_page != "":
		_close_event()
	_phone.close()
	_pocket.close_all()
	_pocket.set_bar_visible(false)


## Quân cờ vừa đặt chân sang một ô mới trong lúc chạy hoạt ảnh. Ô đó giờ mới
## được mở ra, nên bảng thông tin và phông nền cùng dời theo bước chân thay vì
## nhảy thẳng tới đích.
func _on_walk_stepped(coord: Vector2i) -> void:
	if _viewer != null and FreeSkillCourse.has_keen_eye(_viewer) and Game != null and Game.board != null:
		FreeSkillCourse.refresh_keen_eye_glimpses(_viewer, Game.board, coord)
		var wa: Array[Vector2i] = []
		if RentHouseEvent.is_sheltered(_viewer):
			wa = RentHouseEvent.vision_tiles(Game.board, _viewer.coord)
		for t: Vector2i in FreeSkillCourse.vision_tiles(Game.board, coord):
			if not wa.has(t):
				wa.append(t)
		_board_view.watch_area = wa
	_pin(coord)
	_show_scenery(coord, SCENERY_FADE_SECONDS)
	if not _walk_popup.is_empty() and not _board_view.is_walking():
		var popup := _walk_popup
		_walk_popup = {}
		_open_result(popup.get("title", "Bạn đã dính bẫy"),
			popup.get("body", "Bẫy đã tác động lên nhân vật của bạn."), false, "Đã hiểu")
		_refresh()
		return
	# Quân cờ vừa đứng lại ở ô cuối cùng đi được. Giờ mới tới lượt lời giải thích:
	# người chơi thấy mình khựng lại trước, rồi mới biết vì cái gì. Lời này cũng
	# phải theo sang lượt sau như mọi lời báo của Giai đoạn Thực thi, nếu không nó
	# tắt mất ngay khi lượt mới mở ra.
	if not _walk_notice.is_empty() and not _board_view.is_walking():
		_add_notice(_walk_notice)
		_carried_notice = _notice
		_walk_notice = ""
		_refresh()
		return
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
	# Ván đã hết người chơi thì đồng hồ suy nghĩ cũng dừng, nên đừng đếm ngược một
	# khoảng thời gian không còn ai dùng tới.
	if Game.is_over():
		_phase.text = tr("Ván đã kết thúc")
		return
	if Lobby.paused:
		_phase.text = tr("⏸ ĐANG TẠM DỪNG · bấm nút tạm dừng lần nữa để chạy tiếp")
		return
	if Game.phase == Game.Phase.EXECUTING:
		_phase.text = tr("Đang thực thi lượt...")
		return
	var seconds := int(ceil(Lobby.planning_left))
	if Game.has_confirmed(_viewer.id):
		# Chờ đúng những người CÒN THẬT SỰ TRONG VÁN — người đã rời hẳn hay đang
		# mất kết nối thì không tính, không thì cả bàn ngồi nhìn đồng hồ chạy hết
		# giờ chỉ vì một ghế trống.
		var pending := Lobby.waiting_for().size()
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
	_cos_admin.refresh()

	# Vùng nhìn ra từ ô cửa sổ nhà trọ hoặc Tinh mắt, và những ai đang đi lại trong đó.
	# Trong lúc đang chạy hoạt ảnh di chuyển thì để bước chân tự cập nhật watch_area.
	if not _board_view.is_walking():
		_board_view.watch_area = view.get("watch_area", [])
		var watched := {}
		for entry: Dictionary in view.get("watch", []):
			watched[entry.get("coord", Vector2i.ZERO)] = entry.get("people", [])
		_board_view.watch = watched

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
	var intro := _building_intro() if _building_offer() else ""
	var lines: PackedStringArray = MatchObservationPresenter.build_here_lines(view, _building_offer(), intro)
	_render(lines)


## Ô chưa từng đặt chân tới: không được để lộ gì, kể cả tên ô.
func _show_unknown() -> void:
	var kind := _viewer.tile_flag(_pinned)
	var flag_label := _tile_flag_label(kind) if not kind.is_empty() else ""
	var lines: PackedStringArray = MatchObservationPresenter.build_unknown_lines(_viewer, _pinned, flag_label)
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
	var full: PackedStringArray = MatchObservationPresenter.build_special_header_lines(_viewer, Game.board if Game != null else null, _pinned, Game.players if Game != null else {})
	full.append_array(lines)
	if not _notice.is_empty():
		full.append("")
		full.append("[color=#e0a0a0]%s[/color]" % I18n.text_block(_notice))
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

	# Đã bị loại thì hàng nút trống hẳn: đường duy nhất còn lại là nút rời ván ở
	# góc dưới bên phải.
	if _locked_out():
		var gone := Label.new()
		gone.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		gone.add_theme_color_override("font_color", Color("#e0574f"))
		gone.text = tr("Bạn đã hết điểm mạng. Ván này không còn nước đi nào cho bạn — bấm nút rời ván ở góc dưới để quay lại màn hình chính.")
		_actions.add_child(gone)
		return

	# Bộ chọn cờ là ghi chú cá nhân, không phải quyết định của lượt. Vì vậy nó
	# vẫn dùng được sau khi đã chốt lượt hoặc trong lúc hệ thống đang thực thi.
	# Nếu ô vừa được hé lộ trong hoạt ảnh thì đóng ngay, không cho cờ che nội dung.
	if Game.board.in_bounds(_flag_picker_at):
		if not _board_view.is_revealed(_flag_picker_at):
			_add_tile_flag_picker()
			return
		_flag_picker_at = Vector2i(-1, -1)

	if Game.phase != Game.Phase.PLANNING:
		return

	if Game.has_confirmed(_viewer.id):
		var chosen: TurnIntent = Game.my_intent(_viewer.id)
		var label := Label.new()
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_color_override("font_color", Color("#9fd39f"))
		label.text = tr("Đã chốt: %s") % (chosen.summary(Game.catalog, _viewer) if chosen != null
			else tr("lượt này"))
		_actions.add_child(label)
		if Game.has_work_screen(_viewer):
			if _work_open():
				_actions.add_child(_text_button("Tạm rời bếp (xem bản đồ)", _close_work))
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
			else:
				_actions.add_child(_text_button("Xem lại ca làm", _open_work))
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

	# Nút hành động khả dụng tại ô (như Phát tán thông tin của COS)
	if _pinned == _viewer.coord and _path.is_empty():
		var avail_actions: Array = Game.available_actions(_viewer.id)
		for act: Dictionary in avail_actions:
			var act_id: String = act.get("id", "")
			var act_name: String = act.get("label", act.get("name", "Hành động"))
			var act_desc: String = act.get("desc", "")
			var is_cos_action := act_id == "cos_spread" or act_id == "cos_set_trap"
			var act_btn := ActionButton.make(
				"shield" if is_cos_action else "action",
				act_name,
				act_desc,
				Color("#d59a55") if is_cos_action else ActionButton.CONFIRM
			)
			act_btn.pressed.connect(func() -> void:
				_board_view.show_path([])
				_path.clear()
				_submit(_with_orders(TurnIntent.interact(act_id)))
			)
			column.add_child(act_btn)

		# Nút sự kiện đặc biệt dùng chung (Quầy sổ số, Chương trình phần thưởng giới hạn...)
		var cur_tile := Game.board.tile_at(_viewer.coord) if Game != null and Game.board != null else null
		if cur_tile != null:
			if LotteryStall.is_lottery_tile(cur_tile):
				var lot_learn_btn := ActionButton.make(
					"action",
					"Vào tìm hiểu",
					"Xem thể lệ và tham gia thử vận may tại Quầy sổ số.",
					Color("#e0a34f")
				)
				lot_learn_btn.pressed.connect(func() -> void:
					_lottery_window.open(_viewer, Game.round_number, Game.match_seed)
				)
				column.add_child(lot_learn_btn)

				var is_lot_shared: bool = MatchDraftQueries.is_special_event_shared(_orders, _viewer, "lottery_stall", Game.feed if Game != null else [])
				var lot_share_btn := ActionButton.make(
					"broadcast",
					"Chia sẻ lên BUBBLE",
					"Thông tin Quầy sổ số đã được chia sẻ lên BUBBLE." if is_lot_shared else "Đăng thông tin về Quầy sổ số lên BUBBLE.",
					Color("#8a8d98") if is_lot_shared else Color("#78a9ff")
				)
				lot_share_btn.disabled = is_lot_shared
				if not is_lot_shared:
					lot_share_btn.pressed.connect(func() -> void:
						var entry := {
							"id": "lottery_stall_%s_%d" % [_viewer.id, Game.round_number],
							"date": Game.world.date_text() if Game.world != null else "",
							"time": Game.personal_stamp(_viewer.id, "lottery:stall"),
							"coord": _viewer.coord,
							"kind": "event",
							"text": LotteryStall.get_share_text(Game.board, _viewer.coord),
						}
						_on_post_log(entry)
					)
				column.add_child(lot_share_btn)

			elif LimitedReward.is_limited_reward_tile(cur_tile):
				var slots := LimitedReward.slots_left(Game.players)
				var learn_tooltip := ("Xem thể lệ Chương trình phần thưởng giới hạn (Còn %d/2 suất tham gia)." % slots) if not LimitedReward.has_participated(_viewer) else "Mở bảng thông tin Chương trình phần thưởng giới hạn."
				var btn_learn := ActionButton.make(
					"action",
					"Vào tìm hiểu",
					learn_tooltip,
					Color("#e0a34f")
				)
				btn_learn.pressed.connect(func() -> void:
					_limited_reward_window.open(_viewer, Game.players, Game.round_number)
				)
				column.add_child(btn_learn)

				var is_lim_shared: bool = MatchDraftQueries.is_special_event_shared(_orders, _viewer, "limited_reward", Game.feed if Game != null else [])
				var btn_share := ActionButton.make(
					"broadcast",
					"Chia sẻ lên BUBBLE",
					"Thông tin Chương trình phần thưởng giới hạn đã được chia sẻ lên BUBBLE." if is_lim_shared else "Đăng thông tin về Chương trình phần thưởng giới hạn lên BUBBLE.",
					Color("#8a8d98") if is_lim_shared else Color("#78a9ff")
				)
				btn_share.disabled = is_lim_shared
				if not is_lim_shared:
					btn_share.pressed.connect(func() -> void:
						var entry := {
							"id": "limited_reward_%s_%d" % [_viewer.id, Game.round_number],
							"date": Game.world.date_text() if Game.world != null else "",
							"time": Game.personal_stamp(_viewer.id, "limited_reward:stall"),
							"coord": _viewer.coord,
							"kind": "event",
							"text": LimitedReward.get_share_text(Game.board, _viewer.coord),
						}
						_on_post_log(entry)
					)
				column.add_child(btn_share)

			elif FreeSkillCourse.is_course_tile(cur_tile):
				var avail_count: int = FreeSkillCourse.skills_left(Game.players)
				var course_participated: bool = FreeSkillCourse.has_participated(_viewer)
				var course_tooltip: String = "Mở cửa sổ Khóa học kỹ năng miễn phí."
				if course_participated:
					var chosen_name: String = String(FreeSkillCourse.get_skill_info(FreeSkillCourse.chosen_skill_id(_viewer)).get("name", ""))
					course_tooltip = "Bạn đã hoàn thành khóa học (Kỹ năng: %s)." % chosen_name
				elif avail_count > 0:
					course_tooltip = "Xem và chọn 1 trong %d kỹ năng miễn phí còn lại." % avail_count
				else:
					course_tooltip = "Chương trình đã hết kỹ năng."
				var course_btn := ActionButton.make(
					"action",
					"Vào tìm hiểu",
					course_tooltip,
					Color("#e0a34f")
				)
				course_btn.pressed.connect(func() -> void:
					_free_skill_course_window.open(_viewer, Game.players, Game.round_number)
				)
				column.add_child(course_btn)

				var is_course_shared: bool = MatchDraftQueries.is_special_event_shared(_orders, _viewer, "free_skill_course", Game.feed if Game != null else [])
				var course_share_btn := ActionButton.make(
					"broadcast",
					"Chia sẻ lên BUBBLE",
					"Thông tin Khóa học kỹ năng miễn phí đã được chia sẻ lên BUBBLE." if is_course_shared else "Đăng thông tin về Khóa học kỹ năng miễn phí lên BUBBLE.",
					Color("#8a8d98") if is_course_shared else Color("#78a9ff")
				)
				course_share_btn.disabled = is_course_shared
				if not is_course_shared:
					course_share_btn.pressed.connect(func() -> void:
						var entry := {
							"id": "free_skill_course_event_%s_%d" % [_viewer.id, Game.round_number],
							"date": Game.world.date_text() if Game.world != null else "",
							"time": Game.personal_stamp(_viewer.id, "free_skill_course:event"),
							"coord": _viewer.coord,
							"kind": "event",
							"text": FreeSkillCourse.get_share_text(Game.board, _viewer.coord),
						}
						_on_post_log(entry)
					)
				column.add_child(course_share_btn)

			elif UndergroundTrustExchange.is_exchange_tile(cur_tile):
				var exchange_learn_btn := ActionButton.make(
					"action",
					"Vào tìm hiểu",
					"Mở Sàn Tín Nhiệm Ngầm để quy đổi giữa Tiền và Uy tín công dân.",
					Color("#9d7bff")
				)
				exchange_learn_btn.pressed.connect(func() -> void:
					_underground_trust_exchange_window.open(_viewer)
				)
				column.add_child(exchange_learn_btn)

				var exchange_event_type: String = \
					SpecialEventPostsModule.UNDERGROUND_TRUST_EXCHANGE
				var is_exchange_shared := MatchDraftQueries.is_special_event_shared(
					_orders, _viewer, exchange_event_type,
					Game.feed if Game != null else [])
				var exchange_share_btn := ActionButton.make(
					"broadcast",
					"Chia sẻ lên BUBBLE",
					"Thông tin Sàn Tín Nhiệm Ngầm đã được chia sẻ lên BUBBLE." \
						if is_exchange_shared else \
						"Đăng thông tin về Sàn Tín Nhiệm Ngầm lên BUBBLE.",
					Color("#8a8d98") if is_exchange_shared else Color("#78a9ff")
				)
				exchange_share_btn.disabled = is_exchange_shared
				if not is_exchange_shared:
					exchange_share_btn.pressed.connect(func() -> void:
						var entry := {
							"id": "underground_trust_exchange_%s_%d" % [
								_viewer.id, Game.round_number],
							"date": Game.world.date_text() if Game.world != null else "",
							"time": Game.personal_stamp(_viewer.id,
								"underground_trust_exchange:event"),
							"coord": _viewer.coord,
							"kind": "event",
							"text": UndergroundTrustExchange.get_share_text(
								Game.board, _viewer.coord),
						}
						_on_post_log(entry)
					)
				column.add_child(exchange_share_btn)

			elif SupplyStation.is_station_tile(cur_tile):
				var station_learn_btn := ActionButton.make(
					"action",
					"Vào tìm hiểu",
					"Mở Trạm Tiếp Tế để xem hai quyền lợi loại trừ lẫn nhau.",
					Color("#5bb982")
				)
				station_learn_btn.pressed.connect(func() -> void:
					_supply_station_window.open(_viewer)
				)
				column.add_child(station_learn_btn)

				var station_event_type: String = SpecialEventPostsModule.SUPPLY_STATION
				var is_station_shared := MatchDraftQueries.is_special_event_shared(
					_orders, _viewer, station_event_type,
					Game.feed if Game != null else [])
				var station_share_btn := ActionButton.make(
					"broadcast",
					"Chia sẻ lên BUBBLE",
					"Thông tin Trạm Tiếp Tế đã được chia sẻ lên BUBBLE." \
						if is_station_shared else \
						"Đăng thông tin về Trạm Tiếp Tế lên BUBBLE.",
					Color("#8a8d98") if is_station_shared else Color("#78a9ff")
				)
				station_share_btn.disabled = is_station_shared
				if not is_station_shared:
					station_share_btn.pressed.connect(func() -> void:
						var entry := {
							"id": "supply_station_%s_%d" % [
								_viewer.id, Game.round_number],
							"date": Game.world.date_text() if Game.world != null else "",
							"time": Game.personal_stamp(_viewer.id,
								"supply_station:event"),
							"coord": _viewer.coord,
							"kind": "event",
							"text": SupplyStation.get_share_text(
								Game.board, _viewer.coord),
						}
						_on_post_log(entry)
					)
				column.add_child(station_share_btn)

			# Nút Thu thập huy hiệu nếu đang đứng tại ô chứa huy hiệu chưa nhặt
			if LimitedReward.is_badge_available_for(_viewer, Game.board, _viewer.coord):
				var badge := LimitedReward.badge_at_coord(Game.board, _viewer.coord)
				var badge_name: String = badge.get("name", "Huy hiệu")
				var collect_btn := ActionButton.make(
					"action",
					"Thu thập %s" % badge_name,
					"Bỏ %s vào túi đồ để tích lũy đủ 3 huy hiệu nhận 500 $." % badge_name,
					Color("#7fc97f")
				)
				collect_btn.pressed.connect(func() -> void:
					var world_date := Game.world.date_text() if Game.world != null else ""
					var time_text := Game.personal_stamp(_viewer.id, "limited_reward:collect")
					var col_res := LimitedReward.collect_badge(_viewer, Game.board, _viewer.coord, Game.round_number, world_date, time_text)
					if col_res.get("ok", false):
						_notice = col_res.get("text", "")
						_board_view.queue_redraw()
						_refresh()
						if _pocket != null:
							_pocket.refresh()
						if _missions != null and _missions.is_open():
							_missions.refresh()
						if _phone != null:
							_phone.refresh()
				)
				column.add_child(collect_btn)

	# Nút chọn tọa độ / đăng bài cho nhiệm vụ Phá hoại thông tin COS
	var sab_mission := CosRecruitment.active_sabotage_mission(_viewer)
	if sab_mission != null and sab_mission.status == Mission.Status.ACTIVE and Game != null and Game.board != null and Game.board.in_bounds(_pinned):
		var sabotage_queued := MatchDraftQueries.cos_sabotage_post_queued(_orders)
		var sel_coord_var: Variant = CosRecruitment.selected_sabotage_coord(_viewer)
		var is_this_coord: bool = (sel_coord_var is Vector2i and sel_coord_var == _pinned)
		var coord_label := Board.coord_label(_pinned)
		var tile := Game.board.tile_at(_pinned)
		if tile != null and not tile.is_empty_place():
			coord_label += " (%s)" % tile.display_name

		if sel_coord_var == null or not is_this_coord:
			var btn_label := "Gán tọa độ %s cho bài đăng COS" % Board.coord_label(_pinned)
			var btn_desc := "Chọn tọa độ %s gán vào bài đăng phá hoại thông tin của COS." % Board.coord_label(_pinned)
			var sab_btn := ActionButton.make("shield", btn_label, btn_desc, Color("#d59a55"))
			sab_btn.pressed.connect(func() -> void:
				var sel_res := CosRecruitment.select_sabotage_coord(_viewer, Game.board, _pinned)
				if sel_res.get("ok", false):
					_notice = sel_res.get("text", "")
					_refresh()
					if _phone != null:
						_phone.refresh()
					if _missions != null and _missions.is_open():
						_missions.refresh()
				else:
					_notice = sel_res.get("reason", "Tọa độ không hợp lệ. Hãy chọn lại tọa độ khác!")
					_refresh()
			)
			column.add_child(sab_btn)
		else:
			var pub_btn := ActionButton.make("action",
				"Đã xếp đăng bài COS trong lượt" if sabotage_queued else "Đăng bài COS lên BUBBLE",
				"Bài phá hoại thông tin đã được xếp đăng cuối lượt." if sabotage_queued else \
					"Đăng bài phá hoại thông tin ẩn danh lên BUBBLE với tọa độ %s; thưởng 150$ được mở ở lượt sau." % Board.coord_label(_pinned),
				Color("#8a8d98") if sabotage_queued else Color("#d59a55"))
			pub_btn.disabled = sabotage_queued
			if not sabotage_queued:
				pub_btn.pressed.connect(func() -> void:
					_queue_cos_sabotage_publish(_pinned)
				)
			column.add_child(pub_btn)

	var end_button := ActionButton.make("hourglass", "Kết thúc lượt",
		"Kết thúc lượt và đứng yên tại chỗ." if _path.is_empty()
		else "Kết thúc lượt và đứng yên, bỏ đường đi đang chọn.", ActionButton.WAIT)
	end_button.pressed.connect(func() -> void:
		_board_view.show_path([])
		_path.clear()
		if Game.has_work_screen(_viewer):
			_finish_current_work_shift()
		else:
			_submit(_with_orders(TurnIntent.wait_turn()))
	)
	column.add_child(end_button)

	_add_event_buttons()


## Ba lựa chọn cờ cho ô kín đang ghim. Nút dùng đúng tranh FLAG1/2/3; chọn xong
## bộ chọn tự đóng, còn bấm lại chính ô trên bàn thì đóng mà không thay đổi gì.
func _add_tile_flag_picker() -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	_actions.add_child(column)

	# Nút chọn tọa độ / đăng bài cho nhiệm vụ Phá hoại thông tin COS nếu đang active
	var sab_mission := CosRecruitment.active_sabotage_mission(_viewer)
	if sab_mission != null and sab_mission.status == Mission.Status.ACTIVE and Game != null and Game.board != null and Game.board.in_bounds(_flag_picker_at):
		var sabotage_queued := MatchDraftQueries.cos_sabotage_post_queued(_orders)
		var sel_coord_var: Variant = CosRecruitment.selected_sabotage_coord(_viewer)
		var is_this_coord: bool = (sel_coord_var is Vector2i and sel_coord_var == _flag_picker_at)

		if sel_coord_var == null or not is_this_coord:
			var btn_label := "Gán tọa độ %s cho bài đăng COS" % Board.coord_label(_flag_picker_at)
			var btn_desc := "Chọn tọa độ %s gán vào bài đăng phá hoại thông tin của COS." % Board.coord_label(_flag_picker_at)
			var sab_btn := ActionButton.make("shield", btn_label, btn_desc, Color("#d59a55"))
			sab_btn.pressed.connect(func() -> void:
				var sel_res := CosRecruitment.select_sabotage_coord(_viewer, Game.board, _flag_picker_at)
				if sel_res.get("ok", false):
					_notice = sel_res.get("text", "")
					_flag_picker_at = Vector2i(-1, -1)
					_refresh()
					if _phone != null:
						_phone.refresh()
					if _missions != null and _missions.is_open():
						_missions.refresh()
				else:
					_notice = sel_res.get("reason", "Tọa độ không hợp lệ. Hãy chọn lại tọa độ khác!")
					_refresh()
			)
			column.add_child(sab_btn)
		else:
			var pub_btn := ActionButton.make("action",
				"Đã xếp đăng bài COS trong lượt" if sabotage_queued else "Đăng bài COS lên BUBBLE",
				"Bài phá hoại thông tin đã được xếp đăng cuối lượt." if sabotage_queued else \
					"Đăng bài phá hoại thông tin ẩn danh lên BUBBLE với tọa độ %s; thưởng 150$ được mở ở lượt sau." % Board.coord_label(_flag_picker_at),
				Color("#8a8d98") if sabotage_queued else Color("#d59a55"))
			pub_btn.disabled = sabotage_queued
			if not sabotage_queued:
				pub_btn.pressed.connect(func() -> void:
					if _queue_cos_sabotage_publish(_flag_picker_at):
						_flag_picker_at = Vector2i(-1, -1)
				)
			column.add_child(pub_btn)

	var head := Label.new()
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.add_theme_color_override("font_color", Color("#e0b877"))
	head.text = tr("Gắn cờ ghi nhớ cho ô %s") % Board.coord_label(_flag_picker_at)
	column.add_child(head)

	var hint := Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_color_override("font_color", Color("#8a8d94"))
	hint.add_theme_font_size_override("font_size", 11)
	hint.text = tr("Chọn một loại cờ, hoặc bấm lại ô này để đóng.")
	column.add_child(hint)

	for option: Dictionary in TILE_FLAG_OPTIONS:
		var kind: String = option["kind"]
		var button := Button.new()
		button.text = tr(option["label"])
		button.icon = Sticker.texture(option["art"])
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 38)
		button.add_theme_constant_override("h_separation", 10)
		button.custom_minimum_size = Vector2(0.0, 48.0)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = Control.FOCUS_ALL
		if _viewer.tile_flag(_flag_picker_at) == kind:
			button.text = "✓ %s" % button.text
		button.pressed.connect(func() -> void: _set_tile_flag(kind))
		column.add_child(button)

	if not _viewer.tile_flag(_flag_picker_at).is_empty():
		var clear := Button.new()
		clear.text = tr("Gỡ cờ khỏi ô này")
		clear.add_theme_color_override("font_color", Color("#d99a9a"))
		clear.pressed.connect(_clear_tile_flag)
		column.add_child(clear)

	var close_btn := Button.new()
	close_btn.text = tr("Đóng bộ chọn cờ")
	close_btn.pressed.connect(func() -> void:
		_flag_picker_at = Vector2i(-1, -1)
		_rebuild_actions()
	)
	column.add_child(close_btn)


func _set_tile_flag(kind: String) -> void:
	var at := _flag_picker_at
	if Game.board.in_bounds(at) and _viewer.set_tile_flag(at, kind):
		_flag_picker_at = Vector2i(-1, -1)
		_board_view.refresh()
		_refresh_info()
		_rebuild_actions()


func _clear_tile_flag() -> void:
	var at := _flag_picker_at
	if Game.board.in_bounds(at):
		_viewer.clear_tile_flag(at)
	_flag_picker_at = Vector2i(-1, -1)
	_board_view.refresh()
	_refresh_info()
	_rebuild_actions()


func _tile_flag_label(kind: String) -> String:
	for option: Dictionary in TILE_FLAG_OPTIONS:
		if option["kind"] == kind:
			return tr(option["label"])
	return ""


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
	head.text = (tr("Đã xác nhận: %s") if _road_event_choice_confirmed \
		else tr("Đã chọn: %s")) % choice_label if not choice_label.is_empty() \
		else tr("Có một biến cố trên đường đang chờ bạn xử lý.")
	column.add_child(head)

	if not choice_label.is_empty():
		if _road_event_choice_confirmed:
			var finish := ActionButton.make("flag", "Kết thúc lượt",
				"Chốt lựa chọn đã xác nhận và kết thúc lượt.", ActionButton.CONFIRM)
			finish.pressed.connect(_finish_road_event_turn)
			column.add_child(finish)
		else:
			var confirm := ActionButton.make("flag", "Xác nhận",
				"Xác nhận lựa chọn này. Bạn vẫn cần bấm Kết thúc lượt sau đó.",
				ActionButton.CONFIRM)
			confirm.pressed.connect(_confirm_road_event_choice)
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
	var in_cos := CosRecruitment.is_in_recruitment(_viewer)
	var fare := Game.ride_fare(_path.size(), _viewer)
	var head := Label.new()
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.add_theme_color_override("font_color", Color("#e8c96a"))
	head.text = tr("Chuyến xe: %d ô · %s") % [_path.size(), tr("Miễn phí (Nhiệm vụ COS)") if in_cos else ("%d $" % fare)]
	_actions.add_child(head)
	var spare := _viewer.money - _pending_cost()

	var note := Label.new()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_color_override("font_color", Color("#8a8d94"))
	note.add_theme_font_size_override("font_size", 12)
	if in_cos:
		note.text = tr("Đang làm nhiệm vụ COS: Bạn được tài trợ miễn phí toàn bộ tiền xe ViVu.")
	elif _path.is_empty():
		note.text = tr("Kéo chuột từ ô bạn đang đứng để vẽ lộ trình và điểm đến. Bạn tiêu được %d $.") \
			% spare
	elif _board_view.is_full():
		note.text = tr("Còn lại %d $, không đủ cho thêm một ô nào nữa.") % spare
	else:
		note.text = tr("Còn lại %d $ sau chuyến này, đi thêm được %d ô nữa.") % [
			spare, floori(float(spare) / float(Game.RIDE_FARE_PER_TILE))]
	_actions.add_child(note)

	# Hai nút xếp dọc như hàng nút của sự kiện, không gói vào hàng ngang: nút ở
	# đây có bật tự xuống dòng nên nằm ngang cạnh nhau là bị bóp lại còn một sợi.
	if not _path.is_empty():
		var btn_label := tr("Gọi xe · Miễn phí") if in_cos else (tr("Gọi xe · %d $") % fare)
		_actions.add_child(_text_button(btn_label,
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
	if Game.has_work_screen(_viewer):
		if not Game.shift_pending(_viewer.id):
			_actions.add_child(PhoneData.line(
				tr("Ca hôm nay đã xong. Chờ lượt sau."), Color("#8a8d94"), 12, true))
			if _work_open():
				_actions.add_child(_text_button("Tạm rời bếp (xem bản đồ)", _close_work))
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
			else:
				_actions.add_child(_text_button("Xem lại ca làm", _open_work))
			return

		if _work_open():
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
		else:
			var started := (_work_shift_round == Game.round_number) \
				or (_fast_work_shift_round == Game.round_number) \
				or (_tea_work_shift_round == Game.round_number) \
				or (_cafe_work_shift_round == Game.round_number) \
				or not _work.takes.is_empty() or not _fast_work.takes.is_empty() \
				or not _tea_work.served.is_empty() or not _cafe_work.served.is_empty()
			_actions.add_child(_text_button(
				"Quay lại ca làm" if started else "Vào ca làm hôm nay", _open_work))
		return

	if _pinned != _viewer.coord:
		return

	if _viewer.is_busy():
		_actions.add_child(_text_button(_busy_label(),
			func() -> void: _open_event(_busy_page())))
		return
	# Đang trú trong phòng trọ thì đây không phải một lời mời nữa mà là chỗ ở của
	# mình, nên nút vào phòng đứng trước cả `_building_offer()`: bấm "Không quan
	# tâm" ở lượt trước cũng không được cắt đường về phòng.
	#
	# Nó cũng không chiếm lượt: đọc xong đóng lại thì người chơi vẫn còn nguyên
	# quyền vẽ đường đi ra ngoài, hoặc bấm kết thúc lượt để ở lại thêm một lượt.
	if RentHouseEvent.is_sheltered(_viewer):
		_actions.add_child(_text_button("Xem trong phòng trọ",
			func() -> void: _open_event(RentHouseEvent.PAGE_INSIDE)))
		return

	if not _building_offer():
		return

	if _at_rent_house():
		# Còn hợp đồng thì lời mời đổi giọng: không phải "vào hỏi phòng" nữa mà là
		# quay về chỗ mình đã trả tiền.
		_actions.add_child(_text_button(
			"Về phòng trọ" if RentHouseEvent.has_contract(_viewer) else "Vào hỏi phòng",
			func() -> void: _open_event(RentHouseEvent.PAGE_SITUATION)))
		_actions.add_child(_text_button("Không quan tâm", func() -> void:
			_event_dismissed = true
			_rebuild_actions()
		))
		return

	# Tòa soạn, trung tâm thể thao và quán ăn đều chỉ có một lối vào: lời dẫn trước
	# cửa rồi tình huống của lượt.
	if _at_newsroom() or _at_sports() or _at_restaurant() or _at_fastfood() \
			or _at_tea_stall() or _at_cafe() or _at_hospital():
		var enter := NewsroomEvent.PAGE_SITUATION if _at_newsroom() \
			else (SportsEvent.PAGE_SITUATION if _at_sports()
				else (RestaurantEvent.PAGE_SITUATION if _at_restaurant()
					else (FastfoodEvent.PAGE_SITUATION if _at_fastfood()
						else (TeaStallEvent.PAGE_SITUATION if _at_tea_stall()
							else (CafeEvent.PAGE_SITUATION if _at_cafe()
								else HospitalEvent.PAGE_SITUATION)))))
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
	if _viewer.busy_kind == Player.BUSY_TREATMENT:
		return HospitalEvent.PAGE_DAY
	return SchoolEvent.opening_page(_viewer)


func _busy_label() -> String:
	if _viewer.busy_kind == Player.BUSY_TRAINING:
		return "Vào buổi tập hôm nay"
	if _viewer.busy_kind == Player.BUSY_TREATMENT:
		return "Xem hôm nay trong bệnh viện"
	return "Vào buổi học hôm nay" if _viewer.busy_kind == Player.BUSY_COURSE \
		else "Xem tình huống trên lớp"


func _text_button(label: String, on_press: Callable) -> Button:
	var button := Button.new()
	button.text = tr(label)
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
		# Chủ ý rời hẳn thì xoá luôn avatar khỏi hàng — không còn vết tích nào để
		# cả bàn phải nhìn hay phải chờ. Mất kết nối ngoài ý muốn thì khác: họ vẫn
		# được coi là đang ngồi quan sát, avatar ở lại dưới dạng GONE.
		if Lobby.departed.has(id):
			avatar.visible = false
			continue
		avatar.visible = true
		# Bị loại đứng trước mọi trạng thái khác: người đã hết điểm mạng thì có
		# ngồi lại trong phòng hay không cũng không đổi được gì nữa.
		if avatar.player.is_dead():
			avatar.set_state(PlayerAvatar.State.OUT)
		elif Lobby.is_online() and not still_here.has(id):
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
	# Nút tạm dừng chỉ có nghĩa khi chơi một mình: mỗi máy chạy đồng hồ riêng nên
	# một người bấm dừng trong ván nhiều người là hai bên lệch nhau ngay.
	if Lobby.may_pause():
		_pause_button = IconButton.make("pause",
			"Tạm dừng ván: đồng hồ suy nghĩ và đồng hồ thực thi cùng đứng lại.", 34.0)
		_pause_button.pressed.connect(_on_pause_pressed)
		_bottom.add_child(_pause_button)

	var leave := IconButton.make("exit", "Rời ván và quay lại màn hình chính.", 60.0)
	leave.pressed.connect(_on_leave_pressed)
	_bottom.add_child(leave)


## Cửa sổ hỏi lại trước khi rời ván, dựng sẵn và để ẩn. Đặt vào cây sau bảng
## nhiệm vụ nên nó nằm trên tất cả: câu hỏi này phải là thứ duy nhất bấm được
## trong lúc nó còn treo.
func _build_leave_confirm() -> void:
	_leave_confirm = ConfirmWindow.new()
	_leave_confirm.confirmed.connect(_leave_match)
	add_child(_leave_confirm)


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
	_board_button.queue_redraw()


## Bật tắt tạm dừng rồi vẽ lại: dòng trạng thái phải nói rõ ván đang đứng.
func _on_pause_pressed() -> void:
	Lobby.toggle_pause()
	if is_instance_valid(_pause_button):
		_pause_button.tooltip_text = "Chạy tiếp ván." if Lobby.paused \
			else "Tạm dừng ván: đồng hồ suy nghĩ và đồng hồ thực thi cùng đứng lại."
	_refresh_phase()


## Ô đã đi qua nhưng giờ không đứng ở đó: chỉ còn nhớ khung cảnh và công
## trình, không biết hiện giờ ai đang ở đấy.
func _show_remembered(coord: Vector2i) -> void:
	var tile := Game.board.tile_at(coord)
	if tile == null or not _board_view.is_revealed(coord):
		return
	var lines: PackedStringArray = MatchObservationPresenter.build_remembered_lines(tile, Game.catalog if Game != null else null)
	_render(lines)


## Bấm cánh cửa ở góc dưới. Rời ván là bỏ hẳn ván đang chơi — mọi thứ đã đi, đã
## mua, đã làm trong ván đều mất — nên hỏi lại một câu trước khi mở cửa.
func _on_leave_pressed() -> void:
	if _leave_confirm.is_open():
		return
	_leave_confirm.ask("Rời ván?",
		"Ván đang chơi sẽ kết thúc với bạn và không quay lại được. Mọi thứ bạn đã làm trong ván này sẽ mất.",
		"Rời ván", "Ở lại")


## Rời ván thật. Cũng là lối đi khi mất kết nối với phòng: lúc ấy ván đã hỏng
## rồi, không còn gì để hỏi lại nữa.
func _leave_match() -> void:
	Lobby.leave_match()
	get_tree().change_scene_to_file(MENU_SCENE)
