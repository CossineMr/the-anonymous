class_name RoadEventEngine
extends RefCounted

## Bộ máy biến cố trên đường. Luật chỉ biết các toán tử condition/effect tổng quát;
## toàn bộ nội dung, case, action và xác suất nằm trong data/road_events.json.

const DATA_PATH := "res://data/road_events.json"
const ACTION_PREFIX := "road_event::"

const STATUS_TRIGGERED := "TRIGGERED"
const STATUS_WAITING := "WAITING_FOR_PLAYER_ACTION"
const STATUS_RESOLVED := "RESOLVED"

## Những trạng thái ô cắt ngang một chuyến đi. Người chơi KHÔNG được biết trước:
## lúc vẽ lộ trình, ô ngập hay ô cháy trông y hệt mọi ô khác và lộ trình đi qua
## chúng vẫn được chốt bình thường. Chỉ tới Giai đoạn Thực thi, khi quân cờ đi
## thật qua từng ô một, chuyến đi mới khựng lại ngay tại ô ấy — đúng cái cách
## người ta đâm vào một đoạn đường ngập giữa lúc đang đi.
const BLOCKING_STATES := {
	"FLOODED": "Nước ngập chắn ngang, không lội qua được nữa.",
	"FIRE": "Khói lửa bịt kín lối, không đi tiếp được nữa.",
	"POWER_OUTAGE": "Cả khu tối om, không dò được đường đi tiếp.",
}

## Lối ra bị nước cuốn của một ô ngập. Cũng chỉ hiện ra khi thử đi thật, nên câu
## này là lời báo của Giai đoạn Thực thi chứ không phải lời từ chối lúc chốt lượt.
const FLOOD_EXIT_REASON := "Nước ngập quá nguy hiểm, hướng này không đi qua được."

## Tên tiếng Việt cho các hiệu ứng tạm thời dùng trong road_events.json, để dòng
## mô tả dưới mỗi lựa chọn không phải lộ thẳng khoá dữ liệu ra người chơi.
const EFFECT_LABELS := {
	"stun": "Choáng, không thể di chuyển",
	"movement_restriction": "Bị chặn một số hướng đi",
	"building_interaction_restriction": "Không tương tác được với công trình",
	"free_movement": "Được đi thêm miễn phí",
	"money_modifier": "Tiền thay đổi mỗi lượt",
}

var definitions: Dictionary = {}
var pool: Array = []
var state_events: Dictionary = {}


static func load_default() -> RoadEventEngine:
	var engine := RoadEventEngine.new()
	engine._load(DATA_PATH)
	return engine


func _load(path: String) -> void:
	definitions.clear()
	pool.clear()
	state_events.clear()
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
	pool = (parsed.get("tile_event_pool", []) as Array).duplicate(true)
	state_events = (parsed.get("state_events", {}) as Dictionary).duplicate(true)


## Gắn tối đa hai cấu hình biến cố cho mỗi ô. Cùng seed luôn sinh cùng cấu hình,
## còn xác suất vẫn thuộc từng record trên ô chứ không thuộc Event Definition.
func configure_board(board: Board, match_seed: int) -> void:
	if board == null or definitions.is_empty():
		return
	for y in board.size:
		for x in board.size:
			var tile := board.tile_at(Vector2i(x, y))
			tile.road_event_configs.clear()
			tile.states.clear()
			tile.blocked_outgoing_neighbors.clear()

			var marker := absi(hash("%d:road-state:%d:%d" % [match_seed, x, y]))
			var state := ""
			if marker % 43 == 0:
				state = "FLOODED"
			elif marker % 47 == 0:
				state = "FIRE"
			elif marker % 37 == 0:
				state = "TRAFFIC_JAM"
			elif marker % 53 == 0:
				state = "POWER_OUTAGE"
			if not state.is_empty():
				tile.states.append(state)
				if state_events.has(state):
					tile.road_event_configs.append((state_events[state] as Dictionary).duplicate(true))
			if state == "FLOODED":
				_configure_flood_exits(board, tile, match_seed)

			if not pool.is_empty() and tile.road_event_configs.size() < 2:
				var first := marker % pool.size()
				tile.road_event_configs.append(_pool_config(pool[first], marker))
			if pool.size() > 1 and tile.road_event_configs.size() < 2:
				var second := (int(marker / maxi(pool.size(), 1)) + 3) % pool.size()
				if second == marker % pool.size():
					second = (second + 1) % pool.size()
				tile.road_event_configs.append(_pool_config(pool[second], int(marker / 7)))


