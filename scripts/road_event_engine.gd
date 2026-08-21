class_name RoadEventEngine
extends RefCounted

const UndergroundTrustExchangeModule = preload(
	"res://scripts/modules/underground_trust_exchange.gd"
)
const SupplyStationModule = preload("res://scripts/modules/supply_station.gd")

## Bộ máy biến cố trên đường. Luật chỉ biết các toán tử condition/effect tổng quát;
## toàn bộ nội dung, case, action và xác suất nằm trong data/road_events.json.

const DATA_PATH := "res://data/road_events.json"
const ACTION_PREFIX := "road_event::"
const QUICK_FIRST_AID_ACTION := "quick_first_aid"
const COS_TRAP_ACK_ACTION := "cos_trap_ack"

const STATUS_TRIGGERED := "TRIGGERED"
const STATUS_WAITING := "WAITING_FOR_PLAYER_ACTION"
const STATUS_RESOLVED := "RESOLVED"

const TOTAL_EVENT_RATIO := 0.30
const MANDATORY_EVENT_RATIO := 0.10

var definitions: Dictionary = {}
var mandatory_pool: Array = []
var passable_pool: Array = []


static func load_default() -> RoadEventEngine:
	var engine := RoadEventEngine.new()
	engine._load(DATA_PATH)
	return engine


func _load(path: String) -> void:
	definitions.clear()
	mandatory_pool.clear()
	passable_pool.clear()
	if not FileAccess.file_exists(path):
		push_error("Không tìm thấy dữ liệu biến cố: %s" % path)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		push_error("Dữ liệu biến cố không phải JSON object hợp lệ: %s" % path)
		return
	for definition: Dictionary in parsed.get("events", []):
		var id: String = definition.get("id", "")
		if not id.is_empty():
			definitions[id] = definition
	mandatory_pool = (parsed.get("mandatory_event_pool", []) as Array).duplicate(true)
	passable_pool = (parsed.get("passable_event_pool", []) as Array).duplicate(true)
	_validate_distribution_pool(mandatory_pool, true, "mandatory_event_pool")
	_validate_distribution_pool(passable_pool, false, "passable_event_pool")
	_validate_distribution_coverage()


## Làm tròn tổng 30% trước, sau đó lấy nhóm 10% bắt buộc dừng; phần chênh lệch
## còn lại thuộc nhóm đi qua để tổng hai nhóm luôn bằng tổng số ô sự kiện.
func event_slot_counts(board_size: int) -> Dictionary:
	var total_tiles := maxi(board_size, 0) * maxi(board_size, 0)
	var total_events := roundi(float(total_tiles) * TOTAL_EVENT_RATIO)
	var mandatory_events := roundi(float(total_tiles) * MANDATORY_EVENT_RATIO)
	return {
		"total": total_events,
		"mandatory": mandatory_events,
		"passable": total_events - mandatory_events,
	}


func _validate_distribution_pool(source: Array, expected_stop: bool, label: String) -> void:
	var seen := {}
	for raw: Variant in source:
		if not raw is Dictionary:
			push_error("%s chứa phần tử không phải Dictionary." % label)
			continue
		var config: Dictionary = raw
		var event_id: String = config.get("event_id", "")
		var case_ids: Array = config.get("case_ids", [])
		var key := "%s:%s" % [event_id, JSON.stringify(case_ids)]
		if seen.has(key):
			push_error("%s chứa nội dung trùng trong cùng một vòng: %s" % [label, key])
		seen[key] = true
		var definition := event_definition(event_id)
		if definition.is_empty() or case_ids.is_empty():
			push_error("%s chứa cấu hình thiếu event/case hợp lệ: %s" % [label, key])
			continue
		if bool(config.get("stop_travel", not expected_stop)) != expected_stop:
			push_error("%s khai báo stop_travel sai nhóm: %s" % [label, key])
		for case_id: Variant in case_ids:
			var event_case := _case_by_id(definition, String(case_id))
			if event_case.is_empty() \
					or bool(event_case.get("stop_travel", false)) != expected_stop:
				push_error("%s chứa tình huống sai nhóm: %s/%s" % [
					label, event_id, case_id])


func _validate_distribution_coverage() -> void:
	var covered := {}
	for raw: Variant in mandatory_pool + passable_pool:
		if not raw is Dictionary:
			continue
		var config: Dictionary = raw
		for case_id: Variant in config.get("case_ids", []):
			covered["%s/%s" % [config.get("event_id", ""), case_id]] = true
	for definition: Dictionary in definitions.values():
		for event_case: Dictionary in definition.get("cases", []):
			var key := "%s/%s" % [definition.get("id", ""), event_case.get("id", "")]
			if not covered.has(key):
				push_error("Tình huống chưa được đưa vào pool phân phối: %s" % key)


## Bốc ngẫu nhiên không hoàn lại. Pool chỉ được phục hồi sau khi mọi nội dung
## trong vòng hiện tại đã được lấy hết.
func _draw_pool_entries(source: Array, amount: int,
		rng: RandomNumberGenerator) -> Array[Dictionary]:
	var full_pool: Array[Dictionary] = []
	for raw: Variant in source:
		if not raw is Dictionary:
			continue
		var entry := (raw as Dictionary).duplicate(true)
		var event_id: String = entry.get("event_id", "")
		if event_id.is_empty() or not definitions.has(event_id):
			continue
		full_pool.append(entry)
	var drawn: Array[Dictionary] = []
	while drawn.size() < amount and not full_pool.is_empty():
		var cycle: Array = full_pool.duplicate(true)
		_shuffle_array(cycle, rng)
		var take := mini(amount - drawn.size(), cycle.size())
		for i in take:
			drawn.append((cycle[i] as Dictionary).duplicate(true))
	return drawn


