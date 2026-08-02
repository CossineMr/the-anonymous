extends Control

## Bàn đấu. Mỗi lượt: đọc lại trạng thái, mô tả ô đang đứng, chờ người chơi
## chốt đúng một quyết định, rồi khoá lại cho tới khi cả bàn cùng thực thi.
##
## Toàn bộ nội dung hiển thị lấy từ Game.observe() của người chơi cục bộ, nên
## màn hình không lộ bản đồ toàn cục, công trình chưa khám phá hay vị trí
## người chơi khác.

const MENU_SCENE := "res://scenes/menu.tscn"

@onready var _board_view: BoardView = %BoardView
@onready var _time: Label = %Time
@onready var _self: Label = %Self
@onready var _phase: Label = %Phase
@onready var _info: RichTextLabel = %Info
@onready var _actions: VBoxContainer = %Actions
@onready var _players_box: HFlowContainer = %Players
@onready var _bottom: HBoxContainer = %Bottom

var _viewer: Player
var _notice: String = ""

## Đường đi đang chọn trong lượt này, chưa xác nhận.
var _path: Array[Vector2i] = []


func _ready() -> void:
	# Chạy thẳng scene này (F6) mà chưa qua sảnh chờ thì dựng tạm một ván bốn
	# người trên bản đồ 15x15 để xem thử.
	if Game.board == null:
		Game.start_game([{"id": "1", "name": "Bạn"}], 1, 15)
		Lobby.in_match = true
		Lobby.planning_left = Lobby.PLANNING_SECONDS

	_viewer = Game.player(Lobby.local_player_id())
	if _viewer == null:
		_viewer = Game.players[Game.player_order[0]]

	_board_view.setup(Game.board, _viewer)
	_board_view.tile_clicked.connect(_on_tile_clicked)
	_board_view.tile_inspected.connect(_on_tile_inspected)
	# Hướng dẫn dùng bản đồ nằm trong chú thích chứ không chiếm chỗ trên màn hình.
	_board_view.tooltip_text = "Bấm trái vào ô liền kề để chọn đường đi, tối đa %d ô." \
		% Game.MAX_MOVE_TILES \
		+ "\nBấm lại ô đã chọn để bỏ bớt, bấm ô mình đang đứng để bỏ hết." \
		+ "\nBấm phải vào ô đã đi qua để xem lại nơi đó."

	Game.round_started.connect(_on_round_started)
	Game.intent_recorded.connect(_on_intent_recorded)
	Game.round_executed.connect(_on_round_executed)
	Lobby.intent_rejected.connect(_on_intent_rejected)
	Lobby.disconnected.connect(_on_leave_pressed)
	Lobby.roster_changed.connect(_on_roster_changed)

	_build_player_avatars()
	_build_bottom_row()
	_board_view.select(_viewer.coord)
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


func _is_locked() -> bool:
	return Game.phase != Game.Phase.PLANNING or Game.has_confirmed(_viewer.id)


# --- Bấm lên bản đồ: vừa chọn đường vừa xem lại nơi đã đi qua -------------

## Bấm ô kề ô cuối của đường đang chọn thì nối thêm; bấm lại một ô đã chọn thì
## cắt bớt từ đó; bấm ô mình đang đứng thì bỏ hết. Bấm ô nào cũng hiện lại
## thông tin của ô đó, miễn là đã từng đặt chân tới.
func _on_tile_clicked(coord: Vector2i) -> void:
	_notice = ""
	if not _is_locked():
		_update_path(coord)
	_board_view.select(coord)
	_show_tile_info(coord)


## Bấm phải chỉ để xem, không đụng tới đường đi đang chọn.
func _on_tile_inspected(coord: Vector2i) -> void:
	_notice = ""
	_board_view.select(coord)
	_show_tile_info(coord)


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
		# Không phải bước đi được — coi như người chơi chỉ muốn xem ô đó.
		return

	if _path.size() >= Game.MAX_MOVE_TILES:
		_notice = "Mỗi lượt chỉ đi được tối đa %d ô. Bấm lại ô đã chọn để bỏ bớt." \
			% Game.MAX_MOVE_TILES
		return

	var next := _path.duplicate()
	next.append(coord)
	_set_path(next)