func _pool_config(raw: Variant, marker: int) -> Dictionary:
	var source: Dictionary = raw
	var config := {
		"event_id": source.get("event_id", ""),
		"probability": source.get("probability", 0.0),
	}
	var variants: Array = source.get("probabilities", [])
	if not variants.is_empty():
		config["probability"] = variants[marker % variants.size()]
	return config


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


func pending_page(actor: Player) -> Dictionary:
	var pending: Dictionary = actor.pending_road_event
	if pending.is_empty():
		return {}
	var definition := event_definition(pending.get("event_id", ""))
	var selected_case := _case_by_id(definition, pending.get("case_id", ""))
	if selected_case.is_empty():
		return {}
	var choices: Array[Dictionary] = []
	for action: Dictionary in selected_case.get("actions", []):
		if conditions_met(action.get("conditions", []), actor, pending.get("tile", null), [], 0):
			choices.append({
				"id": action.get("id", ""),
				"label": action.get("name", ""),
				"desc": _action_preview(actor, action),
			})
	var consequences: String = _effect_summary(selected_case.get("initial_effects", []))
	var body: String = selected_case.get("description", definition.get("description", ""))
	if not consequences.is_empty():
		body += "\n\n[color=#e0a85c]Hậu quả ban đầu: %s[/color]" % consequences
	return {
		"title": definition.get("name", pending.get("event_id", "Biến cố")),
		"body": body,
		"typing": true,
		"choices": choices,
	}


## Roll theo thứ tự các ô thật sự đã đi vào. Một nước đi chỉ mở tối đa một biến
## cố để không chồng nhiều modal; các ô còn lại vẫn đã được khám phá bình thường.
##
## `priority` là ô đã cắt ngang chuyến đi, nếu có. Ô ấy được xét trước tất cả:
## người chơi vừa khựng lại giữa đường thì thứ hiện ra phải là chuyện của chỗ họ
## đang đứng, chứ không phải một vụ cướp ở ô nào đó đã đi qua từ nãy.
func try_trigger(actor: Player, entered: Array, board: Board, feed: Array,
		round_number: int, match_seed: int,
		priority: Vector2i = Vector2i(-1, -1)) -> Dictionary:
	if actor == null or not actor.pending_road_event.is_empty():
		return {}
	var order: Array = entered.duplicate()
	if order.has(priority):
		order.erase(priority)
		order.push_front(priority)
	for at: Vector2i in order:
		var tile := board.tile_at(at)
		if tile == null:
			continue
		for config: Dictionary in tile.road_event_configs:
			var event_id: String = config.get("event_id", "")
			var definition := event_definition(event_id)
			if definition.is_empty() or not conditions_met(
					definition.get("conditions", []), actor, tile, feed, round_number):
				continue
			var rng := RandomNumberGenerator.new()
			rng.seed = hash("%d:road-roll:%d:%s:%d:%d:%s" % [
				match_seed, round_number, actor.id, at.x, at.y, event_id])
			if rng.randf() > clampf(float(config.get("probability", 0.0)), 0.0, 1.0):
				continue
			var selected_case := _pick_weighted(definition.get("cases", []), rng)
			if selected_case.is_empty():
				continue
			actor.pending_road_event = {
				"event_id": event_id,
				"case_id": selected_case.get("id", ""),
				"tile": at,
				"status": STATUS_TRIGGERED,
				"triggered_turn": round_number,
			}
			_apply_effects(actor, selected_case.get("initial_effects", []), board, feed,
				round_number, match_seed, event_id, "", {})
			actor.pending_road_event["status"] = STATUS_WAITING
			actor.event_history.append(actor.pending_road_event.duplicate(true))
			return {
				"player": actor.id,
				"kind": "road_event",
				"ok": true,
				"event_id": event_id,
				"case_id": selected_case.get("id", ""),
				"text": "Biến cố: %s" % definition.get("name", event_id),
			}
	return {}