## Gieo 30% tổng số ô bằng hai pool độc lập: 10% bắt buộc dừng và phần còn
## lại cho phép đi qua. Tổng được làm tròn trước để hai nhóm luôn cộng đúng 30%.
func configure_board(board: Board, match_seed: int) -> void:
	if board == null or definitions.is_empty():
		return

	var all_coords: Array[Vector2i] = []
	for y in board.size:
		for x in board.size:
			var coord := Vector2i(x, y)
			all_coords.append(coord)
			var tile := board.tile_at(coord)
			tile.road_event_configs.clear()
			tile.states.clear()
			tile.blocked_outgoing_neighbors.clear()

	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:road-board-config" % match_seed)

	# Các ô sự kiện đặc biệt và ô huy hiệu không nhận thêm biến cố đường.
	var available_coords: Array[Vector2i] = []
	for coord: Vector2i in all_coords:
		var tile := board.tile_at(coord)
		if tile == null:
			continue
		if LimitedReward.is_limited_reward_tile(tile) or LotteryStall.is_lottery_tile(tile) \
				or FreeSkillCourse.is_course_tile(tile) \
				or UndergroundTrustExchangeModule.is_exchange_tile(tile) \
				or SupplyStationModule.is_station_tile(tile):
			continue
		if board.limited_reward_badge_coords.has(coord) \
				or (board.free_skill_course_coord != Vector2i(-1, -1) \
				and board.free_skill_course_coord == coord) \
				or (board.underground_trust_exchange_coord != Vector2i(-1, -1) \
				and board.underground_trust_exchange_coord == coord) \
				or (board.supply_station_coord != Vector2i(-1, -1) \
				and board.supply_station_coord == coord):
			continue
		available_coords.append(coord)

	var shuffled_coords := available_coords.duplicate()
	_shuffle_array(shuffled_coords, rng)
	var counts := event_slot_counts(board.size)
	var requested_total := int(counts["total"])
	var actual_total := mini(requested_total, shuffled_coords.size())
	if actual_total < requested_total:
		push_warning("Bàn chỉ còn %d ô hợp lệ, không đủ để gieo %d ô sự kiện." % [
			actual_total, requested_total])
	var mandatory_count := mini(int(counts["mandatory"]), actual_total)
	var passable_count := actual_total - mandatory_count
	var mandatory_configs := _draw_pool_entries(mandatory_pool, mandatory_count, rng)
	var passable_configs := _draw_pool_entries(passable_pool, passable_count, rng)
	if mandatory_configs.size() != mandatory_count or passable_configs.size() != passable_count:
		push_error("Không thể gieo đủ sự kiện: hãy kiểm tra Mandatory/Passable Event Pool.")

	var chosen_configs: Array[Dictionary] = []
	chosen_configs.append_array(mandatory_configs)
	chosen_configs.append_array(passable_configs)
	var coord_idx := 0
	for config: Dictionary in chosen_configs:
		if coord_idx >= shuffled_coords.size():
			break
		var coord: Vector2i = shuffled_coords[coord_idx]
		coord_idx += 1
		var tile := board.tile_at(coord)
		tile.road_event_configs.append(config.duplicate(true))
		var tile_state: String = config.get("tile_state", "")
		if not tile_state.is_empty():
			tile.states.append(tile_state)
			if tile_state == "FLOODED":
				_configure_flood_exits(board, tile, match_seed)


