extends Node

## Sảnh chờ và lớp truyền tin của ván đấu.
##
## Chủ phòng (peer id 1) là bên quyết định: giữ danh sách người chơi, nhận
## quyết định của mọi người trong lượt, đếm giờ suy nghĩ và phát lệnh chuyển
## sang Giai đoạn Thực thi. Nhờ vậy không máy nào tự thực thi trước máy khác.
##
## Mã phòng chính là địa chỉ IPv4 của chủ phòng mã hoá lại cho gọn, nên chỉ
## cần cùng mạng LAN là vào được; chơi qua Internet thì chủ phòng mở cổng PORT.

signal roster_changed(roster: Array)
signal departed_changed(departed: Array)
signal connection_failed(reason: String)
signal disconnected()
signal match_preparing(seed_value: int, roster: Array)
signal ready_peers_changed(ready_peers: Array)
signal match_started()

## Quyết định bị từ chối, kèm lời giải thích để đưa lại cho người chơi.
signal intent_rejected(reason: String)
signal purchase_amendment_rejected(reason: String)
signal chat_received(player_id: String, text: String)
signal player_report_resolved(reporter_id: String, target_id: String, result: Dictionary)
signal self_scan_registered(player_id: String, result: Dictionary)

const PORT := 24565
const MAX_PLAYERS := 8

## Thời gian suy nghĩ mỗi lượt.
const PLANNING_SECONDS := 60.0

## Bảng chữ cái mã phòng: bỏ I, L, O, U để không nhầm với 1, 0 và chữ khác.
const CODE_ALPHABET := "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
const CODE_LENGTH := 7

## roster: mảng { id: String, name: String }, thứ tự = thứ tự người chơi. Nghề
## nghiệp không nằm ở đây vì ván chơi mới là bên bốc nghề khi khởi tạo.
var roster: Array = []

## Mã người chơi đã CHỦ Ý bấm rời ván, phân biệt với người chỉ đang mất kết
## nối. Chủ ý rời thì coi như bỏ ghế hẳn: không đợi họ nữa, và bàn đấu xoá luôn
## avatar của họ. Mất kết nối ngoài ý muốn thì không nằm trong danh sách này —
## họ chỉ tạm vắng, avatar vẫn còn đó cho tới khi nối lại hoặc ván kết thúc.
var departed: Array = []
var room_code: String = ""
var local_name: String = ""
var is_host: bool = false

## Hạt giống bản đồ của ván đang chơi, do chủ phòng phát ra.
var match_seed: int = 0

## Danh sách peer id của các người chơi đã tải xong tài nguyên trước trận đấu.
var ready_peers: Array = []
var is_loading: bool = false

var in_match: bool = false
var planning_left: float = 0.0

## Ván đang tạm dừng. Cả đồng hồ suy nghĩ lẫn đồng hồ thực thi đứng yên, nên
## lượt không tự chốt và cũng không tự sang lượt mới.
##
## Chỉ mở cho ván một mình: nhiều máy mà một người bấm dừng thì mấy máy kia vẫn
## chạy đồng hồ riêng, hai bên lệch nhau ngay.
var paused: bool = false

## Thời gian còn lại của Giai đoạn Thực thi, tức là hoạt ảnh còn phải chạy bao
## lâu nữa trước khi mở lượt mới.
var _execution_left: float = 0.0
var _execution_elapsed: float = 0.0

## Godot luôn gán sẵn một OfflineMultiplayerPeer nên không thể dựa vào
## `multiplayer.multiplayer_peer != null` để biết có đang nối mạng hay không.
var _online: bool = false


func _ready() -> void:
	# Người mới vào sẽ tự khai báo qua _register_player nên không cần bắt
	# peer_connected; chỉ cần biết khi có người rời phòng.
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


