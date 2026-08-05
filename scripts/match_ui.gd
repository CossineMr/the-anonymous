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
const EMPTY_HEAD := "[color=#8a8d94]Bạn thấy tâm trí mình như làn sương che phủ...[/color]"

## Ảnh khung cảnh chỉ hiện rất mờ: nó là phông cho bàn cờ chứ không được át
## màu ô hay làm chữ trong bảng bên khó đọc.
const SCENERY_ALPHA := 0.22

## Thời gian mờ đi rồi hiện lại, tính cho mỗi nửa. Cả hai nửa cộng lại phải
## ngắn hơn một bước đi để phông kịp theo hoạt ảnh di chuyển.
const SCENERY_FADE_SECONDS := 0.22

## Đổi phông theo con trỏ thì không mờ dần: rê chuột sang ô khác là muốn thấy
## ngay nơi đó, chờ hết một nhịp chuyển cảnh sẽ thành ì ạch.
const SCENERY_SNAP_SECONDS := 0.0

@onready var _board_view: BoardView = %BoardView
@onready var _scenery: TextureRect = %Scenery
@onready var _time: Label = %Time
@onready var _self: Label = %Self
@onready var _vitals: VitalBars = %Vitals
@onready var _wallet: WalletRow = %Wallet
@onready var _job: JobRow = %Job
@onready var _phase: Label = %Phase
@onready var _info: RichTextLabel = %Info
@onready var _actions: VBoxContainer = %Actions
@onready var _players_box: HFlowContainer = %Players
@onready var _bottom: HBoxContainer = %Bottom
@onready var _event: EventWindow = %EventWindow

var _viewer: Player
var _notice: String = ""

## Trang sự kiện đang mở, chuỗi rỗng nếu cửa sổ đang đóng.
var _event_page: String = ""

## Lượt này người chơi đã bấm "Không quan tâm" trước cổng trường chưa. Bấm rồi
## thì thôi mời nữa cho tới lượt sau.
var _event_dismissed: bool = false

## Đường đi đang chọn trong lượt này, chưa xác nhận.
var _path: Array[Vector2i] = []

## Ô đang được ghim ở bảng thông tin, đổi khi bấm chuột.
var _pinned: Vector2i = Vector2i(-1, -1)

## Ô con trỏ đang rê qua. Còn hiệu lực thì bảng thông tin tả ô này thay cho ô
## đã ghim, nên xem lướt cả vùng đã đi qua chỉ cần đưa chuột.
var _hovered: Vector2i = Vector2i(-1, -1)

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
	_board_view.setup(Game.board, _viewer)
	_board_view.tile_hovered.connect(_on_tile_hovered)
	_board_view.hover_ended.connect(_on_hover_ended)
	_board_view.tile_clicked.connect(_on_tile_clicked)
	_board_view.tile_activated.connect(_on_tile_activated)
	_board_view.path_drawn.connect(_on_path_drawn)
	_board_view.walk_stepped.connect(_on_walk_stepped)
	# Hướng dẫn dùng bản đồ nằm trong chú thích chứ không chiếm chỗ trên màn hình.
	_board_view.tooltip_text = "Rê chuột qua ô đã đi qua để xem lại nơi đó." \
		+ "\nGiữ chuột trái từ ô mình đang đứng rồi kéo lần lượt qua các ô để vẽ đường đi." \
		+ "\nHoặc bấm đúp vào ô liền kề để nối thêm từng ô một." \
		+ "\nBấm đúp lại ô đã chọn để cắt bớt, bấm đúp ô mình đang đứng để bỏ hết."

	_event.chose.connect(_on_event_choice)

	Game.round_started.connect(_on_round_started)
	Game.intent_recorded.connect(_on_intent_recorded)
	Game.round_executed.connect(_on_round_executed)
	Lobby.intent_rejected.connect(_on_intent_rejected)
	Lobby.disconnected.connect(_on_leave_pressed)
	Lobby.roster_changed.connect(_on_roster_changed)

	_build_player_avatars()
	_build_bottom_row()
	_pin(_viewer.coord)
	_refresh()


func _exit_tree() -> void:
	Game.round_started.disconnect(_on_round_started)
	Game.intent_recorded.disconnect(_on_intent_recorded)
	Game.round_executed.disconnect(_on_round_executed)
	Lobby.intent_rejected.disconnect(_on_intent_rejected)
	Lobby.disconnected.disconnect(_on_leave_pressed)
	Lobby.roster_changed.disconnect(_on_roster_changed)


