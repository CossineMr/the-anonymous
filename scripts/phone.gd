class_name Phone
extends RefCounted

## Điện thoại của nhân vật. Đầu ván máy sạch: chưa có tin nhắn, chưa có liên
## hệ nào. Đây là nơi các giai đoạn sau gắn tin nhắn, đường dẫn đáng ngờ và
## thông báo chính thức vào.

## Pin còn lại, tính theo phần trăm. Mỗi lượt trôi qua thì hao một ít.
##
## Hiện chưa có cách sạc lại và cạn pin cũng chưa gây hậu quả gì — đây mới là
## phần hiển thị, luật của nó chờ thiết kế.
const BATTERY_FULL := 100
const BATTERY_PER_ROUND := 1
const BATTERY_LOW := 20

var battery: int = BATTERY_FULL

## Mỗi tin nhắn: { "from": String, "body": String, "day": int, "time": String }
var messages: Array[Dictionary] = []

## Mỗi liên hệ: { "name": String, "note": String }
var contacts: Array[Dictionary] = []

## Id các ứng dụng đã cài.
var apps: Array[String] = []


## Hao pin sau một lượt. Gọi trong Giai đoạn Thực thi nên máy nào cũng ra cùng
## một con số.
func drain(amount: int = BATTERY_PER_ROUND) -> void:
	battery = clampi(battery - amount, 0, BATTERY_FULL)


## Sạc thêm pin sau một lượt. Cắm sạc thì lượt ấy KHÔNG hao: chỗ này thay hẳn
## cho `drain()` chứ không cộng thêm vào sau nó, nên một lượt qua đêm trong nhà
## trọ được đúng chừng này phần trăm chứ không phải chừng này trừ đi phần hao.
func charge(amount: int) -> void:
	battery = clampi(battery + amount, 0, BATTERY_FULL)


func battery_low() -> bool:
	return battery <= BATTERY_LOW


func receive(sender: String, body: String, day: int, time: String) -> void:
	messages.append({"from": sender, "body": body, "day": day, "time": time})


func unread_count() -> int:
	return messages.size()
