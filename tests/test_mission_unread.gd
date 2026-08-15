extends Node

var _failed := false


func _ready() -> void:
	var actor := Player.create("mission-reader", "Mission Reader", Player.NO_JOB,
		Vector2i.ZERO)
	var first := Missions.create(actor, {
		"title": "Nhiệm vụ mới thứ nhất",
		"kind": Mission.KIND_ACTION,
		"event": Missions.EV_ACTION,
	}, 1)
	var second := Missions.create(actor, {
		"title": "Nhiệm vụ mới thứ hai",
		"kind": Mission.KIND_ACTION,
		"event": Missions.EV_ACTION,
	}, 1)
	_assert(first != null and second != null, "phải tạo được hai nhiệm vụ thử")
	_assert(Missions.unread_count(actor) == 2,
		"hai nhiệm vụ vừa nhận phải cùng được đếm là chưa đọc")

	var host := Control.new()
	host.size = Vector2(1600.0, 900.0)
	add_child(host)
	var board := MissionBoard.new()
	host.add_child(board)
	board.setup(actor)
	board.show_board()
	await get_tree().process_frame

	_assert(board.find_child("UnreadMissionCount", true, false) != null,
		"tab Tất cả phải có badge số nhiệm vụ mới")
	var markers := board.find_children("UnreadMissionMarker", "Label", true, false)
	_assert(markers.size() == 2, "mỗi ô nhiệm vụ chưa đọc phải có một dấu MỚI")
	_assert(not first.seen and not second.seen,
		"chỉ mở danh sách không được đánh dấu nhiệm vụ là đã đọc")

	# 1. Đọc chi tiết nhiệm vụ thứ nhất -> số chưa đọc giảm về 1
	board.open_id = first.id
	board.refresh()
	await get_tree().process_frame
	_assert(first.seen and not second.seen and Missions.unread_count(actor) == 1,
		"mở chi tiết chỉ được đánh dấu đúng nhiệm vụ đang đọc")

	# 2. Đọc chi tiết nhiệm vụ thứ hai -> số chưa đọc giảm về 0
	board.open_id = second.id
	board.refresh()
	await get_tree().process_frame
	_assert(first.seen and second.seen and Missions.unread_count(actor) == 0,
		"đọc cả hai nhiệm vụ thì số chưa đọc phải về 0")

	# 3. Nhận nhiệm vụ (AVAILABLE -> ACTIVE) -> trạng thái đổi, thông báo tăng lại
	Missions.accept(actor, first.id, 1)
	_assert(first.status == Mission.Status.ACTIVE and not first.seen,
		"khi nhận nhiệm vụ trạng thái chuyển ACTIVE và seen = false")
	_assert(Missions.unread_count(actor) == 1,
		"trạng thái chuyển ACTIVE phải tăng số thông báo")

	# Xem chi tiết lại -> giảm về 0
	board.open_id = first.id
	board.refresh()
	await get_tree().process_frame
	_assert(first.seen and Missions.unread_count(actor) == 0,
		"đọc chi tiết xong số thông báo về 0")

	# 4. Khi làm xong nhiệm vụ (ACTIVE -> COMPLETED) -> thông báo tăng lại
	Missions.record(actor, Missions.EV_ACTION, 1)
	_assert(first.status == Mission.Status.COMPLETED and not first.seen,
		"nhiệm vụ chuyển sang hoàn thành phải reset trạng thái seen = false")
	_assert(Missions.unread_count(actor) == 1,
		"trạng thái nhiệm vụ thay đổi thì số thông báo phải tăng tương ứng")

	# 5. Nhấn xem chi tiết lại nhiệm vụ vừa hoàn thành -> số thông báo giảm về 0
	board.open_id = first.id
	board.refresh()
	await get_tree().process_frame
	_assert(first.seen and Missions.unread_count(actor) == 0,
		"xem chi tiết nhiệm vụ vừa hoàn thành thì số thông báo giảm lại về 0")

	board.open_id = ""
	board.refresh()
	await get_tree().process_frame
	markers = board.find_children("UnreadMissionMarker", "Label", true, false)
	_assert(markers.is_empty(),
		"đã đọc hết thì không còn marker nào")

	if _failed:
		get_tree().quit(1)
	else:
		print("MISSION_UNREAD_TESTS_OK")
		get_tree().quit(0)


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error("MISSION UNREAD TEST FAILED: %s" % message)
