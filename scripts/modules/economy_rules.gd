class_name EconomyRules
extends RefCounted

## Luật kinh tế thuần, không giữ trạng thái ván. GameState chỉ làm facade để UI
## cũ tiếp tục gọi Game.wage_of()/Game.ride_fare() mà không phụ thuộc vị trí file.

const RIDE_FARE_PER_TILE := 12


static func wage_of(actor: Player) -> int:
	if actor == null or not actor.has_job():
		return 0
	if RestaurantEvent.is_staff(actor):
		return RestaurantEvent.wage(actor)
	if FastfoodEvent.is_staff(actor):
		return FastfoodEvent.wage(actor)
	if TeaStallEvent.is_staff(actor):
		return TeaStallEvent.wage(actor)
	if CafeEvent.is_staff(actor):
		return CafeEvent.wage(actor)
	return SchoolEvent.wage(actor)


static func career_max_of(actor: Player) -> int:
	if RestaurantEvent.is_staff(actor):
		return RestaurantEvent.career_max()
	if FastfoodEvent.is_staff(actor):
		return FastfoodEvent.career_max()
	if TeaStallEvent.is_staff(actor):
		return TeaStallEvent.career_max()
	if CafeEvent.is_staff(actor):
		return CafeEvent.career_max()
	return SchoolEvent.career_max()


static func career_warning_of(actor: Player) -> int:
	if RestaurantEvent.is_staff(actor):
		return int(RestaurantEvent.work().get("wage_cut_at", 2))
	if FastfoodEvent.is_staff(actor):
		return int(FastfoodEvent.work().get("wage_cut_at", 2))
	if TeaStallEvent.is_staff(actor):
		return int(TeaStallEvent.work().get("wage_cut_at", 2))
	if CafeEvent.is_staff(actor):
		return int(CafeEvent.work().get("wage_cut_at", 2))
	return SchoolEvent.career_warning()


const CosRecruitment = preload("res://scripts/modules/cos_recruitment.gd")


static func ride_fare(tiles: int, actor: Player = null) -> int:
	if actor != null and CosRecruitment.is_in_recruitment(actor):
		return 0
	return RIDE_FARE_PER_TILE * maxi(tiles, 0)


static func ride_limit(actor: Player) -> int:
	if actor == null:
		return 0
	if CosRecruitment.is_in_recruitment(actor):
		return 999
	return actor.money / RIDE_FARE_PER_TILE