func _shuffle_array(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func _configure_flood_exits(board: Board, tile: Tile, match_seed: int) -> void:
	var neighbors: Array[Vector2i] = []
	for key: String in Board.DIRECTIONS:
		neighbors.append(board.step_from(tile.coord, key))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:flood-exits:%d:%d" % [match_seed, tile.coord.x, tile.coord.y])
	# Tự chọn bằng RNG xác định thay vì dựa vào trạng thái random toàn cục.
	var offset := rng.randi_range(0, neighbors.size() - 1)
	for i in 2:
		tile.blocked_outgoing_neighbors.append(neighbors[(offset + i) % neighbors.size()])


func event_definition(event_id: String) -> Dictionary:
	return definitions.get(event_id, {})


func has_pending(actor: Player) -> bool:
	return actor != null and not actor.pending_road_event.is_empty()


func pending_page(actor: Player) -> Dictionary:
	var pending: Dictionary = actor.pending_road_event
	if pending.is_empty():
		return {}
	if pending.get("event_id", "") == "cos_rumor":
		return {
			"title": pending.get("title", "TIN ĐỒN"),
			"body": pending.get("body", ""),
			"typing": true,
			"choices": pending.get("choices", []),
		}
	if pending.get("event_id", "") == "cos_trap":
		return {
			"title": pending.get("title", "BIẾN CỐ BẤT NGỜ"),
			"body": pending.get("body", ""),
			"typing": true,
			"choices": [{
				"id": COS_TRAP_ACK_ACTION,
				"label": "Tiếp tục",
				"desc": "Xác nhận hậu quả và kết thúc biến cố.",
			}],
		}
	var definition := event_definition(pending.get("event_id", ""))
	var selected_case := _case_by_id(definition, pending.get("case_id", ""))
	if selected_case.is_empty():
		return {}
	var choices: Array[Dictionary] = []
	var selected_actions: Array = pending.get("selected_actions", [])
	for action: Dictionary in selected_case.get("actions", []):
		# Road event không còn cho đăng bài lên BUBBLE. Lọc theo hiệu ứng thay vì
		# theo tên/id để mọi thẻ hiện tại và thẻ bổ sung sau này cùng tuân một luật.
		if _action_posts_to_bubble(action):
			continue
		if selected_actions.has(action.get("id", "")):
			continue
		if conditions_met(action.get("conditions", []), actor, pending.get("tile", null), [], 0):
			choices.append({
				"id": action.get("id", ""),
				"label": I18n.text(action.get("name", "")),
				"desc": _action_preview(actor, action),
			})
	# Sơ cứu nhanh là một lựa chọn chính thức của chính thẻ biến cố. Nó chỉ
	# xuất hiện khi thẻ này vừa gây ít nhất một trạng thái cấp 1–3 còn tồn tại.
	if can_use_quick_first_aid(actor):
		var status_names := Statuses.names(first_aid_statuses(actor))
		choices.append({
			"id": QUICK_FIRST_AID_ACTION,
			"label": I18n.text("Sơ cứu nhanh"),
			"desc": I18n.text("Chữa ngay %s, hoàn thành biến cố và kết thúc lượt.") % status_names,
		})
	var consequences: String = _effect_summary(selected_case.get("initial_effects", []))
	var body: String = I18n.text(selected_case.get("description",
		definition.get("description", "")))
	if not consequences.is_empty():
		var consequence_line := tr("[color=#e0a85c]Hậu quả ban đầu: %s[/color]") % consequences
		body += "\n\n" + consequence_line
	var page := {
		"title": I18n.text(definition.get("name", pending.get("event_id", "Biến cố"))),
		"body": body,
		"typing": true,
		"choices": choices,
	}
	# Video nằm trên từng case vì một Event Definition (cướp, tai nạn...) có thể có
	# nhiều tình huống dùng cảnh quay khác nhau. Khoá gồm cả lượt và ô để mở lại cùng
	# biến cố không phát lại, nhưng lần gặp tiếp theo vẫn được xem video mới.
	var video: String = selected_case.get("video", definition.get("video", ""))
	if not video.is_empty():
		var tile: Variant = pending.get("tile", Vector2i.ZERO)
		var coord: Vector2i = tile if tile is Vector2i else Vector2i.ZERO
		page["video"] = video
		page["video_key"] = "%s:%s:%d:%d:%d" % [
			pending.get("event_id", ""), pending.get("case_id", ""),
			int(pending.get("triggered_turn", 0)), coord.x, coord.y]
	return page


func _trigger_cos_rumor(actor: Player, tile: Tile, rumor: Dictionary, rng: RandomNumberGenerator, round_number: int) -> Dictionary:
	var event_card: Dictionary = rumor.get("event_card", {})
	var title: String = event_card.get("title", "TIN ĐỒN")
	var body: String = event_card.get("body", "")
	var raw_choices: Array = event_card.get("choices", [])

	var indices: Array[int] = []
	for i in raw_choices.size():
		indices.append(i)
	_shuffle_array(indices, rng)

	var choices: Array[Dictionary] = []
	for idx: int in indices:
		var c: Dictionary = raw_choices[idx]
		choices.append({
			"id": "cos_choice_%d" % idx,
			"label": c.get("text", ""),
			"desc": "",
			"reputation": int(c.get("reputation", 0)),
		})

	actor.pending_road_event = {
		"event_id": "cos_rumor",
		"case_id": rumor.get("campaign_id", ""),
		"tile": tile.coord,
		"title": title,
		"body": body,
		"choices": choices,
		"planter_id": rumor.get("planter_id", ""),
		"place_name": rumor.get("place_name", tile.display_name),
		"triggered_turn": round_number,
	}
	return {
		"ok": true,
		"event_id": "cos_rumor",
		"tile": tile.coord,
		"text": title,
		"stop_travel": false,
	}


func _trigger_cos_trap(actor: Player, tile: Tile, trap: Dictionary,
		round_number: int, match_seed: int) -> Dictionary:
	var event_card: Dictionary = trap.get("event_card", {})
	var title: String = event_card.get("title", "BIẾN CỐ BẤT NGỜ")
	var body: String = event_card.get("body", "")
	var effect_text := _apply_cos_trap_effects(
		actor,
		trap.get("effects", []),
		round_number,
		match_seed,
		trap.get("trap_id", ""),
		tile.coord,
	)
	if not effect_text.is_empty():
		body += "\n\n[color=#e0a85c]%s[/color]" % effect_text

	# Bẫy không có lựa chọn để trì hoãn sang lượt sau: hậu quả đã áp ngay ở trên
	# và kết quả mang đủ nội dung để UI hiện một hộp thông báo tại điểm dừng.
	return {
		"ok": true,
		"event_id": "cos_trap",
		"tile": tile.coord,
		"text": title,
		"popup_title": title,
		"popup_body": body,
		"effect_text": effect_text,
		"stop_travel": true,
		"planter_id": trap.get("planter_id", ""),
		"place_name": trap.get("place_name", tile.display_name),
		"trap_title": CosRecruitment.find_trap_campaign(
			trap.get("trap_id", "")).get("title", "cái bẫy"),
	}


func _apply_cos_trap_effects(actor: Player, effects: Array, round_number: int,
		match_seed: int, trap_id: String, coord: Vector2i) -> String:
	var details: PackedStringArray = []
	for effect: Dictionary in effects:
		match String(effect.get("type", "")):
			"modify_money_percent":
				var before := actor.money
				var percent := float(effect.get("percent", 0.0))
				var magnitude := int(floor(float(before) * absf(percent) / 100.0))
				var delta := -magnitude if percent < 0.0 else magnitude
				actor.earn(delta)
				details.append("Bạn mất %d $, còn lại %d $." % [before - actor.money, actor.money])
			"modify_reputation":
				var amount := int(effect.get("amount", 0))
				actor.change_reputation(amount)
				details.append("Uy tín công dân thay đổi %+d điểm." % amount)
			"modify_hunger":
				var amount := int(effect.get("amount", 0))
				actor.set_hunger(actor.hunger + amount)
				details.append("Đói tăng %d điểm." % amount)
			"modify_thirst":
				var amount := int(effect.get("amount", 0))
				actor.set_thirst(actor.thirst + amount)
				details.append("Khát tăng %d điểm." % amount)
			"modify_life":
				var amount := int(effect.get("amount", 0))
				var lost := actor.lose_life(-amount) if amount < 0 else 0
				details.append("Bạn mất %d Trái tim." % int(ceil(float(lost) / float(Player.HEART))))
			"cos_random_adverse":
				var options: Array[String] = []
				for raw_id: Variant in effect.get("status_ids", []):
					var status_id := String(raw_id)
					if Statuses.exists(status_id) and not actor.has_status(status_id):
						options.append(status_id)
				if effect.get("include_stun", false):
					options.append("__cos_stun__")
				if options.is_empty():
					continue
				var rng := RandomNumberGenerator.new()
				rng.seed = hash("%d:cos-trap:%d:%s:%s:%d:%d" % [
					match_seed, round_number, actor.id, trap_id, coord.x, coord.y])
				var picked := options[rng.randi_range(0, options.size() - 1)]
				if picked == "__cos_stun__":
					var duration := maxi(int(effect.get("stun_duration", 2)), 1)
					add_temporary_effect(actor, {
						"effect": "stun",
						"duration": duration,
					}, round_number, "cos_trap")
					details.append("Bạn bị Choáng trong %d lượt." % duration)
				else:
					actor.add_status(picked)
					details.append("Bạn nhận trạng thái %s." % Statuses.name_of(picked))
			_:
				push_warning("Hiệu ứng bẫy COS chưa được hỗ trợ: %s" % effect.get("type", ""))
	return " ".join(details)


## Roll theo thứ tự các ô thật sự đã đi vào. Một nước đi chỉ mở tối đa một biến
## cố để không chồng nhiều modal. Tình huống có `stop_travel` được mở ngay và
## cắt đường. Tình huống thường chỉ mở nếu nó nằm ở ô cuối; đi ngang qua thì lưu
## vào `marked_road_events` để đánh dấu và chờ lần người chơi thật sự dừng ở đó.
func try_trigger(actor: Player, entered: Array, board: Board, feed: Array,
		round_number: int, match_seed: int, by_car: bool = false) -> Dictionary:
	if actor == null or not actor.pending_road_event.is_empty():
		return {}
	if CosRecruitment.is_in_recruitment(actor):
		return {}
	var first_non_stopping: Dictionary = {}
	for at: Vector2i in entered:
		var tile := board.tile_at(at)
		if tile == null:
			continue
		# Bẫy COS phải nổ ngay khi đi vào, kể cả ô chỉ nằm giữa lộ trình. Xóa khỏi
		# ô trước khi mở thẻ để không máy nào có thể kích hoạt lần thứ hai.
		for event_index in range(tile.events.size() - 1, -1, -1):
			var trap: Dictionary = tile.events[event_index]
			if trap.get("kind", "") == "cos_trap" \
					and trap.get("planter_id", "") != actor.id:
				tile.events.remove_at(event_index)
				return _trigger_cos_trap(actor, tile, trap, round_number, match_seed)
		for ev: Dictionary in tile.events:
			if ev.get("kind", "") == "cos_rumor" and ev.get("planter_id", "") != actor.id:
				# Sự kiện do nhiệm vụ 1 đặt phải thắng mọi lượt bốc biến cố thường và
				# kích hoạt ngay cả khi ô chỉ nằm giữa lộ trình.
				var rng := RandomNumberGenerator.new()
				rng.seed = hash("%d:cos-rumor:%d:%s:%d:%d" % [match_seed, round_number, actor.id, at.x, at.y])
				var rumor_result := _trigger_cos_rumor(actor, tile, ev, rng, round_number)
				rumor_result["stop_travel"] = true
				return rumor_result
		if at == entered[-1] and actor.marked_road_events.has(at):
			first_non_stopping = _marked_candidate(actor.marked_road_events[at], at)
			if first_non_stopping.is_empty():
				actor.marked_road_events.erase(at)
		for config: Dictionary in tile.road_event_configs:
			var event_id: String = config.get("event_id", "")
			var definition := event_definition(event_id)
			var context := {
				"travel_mode": "car" if by_car else "walk",
				"stopped_on_tile": at == entered[-1],
			}
			if definition.is_empty() or not conditions_met(
					definition.get("conditions", []), actor, tile, feed, round_number, context):
				continue
			var rng := RandomNumberGenerator.new()
			rng.seed = hash("%d:road-roll:%d:%s:%d:%d:%s" % [
				match_seed, round_number, actor.id, at.x, at.y, event_id])
			if rng.randf() > clampf(float(config.get("probability", 0.0)), 0.0, 1.0):
				continue
			var eligible_cases: Array = []
			var configured_case_ids: Array = config.get("case_ids", [])
			for candidate: Dictionary in definition.get("cases", []):
				if not configured_case_ids.is_empty() \
						and not configured_case_ids.has(candidate.get("id", "")):
					continue
				if conditions_met(candidate.get("conditions", []), actor, tile, feed,
						round_number, context):
					eligible_cases.append(candidate)
			var selected_case := _pick_weighted(eligible_cases, rng)
			if selected_case.is_empty():
				continue
			var stops_travel := bool(selected_case.get("stop_travel", false))
			if config.has("stop_travel") \
					and bool(config.get("stop_travel", false)) != stops_travel:
				push_error("Cấu hình %s chứa tình huống sai nhóm stop_travel." % event_id)
				continue
			var candidate := {
				"at": at,
				"event_id": event_id,
				"definition": definition,
				"selected_case": selected_case,
				"context": context,
			}
			if stops_travel:
				return _activate_trigger(actor, candidate, board, feed, round_number, match_seed)
			if at == entered[-1] and first_non_stopping.is_empty():
				first_non_stopping = candidate
			elif at != entered[-1] and not actor.marked_road_events.has(at):
				actor.marked_road_events[at] = {
					"event_id": event_id,
					"case_id": selected_case.get("id", ""),
					"travel_mode": context["travel_mode"],
				}
	if not first_non_stopping.is_empty():
		return _activate_trigger(actor, first_non_stopping, board, feed, round_number,
			match_seed)
	return {}


func _marked_candidate(marked: Dictionary, at: Vector2i) -> Dictionary:
	var event_id: String = marked.get("event_id", "")
	var definition := event_definition(event_id)
	var selected_case := _case_by_id(definition, marked.get("case_id", ""))
	if definition.is_empty() or selected_case.is_empty():
		return {}
	return {
		"at": at,
		"event_id": event_id,
		"definition": definition,
		"selected_case": selected_case,
		"context": {
			"travel_mode": marked.get("travel_mode", "walk"),
			"stopped_on_tile": true,
		},
	}


func _activate_trigger(actor: Player, candidate: Dictionary, board: Board, feed: Array,
		round_number: int, match_seed: int) -> Dictionary:
	var at: Vector2i = candidate.get("at", actor.coord)
	var event_id: String = candidate.get("event_id", "")
	var definition: Dictionary = candidate.get("definition", {})
	var selected_case: Dictionary = candidate.get("selected_case", {})
	var context: Dictionary = candidate.get("context", {})
	var stops_travel := bool(selected_case.get("stop_travel", false))
	actor.marked_road_events.erase(at)
	actor.pending_road_event = {
		"event_id": event_id,
		"case_id": selected_case.get("id", ""),
		"tile": at,
		"stop_travel": stops_travel,
		"status": STATUS_TRIGGERED,
		"triggered_turn": round_number,
		"travel_mode": context.get("travel_mode", "walk"),
		"selected_actions": [],
	}
	var initial_applied := _apply_effects(actor, selected_case.get("initial_effects", []), board, feed,
		round_number, match_seed, event_id, "", {})
	actor.pending_road_event["applied_statuses"] = initial_applied.get("statuses_added", [])
	actor.pending_road_event["status"] = STATUS_WAITING
	actor.event_history.append(actor.pending_road_event.duplicate(true))
	return {
		"player": actor.id,
		"kind": "road_event",
		"ok": true,
		"event_id": event_id,
		"case_id": selected_case.get("id", ""),
		"text": "Biến cố: %s" % definition.get("name", event_id),
		"stop_travel": stops_travel,
		"tile": at,
	}


func conditions_met(conditions: Array, actor: Player, tile: Variant, feed: Array,
		round_number: int, context: Dictionary = {}) -> bool:
	for condition: Dictionary in conditions:
		match String(condition.get("type", "")):
			"tile_state":
				if not tile is Tile or not (tile as Tile).states.has(condition.get("value", "")):
					return false
			"player_can_move":
				if actor == null or actor.is_busy() or has_effect(actor, "stun", round_number):
					return false
			"player_can_interact":
				if actor == null or actor.is_busy() or has_effect(actor, "building_interaction_restriction", round_number):
					return false
			"travel_mode":
				if context.get("travel_mode", "") != condition.get("value", ""):
					return false
			"stopped_on_tile":
				if bool(context.get("stopped_on_tile", false)) != bool(condition.get("value", true)):
					return false
			"player_job":
				if actor == null or actor.job != condition.get("value", ""):
					return false
			"player_skill":
				if actor == null or not actor.has_passive(condition.get("value", "")):
					return false
			"player_flag":
				if actor == null or not actor.has_flag(condition.get("value", "")):
					return false
			"event_not_completed":
				if actor != null and actor.completed_road_events.has(condition.get("event_id", "")):
					return false
			"event_completed":
				if actor == null or not actor.completed_road_events.has(condition.get("event_id", "")):
					return false
			"bubble_post_before":
				var found := false
				for post: Dictionary in feed:
					if post.get("related_event_id", "") == condition.get("related_event_id", "") \
							and int(post.get("created_turn", round_number)) < round_number:
						found = true
						break
				if not found:
					return false
			_:
				push_warning("Condition biến cố chưa được hỗ trợ: %s" % condition.get("type", ""))
				return false
	return true


func check_action(actor: Player, encoded_action: String) -> Dictionary:
	if actor == null or actor.pending_road_event.is_empty():
		return {"ok": false, "reason": "Không có biến cố nào đang chờ xử lý."}
	var action_id := decode_action(encoded_action)
	if actor.pending_road_event.get("event_id", "") == "cos_rumor":
		for choice: Dictionary in actor.pending_road_event.get("choices", []):
			if choice.get("id", "") == action_id:
				return {"ok": true, "reason": ""}
		return {"ok": false, "reason": "Lựa chọn không hợp lệ."}
	if actor.pending_road_event.get("event_id", "") == "cos_trap":
		return {"ok": true, "reason": ""} if action_id == COS_TRAP_ACK_ACTION \
			else {"ok": false, "reason": "Lựa chọn không hợp lệ."}
	if action_id == QUICK_FIRST_AID_ACTION:
		if can_use_quick_first_aid(actor):
			return {"ok": true, "reason": ""}
		return {"ok": false, "reason":
			"Sơ cứu nhanh chỉ dùng được cho trạng thái cấp 1–3 do biến cố hiện tại vừa gây ra."}
	var definition := event_definition(actor.pending_road_event.get("event_id", ""))
	var selected_case := _case_by_id(definition, actor.pending_road_event.get("case_id", ""))
	var selected_actions: Array = actor.pending_road_event.get("selected_actions", [])
	for action: Dictionary in selected_case.get("actions", []):
		if action.get("id", "") == action_id:
			if _action_posts_to_bubble(action):
				return {"ok": false, "reason":
					"Lựa chọn đăng lên BUBBLE đã được gỡ khỏi biến cố trên đường."}
			if selected_actions.has(action_id):
				return {"ok": false, "reason": "Bạn đã chọn hành động này rồi."}
			if not conditions_met(action.get("conditions", []), actor,
					actor.pending_road_event.get("tile", null), [], Game.round_number):
				return {"ok": false, "reason": "Lựa chọn này không còn khả dụng."}
			return {"ok": true, "reason": ""}
	return {"ok": false, "reason": "Lựa chọn không thuộc biến cố đang diễn ra."}


## Hành động an toàn khi hết giờ hoặc bản nháp từ máy khách đã lỗi thời. Ưu tiên
## lựa chọn kết thúc biến cố để không giữ cả bàn ở trạng thái chờ thêm một lượt.
func fallback_action(actor: Player) -> String:
	if actor == null or actor.pending_road_event.is_empty():
		return ""
	if actor.pending_road_event.get("event_id", "") == "cos_rumor":
		var choices: Array = actor.pending_road_event.get("choices", [])
		return choices[0].get("id", "") if not choices.is_empty() else ""
	if actor.pending_road_event.get("event_id", "") == "cos_trap":
		return encode_action(COS_TRAP_ACK_ACTION)
	var definition := event_definition(actor.pending_road_event.get("event_id", ""))
	var selected_case := _case_by_id(definition, actor.pending_road_event.get("case_id", ""))
	var selected_actions: Array = actor.pending_road_event.get("selected_actions", [])
	var available: Array[Dictionary] = []
	for action: Dictionary in selected_case.get("actions", []):
		var action_id: String = action.get("id", "")
		if action_id.is_empty() or selected_actions.has(action_id) \
				or _action_posts_to_bubble(action):
			continue
		if conditions_met(action.get("conditions", []), actor,
			actor.pending_road_event.get("tile", null), [], Game.round_number):
			available.append(action)
	# Nếu có lối kết thúc không gây hậu quả thì đó là phương án ít bất ngờ nhất
	# khi hệ thống buộc phải quyết định thay người chơi lúc hết giờ.
	for action: Dictionary in available:
		if not action.get("continue_event", false) \
				and (action.get("effects", []) as Array).is_empty() \
				and (action.get("outcomes", []) as Array).is_empty():
			return encode_action(action.get("id", ""))
	for action: Dictionary in available:
		if not action.get("continue_event", false):
			return encode_action(action.get("id", ""))
	return encode_action(available[0].get("id", "")) if not available.is_empty() else ""


## Một lựa chọn có đăng bài trực tiếp hoặc qua một kết quả ngẫu nhiên/đặc quyền
## nghề nghiệp hay không. Dùng chung cho trang hiển thị, kiểm tra phía máy chủ và
## phương án tự chọn lúc hết giờ để lựa chọn đã gỡ không lọt qua đường nào khác.
func _action_posts_to_bubble(action: Dictionary) -> bool:
	for effect: Dictionary in action.get("effects", []):
		if effect.get("type", "") == "bubble_post":
			return true
	for outcome: Dictionary in action.get("outcomes", []):
		for effect: Dictionary in outcome.get("effects", []):
			if effect.get("type", "") == "bubble_post":
				return true
	var bonus: Dictionary = action.get("profession_bonus", {})
	for effect: Dictionary in bonus.get("effects", []):
		if effect.get("type", "") == "bubble_post":
			return true
	return false


func action_creates_task(actor: Player, action_id: String) -> bool:
	if actor == null or actor.pending_road_event.is_empty():
		return false
	var definition := event_definition(actor.pending_road_event.get("event_id", ""))
	var selected_case := _case_by_id(definition, actor.pending_road_event.get("case_id", ""))
	for action: Dictionary in selected_case.get("actions", []):
		if action.get("id", "") != action_id:
			continue
		for effect: Dictionary in action.get("effects", []):
			if effect.get("type", "") == "create_task":
				return true
	return false


func action_calls_sos(actor: Player, encoded_or_plain_action: String) -> bool:
	if actor == null or actor.pending_road_event.is_empty():
		return false
	var action_id := decode_action(encoded_or_plain_action) \
		if is_road_action(encoded_or_plain_action) else encoded_or_plain_action
	var definition := event_definition(actor.pending_road_event.get("event_id", ""))
	var selected_case := _case_by_id(definition, actor.pending_road_event.get("case_id", ""))
	for action: Dictionary in selected_case.get("actions", []):
		if action.get("id", "") == action_id:
			return bool(action.get("calls_sos", false))
	return false


## Các trạng thái cấp 1–3 mà chính thẻ biến cố đang chờ đã gây ra và vẫn còn
## tác động lên người chơi. Trạng thái cũ không thuộc thẻ tuyệt đối không lọt vào.
func first_aid_statuses(actor: Player) -> Array[String]:
	var result: Array[String] = []
	if actor == null or actor.pending_road_event.is_empty():
		return result
	for value: Variant in actor.pending_road_event.get("applied_statuses", []):
		var status_id := String(value)
		if actor.has_status(status_id) and FreeSkillCourse.can_first_aid_cure(status_id) \
				and not result.has(status_id):
			result.append(status_id)
	return result


func can_use_quick_first_aid(actor: Player) -> bool:
	return actor != null and FreeSkillCourse.has_first_aid(actor) \
		and not first_aid_statuses(actor).is_empty()


func is_quick_first_aid_action(action_id: String) -> bool:
	return decode_action(action_id) == QUICK_FIRST_AID_ACTION


## Tai nạn hiện có thể gắn hiệu ứng choáng cùng lúc với trạng thái thương tích.
## Chữa xong phải bỏ hiệu ứng tiếp diễn ấy để lượt kế tiếp đi lại bình thường;
## chỉ bỏ choáng do đúng lần kích hoạt của thẻ hiện tại, không đụng hiệu ứng cũ.
func _cancel_quick_first_aid_event_effects(actor: Player, pending: Dictionary) -> void:
	var event_id: String = pending.get("event_id", "")
	var triggered_turn := int(pending.get("triggered_turn", -1))
	for i in range(actor.temporary_effects.size() - 1, -1, -1):
		var effect: Dictionary = actor.temporary_effects[i]
		if effect.get("type", "") == "stun" \
				and effect.get("source_event_id", "") == event_id \
				and int(effect.get("created_turn", -2)) == triggered_turn:
			actor.temporary_effects.remove_at(i)


func resolve_action(actor: Player, encoded_action: String, board: Board, feed: Array,
		round_number: int, match_seed: int) -> Dictionary:
	var checked := check_action(actor, encoded_action)
	if not checked.get("ok", false):
		return {"player": actor.id if actor != null else "", "kind": "road_event",
			"ok": false, "text": checked.get("reason", "")}
	var pending := actor.pending_road_event
	var event_id: String = pending.get("event_id", "")
	var action_id := decode_action(encoded_action)

	if event_id == "cos_rumor":
		var planter_id: String = pending.get("planter_id", "")
		var place_name: String = pending.get("place_name", "Khu vực")
		var chosen_choice: Dictionary = {}
		for c: Dictionary in pending.get("choices", []):
			if c.get("id", "") == action_id:
				chosen_choice = c
				break
		var rep_change: int = int(chosen_choice.get("reputation", 0))
		if rep_change != 0:
			actor.change_reputation(rep_change)

		actor.pending_road_event = {}
		var text := "Bạn đã tiếp nhận tin đồn: %s." % chosen_choice.get("label", "")
		if rep_change > 0:
			text += " (+%d Uy tín công dân)" % rep_change
		elif rep_change < 0:
			text += " (%d Uy tín công dân)" % rep_change
		return {
			"player": actor.id,
			"kind": "road_event_action",
			"ok": true,
			"event_id": event_id,
			"action": action_id,
			"text": text,
			"resolved": true,
			"planter_id": planter_id,
			"place_name": place_name,
		}

	if event_id == "cos_trap":
		var effect_text: String = pending.get("effect_text", "")
		actor.pending_road_event = {}
		return {
			"player": actor.id,
			"kind": "road_event_action",
			"ok": true,
			"event_id": event_id,
			"action": action_id,
			"text": effect_text if not effect_text.is_empty() else "Bạn đã vượt qua biến cố.",
			"resolved": true,
		}

	if action_id == QUICK_FIRST_AID_ACTION:
		var cured := FreeSkillCourse.apply_first_aid(actor, first_aid_statuses(actor))
		_cancel_quick_first_aid_event_effects(actor, pending)
		pending["status"] = STATUS_RESOLVED
		pending["action_id"] = action_id
		pending["resolved_turn"] = round_number
		pending["first_aid_statuses"] = cured.duplicate()
		actor.event_history.append(pending.duplicate(true))
		if not actor.completed_road_events.has(event_id):
			actor.completed_road_events.append(event_id)
		actor.pending_road_event = {}
		return {
			"player": actor.id,
			"kind": "road_event_action",
			"ok": true,
			"event_id": event_id,
			"action": action_id,
			"text": "Bạn đã dùng Sơ cứu nhanh để chữa %s. Biến cố đã được xử lý và lượt của bạn kết thúc." \
				% Statuses.names(cured),
			"cured_statuses": cured,
			"task_created": false,
			"resolved": true,
		}

	var case_id: String = pending.get("case_id", "")
	var definition := event_definition(event_id)
	var selected_case := _case_by_id(definition, case_id)
	var selected_action: Dictionary = {}
	for action: Dictionary in selected_case.get("actions", []):
		if action.get("id", "") == action_id:
			selected_action = action
			break

	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:road-action:%d:%s:%s:%s" % [
		match_seed, round_number, actor.id, event_id, action_id])
	var outcome: Dictionary = {}
	var outcomes: Array = selected_action.get("outcomes", []) as Array
	if not outcomes.is_empty():
		if FreeSkillCourse.has_martial_arts(actor) and event_id == "robbery" and action_id == "chase":
			# Kỹ năng Võ thuật: 100% chiến thắng khi đối mặt cướp giật và đuổi theo
			outcome = outcomes[0]
		else:
			outcome = _pick_weighted(outcomes, rng)
	var effects: Array = selected_action.get("effects", [])
	var text: String = selected_action.get("result_text", "")
	if not outcome.is_empty():
		effects = (outcome.get("effects", []) as Array).duplicate(true)
		text = outcome.get("text", text)

	# Phần thưởng kỹ năng Võ thuật (+20 Uy tín công dân)
	if FreeSkillCourse.has_martial_arts(actor) and event_id == "robbery" and action_id == "chase":
		effects.append({
			"type": "modify_reputation",
			"amount": FreeSkillCourse.MARTIAL_ARTS_REPUTATION,
		})
		text += "\n\n[Kỹ năng Võ thuật] Nhờ có kỹ năng Võ thuật, bạn đã chắc chắn 100%% khống chế tên cướp và nhận thêm +%d Uy tín công dân!" % FreeSkillCourse.MARTIAL_ARTS_REPUTATION

	var meta := {
		"date": "",
		"time": "",
		"event_statuses": (pending.get("applied_statuses", []) as Array).duplicate(),
	}
	var applied := _apply_effects(actor, effects, board, feed, round_number, match_seed,
		event_id, action_id, meta)

	var bonus: Dictionary = selected_action.get("profession_bonus", {})
	if not bonus.is_empty() and conditions_met(bonus.get("conditions", []), actor,
			board.tile_at(actor.coord), feed, round_number):
		_apply_effects(actor, bonus.get("effects", []), board, feed, round_number,
			match_seed, event_id, action_id, meta)
		text += ("\n\n" if not text.is_empty() else "") + String(bonus.get("text", ""))

	var continues := bool(selected_action.get("continue_event", false))
	if continues:
		var selected_actions: Array = pending.get("selected_actions", [])
		selected_actions.append(action_id)
		pending["selected_actions"] = selected_actions
		pending["status"] = STATUS_WAITING
		actor.pending_road_event = pending
		if text.is_empty():
			text = "Bạn đã chọn: %s. Bạn vẫn có thể chọn một hành động khác." \
				% selected_action.get("name", action_id)
		return {
			"player": actor.id,
			"kind": "road_event_action",
			"ok": true,
			"event_id": event_id,
			"action": action_id,
			"text": text,
			"task_created": applied.get("task_created", false),
			"resolved": false,
		}

	pending["status"] = STATUS_RESOLVED
	pending["action_id"] = action_id
	pending["resolved_turn"] = round_number
	actor.event_history.append(pending.duplicate(true))
	if not actor.completed_road_events.has(event_id):
		actor.completed_road_events.append(event_id)
	actor.pending_road_event = {}
	if text.is_empty():
		text = "Bạn đã chọn: %s." % selected_action.get("name", action_id)
	return {
		"player": actor.id,
		"kind": "road_event_action",
		"ok": true,
		"event_id": event_id,
		"action": action_id,
		"text": text,
		"task_created": applied.get("task_created", false),
		"resolved": true,
	}