## Đếm ngược thời gian suy nghĩ, rồi đếm thời gian chạy hoạt ảnh. Chỉ bên
## quyết định mới được chốt lượt và mở lượt mới; các máy khác chạy đồng hồ
## riêng thuần để hiển thị.
func _process(delta: float) -> void:
	if not in_match:
		return
	# Không còn ai trong ván thì đồng hồ dừng hẳn. Không dừng thì mỗi lượt tự chốt
	# ngay lập tức vì chẳng còn ai để chờ, và ván quay vòng vô tận.
	if Game.is_over():
		return
	# Tạm dừng thì cả hai đồng hồ đứng lại: không tự chốt lượt, không tự sang lượt
	# mới. Chỉ dùng được khi chơi một mình — xem `may_pause()`.
	if paused:
		return

	if Game.phase == Game.Phase.PLANNING:
		planning_left = maxf(planning_left - delta, 0.0)
		if is_authority() and planning_left <= 0.0:
			_finish_round()
		return

	_execution_elapsed += delta
	_execution_left = maxf(_execution_left - delta, 0.0)
	if is_authority() and _execution_left <= 0.0:
		if is_online():
			_next_round.rpc()
		_next_round()


## Có đang nối mạng không.
func is_online() -> bool:
	return _online


## Bên có quyền chốt lượt: chủ phòng khi chơi mạng, chính mình khi chơi offline.
func is_authority() -> bool:
	return not is_online() or is_host


## Ván này có tạm dừng được không. Chơi mạng thì không: đồng hồ của mỗi máy chạy
## riêng, một người bấm dừng là hai bên lệch nhau ngay.
func may_pause() -> bool:
	return in_match and not is_online()


## Bật tắt tạm dừng. Trả về trạng thái sau khi bấm.
func toggle_pause() -> bool:
	if not may_pause():
		return false
	paused = not paused
	return paused


func is_connected_to_room() -> bool:
	return _online \
		and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


## Id của người chơi cục bộ trong ván, khớp với Player.id bên GameState.
func local_player_id() -> String:
	return str(multiplayer.get_unique_id()) if is_online() else "1"


# --- Mở và vào phòng ------------------------------------------------------

## Mở phòng mới. Trả về chuỗi lỗi rỗng nếu thành công.
func host_room(player_name: String) -> String:
	leave()
	local_name = player_name

	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(PORT, MAX_PLAYERS)
	if err != OK:
		peer.close()
		return tr("Không mở được phòng (cổng %d có thể đang bận hoặc đang có tiến trình khác mở phòng).") % PORT

	multiplayer.multiplayer_peer = peer
	is_host = true
	_online = true

	var address := _local_ipv4()
	if address.is_empty():
		leave()
		return tr("Không tìm thấy địa chỉ mạng của máy này.")
	room_code = _encode_code(address)

	roster = [{"id": "1", "name": local_name}]
	roster_changed.emit(roster)
	return ""


## Vào phòng bằng mã. Kết quả thật sự đến qua roster_changed hoặc
## connection_failed.
func join_room(code: String, player_name: String) -> String:
	var address := _decode_code(code)
	if address.is_empty():
		return tr("Mã phòng không hợp lệ.")

	leave()
	local_name = player_name
	room_code = code.strip_edges().to_upper()

	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, PORT)
	if err != OK:
		peer.close()
		return tr("Không kết nối được tới %s.") % address

	multiplayer.multiplayer_peer = peer
	is_host = false
	_online = true
	return ""


func leave() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	_online = false
	roster.clear()
	departed.clear()
	ready_peers.clear()
	is_loading = false
	room_code = ""
	is_host = false
	match_seed = 0
	in_match = false
	planning_left = 0.0
	paused = false


## Chủ ý rời một ván ĐANG CHƠI: báo cho chủ phòng biết trước khi ngắt kết nối,
## để ghế của mình được bỏ trống hẳn thay vì để cả bàn ngồi chờ một người không
## quay lại nữa. Gọi hàm này thay vì `leave()` thẳng từ màn hình ván đấu.
func leave_match() -> void:
	if in_match:
		if is_host:
			_mark_departed(local_player_id())
		elif is_online():
			_request_leave.rpc_id(1, local_player_id())
	leave()


## Chủ phòng bấm bắt đầu: chốt hạt giống rồi phát lệnh chuẩn bị/tải tài nguyên cho mọi máy.
func start_match() -> void:
	if not is_authority():
		return
	ready_peers.clear()
	var seed_value := int(Time.get_unix_time_from_system() * 1000.0) & 0x7FFFFFFF
	if is_online():
		_prepare_match.rpc(seed_value, roster)
	_prepare_match(seed_value, roster)