## Cập nhật đường đang chọn và gửi lên làm bản nháp, để hết giờ mà chưa kịp
## xác nhận thì nước đi này vẫn được thực thi.
func _set_path(new_path: Array) -> void:
	_path.clear()
	for step: Vector2i in new_path:
		_path.append(step)
	_board_view.show_path(_path)
	Lobby.set_draft(TurnIntent.move_along(_path) if not _path.is_empty() else TurnIntent.wait_turn())
	_rebuild_actions()


## Thông tin của ô vừa bấm: ô đang đứng thì tả hiện tại, ô đã đi qua thì tả
## theo trí nhớ, ô chưa tới thì nói thẳng là chưa biết gì.
func _show_tile_info(coord: Vector2i) -> void:
	if coord == _viewer.coord:
		_refresh_info()
	elif _viewer.has_discovered(coord):
		_show_remembered(coord)
	else:
		_notice = "Bạn chưa từng đặt chân tới ô đó nên chưa biết gì về nó."
		_refresh_info()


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
	for result: Dictionary in results:
		if result.get("player", "") != _viewer.id:
			continue
		if not result.get("ok", false):
			_notice = result.get("text", "")
		elif result.get("kind", "") == "move":
			_board_view.play_walk(result["from"], result["path"])
	_refresh()


func _on_round_started(_round_number: int) -> void:
	_set_path([])
	_board_view.select(_viewer.coord)
	_refresh()


# --- Hiển thị -------------------------------------------------------------

func _refresh() -> void:
	_refresh_phase()
	_refresh_info()
	_refresh_players()
	_rebuild_actions()
	_board_view.refresh()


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


func _refresh_info() -> void:
	var view := Game.observe(_viewer.id)
	if view.is_empty():
		return

	_time.text = "%s · %s" % [view["time"], view["weather"]]
	_self.text = "%s — %s" % [view["self"]["name"], view["self"]["job"]]

	var lines: PackedStringArray = []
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
			names.append("[color=#%s]%s[/color] (%s)" % [
				(person["color"] as Color).to_html(false), person["name"], person["job"]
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

	var statuses: Array = view["self"]["statuses"]
	if not statuses.is_empty():
		lines.append("")
		lines.append("[color=#d99a9a]Đang mang:[/color] %s" % ", ".join(statuses))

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

	# Tương tác tại chỗ. Chọn một cái là bỏ đường đi: mỗi lượt một quyết định.
	for action: Dictionary in Game.observe(_viewer.id)["actions"]:
		var button := IconButton.make(
			action.get("icon", Glyph.FALLBACK),
			"%s\n%s" % [action.get("label", ""), action.get("description", "")]
		)
		button.pressed.connect(func() -> void:
			_board_view.show_path([])
			_path.clear()
			_submit(TurnIntent.interact(action.get("id", "")))
		)
		row.add_child(button)

	var end_button := IconButton.make("hourglass",
		"Kết thúc lượt và đứng yên tại chỗ." if _path.is_empty()
		else "Kết thúc lượt và đứng yên, bỏ đường đi đang chọn.")
	end_button.pressed.connect(func() -> void:
		_board_view.show_path([])
		_path.clear()
		_submit(TurnIntent.wait_turn())
	)
	row.add_child(end_button)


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
	if tile == null or not _viewer.has_discovered(coord):
		return

	var lines: PackedStringArray = []
	lines.append("[color=#8a8d94]Bạn nhớ về nơi này[/color]")
	lines.append("[b]%s[/b]" % tile.display_name)
	lines.append(tile.description)
	for building_id: String in tile.buildings:
		if Game.catalog.building_name(building_id) == tile.display_name:
			continue
		lines.append("")
		lines.append("[color=#8a8d94]Công trình tại đây:[/color] [b]%s[/b]"
			% Game.catalog.building_name(building_id))
	if not _notice.is_empty():
		lines.append("")
		lines.append("[color=#e0a0a0]%s[/color]" % _notice)
	_info.text = "\n".join(lines)


func _on_leave_pressed() -> void:
	Lobby.leave()
	get_tree().change_scene_to_file(MENU_SCENE)
