extends Control

## Sảnh chờ: hiện mã phòng để gửi cho người khác và danh sách người đã vào.
## Chỉ chủ phòng mới bấm được Bắt đầu; khi đó mọi máy cùng chuyển sang bàn đấu.

const MENU_SCENE := "res://scenes/menu.tscn"
const MATCH_SCENE := "res://scenes/match.tscn"

@onready var _code: Label = %Code
@onready var _copy_button: Button = %CopyButton
@onready var _roster_label: Label = %RosterLabel
@onready var _roster: VBoxContainer = %Roster
@onready var _start_button: Button = %StartButton
@onready var _leave_button: Button = %LeaveButton
@onready var _hint: Label = %Hint
@onready var _status: Label = %Status


func _ready() -> void:
	_code.text = Lobby.room_code if not Lobby.room_code.is_empty() else "-------"
	_copy_button.pressed.connect(_on_copy_pressed)
	_leave_button.pressed.connect(_on_leave_pressed)
	_start_button.pressed.connect(_on_start_pressed)

	Lobby.roster_changed.connect(_on_roster_changed)
	Lobby.match_started.connect(_on_match_started)
	Lobby.disconnected.connect(_on_disconnected)

	if not Lobby.is_host:
		_hint.text = tr("Đang ở trong phòng. Chờ chủ phòng bấm Bắt đầu.")
		_start_button.disabled = true
		_copy_button.disabled = true

	_on_roster_changed(Lobby.roster)


func _exit_tree() -> void:
	Lobby.roster_changed.disconnect(_on_roster_changed)
	Lobby.match_started.disconnect(_on_match_started)
	Lobby.disconnected.disconnect(_on_disconnected)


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


func _on_copy_pressed() -> void:
	DisplayServer.clipboard_set(Lobby.room_code)
	_status.text = tr("Đã sao chép mã phòng.")


func _on_start_pressed() -> void:
	Lobby.start_match()


func _on_match_started() -> void:
	get_tree().change_scene_to_file(MATCH_SCENE)


func _on_leave_pressed() -> void:
	Lobby.leave()
	get_tree().change_scene_to_file(MENU_SCENE)


func _on_disconnected() -> void:
	get_tree().change_scene_to_file(MENU_SCENE)
