class_name RoadEventUIController
extends RefCounted

## Quản lý giao diện, lựa chọn và soạn thảo quyết định biến cố trên đường (Road Events).


static func format_road_event_page(viewer: Player, road_events: RoadEventEngine,
		pick_road_later: String) -> Dictionary:
	if viewer == null or road_events == null:
		return {}
	var raw_page: Dictionary = road_events.pending_page(viewer)
	return RoadEventPresenter.with_decide_later(raw_page, pick_road_later)


static func make_road_event_intent(action_id: String, orders: Array) -> TurnIntent:
	var intent := TurnIntent.interact(action_id)
	for order: Dictionary in orders:
		intent.orders.append(order.duplicate(true))
	return intent
