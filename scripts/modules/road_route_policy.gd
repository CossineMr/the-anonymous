class_name RoadRoutePolicy
extends RefCounted

## Luật đi đường và hiệu ứng tạm thời, tách khỏi nội dung/kết quả biến cố. Đây là
## vùng thường được sửa bởi nhánh bản đồ, nên không còn đụng phần action/effect.

const HIDDEN_BLOCKING_STATES: Array[String] = ["FLOODED", "FIRE", "POWER_OUTAGE"]


static func has_effect(actor: Player, type: String, round_number: int) -> bool:
	if actor == null:
		return false
	for effect: Dictionary in actor.temporary_effects:
		if effect.get("active", true) and effect.get("type", "") == type \
				and int(effect.get("expires_turn", round_number)) >= round_number:
			return true
	return false


static func free_movement_tiles(actor: Player, round_number: int) -> int:
	if actor == null:
		return 0
	var total := 0
	for effect: Dictionary in actor.temporary_effects:
		if effect.get("type", "") == "free_movement" and effect.get("active", true) \
				and int(effect.get("expires_turn", round_number)) >= round_number:
			total += maxi(int(effect.get("value", 0)), 0)
	return total


static func trace_route(from: Vector2i, requested_path: Array, board: Board) -> Dictionary:
	var travelled: Array[Vector2i] = []
	var previous := from
	for step: Vector2i in requested_path:
		var previous_tile := board.tile_at(previous)
		if previous_tile != null and previous_tile.blocked_outgoing_neighbors.has(step):
			return {
				"path": travelled,
				"stopped": true,
				"tile": previous,
				"state": "FLOODED",
				"reason": "Dòng nước ngập bất ngờ chặn lối; bạn phải đứng lại tại chỗ.",
			}

		travelled.append(step)
		var entered_tile := board.tile_at(step)
		if entered_tile != null:
			for state: String in HIDDEN_BLOCKING_STATES:
				if entered_tile.states.has(state):
					return {
						"path": travelled,
						"stopped": true,
						"tile": step,
						"state": state,
						"reason": hidden_state_stop_reason(state),
					}
		previous = step
	return {"path": travelled, "stopped": false}


static func hidden_state_stop_reason(state: String) -> String:
	match state:
		"FLOODED":
			return "Bạn bất ngờ gặp đoạn đường ngập và phải dừng hành trình tại đây."
		"FIRE":
			return "Bạn bất ngờ gặp khu vực đang cháy và phải dừng hành trình tại đây."
		"POWER_OUTAGE":
			return "Khu vực bất ngờ mất điện; hành trình của bạn phải dừng lại tại đây."
	return "Hành trình của bạn bị gián đoạn đột ngột tại đây."


static func movement_block_reason(actor: Player, from: Vector2i, to: Vector2i,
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
