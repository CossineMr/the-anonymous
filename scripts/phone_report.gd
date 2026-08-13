class_name PhoneReport
extends VBoxContainer

## ReportCOS gồm hai dịch vụ tách biệt: tự kiểm tra tài khoản và báo cáo công dân.

signal report_requested(target_id: String)
signal self_scan_requested()

const HOME := "home"
const SELF_SCAN := "self_scan"
const SELF_SCAN_CONFIRM := "self_scan_confirm"
const LIST := "list"
const CONFIRM_COST := "confirm_cost"
const CONFIRM_PENALTY := "confirm_penalty"
const WAITING := "waiting"
const RESULT := "result"

const TEXT := Color("#dfe3ea")
const MUTED := Color("#8e96a6")
const WARN := Color("#e0b877")
const BAD := Color("#e0574f")
const GOOD := Color("#7fc97f")
const SCAN := Color("#75bde8")
const CARD := Color("#181c24")
const SCAN_CARD := Color("#142431")

var player: Player
var selected_id := ""
var stage := HOME
var result: Dictionary = {}
var registration: Dictionary = {}
var scan_request_waiting := false


func setup(player_: Player) -> void:
	player = player_
	stage = HOME
	selected_id = ""
	result.clear()
	registration.clear()
	scan_request_waiting = false
	_build()


func refresh() -> void:
	if stage == HOME or stage == SELF_SCAN or stage == LIST:
		_build()


func show_result(result_: Dictionary) -> void:
	result = result_.duplicate(true)
	stage = RESULT
	_build()


func show_scan_registration(result_: Dictionary) -> void:
	scan_request_waiting = false
	registration = result_.duplicate(true)
	stage = SELF_SCAN
	_build()


func _build() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	add_theme_constant_override("separation", 9)
	match stage:
		HOME: _build_home()
		SELF_SCAN: _build_self_scan()
		SELF_SCAN_CONFIRM: _build_self_scan_confirmation()
		LIST: _build_list()
		CONFIRM_COST: _build_cost_confirmation()
		CONFIRM_PENALTY: _build_penalty_confirmation()
		WAITING: add_child(PhoneData.line(tr("Đang gửi báo cáo tới Bộ Công an…"), MUTED, 12, true))
		RESULT: _build_result()


func _build_home() -> void:
	add_child(PhoneData.line("ReportCOS", SCAN, 18, true))
	add_child(PhoneData.line(tr("Trung tâm kiểm tra và báo cáo rủi ro COS trên tài khoản công dân."), MUTED, 11, true))
	add_child(_service_card(tr("TỰ KIỂM TRA COS"),
		tr("Kiểm tra tài khoản của bạn. Kết quả được trả vào lượt tiếp theo."),
		tr("Mở dịch vụ"), SCAN_CARD, func() -> void: _go(SELF_SCAN)))
	add_child(_service_card(tr("BÁO CÁO CÔNG DÂN"),
		tr("Báo cáo một người chơi bị nghi ngờ thuộc trạng thái Xám hoặc Đen."),
		tr("Chọn công dân"), CARD, func() -> void: _go(LIST)))


func _build_self_scan() -> void:
	add_child(PhoneData.line(tr("TỰ KIỂM TRA COS"), SCAN, 16, true))
	add_child(PhoneData.line(tr("ReportCOS phân tích tài khoản và trả kết quả khi lượt tiếp theo bắt đầu. Nếu phát hiện COS, hệ thống sẽ tự động cô lập và loại bỏ hoàn toàn."), TEXT, 11, true))
	if player == null or not player.is_playing():
		add_child(PhoneData.line(tr("Tài khoản không còn hoạt động trong ván."), BAD, 11, true))
	else:
		var phone := player.phone
		if phone.cos_self_scan_result_round > 0:
			add_child(PhoneData.line(tr("Đang chờ kết quả · trả vào lượt %d") % phone.cos_self_scan_result_round, WARN, 12, true))
		elif Game.round_number < phone.cos_self_scan_available_round:
			add_child(PhoneData.line(tr("Hồi chiêu · còn %d lượt") % (phone.cos_self_scan_available_round - Game.round_number), MUTED, 12, true))
		elif scan_request_waiting:
			add_child(PhoneData.line(tr("Đang gửi yêu cầu tự kiểm tra…"), MUTED, 12, true))
		elif player.money < Game.SELF_SCAN_COST:
			add_child(PhoneData.line(tr("Phí tự kiểm tra: %d $") % Game.SELF_SCAN_COST,
				WARN, 12, true))
			add_child(PhoneData.line(tr("Bạn chưa đủ tiền để sử dụng dịch vụ này."),
				BAD, 11, true))
		else:
			add_child(PhoneData.line(tr("Phí tự kiểm tra: %d $") % Game.SELF_SCAN_COST,
				WARN, 12, true))
			add_child(_button(tr("Tiếp tục · %d $") % Game.SELF_SCAN_COST,
				func() -> void: _go(SELF_SCAN_CONFIRM)))
		if not phone.cos_self_scan_result.is_empty():
			var latest: Dictionary = phone.cos_self_scan_result
			add_child(PhoneData.line(tr("KẾT QUẢ GẦN NHẤT · LƯỢT %d") % int(latest.get("round", 0)), GOOD, 11, true))
			add_child(PhoneData.line(String(latest.get("text", "")), TEXT, 11, true))
	if not registration.is_empty():
		add_child(PhoneData.line(String(registration.get("text", "")), GOOD if registration.get("ok", false) else BAD, 11, true))
	add_child(_button(tr("Quay lại ReportCOS"), func() -> void: _go(HOME)))


