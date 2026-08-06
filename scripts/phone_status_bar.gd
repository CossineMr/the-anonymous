class_name PhoneStatusBar
extends Control

## Thanh trạng thái trên đầu màn hình điện thoại: vạch sóng bên trái, giờ trong
## thành phố ở giữa, mức pin bên phải.
##
## Sóng lấy theo tình trạng hệ thống mạng của cả thành phố, nên lúc mạng trục
## trặc thì máy nào cũng chỉ còn một vạch. Pin là của riêng từng nhân vật.

const TEXT := Color("#c8ccd4")
const MUTED := Color("#585c66")
const LOW := Color("#e0574f")
const FONT_SIZE := 11

const BAR_COUNT := 4
const BAR_WIDTH := 3.0
const BAR_GAP := 2.0
const BAR_MAX_HEIGHT := 11.0

const BATTERY_WIDTH := 22.0
const BATTERY_HEIGHT := 11.0
const BATTERY_TIP := 2.0

## Chừa chỗ cho "100%" bên phải viên pin.
const PERCENT_WIDTH := 40.0

var player: Player


func _draw() -> void:
	var font := get_theme_default_font()
	var baseline := size.y * 0.5 + float(FONT_SIZE) * 0.36

	var bars := Game.world.signal_bars() if Game.world != null else BAR_COUNT
	_draw_signal(bars)

	# Nhãn mạng ngay sau vạch sóng: mất sóng thì nói thẳng ra.
	var label_x := float(BAR_COUNT) * (BAR_WIDTH + BAR_GAP) + 6.0
	draw_string(font, Vector2(label_x, baseline), "5G" if bars >= BAR_COUNT else tr("Chập chờn"),
		HORIZONTAL_ALIGNMENT_LEFT, 60.0, FONT_SIZE, TEXT if bars >= BAR_COUNT else LOW)

	# Giữa thanh là ngày chứ không phải giờ: thành phố đếm thời gian bằng ngày,
	# một lượt trôi qua là vài ngày, nên đồng hồ giờ phút sẽ đứng im mãi ở 07:00.
	# Giờ giấc của từng việc cụ thể thì nằm trong nhật ký hoạt động.
	if Game.world != null:
		draw_string(font, Vector2(0.0, baseline), Game.world.date_text(),
			HORIZONTAL_ALIGNMENT_CENTER, size.x, FONT_SIZE, TEXT)

	_draw_battery(baseline, font)


func _draw_signal(bars: int) -> void:
	var bottom := size.y * 0.5 + BAR_MAX_HEIGHT * 0.5
	for i in BAR_COUNT:
		var height := BAR_MAX_HEIGHT * (0.4 + 0.2 * float(i))
		var rect := Rect2(float(i) * (BAR_WIDTH + BAR_GAP), bottom - height, BAR_WIDTH, height)
		draw_rect(rect, TEXT if i < bars else MUTED)


func _draw_battery(baseline: float, font: Font) -> void:
	var level := player.phone.battery if player != null else Phone.BATTERY_FULL
	var low := player != null and player.phone.battery_low()
	var color := LOW if low else TEXT

	var right := size.x - PERCENT_WIDTH
	var body := Rect2(right - BATTERY_WIDTH - BATTERY_TIP,
		(size.y - BATTERY_HEIGHT) * 0.5, BATTERY_WIDTH, BATTERY_HEIGHT)
	draw_rect(body, color, false, 1.0)
	# Núm nhỏ bên phải viên pin.
	draw_rect(Rect2(body.end.x + 1.0, body.position.y + BATTERY_HEIGHT * 0.3,
		BATTERY_TIP, BATTERY_HEIGHT * 0.4), color)

	var fill := body.grow(-2.0)
	fill.size.x *= clampf(float(level) / float(Phone.BATTERY_FULL), 0.0, 1.0)
	if fill.size.x > 0.0:
		draw_rect(fill, color)

	draw_string(font, Vector2(size.x - PERCENT_WIDTH + 4.0, baseline), "%d%%" % level,
		HORIZONTAL_ALIGNMENT_RIGHT, PERCENT_WIDTH - 4.0, FONT_SIZE, color)
