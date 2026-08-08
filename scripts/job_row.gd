class_name JobRow
extends Control

## Hai dòng nói về công việc của người chơi cục bộ: nghề đang làm kèm mức lương
## mỗi lượt, rồi tới điểm uy tín nghề nghiệp.
##
## Uy tín nghề chỉ có nghĩa khi đang đi làm nên dòng thứ hai biến mất lúc thất
## nghiệp, và cả hàng co lại còn một dòng. Người đã mất việc thì vẫn được ghi
## nhận là người cũ của nghề đó — thất nghiệp nhưng không phải chưa từng đi làm.
##
## Luật đằng sau hai con số này nằm trong chú thích hiện ra khi rê chuột: rê vào
## dòng nào thì đọc đúng luật của dòng ấy.

const JOB_COLOR := Color("#9fd39f")
const IDLE_COLOR := Color("#8a8d94")

## Dòng "cựu <nghề>" viết mờ hơn tên nghề để không tranh chỗ với nó.
const NOTE_COLOR := Color("#6d717c")

const WAGE_COLOR := Color("#e8c96a")
const CAREER_COLOR := Color("#9fd39f")

## Uy tín nghề chạm đáy: lương bị cắt, sắp mất việc.
const CRITICAL_COLOR := Color("#e0574f")

## Uy tín nghề chạm đỉnh: đủ điều kiện ứng cử thăng chức.
const PEAK_COLOR := Color("#f0c674")

## Ô chưa đầy của thanh uy tín nghề, lấy đúng màu thanh đói khát cho đồng bộ.
const EMPTY_COLOR := Color("#282a31")

const ICON_SIZE := 15.0
const ICON_GAP := 6.0
const ROW_HEIGHT := 18.0
const ROW_GAP := 4.0
const FONT_SIZE := 13

## Đủ chỗ cho nhãn dài nhất của cả hai ngôn ngữ.
const LABEL_WIDTH := 82.0

## Đủ chỗ cho "120 $ mỗi lượt" và bản tiếng Anh của nó.
const WAGE_WIDTH := 104.0
const SCORE_WIDTH := 34.0

const PIP_HEIGHT := 9.0
const PIP_GAP := 3.0

var player: Player


func setup(player_: Player) -> void:
	player = player_
	mouse_filter = Control.MOUSE_FILTER_PASS
	refresh()


func refresh() -> void:
	# Hàng cao một hay hai dòng tuỳ người chơi đã có việc hay chưa.
	custom_minimum_size = Vector2(0.0,
		ROW_HEIGHT * 2.0 + ROW_GAP if _has_job() else ROW_HEIGHT)
	queue_redraw()


func _has_job() -> bool:
	return player != null and player.has_job()


## Rê vào dòng nào thì giải thích đúng dòng ấy: trên là nghề và lương, dưới là
## uy tín nghề nghiệp.
func _get_tooltip(at_position: Vector2) -> String:
	if player == null:
		return ""
	if not _has_job() or at_position.y < ROW_HEIGHT + ROW_GAP * 0.5:
		return _job_tooltip()
	return _career_tooltip()


func _job_tooltip() -> String:
	if not _has_job():
		var lines := tr("Bạn chưa có việc làm — nhà nước trợ cấp %d $ mỗi %d lượt.") \
			% [Player.SUBSIDY, Player.SUBSIDY_EVERY]
		lines += "\n" + tr("Tới ô Trường học, Tòa soạn hay Quán ăn để tìm một công việc.")
		if not player.former_job.is_empty():
			var was := tr(Catalog.shared().job_name(player.former_job))
			if player.former_job == RestaurantEvent.JOB:
				return lines + "\n\n" + tr("Bạn từng là %s. Hợp đồng ở quán đã khép lại, và quán không nhận lại người cũ.") % was
			if player.has_flag(SchoolEvent.BANNED_FLAG):
				lines += "\n\n" + tr("Bạn từng là %s nhưng đã bị cho thôi việc, và không bao giờ quay lại nghề đó được nữa.") % was
			else:
				lines += "\n\n" + tr("Bạn từng là %s và đã đi trọn nhiệm kỳ của mình. Nơi cũ vẫn mở cửa đón bạn ghé thăm, nhưng chặng đường ấy thì đã khép lại.") % was
		return lines

	var text := tr("%s — mỗi lượt bạn nhận %d $ tiền lương.") \
		% [tr(Catalog.shared().job_name(player.job)), Game.wage_of(player)]
	text += "\n" + tr("Đã có việc thì thôi nhận trợ cấp thất nghiệp %d $ mỗi %d lượt.") \
		% [Player.SUBSIDY, Player.SUBSIDY_EVERY]
	if Game.wage_of(player) < player.salary:
		text += "\n\n" + tr("Uy tín nghề đang ở mức cảnh báo nên lương bị cắt từ %d $ xuống %d $.") \
			% [player.salary, Game.wage_of(player)]
	if player.job_level >= 2:
		text += "\n\n" + tr("Bạn đang ở bậc chủ chốt của nghề này.")
	return text