## Máy cục bộ báo cáo đã tải xong toàn bộ thành phần.
func report_local_ready() -> void:
	var id := local_player_id()
	if is_authority():
		_add_ready_peer(id)
	elif is_online():
		_report_ready.rpc_id(1, id)


func _add_ready_peer(peer_id: String) -> void:
	if not ready_peers.has(peer_id):
		ready_peers.append(peer_id)
	if is_online():
		_sync_ready_peers.rpc(ready_peers)
	_sync_ready_peers(ready_peers)
	_check_all_ready()


func _check_all_ready() -> void:
	if not is_authority() or not is_loading:
		return
	for entry: Dictionary in roster:
		var id: String = entry.get("id", "")
		if not ready_peers.has(id) and not departed.has(id):
			return
	is_loading = false
	if is_online():
		_all_peers_ready.rpc()
	_all_peers_ready()


# --- Vòng lặp lượt --------------------------------------------------------

## Gửi quyết định của người chơi cục bộ. Trả về { ok, reason }; nếu không hợp
## lệ thì không có dữ liệu nào bị thay đổi.
func submit_intent(intent: TurnIntent) -> Dictionary:
	var id := local_player_id()

	# Đã xác nhận thì không được đổi nữa, chặn ngay tại máy mình thay vì để
	# chủ phòng từ chối sau.
	if Game.has_confirmed(id):
		var locked := {"ok": false, "reason": tr("Bạn đã chốt lượt rồi, không đổi được nữa.")}
		intent_rejected.emit(locked["reason"])
		return locked

	if is_authority():
		var result := Game.record_intent(id, intent)
		if not result["ok"]:
			Game.clear_draft(id)
			intent_rejected.emit(result["reason"])
			return result
		if is_online():
			_peer_confirmed.rpc(id)
		_check_round_end()
		return result

	# Máy khách kiểm tra tại chỗ để phản hồi ngay, rồi chờ chủ phòng xác nhận.
	var check := Game.validate(id, intent)
	if not check["ok"]:
		clear_draft()
		intent_rejected.emit(check["reason"])
		return check
	Game.intents[id] = intent
	Game.mark_confirmed(id)
	_submit_intent.rpc_id(1, intent.to_dict())
	return check


## Bổ sung đơn NgonGo vào quyết định đã chốt trong lúc bàn vẫn đang chờ người
## khác. Quyết định chính và các lệnh cũ không được thay đổi; GameState kiểm tra
## lại điều này ở cả máy người chơi lẫn máy chủ.
func amend_confirmed_purchases(wanted_orders: Array) -> Dictionary:
	var id := local_player_id()
	if Game.phase != Game.Phase.PLANNING or waiting_for().is_empty():
		var closed := {"ok": false,
			"reason": tr("Không còn người chơi nào đang được chờ chốt lượt.")}
		return closed
	var result := Game.amend_confirmed_purchases(id, wanted_orders)
	if not result.get("ok", false):
		return result
	if is_online() and not is_host:
		_amend_confirmed_purchases.rpc_id(1, wanted_orders)
	return result


## Ghi lại lựa chọn đang dở của người chơi cục bộ. Chưa khoá lượt, nhưng hết
## giờ suy nghĩ thì đây chính là thứ được đem đi thực thi.
func set_draft(intent: TurnIntent) -> void:
	var id := local_player_id()
	if Game.has_confirmed(id):
		return
	Game.record_draft(id, intent)
	if is_online() and not is_host:
		_submit_draft.rpc_id(1, intent.to_dict())


## Xóa cả bản nháp cục bộ lẫn bản sao trên máy chủ. Cần cho trường hợp lựa
## chọn của biến cố đã lỗi thời: nếu chỉ xóa giao diện, máy chủ vẫn có thể đem
## bản nháp cũ ra thực thi khi hết giờ.
func clear_draft() -> void:
	var id := local_player_id()
	Game.clear_draft(id)
	if is_online() and not is_host:
		_clear_draft.rpc_id(1)


