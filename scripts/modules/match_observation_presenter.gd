class_name MatchObservationPresenter
extends RefCounted

## Trình bày định dạng văn bản RichText khi quan sát các ô trên bàn cờ trong MatchUI.

const EMPTY_TEXT := "[i][color=#8a8d94]%s[/color][/i]"
const EMPTY_HEAD := "[color=#8a8d94]%s[/color]"
const EMPTY_LINE := "Bạn thấy tâm trí mình như làn sương che phủ..."
const FreeSkillCourse = preload("res://scripts/modules/free_skill_course.gd")
const UndergroundTrustExchangeModule = preload(
	"res://scripts/modules/underground_trust_exchange.gd"
)
const SupplyStationModule = preload("res://scripts/modules/supply_station.gd")


static func _tr(source: String) -> String:
	return I18n.text(source)


## Dựng văn bản mô tả khi đang đứng tại ô hiện tại
static func build_here_lines(view: Dictionary, building_offer: bool, building_intro_text: String) -> PackedStringArray:
	var lines: PackedStringArray = []
	if view.get("empty", false):
		lines.append(EMPTY_HEAD % _tr(EMPTY_LINE))
		lines.append(EMPTY_TEXT % I18n.text(view.get("scene", "")))
	else:
		lines.append("[b]%s[/b]" % I18n.text(view.get("place_name", "")))
		lines.append(I18n.text(view.get("scene", "")))

	# Công trình tại đây
	for building: Dictionary in view.get("buildings", []):
		if building.get("name", "") == view.get("place_name", ""):
			continue
		lines.append("")
		lines.append("[color=#8a8d94]%s[/color] [b]%s[/b]"
			% [_tr("Công trình tại đây:"), I18n.text(building.get("name", ""))])
		lines.append(I18n.text(building.get("description", "")))

	# Người chơi cùng ô
	var people: Array = view.get("people", [])
	if not people.is_empty():
		var names: PackedStringArray = []
		for person: Dictionary in people:
			var job: String = I18n.text(person.get("job_name", ""))
			names.append("[color=#%s]%s[/color]%s" % [
				(person.get("color", Color.WHITE) as Color).to_html(false), person.get("name", ""),
				"" if job.is_empty() else " [color=#8a8d94](%s)[/color]" % job
			])
		lines.append("")
		lines.append("[color=#8a8d94]%s[/color] %s" % [_tr("Cùng ô với bạn:"), ", ".join(names)])

	# Trú trong phòng trọ
	var shelter: Dictionary = view.get("shelter", {})
	if shelter.get("inside", false):
		var watching: PackedStringArray = []
		for entry: Dictionary in view.get("watch", []):
			for person: Dictionary in entry.get("people", []):
				watching.append("[color=#%s]%s[/color]" % [
					(person.get("color", Color.WHITE) as Color).to_html(false), person.get("name", "")])
		lines.append("")
		lines.append("[color=#8fd0ff]%s[/color]" % (_tr("Bạn đang trú trong phòng trọ — còn %d lượt thuê.") % shelter.get("left", 0)))
		lines.append("[color=#8a8d94]%s[/color]" % RentHouseEvent.watch_line(watching))
	elif shelter.get("renting", false):
		lines.append("")
		lines.append("[color=#8fd0ff]%s[/color]"
			% (_tr("Bạn còn %d lượt thuê ở nhà trọ, quay lại là vào phòng được.") % shelter.get("left", 0)))

	# Sự kiện đang diễn ra
	var events: Array = view.get("events", [])
	if not events.is_empty():
		lines.append("")
		lines.append("[color=#8a8d94]%s[/color]" % _tr("Đang diễn ra tại đây:"))
		for event: Dictionary in events:
			lines.append("• %s" % I18n.text(event.get("title", event.get("id", ""))))

	# Nhiệm vụ tại đây
	var quests: Array = view.get("quests_here", [])
	if not quests.is_empty():
		lines.append("")
		lines.append("[color=#8a8d94]%s[/color]" % _tr("Nhiệm vụ tại đây:"))
		for quest: Dictionary in quests:
			lines.append("• %s — %s" % [I18n.text(quest.get("title", "")),
				I18n.text(quest.get("source", ""))])

	if building_offer and not building_intro_text.is_empty():
		lines.append("")
		lines.append("[color=#8a8d94]%s[/color]" % I18n.text(building_intro_text))

	# Trạng thái đang mang
	var self_dict: Dictionary = view.get("self", {})
	var alerts: Array = self_dict.get("status_alerts", [])
	if not alerts.is_empty():
		lines.append("")
		lines.append("[color=#d99a9a]%s[/color]" % _tr("Đang mang:"))
		for alert: Dictionary in alerts:
			lines.append("• [color=%s][b]%s[/b][/color] — %s" % [
				alert.get("color", "#d99a9a"), I18n.text(alert.get("name", "")), I18n.text(alert.get("text", ""))])

	return lines


