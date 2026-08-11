class_name CosAdminPanel
extends VBoxContainer

## Khung kiểm thử COS, CHỈ CHỦ PHÒNG thấy được — xem đầu tệp `Cos` cho luật thật
## của cơ chế. Đây là công cụ dựng riêng để kiểm thử game cho dễ, không phải một
## phần chơi bình thường: nút kích hoạt gieo COS thẳng vào máy của chính chủ
## phòng, và bảng dưới liệt kê những giá NgonGo đang bị bẻ NGAY LÚC NÀY theo góc
## nhìn của họ — thứ mà một người chơi thật không bao giờ được thấy, đúng như
## điều ràng buộc "người bị nhiễm không được báo gì cả" viết ở đầu `Cos`.
##
## Bấm nút chỉ XẾP LỆNH: có hiệu lực khi chốt lượt, giống mọi việc khác bấm qua
## điện thoại — cần vậy để mọi máy mô phỏng ra đúng cùng một kết quả, xem chú
## thích điều 1 ở đầu `Cos`.

## Người chơi bấm nút kích hoạt gieo COS.
signal infect_requested()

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
	button.text = tr("Kích hoạt nhiễm COS")
	button.disabled = infected
	button.pressed.connect(func() -> void: infect_requested.emit.call_deferred())
	add_child(button)

	add_child(_scan_box(infected))


## Bảng dò giá: so giá NgonGo NHƯ MÁY NÀY ĐỌC ĐƯỢC với giá thật, liệt kê những
## món đang lệch. Chạy đúng qua `Cos.price_seen()` — hàm thật mà app đồ ăn dùng
## — nên đây là con số CHÍNH XÁC người chơi sẽ thấy, không phải một phép đoán.
func _scan_box(infected: bool) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	if not infected:
		box.add_child(PhoneData.line(
			tr("Máy sạch thì không có giá nào bị bẻ."), MUTED, 11, true))
		return box

	var lines: Array[String] = []
	for item: Dictionary in PhoneData.listing():
		var id: String = item.get("id", "")
		var real := int(item.get("price", 0))
		var seen := Cos.price_seen(player, Cos.goods_key(id), real)
		if seen == real:
			continue
		var diff := seen - real
		var diff_text := "+%d" % diff if diff >= 0 else "%d" % diff
		lines.append(tr("• %s: bạn đọc %d $, giá thật %d $ (lệch %s $)")
			% [item.get("name", id), seen, real, diff_text])

	if lines.is_empty():
		box.add_child(PhoneData.line(
			tr("Vòng này chưa món nào trên Ngon Go bị bẻ giá — thử vòng sau."),
			MUTED, 11, true))
		return box

	box.add_child(PhoneData.line(
		tr("Giá trên Ngon Go đang bị bẻ NGAY LÚC NÀY, theo máy chủ phòng:"),
		MUTED, 11, true))
	var shown := mini(lines.size(), MAX_LINES)
	for i in shown:
		box.add_child(PhoneData.line(lines[i], BENT_COLOR, 11, true))
	if lines.size() > shown:
		box.add_child(PhoneData.line(
			tr("...và %d món khác.") % (lines.size() - shown), MUTED, 10))
	return box