## Lấy một món trong túi ra dùng. Khác với mọi thứ khác trong lượt, việc này có
## tác dụng ngay: nó chỉ hạ đói khát của chính người dùng nên không ai bị thiệt
## vì người khác bấm nhanh hơn.
##
## Vì không đi ké quyết định của lượt, nó phải tự đi tới các máy khác ngay lúc
## xảy ra, để bản sao nhân vật ở mọi máy cùng no cùng đỡ khát một lúc.
##
## Trả về kết quả áp dụng trên máy mình: { ok, reason, name, hunger, thirst, text }.
func use_item(item_id: String) -> Dictionary:
	var id := local_player_id()
	var result := Game.consume_item(id, item_id)
	if not result["ok"]:
		return result
	if is_online():
		_use_item.rpc(id, item_id)
	return result


## Gửi một câu thoại dựng sẵn. Không làm thay đổi trạng thái thế giới nên vẫn
## dùng được khi đã chốt lượt và đang chờ người khác.
func say(line_id: String) -> void:
	if is_online():
		_chat.rpc(local_player_id(), line_id)
	else:
		_chat(local_player_id(), line_id)


## Gửi báo cáo tới máy chủ để xử lý ngay, không đi cùng quyết định của lượt.
func report_player(target_id: String) -> void:
	if not in_match:
		return
	if is_authority():
		_broadcast_player_report(local_player_id(), target_id)
	elif is_online():
		_request_player_report.rpc_id(1, target_id)


@rpc("any_peer", "call_remote", "reliable")
func _request_player_report(target_id: String) -> void:
	if not is_host:
		return
	_broadcast_player_report(str(multiplayer.get_remote_sender_id()), target_id)


func _broadcast_player_report(reporter_id: String, target_id: String) -> void:
	# Host phát từng yêu cầu theo thứ tự nhận. Nếu hai người cùng nhắm một mục tiêu,
	# yêu cầu thứ hai sẽ thấy người đó đã bị loại và bị từ chối mà không mất điểm.
	if is_online():
		_apply_player_report.rpc(reporter_id, target_id)
	_apply_player_report(reporter_id, target_id)


@rpc("authority", "call_remote", "reliable")
func _apply_player_report(reporter_id: String, target_id: String) -> void:
	var result: Dictionary
	if departed.has(target_id):
		result = {"ok": false, "text": "Công dân được chọn đã rời khỏi ván."}
	else:
		result = Game.apply_player_report(reporter_id, target_id)
	player_report_resolved.emit(reporter_id, target_id, result)
	if is_authority():
		_check_round_end()


## Tự kiểm tra COS là thao tác tức thời của điện thoại; kết quả kiểm tra thật sự
## chỉ được Game giải quyết khi lượt kế tiếp bắt đầu.
func request_self_scan() -> void:
	if not in_match:
		return
	if is_authority():
		_broadcast_self_scan(local_player_id())
	elif is_online():
		_request_self_scan.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _request_self_scan() -> void:
	if is_host:
		_broadcast_self_scan(str(multiplayer.get_remote_sender_id()))


func _broadcast_self_scan(player_id: String) -> void:
	if is_online():
		_apply_self_scan.rpc(player_id)
	_apply_self_scan(player_id)


@rpc("authority", "call_remote", "reliable")
func _apply_self_scan(player_id: String) -> void:
	var result := Game.request_self_scan(player_id)
	self_scan_registered.emit(player_id, result)


## Gửi bản báo cáo một ca làm ở quán ăn cho cả bàn.
##
## Đây là thứ duy nhất trong ván không dựng lại được từ hạt giống: kết quả một ca
## nằm ở tay người chơi trên thanh gia tốc chứ không ở một con số bốc ra. Nên máy
## của chính người làm tính ra rồi phát đi, và mọi máy chạy `Game.apply_shift()`
## với đúng bản ấy — vẫn về cùng một trạng thái, chỉ khác đường tới.
##
## Ca gửi được cả trong lượt suy nghĩ lẫn trong Giai đoạn Thực thi, vì người làm
## ở quán không bị hai mốc thời gian ấy chặn tay như mọi người khác.
func send_shift(report: Dictionary) -> void:
	if is_online():
		_shift_report.rpc(local_player_id(), report)
	_shift_report(local_player_id(), report)


