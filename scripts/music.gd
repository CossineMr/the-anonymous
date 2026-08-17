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
var _tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	# Tệp mp3 tự lặp lại được, chỉ cần bật cờ này một lần — cả hai bài dùng
	# chung cờ vì đây là thuộc tính của resource, không phải của trình phát.
	HOME.loop = true
	MATCH.loop = true

	_player = AudioStreamPlayer.new()
	add_child(_player)


## Bài của trang chủ và sảnh chờ.
func play_home(fade_in_sec: float = 0.0) -> void:
	if fade_in_sec > 0.0:
		fade_in(HOME, fade_in_sec)
	else:
		_play(HOME)


## Bài của ván đấu. Mặc định mở to dần trong 2 giây.
func play_match(fade_in_sec: float = 2.0) -> void:
	if fade_in_sec > 0.0:
		fade_in(MATCH, fade_in_sec)
	else:
		_play(MATCH)


## Giảm âm lượng nhạc nền về 0 (-80 dB) rồi dừng phát.
func fade_out(duration: float = 1.5) -> void:
	if not is_instance_valid(_player) or not _player.playing:
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_player, "volume_db", -80.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(func() -> void:
		_player.stop()
		_player.volume_db = 0.0
	)


## Mở to dần một bản nhạc từ -80 dB lên 0 dB trong khoảng thời gian duration.
func fade_in(track: AudioStream, duration: float = 2.0) -> void:
	if not is_instance_valid(_player):
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if _player.stream != track or not _player.playing:
		_player.stream = track
		_player.volume_db = -80.0
		_player.play()
	_tween = create_tween()
	_tween.tween_property(_player, "volume_db", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Dừng phát nhạc ngay lập tức.
func stop() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if is_instance_valid(_player):
		_player.stop()
		_player.volume_db = 0.0


## Đổi bài, trừ khi bài đó đang phát sẵn ở mức âm lượng bình thường.
func _play(track: AudioStream) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_player.volume_db = 0.0
	if _player.stream == track and _player.playing:
		return
	_player.stream = track
	_player.play()
