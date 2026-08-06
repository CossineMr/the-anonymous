class_name PhoneSocial
extends VBoxContainer

## Ứng dụng mạng xã hội: dòng bài đăng đang trôi trong thành phố.
##
## Bài của tài khoản đã xác minh được đánh dấu rõ; bài chưa xác minh thì không.
## Đây đúng là thứ người chơi phải tự phân biệt, nên giao diện chỉ nêu sự thật
## về tài khoản chứ không phán bài nào thật bài nào giả.
##
## Nút đăng bài chưa nối vào luật chơi: gửi tin lên mạng xã hội là một nước đi
## của lượt, phần đó chờ thiết kế.

const CARD := Color("#181c24")
const TEXT := Color("#dfe3ea")
const MUTED := Color("#7f838d")
const VERIFIED := Color("#5b9dd9")
const LIKES := Color("#9aa0aa")

var player: Player


func setup(player_: Player) -> void:
	player = player_
	_build()


func _build() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	add_theme_constant_override("separation", 8)

	var compose := PanelContainer.new()
	compose.add_theme_stylebox_override("panel", PhoneData.card_style(Color("#1d222c")))
	var compose_text := PhoneData.line(
		tr("Đăng bài sẽ mở khi phần gửi tin lên mạng xã hội được nối vào lượt chơi."),
		MUTED, 11, true)
	compose.add_child(compose_text)
	add_child(compose)

	var parts := PhoneData.scroll_column()
	add_child(parts[0])
	for post: Dictionary in PhoneData.social().get("posts", []):
		(parts[1] as VBoxContainer).add_child(_card(post))


func _card(post: Dictionary) -> PanelContainer:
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