func _check_round_end() -> void:
	if Game.is_over():
		return
	if is_authority() and waiting_for().is_empty():
		_finish_round()


## Ai còn phải chờ để chốt lượt: chỉ những người CÒN THẬT SỰ TRONG VÁN mà chưa
## quyết. Người đã chủ ý rời (`departed`) hoặc đang mất kết nối (không còn
## trong `roster`) thì không tính vào đây nữa — chờ một ghế trống thì lượt nào
## cũng chỉ hết được nhờ đồng hồ chạy cạn, không thì cả bàn phải chờ hết giờ
## suy nghĩ chỉ vì một người không còn ở đó.
func waiting_for() -> Array:
	var out: Array = []
	for id: String in Game.living():
		if departed.has(id):
			continue
		if is_online() and not _present(id):
			continue
		if not Game.has_confirmed(id):
			out.append(id)
	return out


func _present(player_id: String) -> bool:
	for entry: Dictionary in roster:
		if entry.get("id", "") == player_id:
			return true
	return false


## Đánh dấu một người đã chủ ý rời ván, và bỏ họ khỏi danh sách còn phải chờ.
func _mark_departed(player_id: String) -> void:
	if not departed.has(player_id):
		departed.append(player_id)
	if is_online():
		_sync_departed.rpc(departed)
	departed_changed.emit(departed)
	_check_round_end()


## Chốt lượt: ai chưa quyết thì áp quy tắc mặc định, rồi phát cho mọi máy cùng
## thực thi một bộ quyết định giống nhau.
func _finish_round() -> void:
	if not is_authority() or Game.phase != Game.Phase.PLANNING:
		return
	var full := Game.collect_intents()
	if is_online():
		_run_round.rpc(full)
	_run_round(full)


# --- Tín hiệu mạng --------------------------------------------------------

func _on_peer_disconnected(peer_id: int) -> void:
	if not is_host:
		return
	for i in roster.size():
		if roster[i]["id"] == str(peer_id):
			roster.remove_at(i)
			break
	ready_peers.erase(str(peer_id))
	_sync_roster.rpc(roster)
	roster_changed.emit(roster)
	if is_loading:
		if is_online():
			_sync_ready_peers.rpc(ready_peers)
		_sync_ready_peers(ready_peers)
		_check_all_ready()
	elif in_match:
		_check_round_end()


func _on_connected_to_server() -> void:
	_register_player.rpc_id(1, local_name)


func _on_connection_failed() -> void:
	leave()
	connection_failed.emit(tr("Không tìm thấy phòng với mã này."))


func _on_server_disconnected() -> void:
	leave()
	disconnected.emit()


# --- RPC ------------------------------------------------------------------

## Client gọi trên máy chủ để ghi danh vào phòng.
@rpc("any_peer", "call_remote", "reliable")
func _register_player(player_name: String) -> void:
	if not is_host:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	for entry: Dictionary in roster:
		if entry["id"] == str(peer_id):
			return
	roster.append({"id": str(peer_id), "name": player_name})
	_sync_roster.rpc(roster)
	roster_changed.emit(roster)


## Máy chủ phát danh sách người chơi mới nhất.
@rpc("authority", "call_remote", "reliable")
func _sync_roster(new_roster: Array) -> void:
	roster = new_roster
	roster_changed.emit(roster)


## Một máy khách báo trước là mình sắp rời ván, ngay trước khi ngắt kết nối —
## xem `leave_match()`.
@rpc("any_peer", "call_remote", "reliable")
func _request_leave(player_id: String) -> void:
	if not is_host:
		return
	_mark_departed(player_id)


## Máy chủ phát danh sách người đã chủ ý rời.
@rpc("authority", "call_remote", "reliable")
func _sync_departed(new_departed: Array) -> void:
	departed = new_departed
	departed_changed.emit(departed)


