extends Node

## Trạng thái ván chơi và vòng lặp lượt.
##
## Trò chơi chạy theo lượt đồng thời: trong một lượt, mọi người cùng suy nghĩ
## và chốt đúng một quyết định. Quyết định đã chốt KHÔNG làm thay đổi thế giới
## ngay; tất cả chỉ được thực thi cùng lúc ở Giai đoạn Thực thi cuối lượt, nên
## không ai có lợi thế vì bấm nhanh hơn.
##
## Mọi thứ hiển thị cho người chơi phải đi qua `observe()`. Bản đồ đầy đủ nằm
## ở đây nhưng không được đưa thẳng ra giao diện.

signal game_started(board: Board)
signal round_started(round_number: int)
signal intent_recorded(player_id: String)
signal round_executed(results: Array)

## Thời gian chạy hoạt ảnh cho mỗi ô đi qua. Giai đoạn Thực thi kéo dài đúng
## bằng thời gian hoạt ảnh cần, nên con số này quyết định lượt nhanh hay chậm.
## Số ô đi mỗi lượt không giới hạn, nên đường đi càng dài lượt càng lâu.
const MOVE_STEP_SECONDS := 0.7

## Khoảng lặng ngắn sau khi hoạt ảnh chạy xong, trước khi mở lượt mới.
const EXECUTION_TAIL_SECONDS := 0.4

## Mỗi bước của một quy trình nhiều bước (ví dụ vòng tuyển dụng) chạy chừng này
## giây. Chậm hẳn lại như vậy thì mỗi bước mới ra dáng một vòng xét duyệt đang
## được cân nhắc, chứ không phải một danh sách chớp qua trong nháy mắt.
const PROCESS_STEP_SECONDS := 1.8

## Việc bốc nội dung của sự kiện trường học, dùng làm hạt giống cho event_rng.
const SCHOOL_PURPOSE := "truong"

## Buổi học của khóa cộng đồng — không phải một lựa chọn, chỉ là lượt học trôi
## qua, nên nó không nằm trong danh mục hành động của công trình.
const ACT_CLASS := "school_class"

## Màu quân cờ, gán theo thứ tự người chơi tham gia.
const PLAYER_COLORS: Array[Color] = [
	Color("#e8b04b"),
	Color("#5bc0eb"),
	Color("#e8685d"),
	Color("#7fc97f"),
	Color("#c48fd9"),
	Color("#e89ab8"),
	Color("#7f8fe0"),
	Color("#d9d055"),
]

enum Phase {
	PLANNING,   ## Mọi người đang suy nghĩ và chốt quyết định
	EXECUTING,  ## Đang thực thi đồng loạt, không nhận thêm quyết định
}

var catalog: Catalog
var board: Board
var world: WorldState

## Hạt giống của ván. Giữ lại để dựng những lần bốc ngẫu nhiên giữa ván sao cho
## mọi máy ra cùng kết quả.
var match_seed: int = 0

var players: Dictionary = {}            ## player_id -> Player
var player_order: Array[String] = []    ## thứ tự tham gia, dùng để duyệt xác định
var round_number: int = 1
var phase: Phase = Phase.PLANNING

## Quyết định đã chốt của lượt này: player_id -> TurnIntent. Bên chủ ván giữ
## bản đầy đủ; máy khách chỉ giữ quyết định của chính mình.
var intents: Dictionary = {}

## Ai đã chốt xong lượt. Danh sách này được đồng bộ cho mọi máy để hiển thị
## tiến độ, nhưng nội dung quyết định thì không.
var confirmed: Array[String] = []

## Lựa chọn đang dở, chưa bấm xác nhận. Hết giờ suy nghĩ thì bản nháp này vẫn
## được đem đi thực thi, nên người chơi chọn xong đường là đủ.
var drafts: Dictionary = {}

## Giai đoạn Thực thi của lượt vừa rồi kéo dài bao lâu, tính từ hoạt ảnh dài
## nhất phải chạy.
var execution_seconds: float = 0.0

## Lời báo dành riêng cho từng người ở đầu lượt mới, ví dụ quyết định thôi
## việc: player_id -> lời báo. Dọn sạch mỗi khi mở lượt.
var round_notices: Dictionary = {}


