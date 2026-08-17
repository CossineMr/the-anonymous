extends Control

## Sảnh chờ: hiện mã phòng để gửi cho người khác và danh sách người đã vào.
## Khi chủ phòng bấm Bắt đầu: chuyển sang màn hình tải tài nguyên, đếm thời gian
## chờ và số người đã tải xong trước khi chuyển vào bàn đấu.

const MENU_SCENE := "res://scenes/menu.tscn"
const MATCH_SCENE := "res://scenes/match.tscn"

@onready var _lobby_panel: PanelContainer = %LobbyPanel
@onready var _code: Label = %Code
@onready var _copy_button: Button = %CopyButton
@onready var _roster_label: Label = %RosterLabel
@onready var _roster: VBoxContainer = %Roster
@onready var _start_button: Button = %StartButton
@onready var _leave_button: Button = %LeaveButton
@onready var _hint: Label = %Hint
@onready var _status: Label = %Status

@onready var _loading_panel: PanelContainer = %LoadingPanel
@onready var _loading_elapsed: Label = %LoadingElapsed
@onready var _loading_roster_label: Label = %LoadingRosterLabel
@onready var _loading_roster: VBoxContainer = %LoadingRoster
@onready var _local_progress_text: Label = %LocalProgressText
@onready var _local_progress_bar: ProgressBar = %LocalProgressBar

var _is_waiting_load: bool = false
var _elapsed_seconds: float = 0.0
var _loader: GameLoader


func _ready() -> void:
	_code.text = Lobby.room_code if not Lobby.room_code.is_empty() else "-------"
	_copy_button.pressed.connect(_on_copy_pressed)
	_leave_button.pressed.connect(_on_leave_pressed)
	_start_button.pressed.connect(_on_start_pressed)

	Lobby.roster_changed.connect(_on_roster_changed)
	Lobby.match_preparing.connect(_on_match_preparing)
	Lobby.ready_peers_changed.connect(_on_ready_peers_changed)
	Lobby.match_started.connect(_on_match_started)
	Lobby.disconnected.connect(_on_disconnected)

	if not Lobby.is_host:
		_hint.text = tr("Đang ở trong phòng. Chờ chủ phòng bấm Bắt đầu.")
		_start_button.disabled = true
		_copy_button.disabled = true

	_on_roster_changed(Lobby.roster)


func _exit_tree() -> void:
	Lobby.roster_changed.disconnect(_on_roster_changed)
	Lobby.match_preparing.disconnect(_on_match_preparing)
	Lobby.ready_peers_changed.disconnect(_on_ready_peers_changed)
	Lobby.match_started.disconnect(_on_match_started)
	Lobby.disconnected.disconnect(_on_disconnected)
	_loader = null


func _process(delta: float) -> void:
	if _is_waiting_load:
		_elapsed_seconds += delta
		_loading_elapsed.text = tr("Thời gian đã đợi: %d giây") % int(_elapsed_seconds)


func _on_roster_changed(roster: Array) -> void:
	for child in _roster.get_children():
		child.queue_free()

	var local_id := Lobby.local_player_id()
	for i in roster.size():
		var entry: Dictionary = roster[i]
		var row := Label.new()
		var suffix := ""
		if entry["id"] == "1":
			suffix += tr("  · chủ phòng")
		if entry["id"] == local_id:
			suffix += tr("  · bạn")
		row.text = "%d.  %s%s" % [i + 1, entry["name"], suffix]
		row.add_theme_color_override("font_color", Game.PLAYER_COLORS[i % Game.PLAYER_COLORS.size()])
		_roster.add_child(row)

	_roster_label.text = tr("Người chơi (%d/%d)") % [roster.size(), Lobby.MAX_PLAYERS]
	if Lobby.is_host:
		_start_button.disabled = roster.size() < 1
		_status.text = "" if roster.size() > 1 else tr("Chưa có ai vào phòng.")

	if _is_waiting_load:
		_update_loading_roster(Lobby.ready_peers)


func _on_copy_pressed() -> void:
	DisplayServer.clipboard_set(Lobby.room_code)
	_status.text = tr("Đã sao chép mã phòng.")


func _on_start_pressed() -> void:
	Lobby.start_match()


func _on_match_preparing(seed_value: int, roster: Array) -> void:
	_lobby_panel.hide()
	_loading_panel.show()
	_is_waiting_load = true
	_elapsed_seconds = 0.0
	_loading_elapsed.text = tr("Thời gian đã đợi: 0 giây")
	_update_loading_roster(Lobby.ready_peers)
	Music.fade_out(1.5)

	_loader = GameLoader.new()
	_loader.progress_changed.connect(func(prog: float, msg: String) -> void:
		_local_progress_bar.value = prog
		_local_progress_text.text = I18n.text(msg)
	)
	_loader.load_completed.connect(func() -> void:
		Lobby.report_local_ready()
	)
	_loader.load_all_async(get_tree(), roster, seed_value)



func _on_ready_peers_changed(ready_peers: Array) -> void:
	_update_loading_roster(ready_peers)


func _update_loading_roster(ready_peers: Array) -> void:
	for child in _loading_roster.get_children():
		child.queue_free()

	var roster := Lobby.roster
	var local_id := Lobby.local_player_id()
	for i in roster.size():
		var entry: Dictionary = roster[i]
		var id: String = entry.get("id", "")
		var is_ready := ready_peers.has(id)
		var row := Label.new()
		var suffix := ""
		if id == local_id:
			suffix += tr(" (bạn)")
		if is_ready:
			row.text = "%d.  %s%s  ·  %s" % [i + 1, entry.get("name", ""), suffix, tr("[✓] Đã sẵn sàng")]
			row.add_theme_color_override("font_color", Color("#a6e3a1"))
		else:
			row.text = "%d.  %s%s  ·  %s" % [i + 1, entry.get("name", ""), suffix, tr("[...] Đang tải...")]
			row.add_theme_color_override("font_color", Color("#9399b2"))
		_loading_roster.add_child(row)

	_loading_roster_label.text = tr("Người chơi sẵn sàng (%d/%d)") % [ready_peers.size(), roster.size()]


func _on_match_started() -> void:
	_is_waiting_load = false
	get_tree().change_scene_to_file(MATCH_SCENE)


func _on_leave_pressed() -> void:
	Lobby.leave()
	get_tree().change_scene_to_file(MENU_SCENE)


func _on_disconnected() -> void:
	_is_waiting_load = false
	get_tree().change_scene_to_file(MENU_SCENE)