## Máy chủ phát lệnh chuẩn bị và tải tài nguyên trước trận đấu.
@rpc("authority", "call_remote", "reliable")
func _prepare_match(seed_value: int, final_roster: Array) -> void:
	roster = final_roster
	match_seed = seed_value
	ready_peers.clear()
	is_loading = true
	in_match = false
	match_preparing.emit(seed_value, roster)


## Client báo cáo cho chủ phòng rằng mình đã tải xong tài nguyên.
@rpc("any_peer", "call_remote", "reliable")
func _report_ready(peer_id: String) -> void:
	if not is_host:
		return
	_add_ready_peer(peer_id)


## Máy chủ phát danh sách người chơi đã tải xong.
@rpc("authority", "call_remote", "reliable")
func _sync_ready_peers(new_ready: Array) -> void:
	ready_peers = new_ready
	ready_peers_changed.emit(ready_peers)


## Tất cả người chơi đã tải xong, chuyển vào ván chơi chính.
@rpc("authority", "call_remote", "reliable")
func _all_peers_ready() -> void:
	is_loading = false
	in_match = true
	planning_left = PLANNING_SECONDS
	match_started.emit()


## Máy khách gửi quyết định lên chủ phòng.
@rpc("any_peer", "call_remote", "reliable")
func _submit_intent(data: Dictionary) -> void:
	if not is_host:
		return
	var sender := multiplayer.get_remote_sender_id()
	var result := Game.record_intent(str(sender), TurnIntent.from_dict(data))
	if not result["ok"]:
		Game.clear_draft(str(sender))
	_intent_reply.rpc_id(sender, result["ok"], result["reason"])
	if result["ok"]:
		_peer_confirmed.rpc(str(sender))
	_check_round_end()


## Máy khách đã chốt lượt gửi lại toàn bộ danh sách lệnh, trong đó chỉ được nối
## thêm các đơn mua. Máy chủ là nơi quyết định cuối cùng pha còn đang chờ hay đã
## chuyển sang thực thi.
@rpc("any_peer", "call_remote", "reliable")
func _amend_confirmed_purchases(wanted_orders: Array) -> void:
	if not is_host:
		return
	var sender := str(multiplayer.get_remote_sender_id())
	var result := {"ok": false,
		"reason": "Không còn người chơi nào đang được chờ chốt lượt."}
	if Game.phase == Game.Phase.PLANNING and not waiting_for().is_empty():
		result = Game.amend_confirmed_purchases(sender, wanted_orders)
	var authoritative: TurnIntent = Game.my_intent(sender)
	_purchase_amendment_reply.rpc_id(int(sender), result.get("ok", false),
		result.get("reason", ""), authoritative.to_dict() if authoritative != null else {})


## Đồng bộ lại đúng quyết định máy chủ đang giữ. Trường hợp từ chối (ví dụ người
## cuối cùng vừa chốt trước khi gói tin đặt hàng tới), bản lạc quan ở máy khách
## cũng được trả về trạng thái thật.
@rpc("authority", "call_remote", "reliable")
func _purchase_amendment_reply(ok: bool, reason: String, authoritative: Dictionary) -> void:
	var id := local_player_id()
	if not authoritative.is_empty():
		Game.intents[id] = TurnIntent.from_dict(authoritative)
		Game.intent_recorded.emit(id)
	if not ok:
		purchase_amendment_rejected.emit(reason)


## Chủ phòng trả lời riêng cho người vừa gửi quyết định.
@rpc("authority", "call_remote", "reliable")
func _intent_reply(ok: bool, reason: String) -> void:
	if ok:
		return
	Game.clear_intent(local_player_id())
	intent_rejected.emit(reason)


## Báo cho mọi máy biết ai đã chốt lượt — chỉ báo tên, không báo nội dung.
@rpc("authority", "call_remote", "reliable")
func _peer_confirmed(player_id: String) -> void:
	Game.mark_confirmed(player_id)


## Thực thi đồng loạt trên mọi máy với cùng một bộ quyết định.
@rpc("authority", "call_remote", "reliable")
func _run_round(all_intents: Dictionary) -> void:
	Game.execute_round(all_intents)
	_execution_left = Game.execution_seconds
	_execution_elapsed = 0.0