func conditions_met(conditions: Array, actor: Player, tile: Variant, feed: Array,
		round_number: int) -> bool:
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
	var definition := event_definition(actor.pending_road_event.get("event_id", ""))
	var selected_case := _case_by_id(definition, actor.pending_road_event.get("case_id", ""))
	for action: Dictionary in selected_case.get("actions", []):
		if action.get("id", "") == action_id:
			return {"ok": true, "reason": ""}
	return {"ok": false, "reason": "Lựa chọn không thuộc biến cố đang diễn ra."}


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


func resolve_action(actor: Player, encoded_action: String, board: Board, feed: Array,
		round_number: int, match_seed: int) -> Dictionary:
	var checked := check_action(actor, encoded_action)
	if not checked.get("ok", false):
		return {"player": actor.id if actor != null else "", "kind": "road_event",
			"ok": false, "text": checked.get("reason", "")}
	var pending := actor.pending_road_event
	var event_id: String = pending.get("event_id", "")
	var case_id: String = pending.get("case_id", "")
	var action_id := decode_action(encoded_action)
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
	if not (selected_action.get("outcomes", []) as Array).is_empty():
		outcome = _pick_weighted(selected_action.get("outcomes", []), rng)
	var effects: Array = selected_action.get("effects", [])
	var text: String = selected_action.get("result_text", "")
	if not outcome.is_empty():
		effects = outcome.get("effects", [])
		text = outcome.get("text", text)
	var meta := {"date": "", "time": ""}
	var applied := _apply_effects(actor, effects, board, feed, round_number, match_seed,
		event_id, action_id, meta)

	var bonus: Dictionary = selected_action.get("profession_bonus", {})
	if not bonus.is_empty() and conditions_met(bonus.get("conditions", []), actor,
			board.tile_at(actor.coord), feed, round_number):
		_apply_effects(actor, bonus.get("effects", []), board, feed, round_number,
			match_seed, event_id, action_id, meta)
		text += ("\n\n" if not text.is_empty() else "") + String(bonus.get("text", ""))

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
	}


func _apply_effects(actor: Player, effects: Array, board: Board, feed: Array,
		round_number: int, match_seed: int, event_id: String, action_id: String,
		meta: Dictionary) -> Dictionary:
	var result := {"task_created": false}
	for effect: Dictionary in effects:
		match String(effect.get("type", "")):
			"modify_hunger": actor.set_hunger(actor.hunger + int(effect.get("amount", 0)))
			"modify_thirst": actor.set_thirst(actor.thirst + int(effect.get("amount", 0)))
			"modify_money": actor.earn(int(effect.get("amount", 0)))
			"modify_reputation": actor.change_reputation(int(effect.get("amount", 0)))
			"set_profession": actor.job = String(effect.get("value", Player.NO_JOB))
			"add_flag": actor.add_flag(String(effect.get("value", "")))
			"temporary_effect": add_temporary_effect(actor, effect, round_number, event_id)
			"bubble_post": _create_bubble(feed, effect, actor, event_id, round_number, meta)
			"create_task":
				var task: Dictionary = (effect.get("task", {}) as Dictionary).duplicate(true)
				task["source"] = Mission.SRC_EVENT
				task["source_id"] = "%s:%s" % [event_id, action_id]
				task["source_event_id"] = event_id
				task["source_action_id"] = action_id
				task["accepted"] = true
				if Missions.create(actor, task, round_number) != null:
					result["task_created"] = true
			"teleport": _teleport(actor, effect, board, match_seed)
			_:
				push_warning("Effect biến cố chưa được hỗ trợ: %s" % effect.get("type", ""))
	return result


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
	if actor == null:
		return false
	for effect: Dictionary in actor.temporary_effects:
		if effect.get("active", true) and effect.get("type", "") == type \
				and int(effect.get("expires_turn", round_number)) >= round_number:
			return true
	return false


