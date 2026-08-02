class_name Phone
extends RefCounted

## Điện thoại của nhân vật. Đầu ván máy sạch: chưa có tin nhắn, chưa có liên
## hệ nào. Đây là nơi các giai đoạn sau gắn tin nhắn, đường dẫn đáng ngờ và
## thông báo chính thức vào.

## Mỗi tin nhắn: { "from": String, "body": String, "day": int, "time": String }
var messages: Array[Dictionary] = []

## Mỗi liên hệ: { "name": String, "note": String }
var contacts: Array[Dictionary] = []

## Id các ứng dụng đã cài.
var apps: Array[String] = []


func receive(sender: String, body: String, day: int, time: String) -> void:
	messages.append({"from": sender, "body": body, "day": day, "time": time})


func unread_count() -> int:
	return messages.size()
