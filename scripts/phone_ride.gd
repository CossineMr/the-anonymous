class_name PhoneRide
extends VBoxContainer

## Ứng dụng gọi xe ViVu: đặt một chuyến của dịch vụ tài xế online để đi thay vì
## cuốc bộ.
##
## Ứng dụng không tự chọn đường giúp người chơi. Bấm gọi xe là máy gập lại và
## bàn ô chuyển sang chế độ vẽ lộ trình: người chơi tự kéo đường đi tới điểm
## đến, mỗi ô nối thêm là thêm một khoản tiền, và bút dừng lại ngay chỗ ví hết
## kham nổi.
##
## Thứ tự trên màn hình đi từ việc cần làm xuống phần giải thích: tên hãng, giá
## cước, rồi nút gọi xe ngay tầm mắt, mấy dòng cặn kẽ để xuống dưới cùng. Nút
## phải nằm ngay dưới cái giá vừa đọc chứ không bị đẩy xuống tận đáy máy.

## Người chơi bấm gọi xe, xin bàn ô cho vẽ lộ trình.
signal call_ride()

const BRAND_NAME := "ViVu"

const CARD := Color("#181c24")
const HEAD := Color("#12332e")
const TEXT := Color("#dfe3ea")
const MUTED := Color("#7f838d")
const PRICE := Color("#e8c96a")
const BRAND := Color("#3fbfae")

var player: Player


func setup(player_: Player) -> void:
	player = player_
	_build()


func refresh() -> void:
	_build()


func _build() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	add_theme_constant_override("separation", 8)

	var money := player.money if player != null else 0
	var busy := player != null and player.is_busy()

	# --- Tên hãng ---
	var head := PanelContainer.new()
	head.add_theme_stylebox_override("panel", PhoneData.card_style(HEAD))
	var head_column := VBoxContainer.new()
	head_column.add_theme_constant_override("separation", 2)
	head_column.add_child(PhoneData.line(BRAND_NAME, BRAND, 20))
	head_column.add_child(PhoneData.line(
		tr("Tài xế online · có mặt khắp thành phố"), MUTED, 10))
	head.add_child(head_column)
	add_child(head)

	# --- Giá cước và ví ---
	var fare := PanelContainer.new()
	fare.add_theme_stylebox_override("panel", PhoneData.card_style(CARD))
	var fare_row := HBoxContainer.new()
	fare_row.add_theme_constant_override("separation", 8)
	var fare_left := VBoxContainer.new()
	fare_left.add_theme_constant_override("separation", 2)
	fare_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fare_left.add_child(PhoneData.line(tr("Giá cước"), MUTED, 10))
	var in_cos := CosRecruitment.is_in_recruitment(player)
	var fare_text := tr("Miễn phí (Nhiệm vụ COS)") if in_cos else (tr("%d $ mỗi ô") % Game.RIDE_FARE_PER_TILE)
	fare_left.add_child(PhoneData.line(fare_text, Color("#7fc97f") if in_cos else PRICE, 15))
	fare_row.add_child(fare_left)

	var fare_right := VBoxContainer.new()
	fare_right.add_theme_constant_override("separation", 2)
	fare_right.alignment = BoxContainer.ALIGNMENT_END
	fare_right.add_child(PhoneData.line(tr("Ví của bạn"), MUTED, 10))
	fare_right.add_child(PhoneData.line("%d $" % money, TEXT, 15))
	fare_row.add_child(fare_right)
	fare.add_child(fare_row)
	add_child(fare)

	# --- Nút gọi xe, ngay dưới cái giá vừa đọc ---
	var button := Button.new()
	button.text = tr("Gọi xe · vẽ lộ trình")
	button.custom_minimum_size = Vector2(0.0, 40.0)
	button.disabled = busy or (not in_cos and money < Game.RIDE_FARE_PER_TILE)
	# Bấm xong là cả trang này được dựng lại, nên tín hiệu phải bắn sau khi lượt
	# xử lý phím hiện tại kết thúc — nếu không thì cái nút tự xoá mình giữa chừng.
	button.pressed.connect(func() -> void: call_ride.emit.call_deferred())
	add_child(button)

	var hint := PhoneData.line("", MUTED, 11, true)
	if busy:
		hint.text = tr("Lượt này bạn còn đang dở việc nên chưa gọi xe được.")
	elif in_cos:
		hint.text = tr("Đang làm nhiệm vụ COS: Bạn được miễn phí toàn bộ tiền xe ViVu.")
	elif button.disabled:
		hint.text = tr("Không đủ tiền cho dù chỉ một ô.")
	else:
		hint.text = tr("Ví này đủ cho một chuyến dài nhất %d ô.") % Game.ride_limit(player)
	add_child(hint)

	# --- Phần đọc thêm ---
	var parts := PhoneData.scroll_column()
	add_child(parts[0])
	var column: VBoxContainer = parts[1]
	column.add_child(_card(tr("Bấm gọi xe rồi vẽ lộ trình và điểm đến ngay trên bàn ô."),
		tr("Mỗi ô nối thêm là thêm tiền, và bạn không vẽ được quá số tiền đang có.")))
	column.add_child(_card(
		tr("Ngồi xe thì không tốn sức: quãng đường đi bằng xe không cộng đói và khát."), ""))


func _card(title: String, note: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", PhoneData.card_style(CARD))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	column.add_child(PhoneData.line(title, TEXT, 11, true))
	if not note.is_empty():
		column.add_child(PhoneData.line(note, MUTED, 11, true))
	card.add_child(column)
	return card
