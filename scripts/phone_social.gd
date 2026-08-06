class_name PhoneSocial
extends VBoxContainer

## Ứng dụng FLOW, hai mục tách bạch:
##
##   NEWS   — tin của thành phố: tin hệ thống và tin do tòa soạn phát hành.
##            Ai mở máy ra cũng thấy đúng bấy nhiêu tin như nhau.
##   BUBBLE — bài do chính người chơi trong ván đăng lên, mới nhất nằm trên.
##
## Bài đã xác minh được đánh dấu rõ, bài chưa xác minh thì không. Đây đúng là
## thứ người chơi phải tự phân biệt, nên giao diện chỉ nêu sự thật về tài khoản
## chứ không phán bài nào thật bài nào giả.

const NEWS := "news"
const BUBBLE := "bubble"

const CARD := Color("#181c24")
const TAB_ON := Color("#1d2836")
const TAB_OFF := Color("#15171d")
const TEXT := Color("#dfe3ea")
const MUTED := Color("#7f838d")
const VERIFIED := Color("#5b9dd9")
const ANON := Color("#c48fd9")
const PLACE := Color("#e0b877")
const LIKES := Color("#9aa0aa")

var player: Player

## Mục đang mở.
var tab: String = NEWS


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

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	tabs.add_child(_tab(NEWS, "NEWS"))
	tabs.add_child(_tab(BUBBLE, "BUBBLE"))
	add_child(tabs)

	var parts := PhoneData.scroll_column()
	add_child(parts[0])
	var column: VBoxContainer = parts[1]

	if tab == NEWS:
		for post: Dictionary in PhoneData.flow().get("news", []):
			column.add_child(_news_card(post))
		return

	var feed: Array = Game.feed
	if feed.is_empty():
		column.add_child(PhoneData.line(tr("Chưa ai đăng gì lên BUBBLE. "
			+ "Bấm chuột phải vào một ô trên bàn ô để kể về nơi đó, hoặc mở nhật ký "
			+ "hoạt động rồi đăng lại một chuyện mình đã trải qua."), MUTED, 11, true))
		return
	for post: Dictionary in feed:
		column.add_child(_bubble_card(post))


## Một cái thẻ tên mục. Mục đang mở thì nền sáng hơn và không bấm được nữa.
func _tab(id: String, label: String) -> Button:
	var button := Button.new()
	button.text = label
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 13)
	button.add_theme_stylebox_override("normal",
		PhoneData.card_style(TAB_ON if tab == id else TAB_OFF))
	button.add_theme_stylebox_override("hover", PhoneData.card_style(TAB_ON))
	button.add_theme_stylebox_override("pressed", PhoneData.card_style(TAB_ON))
	button.add_theme_color_override("font_color", TEXT if tab == id else MUTED)
	button.pressed.connect(func() -> void:
		tab = id
		# Bấm xong là cả trang dựng lại, nên dựng ở khung hình sau để cái nút
		# không tự xoá mình ngay giữa lúc đang xử lý cú bấm.
		call_deferred("_build")
	)
	return button


## Tin của thành phố: có tên tài khoản, có dấu xác minh, có lượt thích.
func _news_card(post: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", PhoneData.card_style(CARD))

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	card.add_child(column)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	head.add_child(PhoneData.line(post.get("author", ""), TEXT, 12))
	if post.get("verified", false):
		head.add_child(PhoneData.line(tr("· đã xác minh"), VERIFIED, 10))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	head.add_child(PhoneData.line(post.get("time", ""), MUTED, 10))
	column.add_child(head)

	column.add_child(PhoneData.line(post.get("handle", ""), MUTED, 10))
	column.add_child(PhoneData.line(post.get("body", ""), TEXT, 12, true))
	column.add_child(PhoneData.line(
		tr("%d lượt thích") % int(post.get("likes", 0)), LIKES, 10))
	return card


## Bài của người chơi: tên người đăng (hoặc dấu ẩn danh), giờ ngày, chỗ được
## nhắc tới nếu người đăng chịu kèm, rồi tới nội dung.
func _bubble_card(post: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", PhoneData.card_style(CARD))

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	card.add_child(column)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	var anonymous: bool = post.get("anonymous", false)
	head.add_child(PhoneData.line(post.get("author", ""),
		ANON if anonymous else TEXT, 12))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	head.add_child(PhoneData.line("%s · %s" % [
		post.get("time", ""), post.get("date", "")], MUTED, 10))
	column.add_child(head)

	var coord: Variant = post.get("coord", null)
	if coord is Vector2i:
		var at: Vector2i = coord
		var place: String = post.get("place", "")
		column.add_child(PhoneData.line("(%d, %d)%s" % [at.x, at.y,
			"" if place.is_empty() else " · %s" % place], PLACE, 10))

	column.add_child(PhoneData.line(post.get("text", ""), TEXT, 12, true))
	return card