func _process(_delta: float) -> void:
	_refresh_phase()
	_refresh_clock()


func _is_locked() -> bool:
	return Game.phase != Game.Phase.PLANNING or Game.has_confirmed(_viewer.id)


# --- Bấm lên bản đồ: xem là xem, chọn đường là chọn đường -----------------

## Rê chuột chỉ để xem trước, nên không đụng gì tới đường đi và cũng không dựng
## lại hàng nút — chuột đi qua cả chục ô một lúc là chuyện thường.
func _on_tile_hovered(coord: Vector2i) -> void:
	if coord == _hovered:
		return
	_hovered = coord
	_refresh_info()


func _on_hover_ended() -> void:
	if not Game.board.in_bounds(_hovered):
		return
	_hovered = Vector2i(-1, -1)
	_refresh_info()


## Bấm một cái thì ghim ô đó lại: đưa chuột đi chỗ khác bảng thông tin vẫn giữ
## nội dung này. Không đổi đường đi.
##
## Hàng nút cũng dựng lại theo: lời mời của công trình chỉ hiện khi bảng thông
## tin đang tả đúng ô mình đứng, bấm sang ô khác là mất, bấm lại thì có lại.
func _on_tile_clicked(coord: Vector2i) -> void:
	_notice = ""
	_pin(coord)
	_refresh_info()
	_rebuild_actions()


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
	_path.clear()
	for step: Vector2i in new_path:
		_path.append(step)
	_board_view.show_path(_path)
	_rebuild_actions()


## Cập nhật đường đang chọn và gửi lên làm bản nháp, để hết giờ mà chưa kịp
## xác nhận thì nước đi này vẫn được thực thi.
func _set_path(new_path: Array) -> void:
	_preview_path(new_path)
	Lobby.set_draft(TurnIntent.move_along(_path) if not _path.is_empty() else TurnIntent.wait_turn())


# --- Sự kiện tại công trình ------------------------------------------------

## Bộ sinh ngẫu nhiên của sự kiện trường học trong lượt này. Giao diện bốc nội
## dung bằng đúng hạt giống mà Giai đoạn Thực thi sẽ dùng lại, nên thứ người
## chơi đọc được và thứ hệ thống ghi nhận luôn khớp nhau.
func _school_rng() -> RandomNumberGenerator:
	return Game.event_rng(Game.SCHOOL_PURPOSE, _viewer.id)


## Người chơi có đang đứng trên ô trường học không.
func _at_school() -> bool:
	var tile := Game.board.tile_at(_viewer.coord)
	return tile != null and tile.building_id() == SchoolEvent.BUILDING_ID


## Lượt này có lời mời nào của trường học để hiện ra hàng nút không.
func _school_offer() -> bool:
	if _event_dismissed or _viewer.is_busy():
		return false
	return _at_school() and _pinned == _viewer.coord


func _open_event(page_id: String) -> void:
	_event_page = page_id
	_event.show_page(SchoolEvent.page(page_id, _viewer, _school_rng()))


func _close_event() -> void:
	_event_page = ""
	_event.close()


## Lựa chọn trong cửa sổ sự kiện. Lựa chọn nào kết thúc lượt thì gửi đi thành
## quyết định của lượt; lựa chọn chỉ để xem tiếp thì đổi trang tại chỗ.
func _on_event_choice(pick: String) -> void:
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


## Chốt lượt bằng một lựa chọn trong cửa sổ sự kiện: bỏ luôn đường đi đang vẽ
## dở, vì lượt này người chơi ở lại đây chứ không đi đâu nữa.
func _submit_event(intent: TurnIntent) -> void:
	_close_event()
	_path.clear()
	_board_view.show_path([])
	_submit(intent)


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
			_notice = result.get("text", "")


