class_name CosAdminPanel
extends VBoxContainer

## Khung kiểm thử COS, CHỈ CHỦ PHÒNG thấy được — xem đầu tệp `Cos` cho luật thật
## của cơ chế. Đây là công cụ dựng riêng để kiểm thử game cho dễ, không phải một
## phần chơi bình thường: nút bật/tắt COS trên máy của chính chủ phòng, và bảng
## dưới ghi lại những đơn đã bị COS thay đổi ở lượt thực thi trước — thứ mà một
## người chơi thật không bao giờ được thấy, đúng như
## điều ràng buộc "người bị nhiễm không được báo gì cả" viết ở đầu `Cos`.
##
## Bấm nút chỉ XẾP LỆNH: có hiệu lực khi chốt lượt, giống mọi việc khác bấm qua
## điện thoại — cần vậy để mọi máy mô phỏng ra đúng cùng một kết quả, xem chú
## thích điều 1 ở đầu `Cos`.

## Người chơi bấm nút kích hoạt gieo COS.
signal infect_requested()
signal cleanse_requested()

const TITLE_COLOR := Color("#e0574f")
const MUTED := Color("#7f838d")
const CLEAN_COLOR := Color("#7fc97f")
const BENT_COLOR := Color("#e0574f")

## Chỉ liệt kê chừng này dòng lệch giá, đỡ chiếm hết cột thông tin.
const MAX_LINES := 15

var player: Player


func setup(player_: Player) -> void:
	player = player_
	add_theme_constant_override("separation", 4)
	# Host mới thấy được khung này — người chơi thường thì cả bàn đấu ẩn hẳn nó
	# đi, không chừa dấu vết nào.
	visible = Lobby.is_host
	refresh()


func refresh() -> void:
	if not visible or player == null:
		return
	for child in get_children():
		remove_child(child)
		child.queue_free()

	add_child(HSeparator.new())
	add_child(PhoneData.line(
		tr("COS · khung kiểm thử (chỉ chủ phòng thấy)"), TITLE_COLOR, 13))

	var infected := Cos.infected(player)
	var status: String
	if infected:
		status = tr("Đã nhiễm từ vòng %d (%d vòng nay).") \
			% [player.phone.cos_since, Cos.age(player, Game.round_number)]
	else:
		status = tr("Máy sạch, chưa nhiễm COS.")
	add_child(PhoneData.line(status, BENT_COLOR if infected else CLEAN_COLOR, 12))

	var button := Button.new()
	button.text = tr("Thoát khỏi nhiễm COS") if infected else tr("Kích hoạt nhiễm COS")
	button.pressed.connect(func() -> void:
		if infected:
			cleanse_requested.emit.call_deferred()
		else:
			infect_requested.emit.call_deferred()
	)
	add_child(button)

	add_child(_change_log())


## Nhật ký chỉ đọc ảnh chụp đã được GameState chốt khi mở lượt mới, không bốc lại
## COS trong lúc giao diện refresh nên nội dung luôn đứng yên suốt lượt.
func _change_log() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	var changes: Array[Dictionary] = Game.cos_last_order_changes
	if changes.is_empty():
		box.add_child(PhoneData.line(
			tr("Lượt thực thi trước COS không thay đổi thông tin đơn hàng nào."),
			MUTED, 11, true))
		return box

	box.add_child(PhoneData.line(
		tr("COS đã thay đổi trong lượt thực thi trước:"),
		MUTED, 11, true))
	var shown := mini(changes.size(), MAX_LINES)
	for i in shown:
		var change: Dictionary = changes[i]
		var before: String = "%d $" % int(change.get("before", 0)) \
			if change.get("field", "") == "price" else String(change.get("before", ""))
		var after: String = "%d $" % int(change.get("after", 0)) \
			if change.get("field", "") == "price" else String(change.get("after", ""))
		box.add_child(PhoneData.line(
			tr("• %s → %s tại %s · %s → %s") % [
				change.get("from", "Khách"), change.get("to", "quầy"),
				change.get("building", ""), before, after], BENT_COLOR, 11, true))
	if changes.size() > shown:
		box.add_child(PhoneData.line(
			tr("...và %d thay đổi khác.") % (changes.size() - shown), MUTED, 10))
	return box