func _ready() -> void:
	catalog = Catalog.shared()


## Khởi tạo trọn vẹn một ván mới: bản đồ, công trình cố định, người chơi,
## thời gian, rồi trạng thái thế giới.
##
## `player_defs` là mảng Dictionary dạng { "id": "p1", "name": "An" }. Nghề
## nghiệp do đây bốc ngẫu nhiên chứ người chơi không tự chọn.
func start_game(player_defs: Array, board_seed: int = 0, board_size: int = 0) -> void:
	if catalog == null:
		catalog = Catalog.shared()

	var rng := RandomNumberGenerator.new()
	rng.seed = board_seed
	match_seed = board_seed

	if board_size > 0:
		board = Board.custom(board_size, board_seed, catalog)
	else:
		board = Board.for_players(player_defs.size(), board_seed, catalog)

	players.clear()
	player_order.clear()
	intents.clear()
	drafts.clear()
	confirmed.clear()
	execution_seconds = 0.0
	round_number = 1
	phase = Phase.PLANNING

	var starts := board.random_coords(player_defs.size(), rng)
	for def: Dictionary in player_defs:
		var id: String = def.get("id", "")
		if id.is_empty() or players.has(id):
			push_warning("Bỏ qua người chơi thiếu id hoặc trùng id: %s" % def)
			continue
		var index := player_order.size()
		var at: Vector2i = starts[index] if index < starts.size() else Vector2i.ZERO
		# Ai cũng vào ván với hai bàn tay trắng: chưa nghề, chưa lương, sống bằng
		# trợ cấp cho tới khi tự đi xin được việc.
		var new_player := Player.create(id, def.get("name", id), Player.NO_JOB, at)
		new_player.color = PLAYER_COLORS[index % PLAYER_COLORS.size()]
		players[id] = new_player
		player_order.append(id)
		board.tile_at(at).add_occupant(id)

	world = WorldState.create(rng, board_seed)

	# Lượt 1 cũng là một kỳ trợ cấp, nên ai cũng vào ván với tiền sẵn trong túi.
	pay_subsidy()

	game_started.emit(board)
	round_started.emit(round_number)


## Lượt này có phải kỳ phát trợ cấp không: lượt 1, 6, 11...
func is_subsidy_round(which_round: int) -> bool:
	return (which_round - 1) % Player.SUBSIDY_EVERY == 0


## Phát trợ cấp nhà nước. Chỉ người chưa có việc mới được nhận: đã đi làm thì
## sống bằng lương của mình.
func pay_subsidy() -> void:
	for id: String in player_order:
		if not players[id].has_job():
			players[id].earn(Player.SUBSIDY)


## Trả lương của lượt cho những ai đang có việc.
func pay_wages() -> void:
	for id: String in player_order:
		var actor: Player = players[id]
		if actor.has_job():
			actor.earn(SchoolEvent.wage(actor))


func player(player_id: String) -> Player:
	return players.get(player_id, null)


func is_running() -> bool:
	return board != null and not player_order.is_empty()


# --- Bước 1: đọc trạng thái ------------------------------------------------

## Ảnh chụp toàn bộ trạng thái thế giới ở đầu lượt. Đây là góc nhìn của hệ
## thống, dùng cho kiểm thử và ghi vết — không bao giờ hiển thị cho người chơi.
func world_snapshot() -> Dictionary:
	var player_states := {}
	for id: String in player_order:
		var p: Player = players[id]
		player_states[id] = {
			"name": p.display_name,
			"job": p.job,
			"coord": p.coord,
			"hunger": p.hunger,
			"thirst": p.thirst,
			"money": p.money,
			"reputation": p.reputation,
			"statuses": p.statuses.duplicate(),
			"inventory": p.inventory.size(),
			"quests": p.quests.size(),
			"discovered": p.discovered.size(),
		}

	var building_states := {}
	for building_id: String in board.building_ids():
		building_states[building_id] = {
			"coord": board.coord_of_building(building_id),
			"events": board.tile_at(board.coord_of_building(building_id)).events.size(),
		}

	var active_events: Array[Dictionary] = []
	var occupied: Dictionary = {}
	for y in board.size:
		for x in board.size:
			var tile := board.tile_at(Vector2i(x, y))
			for event: Dictionary in tile.events:
				active_events.append({"coord": tile.coord, "event": event})
			if not tile.occupants.is_empty():
				occupied[tile.coord] = tile.occupants.duplicate()

	return {
		"round": round_number,
		"phase": phase,
		"time": world.time_text(),
		"elapsed": world.elapsed_text(),
		"peaceful": world.is_peaceful(),
		"city_systems": world.city_systems.duplicate(),
		"players": player_states,
		"buildings": building_states,
		"events": active_events,
		"occupied_tiles": occupied,
	}


