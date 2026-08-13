class_name PlayerAvatar
extends Control

## Avatar một người chơi trong bảng cả bàn.
##
## Viền đỏ là còn đang suy nghĩ, viền xanh là đã chốt lượt — nhìn lướt qua là
## biết còn phải chờ ai. Chỉ nêu vậy thôi: vị trí và nghề nghiệp của người khác
## vẫn là thông tin không được để lộ, đúng như trên bản đồ.

enum State {
	THINKING,  ## Chưa chốt lượt
	CONFIRMED, ## Đã chốt lượt
	GONE,      ## Đang mất kết nối giữa ván — không chủ ý rời, chỉ đang vắng
	OUT,       ## Đã mất trái tim cuối cùng và bị loại
}

const FILL_RADIUS := 15.5

## Khe tối giữa mặt avatar và viền trạng thái, để viền đỏ hay xanh vẫn đọc
## được kể cả khi màu quân của người đó cũng đỏ hoặc xanh.
const GAP_RADIUS := 17.5
const GAP_WIDTH := 2.5
const BACKDROP := Color("#16171c")

const RING_RADIUS := 20.0
const RING_WIDTH := 3.0

const RING_THINKING := Color("#e0574f")
const RING_CONFIRMED := Color("#6fc46f")
const RING_GONE := Color("#44464e")

## Người bị loại: viền màu của điểm mạng đã cạn, không phải màu xám của người
## rời phòng — họ vẫn ngồi đó xem, chỉ là hết đường chơi.
const RING_OUT := Color("#7a2b28")

const NAME_COLOR := Color("#9aa0aa")
const SELF_NAME_COLOR := Color("#f0c674")
const INITIAL_COLOR := Color("#0e0f12")

var player: Player
var is_self: bool = false
var state: State = State.THINKING


func setup(player_: Player, is_self_: bool) -> void:
	player = player_
	is_self = is_self_
	custom_minimum_size = Vector2(RING_RADIUS * 2.0 + 16.0, RING_RADIUS * 2.0 + 24.0)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_refresh_tooltip()


func set_state(value: State) -> void:
	if state == value:
		return
	state = value
	_refresh_tooltip()
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh_tooltip()


func _refresh_tooltip() -> void:
	if player == null:
		return
	var who := I18n.text("%s (bạn)" % player.display_name) if is_self else player.display_name
	match state:
		State.CONFIRMED:
			tooltip_text = I18n.text("%s — đã chốt lượt." % who)
		State.GONE:
			tooltip_text = I18n.text("%s — đang mất kết nối. Lượt của họ được tính là đứng yên, " \
				% who + "và cả bàn không phải chờ họ nữa.")
		State.OUT:
			tooltip_text = I18n.text("%s — đã mất trái tim cuối cùng và bị loại khỏi ván." % who)
		_:
			tooltip_text = I18n.text("%s — đang còn suy nghĩ." % who)


func _draw() -> void:
	if player == null:
		return
	var font := get_theme_default_font()
	var center := Vector2(size.x * 0.5, RING_RADIUS + RING_WIDTH * 0.5 + 1.0)
	var gone := state == State.GONE
	var out := state == State.OUT

	# Cả người rời phòng lẫn người bị loại đều tối màu đi: nhìn lướt qua là biết
	# bàn cờ này không còn phải chờ họ nữa.
	var fill := player.color
	if gone or out:
		fill = fill * Color(0.38, 0.38, 0.38, 1.0)
	draw_circle(center, FILL_RADIUS, fill)

	var initial_size := int(FILL_RADIUS * 1.1)
	var box := Rect2(center - Vector2(FILL_RADIUS, FILL_RADIUS),
		Vector2(FILL_RADIUS, FILL_RADIUS) * 2.0)
	draw_string(font, Vector2(box.position.x, center.y + float(initial_size) * 0.36),
		player.initial(), HORIZONTAL_ALIGNMENT_CENTER, box.size.x, initial_size, INITIAL_COLOR)

	draw_arc(center, GAP_RADIUS, 0.0, TAU, 40, BACKDROP, GAP_WIDTH, true)

	var ring := RING_THINKING
	if out:
		ring = RING_OUT
	elif state == State.CONFIRMED:
		ring = RING_CONFIRMED
	elif gone:
		ring = RING_GONE
	draw_arc(center, RING_RADIUS, 0.0, TAU, 40, ring, RING_WIDTH, true)

	var name_color := SELF_NAME_COLOR if is_self else NAME_COLOR
	if gone or out:
		name_color = RING_GONE
	draw_string(font, Vector2(0.0, RING_RADIUS * 2.0 + 16.0), player.display_name,
		HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, name_color)
