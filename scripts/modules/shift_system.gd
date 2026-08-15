class_name ShiftSystem
extends RefCounted

## Quản lý ca làm việc của người chơi cho các nghề nghiệp có màn hình làm việc riêng:
## Nhân viên Quán ăn, Fast Food, Quán nước, Cà phê.
## Module xử lý nhận báo cáo ca, chấm công, giải quyết gia hạn và khép ca quá giờ.

const LOG_PLACE := "place"

var shifts_done: Dictionary = {}
var shift_overtime: Dictionary = {}


func reset() -> void:
	shifts_done.clear()
	shift_overtime.clear()


func has_work_screen(actor: Player) -> bool:
	if actor == null:
		return false
	return RestaurantEvent.is_staff(actor) or FastfoodEvent.is_staff(actor) \
		or TeaStallEvent.is_staff(actor) or CafeEvent.is_staff(actor)


func shift_pending(player_id: String, players: Dictionary) -> bool:
	var actor: Player = players.get(player_id, null)
	return has_work_screen(actor) and not shifts_done.has(player_id)


func apply_shift(player_id: String, report: Dictionary, players: Dictionary,
		commerce: CommerceSystem, world: WorldState, round_number: int,
		personal_stamp_fn: Callable, shift_resolved_fn: Callable) -> void:
	var actor: Player = players.get(player_id, null)
	if actor == null or not has_work_screen(actor) or shifts_done.has(player_id):
		return
	shifts_done[player_id] = true
	shift_overtime.erase(player_id)

	var at_fastfood := FastfoodEvent.is_staff(actor)
	var at_tea := TeaStallEvent.is_staff(actor)
	var at_cafe := CafeEvent.is_staff(actor)
	var outcome: Dictionary
	var where := RestaurantEvent.BUILDING_ID
	if at_cafe:
		outcome = CafeEvent.resolve_shift(actor, commerce.cafe_orders, report)
		where = CafeEvent.BUILDING_ID
	elif at_tea:
		outcome = TeaStallEvent.resolve_shift(actor, commerce.tea_stall_orders, report)
		where = TeaStallEvent.BUILDING_ID
	elif at_fastfood:
		outcome = FastfoodEvent.resolve_shift(actor, commerce.fastfood_orders, report)
		where = FastfoodEvent.BUILDING_ID
	else:
		outcome = RestaurantEvent.resolve_shift(actor, commerce.restaurant_orders, report)

	Missions.record(actor, Missions.EV_ORDER, int(outcome.get("served", 0)))
	var stamp_text := String(personal_stamp_fn.call(player_id, "ca:%d" % round_number)) \
		if personal_stamp_fn.is_valid() else ""
	actor.note_here({
		"text": "Một ca làm tại %s" % Catalog.shared().building_name(where),
		"kind": LOG_PLACE,
		"date": world.date_text(),
		"time": stamp_text,
	})

	if at_cafe:
		outcome["job"] = CafeEvent.JOB
	elif at_tea:
		outcome["job"] = TeaStallEvent.JOB
	else:
		outcome["job"] = FastfoodEvent.JOB if at_fastfood else RestaurantEvent.JOB

	if shift_resolved_fn.is_valid():
		shift_resolved_fn.call(player_id, outcome)


func apply_extend(player_id: String, accept: bool, players: Dictionary,
		shift_resolved_fn: Callable) -> void:
	var actor: Player = players.get(player_id, null)
	if actor == null:
		return
	if TeaStallEvent.offer_open(actor):
		var word := TeaStallEvent.resolve_extend(actor, accept)
		word["job"] = TeaStallEvent.JOB
		if shift_resolved_fn.is_valid():
			shift_resolved_fn.call(player_id, word)
		return
	if CafeEvent.offer_open(actor):
		var reply := CafeEvent.resolve_extend(actor, accept)
		reply["job"] = CafeEvent.JOB
		if shift_resolved_fn.is_valid():
			shift_resolved_fn.call(player_id, reply)
		return
	if FastfoodEvent.offer_open(actor):
		var told := FastfoodEvent.resolve_extend(actor, accept)
		told["job"] = FastfoodEvent.JOB
		if shift_resolved_fn.is_valid():
			shift_resolved_fn.call(player_id, told)
		return
	if not RestaurantEvent.offer_open(actor):
		return
	var answer := RestaurantEvent.resolve_extend(actor, accept)
	answer["job"] = RestaurantEvent.JOB
	if shift_resolved_fn.is_valid():
		shift_resolved_fn.call(player_id, answer)


func close_open_shifts(player_order: Array, players: Dictionary, commerce: CommerceSystem,
		apply_shift_fn: Callable, apply_extend_fn: Callable) -> void:
	for id: String in shift_overtime.keys():
		if shift_pending(id, players):
			var waiting := commerce.fastfood_orders.size()
			var actor: Player = players.get(id, null)
			if actor != null:
				if TeaStallEvent.is_staff(actor):
					waiting = commerce.tea_stall_orders.size()
				elif CafeEvent.is_staff(actor):
					waiting = commerce.cafe_orders.size()
			if apply_shift_fn.is_valid():
				apply_shift_fn.call(id, {
					"takes": {},
					"served": {},
					"cook_scores": [],
					"pack_scores": [],
					"bar_scores": [],
					"overtime": true,
					"left": waiting,
					"revenue": 0,
					"menu": [],
				})
	for id: String in player_order:
		var actor: Player = players.get(id, null)
		if actor != null:
			if RestaurantEvent.offer_open(actor) or FastfoodEvent.offer_open(actor) \
					or TeaStallEvent.offer_open(actor) or CafeEvent.offer_open(actor):
				if apply_extend_fn.is_valid():
					apply_extend_fn.call(id, false)