func _apply_effects(actor: Player, effects: Array, board: Board, feed: Array,
		round_number: int, match_seed: int, event_id: String, action_id: String,
		meta: Dictionary) -> Dictionary:
	var result := {"task_created": false, "statuses_added": []}
	for effect: Dictionary in effects:
		match String(effect.get("type", "")):
			"modify_hunger": actor.set_hunger(actor.hunger + int(effect.get("amount", 0)))
			"modify_thirst": actor.set_thirst(actor.thirst + int(effect.get("amount", 0)))
			"modify_vitals_with_overflow": _modify_vitals_with_overflow(actor,
				int(effect.get("amount", 0)))
			"modify_money": actor.earn(int(effect.get("amount", 0)))
			"modify_money_percent": actor.earn(int(float(actor.money) \
				* float(effect.get("percent", 0.0)) / 100.0))
			"modify_reputation": actor.change_reputation(int(effect.get("amount", 0)))
			"set_profession": actor.job = String(effect.get("value", Player.NO_JOB))
			"add_flag": actor.add_flag(String(effect.get("value", "")))
			"temporary_effect": add_temporary_effect(actor, effect, round_number, event_id)
			"random_status":
				var added_status := _add_random_status(actor, effect, match_seed, round_number,
					event_id, action_id)
				if not added_status.is_empty():
					(result["statuses_added"] as Array).append(added_status)
			"delay_event_statuses":
				var delay := maxi(int(effect.get("amount", 1)), 1)
				for status: String in meta.get("event_statuses", []):
					actor.delay_status(status, delay)
			"bubble_post": _create_bubble(feed, effect, actor, event_id, round_number, meta)
			"create_task":
				var task: Dictionary = (effect.get("task", {}) as Dictionary).duplicate(true)
				_prepare_task_target(task, actor, board, match_seed, round_number,
					event_id, action_id)
				task["source"] = Mission.SRC_EVENT
				task["source_id"] = "%s:%s" % [event_id, action_id]
				task["source_event_id"] = event_id
				task["source_action_id"] = action_id
				task["accepted"] = true
				if Missions.create(actor, task, round_number) != null:
					result["task_created"] = true
			"teleport": _teleport(actor, effect, board, match_seed, round_number, event_id,
				action_id)
			_:
				push_warning("Effect biến cố chưa được hỗ trợ: %s" % effect.get("type", ""))
	return result