func _career_tooltip() -> String:
	var text := tr("Uy tín nghề nghiệp: %d/%d — cách bạn cư xử trong những tình huống ở nơi làm việc.") \
		% [player.career, Game.career_max_of(player)]
	# Quán ăn chấm bằng tay nghề trên bếp chứ không chấm từng tình huống, và nghề
	# này không có bậc nào để thăng, nên luật của nó phải nói riêng.
	if player.job == RestaurantEvent.JOB:
		text += "\n\n" + tr("Mỗi ca làm ở quán chấm theo bốn lần canh lửa: 300–400 điểm cộng 1, 200–300 giữ nguyên, 100–200 trừ 1, dưới 100 trừ 2.")
		text += "\n" + tr("Xử lý đơn đúng cộng 1, báo sai thanh toán nhầm hoặc cho lọt đơn lệch thì trừ 1.")
		text += "\n" + tr("Còn %d điểm trở xuống: lương bị cắt một nửa.") \
			% Game.career_warning_of(player)
		text += "\n" + tr("Xuống dưới 0: bạn bị cho thôi việc ngay trong ca, mất %d điểm uy tín công dân và quán không nhận lại.") \
			% int(RestaurantEvent.work().get("fired_reputation", 15))
		text += "\n" + tr("Giữ đủ %d điểm tới hết hợp đồng: chủ quán mời bạn ở lại thêm %d lượt.") \
			% [Game.career_max_of(player), RestaurantEvent.extension_turns()]
		return text
	text += "\n\n" + tr("Cư xử đúng cộng 1 điểm, hơi đúng thì giữ nguyên, cư xử sai trừ 1 điểm.")
	text += "\n" + tr("Còn %d điểm: lương bị cắt xuống %d $ mỗi lượt.") \
		% [SchoolEvent.career_warning(), SchoolEvent.warning_wage()]
	text += "\n" + tr("Hết điểm: lượt sau bạn bị cho thôi việc, mất %d điểm uy tín công dân và vĩnh viễn không quay lại nghề này được nữa.") \
		% int(SchoolEvent.teaching().get("fired_reputation", 40))
	text += "\n" + tr("Đủ %d điểm: nơi làm việc sẽ mời bạn ứng cử thăng chức.") \
		% SchoolEvent.career_max()
	return text


func _draw() -> void:
	if player == null:
		return
	_draw_job_row()
	if _has_job():
		_draw_career_row(ROW_HEIGHT + ROW_GAP)


## Dòng trên: nghề đang làm và lương mỗi lượt. Thất nghiệp thì bỏ trống phần
## lương, và nếu từng đi làm thì ghi thêm mình là người cũ của nghề đó.
func _draw_job_row() -> void:
	var font := get_theme_default_font()
	var baseline := ROW_HEIGHT * 0.5 + float(FONT_SIZE) * 0.36
	var color := JOB_COLOR if _has_job() else IDLE_COLOR
	Glyph.draw_glyph(self, "wrench",
		Rect2(0.0, (ROW_HEIGHT - ICON_SIZE) * 0.5, ICON_SIZE, ICON_SIZE), color)

	var left := ICON_SIZE + ICON_GAP
	var title := tr(Catalog.shared().job_name(player.job)) if _has_job() else tr("Thất nghiệp")
	var room := maxf(size.x - WAGE_WIDTH - left, 40.0)
	draw_string(font, Vector2(left, baseline), title,
		HORIZONTAL_ALIGNMENT_LEFT, room, FONT_SIZE, color)

	if _has_job():
		draw_string(font, Vector2(size.x - WAGE_WIDTH, baseline),
			tr("%d $ mỗi lượt") % Game.wage_of(player),
			HORIZONTAL_ALIGNMENT_RIGHT, WAGE_WIDTH, FONT_SIZE,
			CRITICAL_COLOR if Game.wage_of(player) < player.salary else WAGE_COLOR)
		return

	if player.former_job.is_empty():
		return
	# Chú thích "cựu ..." nối ngay sau chữ Thất nghiệp nên phải tự đo bề ngang
	# của chữ trước đó chứ không có cột cố định nào để bám.
	var used := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	draw_string(font, Vector2(left + used + ICON_GAP, baseline),
		tr("· cựu %s") % tr(Catalog.shared().job_name(player.former_job)),
		HORIZONTAL_ALIGNMENT_LEFT, maxf(size.x - left - used - ICON_GAP, 20.0),
		FONT_SIZE, NOTE_COLOR)


## Dòng dưới: thang uy tín nghề nghiệp, mỗi điểm một ô vuông.
func _draw_career_row(y: float) -> void:
	var font := get_theme_default_font()
	var baseline := y + ROW_HEIGHT * 0.5 + float(FONT_SIZE) * 0.36
	var total := Game.career_max_of(player)
	var color := CAREER_COLOR
	if player.career <= Game.career_warning_of(player):
		color = CRITICAL_COLOR
	elif player.career >= total:
		color = PEAK_COLOR

	Glyph.draw_glyph(self, "medal",
		Rect2(0.0, y + (ROW_HEIGHT - ICON_SIZE) * 0.5, ICON_SIZE, ICON_SIZE), color)

	var left := ICON_SIZE + ICON_GAP
	draw_string(font, Vector2(left, baseline), tr("Uy tín nghề"),
		HORIZONTAL_ALIGNMENT_LEFT, LABEL_WIDTH, FONT_SIZE, color)

	var bar_x := left + LABEL_WIDTH
	var bar_width := maxf(size.x - SCORE_WIDTH - bar_x, 20.0)
	var bar_top := y + (ROW_HEIGHT - PIP_HEIGHT) * 0.5
	var step := (bar_width + PIP_GAP) / float(maxi(total, 1))
	for i in total:
		var pip := Rect2(bar_x + float(i) * step, bar_top, step - PIP_GAP, PIP_HEIGHT)
		draw_rect(pip, color if i < player.career else EMPTY_COLOR)

	draw_string(font, Vector2(size.x - SCORE_WIDTH, baseline),
		"%d/%d" % [maxi(player.career, 0), total],
		HORIZONTAL_ALIGNMENT_RIGHT, SCORE_WIDTH, FONT_SIZE, color)
