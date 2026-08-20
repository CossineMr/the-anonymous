class_name UndergroundTrustExchange
extends RefCounted

const SpecialEventPostsModule = preload("res://scripts/modules/special_event_posts.gd")

## Sàn Tín Nhiệm Ngầm là ô sự kiện đặc biệt tồn tại suốt ván. Mọi tỷ lệ quy
## đổi nằm tập trung ở đây để giao diện chỉ hiển thị và gửi số đơn vị giao dịch.

const SCENERY_ID := "underground_trust_exchange"
const DISPLAY_NAME := "Sàn Tín Nhiệm Ngầm"

const MONEY_TO_REPUTATION_COST := 100
const MONEY_TO_REPUTATION_GAIN := 10
const REPUTATION_TO_MONEY_COST := 10
const REPUTATION_TO_MONEY_GAIN := 100


static func is_exchange_tile(tile: Tile) -> bool:
	return tile != null and (tile.scenery_id == SCENERY_ID \
		or tile.display_name == DISPLAY_NAME)


static func find_tile(board) -> Tile:
	if board == null:
		return null
	for y in board.size:
		for x in board.size:
			var tile: Tile = board.tile_at(Vector2i(x, y))
			if is_exchange_tile(tile):
				return tile
	return null


static func get_exchange_coord(board) -> Vector2i:
	var tile := find_tile(board)
	if tile != null:
		return tile.coord
	if board != null and "underground_trust_exchange_coord" in board:
		return board.underground_trust_exchange_coord
	return Vector2i(-1, -1)


static func get_share_text(board = null,
		fallback_coord: Vector2i = Vector2i(-1, -1)) -> String:
	var coord := fallback_coord
	if coord.x < 0 and board != null:
		coord = get_exchange_coord(board)
	return SpecialEventPostsModule.text(
		SpecialEventPostsModule.UNDERGROUND_TRUST_EXCHANGE, coord)


static func max_money_to_reputation_units(actor: Player) -> int:
	if actor == null:
		return 0
	return mini(actor.money / MONEY_TO_REPUTATION_COST,
		(Player.REPUTATION_MAX - actor.reputation) / MONEY_TO_REPUTATION_GAIN)


static func max_reputation_to_money_units(actor: Player) -> int:
	if actor == null:
		return 0
	return actor.reputation / REPUTATION_TO_MONEY_COST


static func exchange_money_for_reputation(actor: Player, units: int = 1) -> Dictionary:
	if actor == null:
		return {"ok": false, "reason": "Người chơi không hợp lệ."}
	if units <= 0:
		return {"ok": false, "reason": "Số lượng quy đổi phải lớn hơn 0."}
	var money_cost := MONEY_TO_REPUTATION_COST * units
	var reputation_gain := MONEY_TO_REPUTATION_GAIN * units
	if actor.money < money_cost:
		return {"ok": false, "reason": "Bạn không đủ %d $ để thực hiện giao dịch." % money_cost}
	if actor.reputation + reputation_gain > Player.REPUTATION_MAX:
		return {"ok": false, "reason": "Uy tín công dân không thể vượt quá %d." % Player.REPUTATION_MAX}
	actor.money -= money_cost
	actor.change_reputation(reputation_gain)
	return {
		"ok": true,
		"direction": "money_to_reputation",
		"units": units,
		"money": -money_cost,
		"reputation": reputation_gain,
		"text": "Đã đổi %d $ thành %d Uy tín công dân." % [money_cost, reputation_gain],
	}


static func exchange_reputation_for_money(actor: Player, units: int = 1) -> Dictionary:
	if actor == null:
		return {"ok": false, "reason": "Người chơi không hợp lệ."}
	if units <= 0:
		return {"ok": false, "reason": "Số lượng quy đổi phải lớn hơn 0."}
	var reputation_cost := REPUTATION_TO_MONEY_COST * units
	var money_gain := REPUTATION_TO_MONEY_GAIN * units
	if actor.reputation < reputation_cost:
		return {"ok": false, "reason": "Bạn không đủ %d Uy tín công dân để thực hiện giao dịch." % reputation_cost}
	actor.reputation -= reputation_cost
	actor.earn(money_gain)
	return {
		"ok": true,
		"direction": "reputation_to_money",
		"units": units,
		"money": money_gain,
		"reputation": -reputation_cost,
		"text": "Đã đổi %d Uy tín công dân thành %d $." % [reputation_cost, money_gain],
	}