func _prepare_task_target(task: Dictionary, actor: Player, board: Board,
		match_seed: int, round_number: int, event_id: String, action_id: String) -> void:
	if not task.get("random_building", false):
		return
	var candidates: Array[String] = []
	for building_id: String in board.building_ids():
		if board.coord_of_building(building_id) != actor.coord:
			candidates.append(building_id)
	if candidates.is_empty():
		for building_id: String in board.building_ids():
			candidates.append(building_id)
	if candidates.is_empty():
		return
	candidates.sort()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:road-task-target:%d:%s:%s:%s" % [match_seed, round_number,
		actor.id, event_id, action_id])
	var target_id := candidates[rng.randi_range(0, candidates.size() - 1)]
	var target_tile := board.tile_at(board.coord_of_building(target_id))
	task["kind"] = Mission.KIND_REACH
	task["event"] = Missions.EV_VISIT
	task["tag"] = target_id
	task["target"] = 1
	task["description"] = "Đưa người đó tới %s trong vòng 4 lượt; chỉ cần đi đến hoặc đi qua nơi này." % [
		target_tile.display_name]
	task.erase("random_building")


func _modify_vitals_with_overflow(actor: Player, amount: int) -> void:
	var overflowed := actor.hunger + amount > actor.vital_limit \
		or actor.thirst + amount > actor.vital_limit
	actor.spend_vitals(amount)
	if overflowed:
		actor.lose_life(Player.HEART)
		if actor.is_exhausted():
			actor.recover_from_exhaustion()


