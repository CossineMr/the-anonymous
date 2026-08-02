class_name WorldState
extends RefCounted

## Trạng thái chung của thành phố: thời gian, thời tiết và các cờ diễn biến.
##
## Đầu ván thành phố ở trạng thái hoà bình: chưa có sự kiện ngẫu nhiên, chưa
## có thiên tai, chưa có tin giả, chưa có NPC khả nghi, COS chưa ra mặt và mọi
## hệ thống đều chạy bình thường.

const START_DAY := 1
const START_HOUR := 7
const START_MINUTE := 0

const SYSTEM_NORMAL := "bình thường"

var day: int = START_DAY
var hour: int = START_HOUR
var minute: int = START_MINUTE

var weather_id: String = ""
var weather_name: String = ""
var weather_description: String = ""

## Cờ diễn biến, tất cả đều tắt khi bắt đầu ván.
var random_events_enabled: bool = false
var disaster_active: bool = false
var fake_news_active: bool = false
var suspicious_npc_present: bool = false
var cos_acted_publicly: bool = false

## Tình trạng các hệ thống của thành phố.
var city_systems: Dictionary = {
	"power": SYSTEM_NORMAL,
	"water": SYSTEM_NORMAL,
	"network": SYSTEM_NORMAL,
	"transport": SYSTEM_NORMAL,
}


## Khởi tạo thế giới ở trạng thái đầu ván. Thời tiết bốc theo hạt giống nên
## mọi máy trong cùng ván nhận cùng một kiểu thời tiết.
static func create(rng: RandomNumberGenerator, catalog: Catalog) -> WorldState:
	var world := WorldState.new()
	world.weather_id = catalog.pick_weather(rng)
	var entry := catalog.weather_entry(world.weather_id)
	world.weather_name = entry.get("name", world.weather_id)
	world.weather_description = entry.get("description", "")
	return world


## "07:00"
func clock_text() -> String:
	return "%02d:%02d" % [hour, minute]


## "Ngày 1 · 07:00"
func time_text() -> String:
	return "Ngày %d · %s" % [day, clock_text()]


## Thành phố có đang yên ổn không: không thiên tai, không tin giả, không có
## hệ thống nào trục trặc.
func is_peaceful() -> bool:
	if disaster_active or fake_news_active or suspicious_npc_present or cos_acted_publicly:
		return false
	for status: String in city_systems.values():
		if status != SYSTEM_NORMAL:
			return false
	return true


func advance_minutes(amount: int) -> void:
	minute += amount
	hour += minute / 60
	minute = minute % 60
	day += hour / 24
	hour = hour % 24