## Trả lời lời mời ở lại quán thêm một chặng.
func send_extend(accept: bool) -> void:
	if is_online():
		_extend_reply.rpc(local_player_id(), accept)
	_extend_reply(local_player_id(), accept)


## Bản báo cáo một ca làm ở quán, phát cho mọi máy cùng chấm.
@rpc("any_peer", "call_remote", "reliable")
func _shift_report(player_id: String, report: Dictionary) -> void:
	Game.apply_shift(player_id, report)
	# Ca làm bù cuối cùng vừa xong: bỏ ngay phần 20 giây được cộng riêng cho quầy,
	# nhưng vẫn giữ đủ thời gian cho hoạt ảnh bình thường chưa chạy hết.
	if Game.phase == Game.Phase.EXECUTING and Game.shift_overtime.is_empty():
		_execution_left = minf(_execution_left,
			maxf(Game.execution_base_seconds - _execution_elapsed, 0.0))


@rpc("any_peer", "call_remote", "reliable")
func _extend_reply(player_id: String, accept: bool) -> void:
	Game.apply_extend(player_id, accept)


## Hoạt ảnh đã chạy xong, mở lượt suy nghĩ tiếp theo.
@rpc("authority", "call_remote", "reliable")
func _next_round() -> void:
	planning_left = PLANNING_SECONDS
	_execution_left = 0.0
	_execution_elapsed = 0.0
	Game.begin_next_round()


## Máy khách gửi lựa chọn đang dở lên chủ phòng.
@rpc("any_peer", "call_remote", "reliable")
func _submit_draft(data: Dictionary) -> void:
	if not is_host:
		return
	Game.record_draft(str(multiplayer.get_remote_sender_id()), TurnIntent.from_dict(data))


@rpc("any_peer", "call_remote", "reliable")
func _clear_draft() -> void:
	if is_host:
		Game.clear_draft(str(multiplayer.get_remote_sender_id()))


## Có người vừa lấy đồ trong túi ra dùng. Mỗi máy tự áp dụng vào bản sao nhân
## vật của mình; món đã dùng rồi thì `consume_item` tự từ chối, nên tin tới hai
## lần cũng không ăn thành hai phần.
@rpc("any_peer", "call_remote", "reliable")
func _use_item(player_id: String, item_id: String) -> void:
	Game.consume_item(player_id, item_id)


## Câu thoại dựng sẵn.
@rpc("any_peer", "call_remote", "reliable")
func _chat(player_id: String, line_id: String) -> void:
	var text := Catalog.shared().chat_line_text(line_id)
	if not text.is_empty():
		chat_received.emit(player_id, text)


# --- Mã phòng -------------------------------------------------------------

## Địa chỉ IPv4 trong mạng nội bộ của máy này, ưu tiên dải riêng.
func _local_ipv4() -> String:
	var fallback := ""
	for address: String in IP.get_local_addresses():
		if address.count(".") != 3 or address.begins_with("127."):
			continue
		if address.begins_with("192.168.") or address.begins_with("10.") \
			or address.begins_with("172."):
			return address
		if fallback.is_empty():
			fallback = address
	return fallback


## Bốn octet của IPv4 -> 7 ký tự base32.
func _encode_code(address: String) -> String:
	var parts := address.split(".")
	if parts.size() != 4:
		return ""
	var value := 0
	for part: String in parts:
		value = (value << 8) | (int(part) & 0xFF)
	var code := ""
	for i in CODE_LENGTH:
		code = CODE_ALPHABET[value & 31] + code
		value >>= 5
	return code


## 7 ký tự base32 -> IPv4. Trả về chuỗi rỗng nếu mã sai.
func _decode_code(code: String) -> String:
	var clean := code.strip_edges().to_upper().replace("-", "").replace(" ", "")
	if clean.length() != CODE_LENGTH:
		return ""
	var value := 0
	for i in clean.length():
		var digit := CODE_ALPHABET.find(clean[i])
		if digit < 0:
			return ""
		value = (value << 5) | digit
	return "%d.%d.%d.%d" % [
		(value >> 24) & 0xFF,
		(value >> 16) & 0xFF,
		(value >> 8) & 0xFF,
		value & 0xFF,
	]