func _add_random_status(actor: Player, effect: Dictionary, match_seed: int,
		round_number: int, event_id: String, action_id: String) -> String:
	var candidates: Array = []
	var category: String = effect.get("category", "")
	for entry: Dictionary in Statuses.all():
		if (category.is_empty() or entry.get("category", "") == category) \
				and not actor.has_status(String(entry.get("id", ""))):
			candidates.append(entry)
	if candidates.is_empty():
		return ""
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:road-status:%d:%s:%s:%s:%d" % [match_seed, round_number,
		actor.id, event_id, action_id, actor.statuses.size()])
	var status := String(candidates[rng.randi_range(0, candidates.size() - 1)].get("id", ""))
	actor.add_status(status)
	return status


func add_temporary_effect(actor: Player, spec: Dictionary, round_number: int,
		source_event_id: String) -> void:
	var duration := maxi(int(spec.get("duration", 1)), 1)
	actor.temporary_effects.append({
		"type": spec.get("effect", ""),
		"value": spec.get("value", null),
		"duration": duration,
		"created_turn": round_number,
		"expires_turn": round_number + duration,
		"active": true,
		"source_event_id": source_event_id,
	})


func tick_temporary_effects(actor: Player, round_number: int) -> void:
	for i in range(actor.temporary_effects.size() - 1, -1, -1):
		var effect: Dictionary = actor.temporary_effects[i]
		if int(effect.get("expires_turn", 0)) < round_number:
			effect["active"] = false
			actor.temporary_effects.remove_at(i)
		elif effect.get("type", "") == "money_modifier":
			actor.earn(int(effect.get("value", 0)))


