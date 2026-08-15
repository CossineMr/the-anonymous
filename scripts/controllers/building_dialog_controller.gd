class_name BuildingDialogController
extends RefCounted

## Điều phối cửa sổ hội thoại và các lựa chọn (choices) cho các công trình:
## Trường học, Tòa soạn, Thể thao, Quán ăn, Fastfood, Quán nước, Cà phê, Bệnh viện, Nhà trọ.
## Tách biệt khỏi match_ui.gd để giảm thiểu xung đột git khi mở rộng hoặc chỉnh sửa nội dung công trình.


static func building_offer(viewer: Player, pinned: Vector2i, event_dismissed: bool) -> bool:
	if viewer == null or event_dismissed or viewer.is_busy():
		return false
	var at_any := at_school(viewer) or at_newsroom(viewer) or at_sports(viewer) \
		or at_restaurant(viewer) or at_fastfood(viewer) or at_tea_stall(viewer) \
		or at_cafe(viewer) or at_hospital(viewer) or at_rent_house(viewer)
	return at_any and pinned == viewer.coord


static func building_intro(viewer: Player) -> String:
	if at_newsroom(viewer):
		return NewsroomEvent.data().get("intro", "")
	if at_sports(viewer):
		return SportsEvent.data().get("intro", "")
	if at_restaurant(viewer):
		return RestaurantEvent.data().get("intro", "")
	if at_fastfood(viewer):
		return FastfoodEvent.data().get("intro", "")
	if at_tea_stall(viewer):
		return TeaStallEvent.data().get("intro", "")
	if at_cafe(viewer):
		return CafeEvent.data().get("intro", "")
	if at_hospital(viewer):
		return HospitalEvent.data().get("intro", "")
	if at_rent_house(viewer):
		return RentHouseEvent.data().get("intro", "")
	return SchoolEvent.data().get("intro", "")


static func open_building_event(page_id: String, viewer: Player, event_window: EventWindow,
		rent_turns: int, rng_callbacks: Dictionary) -> void:
	if event_window == null or viewer == null:
		return

	if page_id.begins_with("news_"):
		var rng: RandomNumberGenerator = rng_callbacks.get("newsroom", Callable()).call() \
			if rng_callbacks.has("newsroom") else RandomNumberGenerator.new()
		event_window.show_page(NewsroomEvent.page(page_id, viewer, rng))
		return
	if page_id.begins_with("sports_"):
		var rng: RandomNumberGenerator = rng_callbacks.get("sports", Callable()).call() \
			if rng_callbacks.has("sports") else RandomNumberGenerator.new()
		event_window.show_page(SportsEvent.page(page_id, viewer, rng))
		return
	if page_id.begins_with("eatery_"):
		var rng: RandomNumberGenerator = rng_callbacks.get("restaurant", Callable()).call() \
			if rng_callbacks.has("restaurant") else RandomNumberGenerator.new()
		event_window.show_page(RestaurantEvent.page(page_id, viewer, rng))
		return
	if page_id.begins_with("fast_"):
		var rng: RandomNumberGenerator = rng_callbacks.get("fastfood", Callable()).call() \
			if rng_callbacks.has("fastfood") else RandomNumberGenerator.new()
		event_window.show_page(FastfoodEvent.page(page_id, viewer, rng))
		return
	if page_id.begins_with("tea_"):
		var rng: RandomNumberGenerator = rng_callbacks.get("tea_stall", Callable()).call() \
			if rng_callbacks.has("tea_stall") else RandomNumberGenerator.new()
		event_window.show_page(TeaStallEvent.page(page_id, viewer, rng))
		return
	if page_id.begins_with("cafe_"):
		var rng: RandomNumberGenerator = rng_callbacks.get("cafe", Callable()).call() \
			if rng_callbacks.has("cafe") else RandomNumberGenerator.new()
		event_window.show_page(CafeEvent.page(page_id, viewer, rng))
		return
	if page_id.begins_with("hosp_"):
		var rng: RandomNumberGenerator = rng_callbacks.get("hospital", Callable()).call() \
			if rng_callbacks.has("hospital") else RandomNumberGenerator.new()
		event_window.show_page(HospitalEvent.page(page_id, viewer, rng))
		return
	if page_id.begins_with("rent_"):
		var rng: RandomNumberGenerator = rng_callbacks.get("rent", Callable()).call() \
			if rng_callbacks.has("rent") else RandomNumberGenerator.new()
		event_window.show_page(RentHouseEvent.page(page_id, viewer, rng, rent_turns))
		return

	var rng: RandomNumberGenerator = rng_callbacks.get("school", Callable()).call() \
		if rng_callbacks.has("school") else RandomNumberGenerator.new()
	event_window.show_page(SchoolEvent.page(page_id, viewer, rng))


# --- Kiểm tra vị trí công trình --------------------------------------------

static func at_school(viewer: Player) -> bool:
	return is_at_building(viewer, SchoolEvent.BUILDING_ID)

static func at_newsroom(viewer: Player) -> bool:
	return is_at_building(viewer, NewsroomEvent.BUILDING_ID)

static func at_sports(viewer: Player) -> bool:
	return is_at_building(viewer, SportsEvent.BUILDING_ID)

static func at_restaurant(viewer: Player) -> bool:
	return is_at_building(viewer, RestaurantEvent.BUILDING_ID)

static func at_fastfood(viewer: Player) -> bool:
	return is_at_building(viewer, FastfoodEvent.BUILDING_ID)

static func at_tea_stall(viewer: Player) -> bool:
	return is_at_building(viewer, TeaStallEvent.BUILDING_ID)

static func at_cafe(viewer: Player) -> bool:
	return is_at_building(viewer, CafeEvent.BUILDING_ID)

static func at_hospital(viewer: Player) -> bool:
	return is_at_building(viewer, HospitalEvent.BUILDING_ID)

static func at_rent_house(viewer: Player) -> bool:
	return is_at_building(viewer, RentHouseEvent.BUILDING_ID)

static func is_at_building(viewer: Player, building_id: String) -> bool:
	if viewer == null or not Game.is_running() or Game.board == null:
		return false
	var tile := Game.board.tile_at(viewer.coord)
	return tile != null and tile.building_id() == building_id
