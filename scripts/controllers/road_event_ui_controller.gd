class_name RoadEventUIController
extends RefCounted

## Quản lý giao diện, lựa chọn và soạn thảo quyết định biến cố trên đường (Road Events).


static func format_road_event_page(viewer: Player, board: Board, road_events: RoadEventEngine,
		pick_road_later: String) -> Dictionary:
	if viewer == null or board == null or road_events == null:
		return {}
	var tile := board.tile_at(viewer.coord)
	if tile == null:
		return {}
	var state := road_events.active_state_for_tile(tile, viewer)
	var raw_page := road_events.card_for_state(state, viewer, tile)
	return RoadEventPresenter.with_decide_later(raw_page, pick_road_later)


static func make_road_event_intent(action_id: String, orders: Array) -> TurnIntent:
	var intent := TurnIntent.interact(action_id)
	for order: Dictionary in orders:
		intent.orders.append(order.duplicate(true))
	return intent