## Dựng văn bản mô tả ô chưa khám phá
static func build_unknown_lines(viewer: Player, pinned_coord: Vector2i, flag_label: String) -> PackedStringArray:
	var lines: PackedStringArray = []
	lines.append("[color=#8a8d94]%s[/color]" % _tr("Vùng chưa khám phá"))
	lines.append(_tr("Bạn chưa từng đặt chân tới ô này nên chưa biết ở đó có gì."))
	if viewer != null:
		var kind := viewer.tile_flag(pinned_coord)
		if not kind.is_empty():
			lines.append("")
			lines.append("[color=#e0b877]%s[/color]" % (
				_tr("Cờ ghi nhớ: %s") % flag_label))
	return lines


## Dựng văn bản mô tả ô nhớ về nơi đã từng đi qua
static func build_remembered_lines(tile: Tile, catalog: Catalog) -> PackedStringArray:
	var lines: PackedStringArray = []
	if tile == null:
		return lines

	if tile.is_empty_place():
		lines.append(EMPTY_HEAD % _tr(EMPTY_LINE))
		lines.append(EMPTY_TEXT % I18n.text(tile.description))
	else:
		lines.append("[color=#8a8d94]%s[/color]" % _tr("Bạn nhớ về nơi này"))
		lines.append("[b]%s[/b]" % I18n.text(tile.display_name))
		lines.append(I18n.text(tile.description))

	if catalog != null:
		for building_id: String in tile.buildings:
			if catalog.building_name(building_id) == tile.display_name:
				continue
			lines.append("")
			lines.append("[color=#8a8d94]%s[/color] [b]%s[/b]"
				% [_tr("Công trình tại đây:"), I18n.text(catalog.building_name(building_id))])

	return lines