func _open_result(title: String, body: String, typing: bool) -> void:
	_event_page = "result"
	_event.show_page({
		"title": title,
		"body": body,
		"typing": typing,
		"choices": [{"id": SchoolEvent.PICK_CLOSE, "label": "Đóng"}],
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
	_path.clear()
	_board_view.show_path([])
	# Đã sang ô khác thì bảng thông tin quay về tả nơi mình vừa tới.
	_pin(_viewer.coord)
	for result: Dictionary in results:
		if result.get("player", "") != _viewer.id:
			continue
		if not result.get("ok", false):
			_notice = result.get("text", "")
		elif result.get("kind", "") == "school":
			_show_event_result(result)
		elif result.get("kind", "") == "move":
			# Ghim lại ô xuất phát rồi mới chạy hoạt ảnh: bảng thông tin đi
			# cùng quân cờ qua từng ô chứ không tả sẵn nơi chưa tới.
			_pin(result["from"])
			_board_view.play_walk(result["from"], result["path"])
	_refresh()


func _on_round_started(round_number: int) -> void:
	_set_path([])
	_pin(_viewer.coord)
	_event_dismissed = false
	# Kỳ trợ cấp thì báo một câu, nếu không người chơi chỉ thấy con số tự nhảy.
	# Người đã có việc thì sống bằng lương chứ không còn nhận trợ cấp nữa.
	if Game.is_subsidy_round(round_number) and not _viewer.has_job():
		_notice = "Bạn vừa nhận %d $ tiền trợ cấp nhà nước." % Player.SUBSIDY
	elif _viewer.has_job():
		_notice = "Bạn vừa nhận %d $ tiền lương." % SchoolEvent.wage(_viewer)
	# Quyết định thôi việc và những lời báo tương tự chờ sẵn ở đầu lượt.
	var notice: String = Game.round_notices.get(_viewer.id, "")
	if not notice.is_empty():
		_open_result("Thông báo từ nơi làm việc", notice, false)
	elif _viewer.is_busy() and not _event.is_open():
		# Đang trong buổi học hay ca làm thì lượt này là của việc đó, mở luôn.
		_open_event(SchoolEvent.opening_page(_viewer))
	_refresh()


# --- Hiển thị -------------------------------------------------------------

func _refresh() -> void:
	_refresh_phase()
	_refresh_info()
	_refresh_players()
	_rebuild_actions()
	_board_view.refresh()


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
func _refresh_clock() -> void:
	_time.text = "%s\nĐã chơi %s" % [Game.world.time_text(), Game.world.elapsed_text()]


func _refresh_phase() -> void:
	if Game.phase == Game.Phase.EXECUTING:
		_phase.text = "Đang thực thi lượt..."
		return
	var seconds := int(ceil(Lobby.planning_left))
	if Game.has_confirmed(_viewer.id):
		var pending := Game.pending_count()
		if pending > 0:
			_phase.text = "Vòng %d · đã chốt, chờ %d người (%ds)" % [
				Game.round_number, pending, seconds
			]
		else:
			_phase.text = "Vòng %d · đang tổng hợp lượt..." % Game.round_number
	else:
		_phase.text = "Vòng %d · còn %d giây để quyết định" % [Game.round_number, seconds]


## Bảng thông tin luôn tả đúng một ô: ô con trỏ đang rê qua nếu có, không thì ô
## đã bấm ghim. Ô đang đứng thì tả hiện tại, ô đã đi qua thì tả theo trí nhớ, ô
## chưa tới thì nói thẳng là chưa biết gì.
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

	var coord := _hovered if Game.board.in_bounds(_hovered) else _pinned

	# Phông nền bám theo đúng ô mà bảng thông tin đang tả, đổi ngay chứ không
	# chờ chuyển cảnh. Lúc đang chạy hoạt ảnh thì để bước chân dẫn phông, nếu
	# không con trỏ sẽ giật phông ra khỏi nước đi đang xem.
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
		lines.append(EMPTY_HEAD)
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
		lines.append("[color=#8a8d94]Công trình tại đây:[/color] [b]%s[/b]" % building["name"])
		lines.append(building["description"])

	var people: Array = view["people"]
	if not people.is_empty():
		var names: PackedStringArray = []
		for person: Dictionary in people:
			names.append("[color=#%s]%s[/color]" % [
				(person["color"] as Color).to_html(false), person["name"]
			])
		lines.append("")
		lines.append("[color=#8a8d94]Cùng ô với bạn:[/color] %s" % ", ".join(names))

	var events: Array = view["events"]
	if not events.is_empty():
		lines.append("")
		lines.append("[color=#8a8d94]Đang diễn ra tại đây:[/color]")
		for event: Dictionary in events:
			lines.append("• %s" % event.get("title", event.get("id", "")))

	var quests: Array = view["quests_here"]
	if not quests.is_empty():
		lines.append("")
		lines.append("[color=#8a8d94]Nhiệm vụ tại đây:[/color]")
		for quest: Dictionary in quests:
			lines.append("• %s" % quest.get("title", quest.get("id", "")))

	# Việc đang giữ chân người chơi tại chỗ, nói rõ còn mấy lượt nữa mới xong.
	if _viewer.is_busy():
		lines.append("")
		lines.append("[color=#f0c674]%s[/color]" % Game.busy_reason(_viewer))
	elif _school_offer():
		lines.append("")
		lines.append("[color=#8a8d94]%s[/color]" % SchoolEvent.data().get("intro", ""))

	var statuses: Array = view["self"]["statuses"]
	if not statuses.is_empty():
		lines.append("")
		lines.append("[color=#d99a9a]Đang mang:[/color] %s" % ", ".join(statuses))

	_render(lines)


## Ô chưa từng đặt chân tới: không được để lộ gì, kể cả tên ô.
func _show_unknown() -> void:
	var lines: PackedStringArray = []
	lines.append("[color=#8a8d94]Vùng chưa khám phá[/color]")
	lines.append("Bạn chưa từng đặt chân tới ô này nên chưa biết ở đó có gì.")
	_render(lines)


## Lời nhắc của lượt luôn nằm cuối bảng, dù đang tả ô nào.
func _render(lines: PackedStringArray) -> void:
	if not _notice.is_empty():
		lines.append("")
		lines.append("[color=#e0a0a0]%s[/color]" % _notice)
	_info.text = "\n".join(lines)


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
		label.text = "Đã chốt: %s" % (chosen.summary(Game.catalog) if chosen != null else "lượt này")
		_actions.add_child(label)
		return

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_actions.add_child(row)

	if not _path.is_empty():
		var confirm := IconButton.make("flag",
			"Xác nhận đi theo đường đã chọn (%d ô).\nHết giờ mà chưa bấm thì vẫn đi theo đường này."
				% _path.size())
		confirm.pressed.connect(func() -> void: _submit(TurnIntent.move_along(_path)))
		row.add_child(confirm)

		var clear := IconButton.make("cancel", "Bỏ đường đi đang chọn.")
		clear.pressed.connect(func() -> void: _set_path([]))
		row.add_child(clear)

		row.add_child(VSeparator.new())

	# Hàng nút tương tác của công trình tạm thời chưa dựng: phần hành động tại
	# công trình còn đang chờ thiết kế. Dữ liệu và khâu kiểm tra hợp lệ vẫn giữ
	# nguyên trong Game.observe()/validate(), chỉ chưa có nút để bấm.

	var end_button := IconButton.make("hourglass",
		"Kết thúc lượt và đứng yên tại chỗ." if _path.is_empty()
		else "Kết thúc lượt và đứng yên, bỏ đường đi đang chọn.")
	end_button.pressed.connect(func() -> void:
		_board_view.show_path([])
		_path.clear()
		_submit(TurnIntent.wait_turn())
	)
	row.add_child(end_button)

	_add_event_buttons()


## Hàng lựa chọn của sự kiện tại chỗ: lời mời trước cổng trường, hoặc lối vào
## buổi học và ca làm đang dở. Đây là những lựa chọn có chữ hẳn hoi, không gói
## vào biểu tượng như hàng nút của lượt.
func _add_event_buttons() -> void:
	if _viewer.is_busy():
		_actions.add_child(_text_button(
			"Vào buổi học hôm nay" if _viewer.busy_kind == Player.BUSY_COURSE
				else "Xem tình huống trên lớp",
			func() -> void: _open_event(SchoolEvent.opening_page(_viewer))))
		return

	if not _school_offer():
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


func _build_bottom_row() -> void:
	var leave := IconButton.make("exit", "Rời ván và quay lại màn hình chính.", 34.0)
	leave.pressed.connect(_on_leave_pressed)
	_bottom.add_child(leave)


## Ô đã đi qua nhưng giờ không đứng ở đó: chỉ còn nhớ khung cảnh và công
## trình, không biết hiện giờ ai đang ở đấy.
func _show_remembered(coord: Vector2i) -> void:
	var tile := Game.board.tile_at(coord)
	if tile == null or not _board_view.is_revealed(coord):
		return

	var lines: PackedStringArray = []
	if tile.is_empty_place():
		lines.append(EMPTY_HEAD)
		lines.append(EMPTY_TEXT % tile.description)
	else:
		lines.append("[color=#8a8d94]Bạn nhớ về nơi này[/color]")
		lines.append("[b]%s[/b]" % tile.display_name)
		lines.append(tile.description)
	for building_id: String in tile.buildings:
		if Game.catalog.building_name(building_id) == tile.display_name:
			continue
		lines.append("")
		lines.append("[color=#8a8d94]Công trình tại đây:[/color] [b]%s[/b]"
			% Game.catalog.building_name(building_id))
	_render(lines)


func _on_leave_pressed() -> void:
	Lobby.leave()
	get_tree().change_scene_to_file(MENU_SCENE)
