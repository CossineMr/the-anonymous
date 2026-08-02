extends Control

## Màn hình đầu game: đặt tên rồi tạo phòng hoặc vào phòng bằng mã. Nghề
## nghiệp không chọn ở đây — ván chơi bốc ngẫu nhiên lúc khởi tạo.

const LOBBY_SCENE := "res://scenes/lobby.tscn"

@onready var _name_input: LineEdit = %NameInput
@onready var _code_input: LineEdit = %CodeInput
@onready var _host_button: Button = %HostButton
@onready var _join_button: Button = %JoinButton
@onready var _status: Label = %Status


func _ready() -> void:
	_name_input.text = "Người chơi %d" % (randi() % 90 + 10)
	_host_button.pressed.connect(_on_host_pressed)
	_join_button.pressed.connect(_on_join_pressed)
	_code_input.text_submitted.connect(func(_text: String) -> void: _on_join_pressed())

	Lobby.roster_changed.connect(_on_roster_changed)
	Lobby.connection_failed.connect(_on_connection_failed)


func _exit_tree() -> void:
	Lobby.roster_changed.disconnect(_on_roster_changed)
	Lobby.connection_failed.disconnect(_on_connection_failed)


func _player_name() -> String:
	var value := _name_input.text.strip_edges()
	return value if not value.is_empty() else "Ẩn danh"


func _on_host_pressed() -> void:
	_status.text = ""
	var error := Lobby.host_room(_player_name())
	if not error.is_empty():
		_status.text = error
		return
	get_tree().change_scene_to_file(LOBBY_SCENE)


func _on_join_pressed() -> void:
	_status.text = ""
	var code := _code_input.text.strip_edges()
	if code.is_empty():
		_status.text = "Hãy nhập mã phòng."
		return
	var error := Lobby.join_room(code, _player_name())
	if not error.is_empty():
		_status.text = error
		return
	_set_busy(true)
	_status.text = "Đang kết nối..."


## Vào được phòng: danh sách người chơi đầu tiên từ chủ phòng là tín hiệu
## kết nối thành công.
func _on_roster_changed(_roster: Array) -> void:
	if not Lobby.is_host and Lobby.is_connected_to_room():
		get_tree().change_scene_to_file(LOBBY_SCENE)


func _on_connection_failed(reason: String) -> void:
	_set_busy(false)
	_status.text = reason


func _set_busy(busy: bool) -> void:
	_host_button.disabled = busy
	_join_button.disabled = busy
	_code_input.editable = not busy