func free_movement_tiles(actor: Player, round_number: int) -> int:
	var total := 0
	for effect: Dictionary in actor.temporary_effects:
		if effect.get("type", "") == "free_movement" and effect.get("active", true) \
				and int(effect.get("expires_turn", round_number)) >= round_number:
			total += maxi(int(effect.get("value", 0)), 0)
	return total


## Lý do một nước đi bị chặn NGAY TỪ LÚC CHỐT LƯỢT. Ở đây chỉ còn những rào cản
## mà người chơi đã biết rõ: hiệu ứng đang mang trên người, do chính họ nhận lấy
## từ một biến cố trước đó. Trạng thái của ô thì không — cái đó thuộc về
## `trace_route()`, và người chơi chỉ vấp phải nó khi đã đi thật.
func movement_block_reason(actor: Player, from: Vector2i, to: Vector2i,
		board: Board, round_number: int) -> String:
	if has_effect(actor, "stun", round_number):
		return "Bạn đang choáng và chưa thể di chuyển trong lượt này."
	for effect: Dictionary in actor.temporary_effects:
		if effect.get("type", "") != "movement_restriction" or not effect.get("active", true) \
				or int(effect.get("expires_turn", round_number)) < round_number:
			continue
		var restricted: Variant = effect.get("value", null)
		if restricted == null or not restricted is Array:
			return "Tuyến đường tạm thời bị phong tỏa."
		for direction: Variant in restricted:
			if direction is String and Board.DIRECTIONS.has(direction) \
					and board.step_from(from, direction) == to:
				return "Hiệu ứng hiện tại không cho phép đi theo hướng này."
	return ""


## Đi thử lộ trình theo đúng thứ tự từng ô mà Giai đoạn Thực thi sẽ đi qua, để
## biết chuyến đi thật sự tới được đâu.
##
## Trả về { path, reason, state, stopped }:
## - `path` là đoạn đường đi được. Ô làm chuyến đi đứt gánh VẪN nằm trong đó:
##   người chơi bước vào rồi mới kẹt lại, nên họ đứng ở chính ô ấy khi lượt khép.
## - `path` rỗng nghĩa là ngay bước đầu đã không nhấc chân lên nổi — đó là lúc
##   người chơi đang đứng trên ô ngập và chọn đúng một lối ra bị nước cuốn.
## - `reason` rỗng nghĩa là đi trọn lộ trình, không gặp gì cả.
##
## Hàm này chỉ đọc trạng thái ô nên trong cùng một vòng, gọi lúc nào cũng ra một
## kết quả: mọi máy đều cắt lộ trình ở đúng một chỗ.
func trace_route(from: Vector2i, path: Array, board: Board) -> Dictionary:
	var walked: Array[Vector2i] = []
	var previous := from
	for step: Vector2i in path:
		var origin := board.tile_at(previous)
		# Lối ra bị chặn thì chân còn chưa rời ô cũ, nên ô này không được tính là
		# đã đi qua.
		if origin != null and origin.blocked_outgoing_neighbors.has(step):
			return {"path": walked, "reason": FLOOD_EXIT_REASON, "state": "FLOODED",
				"stopped": true}
		walked.append(step)
		previous = step
		var tile := board.tile_at(step)
		if tile == null:
			continue
		for state: String in tile.states:
			if BLOCKING_STATES.has(state):
				return {"path": walked, "reason": String(BLOCKING_STATES[state]),
					"state": state, "stopped": true}
	return {"path": walked, "reason": "", "state": "", "stopped": false}