func _build_self_scan_confirmation() -> void:
	add_child(PhoneData.line(tr("XÁC NHẬN TỰ KIỂM TRA"), WARN, 15, true))
	add_child(PhoneData.line(tr("Bạn sẽ thanh toán ngay %d $. Kết quả tự kiểm tra "
		+ "được trả vào lượt tiếp theo.") % Game.SELF_SCAN_COST, TEXT, 12, true))
	add_child(_button(tr("Xác nhận quét · %d $") % Game.SELF_SCAN_COST, func() -> void:
		registration.clear()
		scan_request_waiting = true
		stage = SELF_SCAN
		_build()
		self_scan_requested.emit()
	))
	add_child(_button(tr("Huỷ"), func() -> void: _go(SELF_SCAN)))


func _build_list() -> void:
	add_child(PhoneData.line(tr("BÁO CÁO CÔNG DÂN"), WARN, 15, true))
	add_child(PhoneData.line(tr("Chọn duy nhất một công dân còn trong ván để báo cáo."), MUTED, 11, true))
	if player == null or not player.is_playing():
		add_child(PhoneData.line(tr("Bạn đã bị loại nên không thể gửi báo cáo."), BAD, 11, true))
	elif player.reputation < Game.REPORT_COST:
		add_child(PhoneData.line(tr("Bạn cần ít nhất %d điểm Uy tín công dân để báo cáo.") % Game.REPORT_COST, BAD, 11, true))
	else:
		var targets := Game.report_targets(player.id)
		for i in range(targets.size() - 1, -1, -1):
			if Lobby.departed.has(String(targets[i].get("id", ""))): targets.remove_at(i)
		if targets.is_empty():
			add_child(PhoneData.line(tr("Không còn người chơi nào khác để báo cáo."), MUTED, 11, true))
		else:
			var parts := PhoneData.scroll_column(6)
			add_child(parts[0])
			var column: VBoxContainer = parts[1]
			for entry: Dictionary in targets:
				var id: String = entry.get("id", "")
				column.add_child(_button(String(entry.get("name", id)), func() -> void:
					selected_id = id
					_go(CONFIRM_COST)))
	add_child(_button(tr("Quay lại ReportCOS"), func() -> void: _go(HOME)))


func _build_cost_confirmation() -> void:
	add_child(PhoneData.line(tr("XÁC NHẬN BÁO CÁO"), WARN, 15, true))
	add_child(PhoneData.line(_selected_name(), TEXT, 13, true))
	add_child(PhoneData.line(tr("Bạn có chắc chắn muốn báo cáo người chơi này? Việc báo cáo sẽ khiến bạn mất 20 điểm Uy tín công dân."), WARN, 12, true))
	add_child(_button(tr("Tiếp tục"), func() -> void: _go(CONFIRM_PENALTY)))
	add_child(_button(tr("Huỷ"), _back_to_list))


func _build_penalty_confirmation() -> void:
	add_child(PhoneData.line(tr("CẢNH BÁO CUỐI CÙNG"), BAD, 15, true))
	add_child(PhoneData.line(_selected_name(), TEXT, 13, true))
	add_child(PhoneData.line(tr("Nếu báo cáo sai, bạn sẽ bị trừ thêm 30 điểm Uy tín công dân. Bạn vẫn muốn tiếp tục?"), BAD, 12, true))
	add_child(_button(tr("Xác nhận báo cáo"), func() -> void:
		stage = WAITING
		_build()
		report_requested.emit(selected_id)))
	add_child(_button(tr("Huỷ"), _back_to_list))


func _build_result() -> void:
	var correct: bool = result.get("correct", false)
	var ok: bool = result.get("ok", false)
	add_child(PhoneData.line(result.get("title", tr("Kết quả báo cáo")), GOOD if ok and correct else BAD, 15, true))
	add_child(PhoneData.line(result.get("text", ""), TEXT, 12, true))
	if result.has("reputation"):
		add_child(PhoneData.line(tr("Uy tín công dân hiện tại: %d") % int(result["reputation"]), MUTED, 11, true))
	add_child(_button(tr("Về ReportCOS"), func() -> void: _go(HOME)))


func _service_card(title: String, description: String, label: String, color: Color, action: Callable) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", PhoneData.card_style(color))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.add_child(PhoneData.line(title, TEXT, 13, true))
	box.add_child(PhoneData.line(description, MUTED, 11, true))
	box.add_child(_button(label, action))
	panel.add_child(box)
	return panel


func _selected_name() -> String:
	var target := Game.player(selected_id)
	return target.display_name if target != null else tr("Người chơi đã chọn")


func _back_to_list() -> void:
	selected_id = ""
	result.clear()
	_go(LIST)


func _go(next: String) -> void:
	stage = next
	call_deferred("_build")


func _button(label: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = label
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.pressed.connect(action)
	return button