## Dựng phần thông tin đặc biệt trên đỉnh (bị loại, bận rộn, COS sabotage, quầy sổ số, limited reward, huy hiệu)
static func build_special_header_lines(viewer: Player, board: Board, pinned_coord: Vector2i, players: Dictionary) -> PackedStringArray:
	var full: PackedStringArray = []
	if viewer == null:
		return full

	if viewer.is_dead():
		full.append("[color=#e0574f]%s[/color]" % _tr("Bạn đã bị loại khỏi ván."))
		full.append("")
		return full
	elif viewer.is_busy():
		full.append("[color=#f0c674]%s[/color]" % I18n.text(Game.busy_reason(viewer)))
		full.append("")

	# Hướng dẫn nhiệm vụ Phá hoại thông tin của COS trong cửa sổ Quản lý thông tin
	var sab_mission := CosRecruitment.active_sabotage_mission(viewer)
	if sab_mission != null and sab_mission.status == Mission.Status.ACTIVE:
		var sel_coord_var: Variant = CosRecruitment.selected_sabotage_coord(viewer)
		if sel_coord_var == null:
			full.append("[color=#f0c674][b]Nhiệm vụ COS:[/b] Hãy chọn một tọa độ trên bàn ô (điều kiện: ô đã khám phá và không chứa sự kiện hay công trình).[/color]")
			full.append("")
		else:
			var coord: Vector2i = sel_coord_var
			var coord_label := Board.coord_label(coord)
			full.append("[color=#9fd39f][b]Nhiệm vụ COS (Đã gán ô %s):[/b] Hãy đăng bài đăng này lên Bubble với chế độ ẩn danh.[/color]" % coord_label)
			full.append("")

	var trap_mission := CosRecruitment.active_trap_mission(viewer)
	if trap_mission != null or viewer.has_flag(CosRecruitment.FLAG_TRAP_REWARD_PENDING):
		var trap := CosRecruitment.assigned_trap(viewer)
		var target_var: Variant = CosRecruitment.selected_sabotage_coord(viewer)
		var target_label := Board.coord_label(target_var) if target_var is Vector2i else "tọa độ được chỉ định"
		if viewer.has_flag(CosRecruitment.FLAG_TRAP_REWARD_PENDING):
			full.append("[color=#9fd39f][b]Nhiệm vụ COS:[/b] Bẫy đã được thiết lập tại %s. Tổ chức sẽ chuyển 170$ vào lượt kế tiếp.[/color]" % target_label)
		else:
			full.append("[color=#f0c674][b]Nhiệm vụ COS — %s:[/b] Đến ô %s và thực hiện hành động 'Thiết lập bẫy'.[/color]" % [trap.get("title", "Thiết lập bẫy"), target_label])
		full.append("")

	# Thông tin Ô sự kiện đặc biệt nếu đang đứng tại ô đặc biệt hoặc ô có huy hiệu
	if board != null and board.in_bounds(pinned_coord) and pinned_coord == viewer.coord:
		var pin_tile := board.tile_at(pinned_coord)
		if pin_tile != null and LotteryStall.is_lottery_tile(pin_tile):
			if LotteryStall.has_participated(viewer):
				full.append("[color=#8a8d98][b]Ô sự kiện đặc biệt — Quầy sổ số:[/b] Bạn đã tham gia thử vận may tại đây (mỗi người chơi chỉ được tham gia 1 lần duy nhất).[/color]")
				full.append("")
			else:
				var free_left := LotteryStall.free_tickets_left(viewer)
				var free_hint := ("Còn %d lượt miễn phí" % free_left) if free_left > 0 else "Vé mua thêm 150 $"
				full.append("[color=#f0c674][b]Ô sự kiện đặc biệt — Quầy sổ số:[/b] Thử vận may với 50 mã số (%s). Kết quả được gửi vào FLOW sau 4 lượt.[/color]" % free_hint)
				full.append("")
		elif pin_tile != null and LimitedReward.is_limited_reward_tile(pin_tile):
			if LimitedReward.has_participated(viewer):
				var col_cnt := LimitedReward.collected_count(viewer)
				if col_cnt >= LimitedReward.TOTAL_BADGES:
					full.append("[color=#7fc97f][b]Ô sự kiện đặc biệt — Chương trình phần thưởng giới hạn:[/b] Bạn đã hoàn thành thu thập đủ 3/3 huy hiệu (thưởng 500 $ trong FLOW).[/color]")
				else:
					full.append("[color=#f0c674][b]Ô sự kiện đặc biệt — Chương trình phần thưởng giới hạn:[/b] Bạn đã tham gia (Đã thu thập %d/%d huy hiệu). Hãy quan sát biểu tượng trên bản đồ để thu thập đủ 3 huy hiệu nhận 500 $.[/color]" % [col_cnt, LimitedReward.TOTAL_BADGES])
				full.append("")
			else:
				var slots := LimitedReward.slots_left(players)
				if slots > 0:
					full.append("[color=#f0c674][b]Ô sự kiện đặc biệt — Chương trình phần thưởng giới hạn:[/b] Chương trình thử thách đặc biệt (Còn %d/2 suất). Bấm 'Vào tìm hiểu' để xem thể lệ và nhận thưởng 500 $.[/color]" % slots)
				else:
					full.append("[color=#8a8d98][b]Ô sự kiện đặc biệt — Chương trình phần thưởng giới hạn:[/b] Chương trình đã đủ 2 người chơi tham gia (Đã hết suất).[/color]")
				full.append("")
		elif pin_tile != null and FreeSkillCourse.is_course_tile(pin_tile):
			if FreeSkillCourse.has_participated(viewer):
				var chosen_id := FreeSkillCourse.chosen_skill_id(viewer)
				var skill_info := FreeSkillCourse.get_skill_info(chosen_id)
				var s_name: String = skill_info.get("name", chosen_id)
				full.append("[color=#7fc97f][b]Ô sự kiện đặc biệt — Khóa học kỹ năng miễn phí:[/b] Bạn đã tham gia và hoàn thành kỹ năng [b]%s[/b].[/color]" % s_name)
				full.append("")
			else:
				var s_left := FreeSkillCourse.skills_left(players)
				if s_left > 0:
					full.append("[color=#f0c674][b]Ô sự kiện đặc biệt — Khóa học kỹ năng miễn phí:[/b] Cơ hội học 1 kỹ năng đặc biệt hoàn toàn miễn phí (Còn %d/%d kỹ năng). Bấm 'Vào tìm hiểu' để chọn học.[/color]" % [s_left, FreeSkillCourse.TOTAL_SKILLS])
				else:
					full.append("[color=#8a8d98][b]Ô sự kiện đặc biệt — Khóa học kỹ năng miễn phí:[/b] Chương trình đã kết thúc (tất cả kỹ năng đã được chọn).[/color]")
				full.append("")
		elif pin_tile != null and UndergroundTrustExchangeModule.is_exchange_tile(pin_tile):
			full.append("[color=#c7b6ff][b]Ô sự kiện đặc biệt — Sàn Tín Nhiệm Ngầm:[/b] Quy đổi hai chiều giữa Tiền và Uy tín công dân. Bấm 'Vào tìm hiểu' để mở sàn giao dịch.[/color]")
			full.append("")
		elif pin_tile != null and SupplyStationModule.is_station_tile(pin_tile):
			var station_state := "Bạn đã nhận quyền lợi của mình." \
				if SupplyStationModule.has_used(viewer) else \
				"Bạn chưa nhận quyền lợi; hãy chọn đúng một trong hai phương án."
			full.append("[color=#9fe0b7][b]Ô sự kiện đặc biệt — Trạm Tiếp Tế:[/b] %s Bấm 'Vào tìm hiểu' để xem chi tiết.[/color]" % station_state)
			full.append("")
		elif pin_tile != null and LimitedReward.is_badge_available_for(viewer, board, pinned_coord):
			var badge := LimitedReward.badge_at_coord(board, pinned_coord)
			if not badge.is_empty():
				full.append("[color=#7fc97f][b]Huy hiệu đặc biệt:[/b] Phát hiện %s tại đây! Hãy bấm nút 'Thu thập' để bỏ vào túi đồ.[/color]" % badge.get("name", "Huy hiệu"))
				full.append("")

	return full