func has_effect(actor: Player, type: String, round_number: int) -> bool:
	return RoadRoutePolicy.has_effect(actor, type, round_number)


func free_movement_tiles(actor: Player, round_number: int) -> int:
	return RoadRoutePolicy.free_movement_tiles(actor, round_number)


## Cắt một lộ trình tại đúng bước chân đầu tiên gặp trạng thái nguy hiểm bí mật.
## Hàm này chỉ được gọi trong Giai đoạn Thực thi; giai đoạn chọn đường tuyệt đối
## không dùng nó, nếu không vị trí của ô nguy hiểm sẽ bị lộ qua thông báo hợp lệ.
##
## Ngập còn có các lối ra bị dòng nước chặn. Nếu người chơi đang đứng trên ô
## ngập và thử đúng một lối như vậy, họ chưa rời được ô nên path trả về rỗng.
func trace_route(from: Vector2i, requested_path: Array, board: Board) -> Dictionary:
	return RoadRoutePolicy.trace_route(from, requested_path, board)


func movement_block_reason(actor: Player, from: Vector2i, to: Vector2i,
		board: Board, round_number: int) -> String:
	return RoadRoutePolicy.movement_block_reason(actor, from, to, board, round_number)


func _teleport(actor: Player, effect: Dictionary, board: Board, match_seed: int,
		round_number: int = 0, event_id: String = "", action_id: String = "") -> void:
	var target := Vector2i(-1, -1)
	if effect.get("target", "") == "nearest_safe":
		for key: String in Board.DIRECTIONS:
			var candidate := board.step_from(actor.coord, key)
			var tile := board.tile_at(candidate)
			if tile != null and tile.states.is_empty():
				target = candidate
				break
	elif effect.get("target", "") == "random_building":
		var wanted: String = effect.get("building_id", "")
		var candidates: Array[Vector2i] = []
		for y in board.size:
			for x in board.size:
				var candidate := Vector2i(x, y)
				if board.tile_at(candidate).buildings.has(wanted):
					candidates.append(candidate)
		if not candidates.is_empty():
			var rng := RandomNumberGenerator.new()
			rng.seed = hash("%d:road-teleport:%d:%s:%s:%s" % [match_seed,
				round_number, actor.id, event_id, action_id])
			target = candidates[rng.randi_range(0, candidates.size() - 1)]
	elif effect.has("tile_x") and effect.has("tile_y"):
		target = Vector2i(int(effect.get("tile_x", -1)), int(effect.get("tile_y", -1)))
	elif effect.has("tile_id"):
		target = board.coord_of_building(String(effect.get("tile_id", "")))
	if not board.in_bounds(target) or target == actor.coord:
		return
	board.tile_at(actor.coord).remove_occupant(actor.id)
	actor.coord = target
	actor.discover(target)
	board.tile_at(target).add_occupant(actor.id)


