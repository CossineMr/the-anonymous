extends Node

## Nhạc nền của ván, phát lặp lại vô tận.
##
## Phải là autoload chứ không nằm trong cảnh, cùng lý do với `Sfx`: đổi cảnh là
## cảnh cũ chết theo, nhạc đang phát sẽ bị cắt ngang giữa chừng.
##
## Trang chủ và sảnh chờ dùng chung một bài — sảnh chờ chưa vào ván nên vẫn
## thuộc không khí "trang chủ". Vào ván đấu mới đổi bài.
##
## Đi qua bus Master nên thanh trượt âm lượng trong Cài đặt điều khiển luôn.

## `var` chứ không `const`: cờ loop bên dưới gán thẳng vào thuộc tính của
## resource, mà GDScript không cho gán vào bất cứ gì bám theo một hằng.
var HOME: AudioStreamMP3 = preload("res://audio/SOUNDTRACK1.mp3")
var MATCH: AudioStreamMP3 = preload("res://audio/SOUNDTRACK2.mp3")

var _player: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	# Tệp mp3 tự lặp lại được, chỉ cần bật cờ này một lần — cả hai bài dùng
	# chung cờ vì đây là thuộc tính của resource, không phải của trình phát.
	HOME.loop = true
	MATCH.loop = true

	_player = AudioStreamPlayer.new()
	add_child(_player)


## Bài của trang chủ và sảnh chờ.
func play_home() -> void:
	_play(HOME)


## Bài của ván đấu.
func play_match() -> void:
	_play(MATCH)


## Đổi bài, trừ khi bài đó đang phát sẵn — không thì mỗi lần dựng lại màn hình
## (đổi ngôn ngữ, mở lại bảng...) nhạc lại giật về đầu bài.
func _play(track: AudioStream) -> void:
	if _player.stream == track and _player.playing:
		return
	_player.stream = track
	_player.play()