# --- Bước 2 & 3: dữ liệu ô hiện tại và những gì được phép thấy -------------

## Tất cả những gì một người chơi được phép biết ngay lúc này. Giao diện chỉ
## được đọc từ đây, không được đọc thẳng bản đồ.
func observe(player_id: String) -> Dictionary:
	var actor := player(player_id)
	if actor == null:
		return {}
	var tile := board.tile_at(actor.coord)

	var buildings_here: Array[Dictionary] = []
	for building_id: String in tile.buildings:
		buildings_here.append({
			"id": building_id,
			"name": catalog.building_name(building_id),
			"description": catalog.building(building_id).get("description", ""),
		})

	# Chỉ thấy người đứng cùng ô với mình.
	var people_here: Array[Dictionary] = []
	for other_id: String in tile.occupants:
		if other_id == player_id:
			continue
		var other: Player = players[other_id]
		# Nghề nghiệp chưa được công bố ở giai đoạn này nên không nêu ra đây.
		people_here.append({
			"id": other.id,
			"name": other.display_name,
			"color": other.color,
		})

	var exits: Array[Dictionary] = []
	for key: String in Board.DIRECTIONS:
		if board.in_bounds(actor.coord + Board.DIRECTIONS[key]):
			exits.append({"id": key, "name": Board.DIRECTION_NAMES[key]})

	return {
		"round": round_number,
		"date": world.date_text(),
		"time": world.time_text(),
		"elapsed": world.elapsed_text(),
		"self": {
			"id": actor.id,
			"name": actor.display_name,
			"hunger": actor.hunger,
			"thirst": actor.thirst,
			# Thanh đói không hạ xuống dưới mốc này chừng nào chưa uống nước.
			"hunger_floor": actor.hunger_floor(),
			"vital_max": Player.VITAL_MAX,
			"money": actor.money,
			"reputation": actor.reputation,
			"reputation_max": Player.REPUTATION_MAX,
			"statuses": actor.statuses,
			"inventory": actor.inventory,
			"quests": actor.quests,
			"messages": actor.phone.messages.size(),
			# Nghề nghiệp và công việc đang làm — chỉ mình người chơi thấy.
			"job": actor.job,
			"job_name": catalog.job_name(actor.job) if actor.has_job() else "",
			"job_level": actor.job_level,
			"career": actor.career,
			"wage": SchoolEvent.wage(actor) if actor.has_job() else 0,
			"busy_kind": actor.busy_kind,
			"busy_left": actor.busy_left,
			"passives": actor.passives,
		},
		"coord": actor.coord,
		"place_name": tile.display_name,
		"scene": tile.description,
		# Ô trống thì lời dẫn đứng một mình, giao diện không nêu tên nơi chốn.
		"empty": tile.is_empty_place(),
		"buildings": buildings_here,
		"people": people_here,
		"events": tile.events,
		"quests_here": quests_available_at(player_id),
		"exits": exits,
		"actions": available_actions(player_id),
	}


## Nhiệm vụ có thể nhận hoặc tiếp tục tại ô đang đứng. Chưa có nguồn sinh
## nhiệm vụ nào ở giai đoạn này nên danh sách còn rỗng.
func quests_available_at(player_id: String) -> Array:
	var actor := player(player_id)
	if actor == null:
		return []
	var here := actor.coord
	var result: Array = []
	for quest: Dictionary in actor.quests:
		if quest.get("coord", here) == here:
			result.append(quest)
	return result