## Tin tìm người mất tích không đăng ngay từ đầu ván: kể từ vòng khởi động
## (mặc định vòng 3), mỗi vòng chưa đăng sẽ có xác suất P(n) = n * C, với n là
## số vòng tính từ vòng khởi động (n = 1 ở vòng khởi động) và C lấy từ
## "story_trigger.base_probability" trong road_events.json.
func ensure_story_posts(_feed: Array, _round_number: int, _date: String, _time: String,
		_match_seed: int) -> void:
	pass


func _create_bubble(feed: Array, effect: Dictionary, actor: Player, event_id: String,
		round_number: int, meta: Dictionary) -> void:
	var author: String = effect.get("author", "Hệ thống")
	if author == "Bạn":
		author = actor.display_name
	var content: String = effect.get("content", "")
	feed.push_front({
		"id": "road-%s-%s-%d" % [event_id, actor.id, round_number],
		"author": author,
		"author_id": actor.id if effect.get("author", "") == "Bạn" else "",
		"anonymous": false,
		"date": meta.get("date", ""),
		"time": meta.get("time", ""),
		"coord": actor.coord,
		"place": "",
		"text": content,
		"content": content,
		"fake": effect.get("fake", false),
		"source_type": "EVENT",
		"sourceType": "EVENT",
		"related_event_id": event_id,
		"relatedEventId": event_id,
		"created_turn": round_number,
		"createdAt": round_number,
		"dislikes": [],
	})


func encode_action(action_id: String) -> String:
	return ACTION_PREFIX + action_id


func decode_action(encoded: String) -> String:
	return encoded.trim_prefix(ACTION_PREFIX)


func is_road_action(action_id: String) -> bool:
	return action_id.begins_with(ACTION_PREFIX)


func _case_by_id(definition: Dictionary, case_id: String) -> Dictionary:
	for entry: Dictionary in definition.get("cases", []):
		if entry.get("id", "") == case_id:
			return entry
	return {}


func _pick_weighted(entries: Array, rng: RandomNumberGenerator) -> Dictionary:
	if entries.is_empty():
		return {}
	var total := 0.0
	for entry: Dictionary in entries:
		total += maxf(float(entry.get("weight", 1.0)), 0.0)
	if total <= 0.0:
		return entries[0]
	var roll := rng.randf() * total
	for entry: Dictionary in entries:
		roll -= maxf(float(entry.get("weight", 1.0)), 0.0)
		if roll <= 0.0:
			return entry
	return entries[-1]


func _effect_summary(effects: Array) -> String:
	return RoadEventPresenter.effect_summary(effects)


## Dòng mô tả nhỏ dưới mỗi hành động đề xuất. Nội dung được dựng trực tiếp từ
## hiệu ứng nên khi cân bằng lại tiền, uy tín hay thời hạn trong JSON, giao diện
## cũng đổi theo và không thể báo một con số đã cũ.
func _action_preview(actor: Player, action: Dictionary) -> String:
	return RoadEventPresenter.action_preview(actor, action, conditions_met)