func _teleport(actor: Player, effect: Dictionary, board: Board, match_seed: int) -> void:
	var target := Vector2i(-1, -1)
	if effect.get("target", "") == "nearest_safe":
		for key: String in Board.DIRECTIONS:
			var candidate := board.step_from(actor.coord, key)
			var tile := board.tile_at(candidate)
			if tile != null and tile.states.is_empty():
				target = candidate
				break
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
func ensure_story_posts(feed: Array, round_number: int, date: String, time: String,
		match_seed: int) -> void:
	for post: Dictionary in feed:
		if post.get("related_event_id", "") == "missing_person":
			return
	var trigger: Dictionary = event_definition("missing_person").get("story_trigger", {})
	var start_round := int(trigger.get("start_round", 3))
	if round_number < start_round:
		return
	var n := round_number - start_round + 1
	var probability := clampf(n * float(trigger.get("base_probability", 0.0)), 0.0, 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:missing-person-story:%d" % [match_seed, round_number])
	if rng.randf() > probability:
		return
	feed.push_front({
		"id": "road-story-missing-person",
		"author": "Người dân thành phố",
		"author_id": "",
		"anonymous": false,
		"date": date,
		"time": time,
		"coord": null,
		"place": "",
		"text": "Người thân của tôi đã mất tích. Mong mọi người giúp tìm kiếm.",
		"content": "Người thân của tôi đã mất tích. Mong mọi người giúp tìm kiếm.",
		"source_type": "NPC",
		"sourceType": "NPC",
		"related_event_id": "missing_person",
		"relatedEventId": "missing_person",
		"created_turn": round_number,
		"createdAt": round_number,
		"dislikes": [],
	})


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
	var parts: PackedStringArray = []
	for effect: Dictionary in effects:
		var amount := int(effect.get("amount", 0))
		match String(effect.get("type", "")):
			"modify_hunger": parts.append("Đói %+d" % amount)
			"modify_thirst": parts.append("Khát %+d" % amount)
			"modify_money": parts.append("Tiền %+d $" % amount)
			"modify_reputation": parts.append("Uy tín %+d" % amount)
			"temporary_effect":
				var key: String = effect.get("effect", "")
				var duration := int(effect.get("duration", 1))
				var name: String = EFFECT_LABELS.get(key, key)
				if key == "free_movement":
					parts.append("%s: %d ô (%d lượt)" % [name, int(effect.get("value", 0)), duration])
				elif key == "money_modifier":
					parts.append("%s: %+d $ (%d lượt)" % [name, int(effect.get("value", 0)), duration])
				else:
					parts.append("%s (%d lượt)" % [name, duration])
			"teleport": parts.append("Được đưa tới một ô an toàn gần đó")
	return " · ".join(parts)


## Dòng mô tả ngắn hiện dưới một nút lựa chọn trong cửa sổ biến cố: hiệu ứng
## gặp phải và thông số nào sẽ đổi nếu bấm nút đó. Kết quả có thể may rủi (mảng
## `outcomes`), nên mỗi khả năng hiện riêng một dòng kèm xác suất.
func _action_preview(actor: Player, action: Dictionary) -> String:
	var lines: PackedStringArray = []
	var outcomes: Array = action.get("outcomes", [])
	if not outcomes.is_empty():
		var total := 0.0
		for outcome: Dictionary in outcomes:
			total += maxf(float(outcome.get("weight", 1.0)), 0.0)
		for outcome: Dictionary in outcomes:
			var chance := 0
			if total > 0.0:
				chance = int(roundf(maxf(float(outcome.get("weight", 1.0)), 0.0) / total * 100.0))
			var summary := _effect_summary(outcome.get("effects", []))
			lines.append("%d%%: %s" % [chance, summary if not summary.is_empty() else "Không thay đổi"])
	else:
		var summary := _effect_summary(action.get("effects", []))
		lines.append(summary if not summary.is_empty() else "Không thay đổi")

	var bonus: Dictionary = action.get("profession_bonus", {})
	if not bonus.is_empty() and actor != null \
			and conditions_met(bonus.get("conditions", []), actor, null, [], 0):
		var bonus_summary := _effect_summary(bonus.get("effects", []))
		if not bonus_summary.is_empty():
			lines.append("Kỹ năng: %s" % bonus_summary)
	return "\n".join(lines)
