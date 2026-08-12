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

	board.open_id = first.id
	board.refresh()
	await get_tree().process_frame
	_assert(first.seen and not second.seen and Missions.unread_count(actor) == 1,
		"mở chi tiết chỉ được đánh dấu đúng nhiệm vụ đang đọc")

	board.open_id = ""
	board.refresh()
	await get_tree().process_frame
	markers = board.find_children("UnreadMissionMarker", "Label", true, false)
	_assert(markers.size() == 1,
		"quay lại danh sách chỉ nhiệm vụ chưa đọc mới còn dấu chỉ báo")
	var count_label := board.find_child("UnreadMissionCount", true, false) as Label
	_assert(count_label != null and count_label.text == "1",
		"badge cạnh tab Tất cả phải giảm theo số nhiệm vụ còn chưa đọc")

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
