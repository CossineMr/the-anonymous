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

## Lượt mà COS bắt đầu trú trong máy này, 0 khi máy còn sạch.
##
## Nằm ở điện thoại chứ không ở nhân vật vì COS trú trong THIẾT BỊ, không phải
## trong người. Nó là một phần của mô phỏng nên máy nào cũng dựng ra như nhau,
## không phải gửi gì qua mạng.
##
## Con số này KHÔNG bao giờ được đi ra giao diện của chính chủ máy: người bị nhiễm
## không được báo gì cả. Xem `Cos`.
var cos_since: int = 0

## Trạng thái dịch vụ Tự kiểm tra COS trong ReportCOS. Yêu cầu ở lượt n được
## trả ở lượt n+1; lần tiếp theo chỉ được đăng ký từ n+3.
var cos_self_scan_result_round: int = 0
var cos_self_scan_available_round: int = 0
var cos_self_scan_result: Dictionary = {}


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
