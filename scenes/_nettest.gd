extends Node

## Kiểm tra luồng mạng bằng hai tiến trình:
##   Godot --headless --path . res://scenes/_nettest.tscn -- host
##   Godot --headless --path . res://scenes/_nettest.tscn -- join

const CODE_FILE := "user://nettest_code.txt"

var _who := "client"


func _ready() -> void:
	Game.round_executed.connect(_on_round_executed)
	if OS.get_cmdline_user_args().has("host"):
		_who = "host"
		await _run_host()
	else:
		await _run_client()
	get_tree().quit()


func _run_host() -> void:
	var error := Lobby.host_room("Chủ phòng")
	print("[host] host_room error=%s code=%s"
		% ["(không)" if error.is_empty() else error, Lobby.room_code])
	if not error.is_empty():
		return
	var file := FileAccess.open(CODE_FILE, FileAccess.WRITE)
	file.store_string(Lobby.room_code)
	file.close()

	Lobby.roster_changed.connect(func(r: Array) -> void: print("[host] roster=%d" % r.size()))
	Lobby.match_started.connect(_on_match_started)

	await get_tree().create_timer(4.0).timeout
	print("[host] bắt đầu ván với %d người" % Lobby.roster.size())
	Lobby.start_match()
	await get_tree().create_timer(6.0).timeout


func _run_client() -> void:
	await get_tree().create_timer(1.5).timeout
	var code := FileAccess.get_file_as_string(CODE_FILE).strip_edges()
	var error := Lobby.join_room(code, "Khách")
	print("[client] join code=%s error=%s" % [code, "(không)" if error.is_empty() else error])
	Lobby.connection_failed.connect(func(reason: String) -> void: print("[client] FAIL: %s" % reason))
	Lobby.match_started.connect(_on_match_started)
	await get_tree().create_timer(9.0).timeout


func _on_match_started() -> void:
	print("[%s] ván bắt đầu — bản đồ %dx%d, seed=%d, %s, thời tiết %s" % [
		_who, Game.board.size, Game.board.size, Lobby.match_seed,
		Game.world.time_text(), Game.world.weather_name,
	])
	_report_positions("đầu ván")

	# Máy khách chốt trước, chủ phòng chốt sau, để thấy lượt chỉ thực thi khi
	# cả hai đã xong chứ không phải khi người đầu tiên bấm.
	await get_tree().create_timer(1.0 if _who == "client" else 3.0).timeout
	var me := Lobby.local_player_id()
	var here: Vector2i = Game.player(me).coord
	# Chủ phòng đi hai ô, khách đi một ô — chọn hướng còn nằm trong bản đồ.
	var step := Vector2i(1, 0) if Game.board.in_bounds(here + Vector2i(2, 0)) else Vector2i(-1, 0)
	var path: Array = [here + step, here + step * 2] if _who == "host" else [here + step]
	var result := Lobby.submit_intent(TurnIntent.move_along(path))
	print("[%s] chốt đường %s -> ok=%s %s" % [_who, path, result["ok"], result["reason"]])

	assert(result["ok"], "Đường đi hợp lệ mà bị từ chối: %s" % result["reason"])

	# Chốt lần hai phải bị từ chối.
	var again := Lobby.submit_intent(TurnIntent.move_along([here + Vector2i(0, 1)]))
	print("[%s] chốt lần hai -> ok=%s | %s" % [_who, again["ok"], again["reason"]])
	print("[%s] đã chốt %d/%d, tôi là %s"
		% [_who, Game.confirmed.size(), Game.player_order.size(), me])


func _on_round_executed(_results: Array) -> void:
	print("[%s] === THỰC THI XONG, sang vòng %d, %s ===—"
		% [_who, Game.round_number, Game.world.time_text()])
	_report_positions("sau lượt 1")


func _report_positions(label: String) -> void:
	for id: String in Game.player_order:
		var player: Player = Game.players[id]
		print("[%s] %s: %s (%s) @ %s" % [_who, label, player.display_name, player.job, player.coord])
