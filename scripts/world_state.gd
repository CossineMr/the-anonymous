class_name WorldState
extends RefCounted

## Trạng thái chung của thành phố: ngày tháng trong game, thời gian ván đã chạy
## ngoài đời và các cờ diễn biến.
##
## Ván nào cũng mở màn vào một ngày bốc ngẫu nhiên của năm 2030, và mỗi lượt
## trôi qua thì lịch nhảy thêm một quãng vài ngày — thành phố sống tiếp trong
## lúc người chơi không nhìn tới.
##
## Đầu ván thành phố ở trạng thái hoà bình: chưa có sự kiện ngẫu nhiên, chưa
## có thiên tai, chưa có tin giả, chưa có NPC khả nghi, COS chưa ra mặt và mọi
## hệ thống đều chạy bình thường.

## Ván nào cũng diễn ra trong năm này.
const YEAR := 2030

const START_HOUR := 7
const START_MINUTE := 0

## Mỗi lượt kết thúc thì lịch nhảy thêm chừng này ngày.
const MIN_DAY_STEP := 1
const MAX_DAY_STEP := 7

const SECONDS_PER_DAY := 86400

## Số ngày của mười hai tháng năm 2030 — không phải năm nhuận.
const DAYS_IN_MONTH: Array[int] = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]

const SYSTEM_NORMAL := "bình thường"

## Số vạch sóng đầy đủ trên thanh trạng thái điện thoại.
const MAX_SIGNAL_BARS := 4

## Hạt giống của ván, dùng để bốc bước nhảy ngày. Mọi máy trong cùng ván nhận
## cùng hạt giống nên đọc ra cùng một cuốn lịch.
var seed_value: int = 0

## Ngày giờ trong game, giữ dưới dạng dấu thời gian Unix để tháng và ngày tự
## cuộn đúng khi cộng thêm ngày.
var timestamp: int = 0

## Mốc bắt đầu ván trên máy này, tính bằng mili giây từ lúc engine chạy. Đây là
## gốc để đo thời gian đã chơi ngoài đời thực.
var started_msec: int = 0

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


## Khởi tạo thế giới ở trạng thái đầu ván. Ngày mở màn bốc theo hạt giống nên
## mọi máy trong cùng ván bắt đầu từ cùng một ngày.
static func create(rng: RandomNumberGenerator, match_seed: int) -> WorldState:
	var world := WorldState.new()
	world.seed_value = match_seed
	var month := rng.randi_range(1, 12)
	world.timestamp = Time.get_unix_time_from_datetime_dict({
		"year": YEAR,
		"month": month,
		"day": rng.randi_range(1, DAYS_IN_MONTH[month - 1]),
		"hour": START_HOUR,
		"minute": START_MINUTE,
		"second": 0,
	})
	world.started_msec = Time.get_ticks_msec()
	return world


## "07:00"
func clock_text() -> String:
	var stamp := Time.get_datetime_dict_from_unix_time(timestamp)
	return "%02d:%02d" % [stamp["hour"], stamp["minute"]]


## "12/03/2030"
func date_text() -> String:
	var stamp := Time.get_datetime_dict_from_unix_time(timestamp)
	return "%02d/%02d/%d" % [stamp["day"], stamp["month"], stamp["year"]]


## "12/03/2030 · 07:00"
func time_text() -> String:
	return "%s · %s" % [date_text(), clock_text()]


## Một giờ giấc bốc ngẫu nhiên trong ngày hôm nay, dạng "14:37".
##
## Nhật ký hoạt động dùng nó để đóng dấu giờ cho từng việc: người chơi không
## theo dõi đồng hồ trong ngày, chỉ nhớ mang máng là chuyện xảy ra lúc nào.
## Giờ giấc bốc từ RNG bên gọi truyền vào, nên hai người cùng dự một việc thì
## chỉ cần đưa cùng một bộ sinh là ra cùng một giờ.
func stamp_within_day(rng: RandomNumberGenerator) -> String:
	return "%02d:%02d" % [rng.randi_range(0, 23), rng.randi_range(0, 59)]


## Ván này đã chạy bao nhiêu giây ngoài đời thực.
func elapsed_seconds() -> int:
	return int((Time.get_ticks_msec() - started_msec) / 1000)


## Thời gian đã chơi tính từ lúc ván bắt đầu: "04:21", hoặc "1:04:21" khi đã
## quá một giờ.
func elapsed_text() -> String:
	var total := elapsed_seconds()
	var hours := total / 3600
	var minutes := (total % 3600) / 60
	var seconds := total % 60
	if hours > 0:
		return "%d:%02d:%02d" % [hours, minutes, seconds]
	return "%02d:%02d" % [minutes, seconds]


## Lịch nhảy tới sau khi lượt `finished_round` khép lại.
##
## Bước nhảy tính thẳng từ hạt giống ván và số vòng chứ không rút từ một dòng
## ngẫu nhiên chạy dài, nên máy nào gọi trước gọi sau cũng ra cùng một ngày.
func advance_after_round(finished_round: int) -> void:
	timestamp += day_step(finished_round) * SECONDS_PER_DAY


## Số ngày trôi qua sau một lượt cụ thể.
func day_step(finished_round: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:ngay:%d" % [seed_value, finished_round])
	return rng.randi_range(MIN_DAY_STEP, MAX_DAY_STEP)


## Thành phố có đang yên ổn không: không thiên tai, không tin giả, không có
## hệ thống nào trục trặc.
func is_peaceful() -> bool:
	if disaster_active or fake_news_active or suspicious_npc_present or cos_acted_publicly:
		return false
	for status: String in city_systems.values():
		if status != SYSTEM_NORMAL:
			return false
	return true


## Số vạch sóng mà điện thoại trong thành phố bắt được lúc này. Mạng chạy bình
## thường thì đầy vạch; hệ thống trục trặc thì chỉ còn lay lắt một vạch.
func signal_bars() -> int:
	return MAX_SIGNAL_BARS if city_systems.get("network", "") == SYSTEM_NORMAL else 1


func advance_minutes(amount: int) -> void:
	timestamp += amount * 60
