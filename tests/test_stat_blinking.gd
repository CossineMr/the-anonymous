extends Node


func _ready() -> void:
	I18n.set_locale("vi")
	Game.start_game([
		{"id": "p1", "name": "Người chơi kiểm thử"},
	], 86420, 7)
	var player: Player = Game.players["p1"]

	_test_hunger_blinking(player)
	_test_thirst_blinking(player)
	_test_heart_loss_blinking(player)
	_test_reputation_blinking(player)

	print("ALL_STAT_BLINKING_TESTS_OK")
	get_tree().quit(0)


func _test_hunger_blinking(player: Player) -> void:
	player.hunger = 50
	player.thirst = 0
	player.life = Player.LIFE_MAX
	var vitals := VitalBars.new()
	add_child(vitals)
	vitals.setup(player)

	assert(not vitals.is_processing(), "Khi đói <= 75 và không có cảnh báo, không được bật process")
	assert(not vitals._should_process(), "Đói <= 75 không được kích hoạt _should_process")

	# Tăng đói lên 76 (> 75)
	player.hunger = 76
	vitals.refresh()
	assert(vitals.is_processing(), "Khi đói > 75, phải kích hoạt process để nháy viền")
	assert(vitals._should_process(), "Đói > 75 phải thỏa mãn _should_process")

	# Cho trôi hết hoạt ảnh
	vitals._process(VitalBars.EASE_SECONDS + 0.1)
	assert(vitals.is_processing(), "Đói vẫn > 75 sau khi trôi xong thì vẫn phải tiếp tục nháy")

	# Giảm đói về 70 (<= 75)
	player.hunger = 70
	vitals.refresh()
	vitals._process(VitalBars.EASE_SECONDS + 0.1)
	assert(not vitals.is_processing(), "Khi đói giảm về <= 75 và trôi xong, phải dừng nháy và tắt process")
	assert(not vitals._should_process(), "Đói <= 75 không còn thỏa mãn _should_process")

	vitals.queue_free()


func _test_thirst_blinking(player: Player) -> void:
	player.hunger = 0
	player.thirst = 30
	player.life = Player.LIFE_MAX
	var vitals := VitalBars.new()
	add_child(vitals)
	vitals.setup(player)

	assert(not vitals.is_processing(), "Khi khát <= 75, không được bật process")

	# Tăng khát lên 80 (> 75)
	player.thirst = 80
	vitals.refresh()
	assert(vitals.is_processing(), "Khi khát > 75, phải kích hoạt process để nháy viền")
	assert(vitals._should_process(), "Khát > 75 phải thỏa mãn _should_process")

	# Giảm khát về 75 (<= 75)
	player.thirst = 75
	vitals.refresh()
	vitals._process(VitalBars.EASE_SECONDS + 0.1)
	assert(not vitals.is_processing(), "Khi khát giảm về <= 75 và trôi xong, phải dừng nháy")
	assert(not vitals._should_process(), "Khát <= 75 không còn thỏa mãn _should_process")

	vitals.queue_free()


func _test_heart_loss_blinking(player: Player) -> void:
	player.hunger = 0
	player.thirst = 0
	player.life = Player.LIFE_MAX
	var vitals := VitalBars.new()
	add_child(vitals)
	vitals.setup(player)

	assert(not vitals.is_processing(), "Ban đầu đầy tim, không được bật process")
	assert(vitals._heart_blink_timer == 0.0, "Timer nháy tim ban đầu phải bằng 0")

	# Mất 1 tim (từ 300 về 200)
	player.life = 200
	vitals.refresh()
	assert(vitals._heart_blink_timer == VitalBars.HEART_BLINK_DURATION,
		"Mất tim phải kích hoạt timer đúng 3 giây")
	assert(vitals.is_processing(), "Mất tim phải bật process để chạy hiệu ứng nháy 3s")

	# Chạy 1.5 giây
	vitals._process(1.5)
	assert(is_equal_approx(vitals._heart_blink_timer, 1.5),
		"Sau 1.5s timer phải còn đúng 1.5s")
	assert(vitals.is_processing(), "Trong thời gian 3s mất tim, process vẫn phải chạy")

	# Chạy tiếp 1.6 giây (tổng > 3s)
	vitals._process(1.6)
	assert(vitals._heart_blink_timer == 0.0, "Hết 3s timer phải về 0")
	assert(not vitals.is_processing(), "Hết 3s nháy tim và không còn cảnh báo khác, process phải tắt")

	vitals.queue_free()


func _test_reputation_blinking(player: Player) -> void:
	player.reputation = 50
	var wallet := WalletRow.new()
	add_child(wallet)
	wallet.setup(player)

	assert(not wallet.is_processing(), "Uy tín >= 25 không được bật process")
	assert(not wallet._should_process(), "Uy tín >= 25 không được thỏa mãn _should_process")

	# Giảm uy tín xuống 20 (< 25)
	player.reputation = 20
	wallet.refresh()
	assert(wallet.is_processing(), "Uy tín < 25 phải bật process để nháy viền")
	assert(wallet._should_process(), "Uy tín < 25 phải thỏa mãn _should_process")

	# Tăng uy tín lên 30 (>= 25)
	player.reputation = 30
	wallet.refresh()
	wallet._process(0.016)
	assert(not wallet.is_processing(), "Uy tín tăng lên >= 25 phải tắt nháy và tắt process")
	assert(not wallet._should_process(), "Uy tín >= 25 không còn thỏa mãn _should_process")

	wallet.queue_free()