## Những hành động của công trình mà người chơi này được mở. Ô thường luôn trả
## về mảng rỗng: ở đó chỉ có thể đi qua hoặc chờ.
func available_actions(player_id: String) -> Array:
	var actor := player(player_id)
	if actor == null:
		return []
	var tile := board.tile_at(actor.coord)
	if tile == null or not tile.is_building():
		return []
	var result: Array = []
	for action: Dictionary in catalog.building_actions(tile.building_id()):
		if _is_action_open(action, actor):
			result.append(action)
	return result


# --- Bước 5: kiểm tra hành động -------------------------------------------

## Lời giải thích vì sao người chơi đang không rời chỗ được.
func busy_reason(actor: Player) -> String:
	if actor.busy_kind == Player.BUSY_COURSE:
		return "Bạn đang theo khóa học, còn %d lượt nữa mới xong." % actor.busy_left
	return "Bạn đang trong ca làm, còn %d lượt nữa mới xong." % actor.busy_left


## Bộ sinh ngẫu nhiên cho một lần bốc nội dung hoặc một phép thử của sự kiện.
##
## Hạt giống dựng từ hạt giống ván, việc đang bốc, số vòng và người chơi, nên
## giao diện bốc trước hay Giai đoạn Thực thi bốc sau đều ra cùng kết quả, và
## máy nào cũng vậy.
func event_rng(purpose: String, player_id: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:%s:%d:%s" % [match_seed, purpose, round_number, player_id])
	return rng


## Kiểm tra một quyết định mà không đụng tới dữ liệu nào. Trả về
## { ok: bool, reason: String } — `reason` là lời giải thích để đưa lại cho
## người chơi khi hành động không hợp lệ.
func validate(player_id: String, intent: TurnIntent) -> Dictionary:
	if phase != Phase.PLANNING:
		return {"ok": false, "reason": "Lượt đang được thực thi, chưa nhận quyết định mới."}
	return check_legality(player_id, intent)


## Kiểm tra thuần tính hợp lệ của một quyết định, không xét đang ở giai đoạn
## nào. Giai đoạn Thực thi dùng lại đúng hàm này để soát lại điều kiện.
func check_legality(player_id: String, intent: TurnIntent) -> Dictionary:
	var actor := player(player_id)
	if actor == null:
		return {"ok": false, "reason": "Không có người chơi %s." % player_id}

	match intent.kind:
		TurnIntent.Kind.WAIT:
			return {"ok": true, "reason": ""}

		TurnIntent.Kind.MOVE:
			# Việc đang làm giữ chân người chơi tại chỗ cho tới khi xong.
			if actor.is_busy():
				return {"ok": false, "reason": busy_reason(actor)}
			if intent.path.is_empty():
				return {"ok": false, "reason": "Bạn chưa chọn ô nào để đi tới."}
			# Đường đi dài bao nhiêu ô cũng được, miễn là liền mạch và không
			# quay lại ô đã qua trong cùng lượt.
			var previous := actor.coord
			var seen := {actor.coord: true}
			for step: Vector2i in intent.path:
				if not board.in_bounds(step):
					return {"ok": false, "reason": "Có ô nằm ngoài thành phố."}
				if not board.is_adjacent(previous, step):
					return {"ok": false, "reason": "Đường đi phải gồm các ô liền kề nhau."}
				if seen.has(step):
					return {"ok": false, "reason": "Không được đi lại ô đã qua trong cùng lượt."}
				seen[step] = true
				previous = step
			return {"ok": true, "reason": ""}

		TurnIntent.Kind.ACTION:
			# Đang bận thì chỉ còn giải quyết được đúng việc mình đang làm.
			if actor.is_busy() and intent.action_id != SchoolEvent.ACT_TEACH:
				return {"ok": false, "reason": busy_reason(actor)}
			var tile := board.tile_at(actor.coord)
			if tile == null or not tile.is_building():
				return {"ok": false, "reason": "Ở đây không có công trình nào để tương tác."}
			for action: Dictionary in catalog.building_actions(tile.building_id()):
				if action.get("id", "") != intent.action_id:
					continue
				if not _is_action_open(action, actor):
					return {
						"ok": false,
						"reason": "%s chưa mở cho bạn: %s"
							% [action.get("label", intent.action_id), _blocking_reason(action, actor)],
					}
				return {"ok": true, "reason": ""}
			return {
				"ok": false,
				"reason": "%s không có hành động bạn vừa chọn." % tile.display_name,
			}

	return {"ok": false, "reason": "Loại hành động không nhận ra."}


## Ghi nhận quyết định hợp lệ và chốt lượt của người chơi đó. Không thay đổi
## thế giới — chỉ lưu lại chờ Giai đoạn Thực thi.
func record_intent(player_id: String, intent: TurnIntent) -> Dictionary:
	var check := validate(player_id, intent)
	if not check["ok"]:
		return check
	if has_confirmed(player_id):
		return {"ok": false, "reason": "Bạn đã chốt lượt rồi, không đổi được nữa."}

	intents[player_id] = intent
	drafts.erase(player_id)
	if not confirmed.has(player_id):
		confirmed.append(player_id)
	intent_recorded.emit(player_id)
	return {"ok": true, "reason": ""}


## Ghi lại lựa chọn đang dở. Chưa khoá lượt, nhưng nếu hết giờ mà người chơi
## chưa kịp bấm xác nhận thì đây là thứ được đem đi thực thi.
func record_draft(player_id: String, intent: TurnIntent) -> void:
	if has_confirmed(player_id):
		return
	if intent.kind == TurnIntent.Kind.WAIT:
		drafts.erase(player_id)
	else:
		drafts[player_id] = intent


func has_confirmed(player_id: String) -> bool:
	return confirmed.has(player_id)


## Gỡ quyết định đã ghi, dùng khi chủ ván từ chối một quyết định mà máy khách
## đã tạm khoá ở phía mình.
func clear_intent(player_id: String) -> void:
	intents.erase(player_id)
	confirmed.erase(player_id)
	drafts.erase(player_id)


func mark_confirmed(player_id: String) -> void:
	if not confirmed.has(player_id):
		confirmed.append(player_id)
		intent_recorded.emit(player_id)


func everyone_confirmed() -> bool:
	return confirmed.size() >= player_order.size()


func pending_count() -> int:
	return maxi(player_order.size() - confirmed.size(), 0)


## Quyết định của chính mình trong lượt này, null nếu chưa chốt.
func my_intent(player_id: String) -> TurnIntent:
	return intents.get(player_id, null)


## Bộ quyết định đầy đủ để gửi đi thực thi. Ai đã chốt thì dùng quyết định đã
## chốt; ai mới chọn dở mà chưa xác nhận thì vẫn dùng bản nháp của họ; ai
## không làm gì cả thì mặc định đứng yên.
func collect_intents() -> Dictionary:
	var full := {}
	for id: String in player_order:
		var intent: TurnIntent = intents.get(id, null)
		if intent == null:
			var draft: TurnIntent = drafts.get(id, null)
			if draft != null and check_legality(id, draft)["ok"]:
				intent = draft
		full[id] = intent.to_dict() if intent != null else TurnIntent.wait_turn().to_dict()
	return full


# --- Bước 6: giai đoạn thực thi -------------------------------------------

## Thực thi đồng loạt quyết định của tất cả người chơi.
##
## Mọi máy chạy hàm này với cùng một bộ quyết định và duyệt theo `player_order`
## nên kết quả giống hệt nhau. Đường đi của mọi người được chốt hết dựa trên
## trạng thái đầu lượt trước khi ghi bất cứ thay đổi nào, để không ai đi trước
## ai.
##
## Hàm này chưa mở lượt mới: giao diện còn phải chạy hoạt ảnh. Lượt kế tiếp
## bắt đầu khi `begin_next_round()` được gọi sau `execution_seconds` giây.
func execute_round(all_intents: Dictionary) -> Array:
	phase = Phase.EXECUTING
	var results: Array = []

	var parsed := {}
	for id: String in player_order:
		if all_intents.has(id):
			parsed[id] = TurnIntent.from_dict(all_intents[id])
		else:
			parsed[id] = TurnIntent.wait_turn()

	# Chốt trước đường đi của mọi người dựa trên vị trí đầu lượt.
	var routes := {}
	var longest := 0
	for id: String in player_order:
		var intent: TurnIntent = parsed[id]
		if intent.kind != TurnIntent.Kind.MOVE:
			continue
		if not check_legality(id, intent)["ok"]:
			continue
		routes[id] = intent.path.duplicate()
		longest = maxi(longest, intent.path.size())

	execution_seconds = MOVE_STEP_SECONDS * float(longest) + EXECUTION_TAIL_SECONDS

	# Người đang bận thì cả lượt của họ trôi qua trong buổi học hoặc ca làm.
	# Người rảnh thì tương tác được giải quyết tại chỗ họ đứng đầu lượt.
	for id: String in player_order:
		var intent: TurnIntent = parsed[id]
		if players[id].is_busy():
			results.append(_apply_busy_turn(id, intent))
		elif intent.kind == TurnIntent.Kind.ACTION:
			var done := _apply_action(id, intent.action_id, intent.choice)
			results.append(done)
			# Hoạt ảnh quy trình tuyển dụng phải chạy hết trong Giai đoạn Thực
			# thi, nên giai đoạn này không được kết thúc trước nó.
			if done.get("action", "") == SchoolEvent.ACT_APPLY:
				execution_seconds = maxf(execution_seconds,
					PROCESS_STEP_SECONDS * float((done.get("steps", []) as Array).size())
					+ EXECUTION_TAIL_SECONDS)

	# Rồi mới dời quân, tất cả cùng lúc.
	for id: String in player_order:
		if routes.has(id):
			results.append(_apply_move(id, routes[id]))
		elif parsed[id].kind == TurnIntent.Kind.MOVE:
			results.append({
				"player": id,
				"kind": "move",
				"ok": false,
				"text": "%s không đi được, đứng lại tại chỗ." % players[id].display_name,
			})
		elif parsed[id].kind == TurnIntent.Kind.WAIT:
			results.append({
				"player": id,
				"kind": "wait",
				"ok": true,
				"text": "%s đứng yên hết lượt." % players[id].display_name,
			})

	round_executed.emit(results)
	return results


## Mở lượt suy nghĩ tiếp theo. Gọi sau khi hoạt ảnh của Giai đoạn Thực thi đã
## chạy xong.
func begin_next_round() -> void:
	if phase != Phase.EXECUTING:
		return
	# Lượt vừa khép lại kéo theo vài ngày trên lịch thành phố.
	world.advance_after_round(round_number)
	round_number += 1
	round_notices.clear()
	# Ai đã cạn uy tín nghề thì lượt này mới nhận quyết định thôi việc, và dĩ
	# nhiên không còn lương của lượt đó nữa.
	_dismiss_failing_workers()
	if is_subsidy_round(round_number):
		pay_subsidy()
	pay_wages()
	intents.clear()
	drafts.clear()
	confirmed.clear()
	execution_seconds = 0.0
	phase = Phase.PLANNING
	round_started.emit(round_number)


## Cho thôi việc những ai đã hết sạch uy tín nghề, rồi để lại lời báo cho họ
## đọc ở đầu lượt.
func _dismiss_failing_workers() -> void:
	for id: String in player_order:
		var actor: Player = players[id]
		if SchoolEvent.should_fire(actor):
			round_notices[id] = SchoolEvent.fire(actor)


## Đi hết đường đã chọn, khám phá từng ô đi qua.
func _apply_move(player_id: String, path: Array) -> Dictionary:
	var actor: Player = players[player_id]
	var from := actor.coord
	board.tile_at(from).remove_occupant(player_id)
	for step: Vector2i in path:
		actor.discover(step)
	actor.coord = path[-1]
	board.tile_at(actor.coord).add_occupant(player_id)
	# Mỗi ô đi bộ ngốn một khoản đói khát bốc riêng, cộng vào cả hai thanh.
	var cost := Player.walk_cost(path.size(), _walk_rng(player_id))
	actor.add_travel_cost(cost)
	return {
		"player": player_id,
		"kind": "move",
		"ok": true,
		"from": from,
		"path": path,
		"to": actor.coord,
		"cost": cost,
		"hunger": actor.hunger,
		"thirst": actor.thirst,
		"text": "%s đi %d ô tới %s." % [
			actor.display_name, path.size(), board.tile_at(actor.coord).display_name
		],
	}


## Bộ sinh ngẫu nhiên cho một lần đi bộ. Hạt giống dựng từ hạt giống ván, số
## vòng và người đang đi nên máy nào cũng bốc ra đúng bấy nhiêu điểm, không phụ
## thuộc vào thứ tự gọi.
func _walk_rng(player_id: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:di:%d:%s" % [match_seed, round_number, player_id])
	return rng


## Một lượt của người đang bận: buổi học hoặc ca làm tự trôi qua, quyết định
## duy nhất của người chơi là cách cư xử trong tình huống gặp phải.
func _apply_busy_turn(player_id: String, intent: TurnIntent) -> Dictionary:
	var actor: Player = players[player_id]
	var rng := event_rng(SCHOOL_PURPOSE, player_id)
	if actor.busy_kind == Player.BUSY_COURSE:
		return _school_result(player_id, ACT_CLASS, SchoolEvent.resolve_class_turn(actor, rng))
	var choice := -1
	if intent.kind == TurnIntent.Kind.ACTION and intent.action_id == SchoolEvent.ACT_TEACH:
		choice = intent.choice
	return _school_result(player_id, SchoolEvent.ACT_TEACH,
		SchoolEvent.resolve_teaching_turn(actor, rng, choice))


## Kiểm tra lại điều kiện ngay lúc thực thi: trạng thái có thể đã đổi kể từ
## lúc người chơi chốt quyết định.
func _apply_action(player_id: String, action_id: String, choice: int = -1) -> Dictionary:
	var actor: Player = players[player_id]
	var recheck := check_legality(player_id, TurnIntent.interact(action_id, choice))
	if not recheck["ok"]:
		return {
			"player": player_id,
			"kind": "action",
			"ok": false,
			"text": "%s không thực hiện được: %s" % [actor.display_name, recheck["reason"]],
		}
	var tile := board.tile_at(actor.coord)
	if tile.building_id() == SchoolEvent.BUILDING_ID:
		return _apply_school_action(player_id, action_id, choice)
	return {
		"player": player_id,
		"kind": "action",
		"ok": true,
		"action": action_id,
		"building": tile.building_id(),
		"text": "%s: %s tại %s." % [
			actor.display_name, catalog.action_label(action_id), tile.display_name
		],
	}


## Xử lý một lựa chọn trong cửa sổ sự kiện của trường học.
func _apply_school_action(player_id: String, action_id: String, choice: int) -> Dictionary:
	var actor: Player = players[player_id]
	var rng := event_rng(SCHOOL_PURPOSE, player_id)
	var outcome := {}
	match action_id:
		SchoolEvent.ACT_LEAVE:
			outcome = SchoolEvent.resolve_leave(actor, rng)
		SchoolEvent.ACT_APPLY:
			outcome = SchoolEvent.resolve_apply(actor, rng)
		SchoolEvent.ACT_ENROLL:
			outcome = SchoolEvent.resolve_enroll(actor, rng)
		SchoolEvent.ACT_TEACH:
			outcome = SchoolEvent.resolve_teaching_turn(actor, rng, choice)
		SchoolEvent.ACT_PROMOTE:
			outcome = SchoolEvent.resolve_promotion(actor, rng)
	return _school_result(player_id, action_id, outcome)


## Gói kết quả của một sự kiện trường học về đúng một dạng cho giao diện đọc.
##
## `ok` ở đây nói rằng hành động đã được thực hiện, còn `success` mới là kết
## quả của nó — trượt vòng tuyển dụng vẫn là một lượt đã diễn ra bình thường.
func _school_result(player_id: String, action_id: String, outcome: Dictionary) -> Dictionary:
	return {
		"player": player_id,
		"kind": "school",
		"ok": true,
		"action": action_id,
		"success": outcome.get("ok", true),
		"text": outcome.get("text", ""),
		"steps": outcome.get("steps", []),
		"reached": outcome.get("reached", -1),
		"reason": outcome.get("reason", ""),
		"last": outcome.get("last", false),
		"grade": outcome.get("grade", ""),
		"career": outcome.get("career", players[player_id].career),
		"reputation": outcome.get("reputation", 0),
	}


func _is_action_open(action: Dictionary, actor: Player) -> bool:
	var allowed_jobs: Array = action.get("jobs", [])
	if not allowed_jobs.is_empty() and not allowed_jobs.has(actor.job):
		return false
	for flag: String in action.get("requires_flags", []):
		if not actor.has_flag(flag):
			return false
	# Cờ chặn: có nó là vĩnh viễn không làm được việc này nữa.
	for flag: String in action.get("forbids_flags", []):
		if actor.has_flag(flag):
			return false
	for status: String in action.get("requires_statuses", []):
		if status == Catalog.ANY_STATUS:
			if actor.statuses.is_empty():
				return false
		elif not actor.has_status(status):
			return false
	return true


## Lý do cụ thể khiến một hành động chưa mở, để giải thích cho người chơi.
func _blocking_reason(action: Dictionary, actor: Player) -> String:
	var allowed_jobs: Array = action.get("jobs", [])
	if not allowed_jobs.is_empty() and not allowed_jobs.has(actor.job):
		var names: PackedStringArray = []
		for job_id: String in allowed_jobs:
			names.append(catalog.job_name(job_id))
		return "chỉ dành cho %s." % " hoặc ".join(names)
	for flag: String in action.get("requires_flags", []):
		if not actor.has_flag(flag):
			return "bạn chưa có thứ cần thiết để làm việc này."
	for flag: String in action.get("forbids_flags", []):
		if actor.has_flag(flag):
			return "cánh cửa này đã đóng lại với bạn."
	for status: String in action.get("requires_statuses", []):
		if status == Catalog.ANY_STATUS and actor.statuses.is_empty():
			return "bạn đang không mang trạng thái bất lợi nào."
		if status != Catalog.ANY_STATUS and not actor.has_status(status):
			return "bạn không ở trong trạng thái phù hợp."
	return "chưa đủ điều kiện."


## Lời dẫn dạng văn bản cho ô hiện tại, dựng từ đúng phần observe() trả về.
func narrate(player_id: String) -> String:
	var info := observe(player_id)
	if info.is_empty():
		return ""

	var lines: PackedStringArray = []
	lines.append("%s · đã chơi %s" % [info["time"], info["elapsed"]])
	lines.append(info["self"]["name"])
	lines.append("Đói %d/%d · Khát %d/%d" % [
		info["self"]["hunger"], info["self"]["vital_max"],
		info["self"]["thirst"], info["self"]["vital_max"],
	])
	lines.append("%d $ · uy tín %d/%d" % [
		info["self"]["money"], info["self"]["reputation"], info["self"]["reputation_max"],
	])
	lines.append("")
	if not info["empty"]:
		lines.append(info["place_name"])
	lines.append(info["scene"])

	for building: Dictionary in info["buildings"]:
		lines.append("Tại đây có %s. %s" % [building["name"], building["description"]])

	var people: Array = info["people"]
	if not people.is_empty():
		var names: PackedStringArray = []
		for person: Dictionary in people:
			names.append(person["name"])
		lines.append("Cùng ô với bạn: %s." % ", ".join(names))

	var actions: Array = info["actions"]
	if not actions.is_empty():
		lines.append("Bạn có thể:")
		for action: Dictionary in actions:
			lines.append("- %s: %s" % [action.get("label", ""), action.get("description", "")])
	elif not info["buildings"].is_empty():
		lines.append("Bạn không có việc gì cần làm ở đây lúc này.")
	else:
		lines.append("Chỗ này chỉ để đi qua hoặc dừng chân.")

	var exit_names: PackedStringArray = []
	for exit_info: Dictionary in info["exits"]:
		exit_names.append(exit_info["name"])
	lines.append("Hướng đi được: %s." % ", ".join(exit_names))

	var statuses: Array = info["self"]["statuses"]
	if not statuses.is_empty():
		lines.append("Đang mang: %s." % ", ".join(statuses))

	return "\n".join(lines)
