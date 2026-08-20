class_name SupplyStation
extends RefCounted

const SpecialEventPostsModule = preload("res://scripts/modules/special_event_posts.gd")
const PhoneDataModule = preload("res://scripts/phone_data.gd")

## Trạm tồn tại suốt ván; giới hạn nằm trên từng người chơi, không nằm trên ô.
const SCENERY_ID := "supply_station"
const DISPLAY_NAME := "Trạm Tiếp Tế"
const USED_FLAG := "used:supply_station"
const MAX_FREE_ITEMS := 10


static func is_station_tile(tile: Tile) -> bool:
	return tile != null and (tile.scenery_id == SCENERY_ID \
		or tile.display_name == DISPLAY_NAME)


static func find_tile(board) -> Tile:
	if board == null:
		return null
	for y in board.size:
		for x in board.size:
			var tile: Tile = board.tile_at(Vector2i(x, y))
			if is_station_tile(tile):
				return tile
	return null


static func get_station_coord(board) -> Vector2i:
	var tile := find_tile(board)
	if tile != null:
		return tile.coord
	if board != null and "supply_station_coord" in board:
		return board.supply_station_coord
	return Vector2i(-1, -1)


static func get_share_text(board = null,
		fallback_coord: Vector2i = Vector2i(-1, -1)) -> String:
	var coord := fallback_coord
	if coord.x < 0 and board != null:
		coord = get_station_coord(board)
	return SpecialEventPostsModule.text(SpecialEventPostsModule.SUPPLY_STATION, coord)


static func has_used(actor: Player) -> bool:
	return actor != null and actor.has_flag(USED_FLAG)


static func available_goods() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var seen := {}
	for raw: Variant in PhoneDataModule.listing():
		if not raw is Dictionary:
			continue
		var item := raw as Dictionary
		var item_id: String = item.get("id", "")
		if item_id.is_empty() or seen.has(item_id):
			continue
		seen[item_id] = true
		result.append(item.duplicate(true))
	return result


static func claim_heart(actor: Player) -> Dictionary:
	var check := _check_unused(actor)
	if not check.get("ok", false):
		return check
	if actor.life >= Player.LIFE_MAX:
		return {"ok": false, "reason": "Bạn đang có đủ trái tim."}
	var restored := actor.restore_life(Player.HEART)
	actor.add_flag(USED_FLAG)
	return {
		"ok": true,
		"choice": "heart",
		"restored_life": restored,
		"text": "Bạn đã chọn hồi phục 1 trái tim. Trạm Tiếp Tế đã ghi nhận quyền lợi duy nhất của bạn.",
	}


static func claim_supplies(actor: Player, selections: Dictionary) -> Dictionary:
	var check := _check_unused(actor)
	if not check.get("ok", false):
		return check

	var goods_by_id := {}
	for goods: Dictionary in available_goods():
		goods_by_id[goods.get("id", "")] = goods
	var total := 0
	var grants: Array[Dictionary] = []
	for key: Variant in selections:
		var item_id := String(key)
		var count := int(selections[key])
		if count < 0:
			return {"ok": false, "reason": "Số lượng vật phẩm không hợp lệ."}
		if count == 0:
			continue
		if not goods_by_id.has(item_id):
			return {"ok": false, "reason": "Vật phẩm tiếp tế không hợp lệ: %s." % item_id}
		total += count
		if total > MAX_FREE_ITEMS:
			return {"ok": false, "reason": "Bạn chỉ được nhận tối đa %d món." % MAX_FREE_ITEMS}
		grants.append({"goods": goods_by_id[item_id], "count": count})

	# Hạ khát trước để bỏ sàn đói phụ thuộc vào thanh khát.
	actor.set_thirst(0)
	actor.set_hunger(0)
	for grant: Dictionary in grants:
		actor.store_goods(grant["goods"], int(grant["count"]))
	actor.add_flag(USED_FLAG)
	return {
		"ok": true,
		"choice": "supplies",
		"item_count": total,
		"items": grants,
		"text": "Đói và Khát đã về 0. Bạn nhận %d/%d món tiếp tế miễn phí." \
			% [total, MAX_FREE_ITEMS],
	}


static func _check_unused(actor: Player) -> Dictionary:
	if actor == null:
		return {"ok": false, "reason": "Người chơi không hợp lệ."}
	if has_used(actor):
		return {"ok": false,
			"reason": "Bạn đã nhận quyền lợi từ Trạm Tiếp Tế trong ván này."}
	return {"ok": true}
