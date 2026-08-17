class_name BuildingActionDispatcher
extends RefCounted

## Điều phối thực thi hành động công trình (Building Actions) và đóng gói kết quả (Results).
## Giúp game_state.gd không phải chứa chuỗi if-else / switch case dài cho từng công trình,
## cho phép mỗi nhánh tính năng công trình phát triển độc lập mà không gây xung đột git.


static func apply_building_action(building_id: String, player_id: String, action_id: String,
		choice: int, picks: Array, actor: Player, board: Board,
		event_rng_fn: Callable) -> Dictionary:
	match building_id:
		SchoolEvent.BUILDING_ID:
			var rng: RandomNumberGenerator = event_rng_fn.call("truong", player_id)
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
			return school_result(player_id, action_id, outcome, actor.career)

		NewsroomEvent.BUILDING_ID:
			var rng: RandomNumberGenerator = event_rng_fn.call("toasoan", player_id)
			var outcome := {}
			match action_id:
				NewsroomEvent.ACT_LEAVE:
					outcome = NewsroomEvent.resolve_leave(actor, rng)
				NewsroomEvent.ACT_APPLY:
					outcome = NewsroomEvent.resolve_apply(actor, rng)
				NewsroomEvent.ACT_QUIT:
					outcome = NewsroomEvent.resolve_quit(actor)
			var packed := school_result(player_id, action_id, outcome, actor.career)
			packed["title"] = outcome.get("title", "")
			return packed

		SportsEvent.BUILDING_ID:
			var rng: RandomNumberGenerator = event_rng_fn.call("theethao", player_id)
			var outcome := {}
			match action_id:
				SportsEvent.ACT_LEAVE:
					outcome = SportsEvent.resolve_leave(actor, rng)
				SportsEvent.ACT_JOIN_COURSE:
					outcome = SportsEvent.resolve_join(actor, SportsEvent.COURSE, rng)
				SportsEvent.ACT_JOIN_FESTIVAL:
					outcome = SportsEvent.resolve_join(actor, SportsEvent.FESTIVAL, rng)
			return sports_result(player_id, action_id, outcome)

		RestaurantEvent.BUILDING_ID:
			var rng: RandomNumberGenerator = event_rng_fn.call("quanan", player_id)
			var outcome := {}
			match action_id:
				RestaurantEvent.ACT_LEAVE:
					outcome = RestaurantEvent.resolve_leave(actor, rng)
				RestaurantEvent.ACT_APPLY:
					outcome = RestaurantEvent.resolve_apply(actor, rng)
			return restaurant_result(player_id, action_id, outcome, actor.career)

		FastfoodEvent.BUILDING_ID:
			var rng: RandomNumberGenerator = event_rng_fn.call("annhanh", player_id)
			var outcome := {}
			match action_id:
				FastfoodEvent.ACT_LEAVE:
					outcome = FastfoodEvent.resolve_leave(actor, rng)
				FastfoodEvent.ACT_APPLY:
					outcome = FastfoodEvent.resolve_apply(actor, rng)
			return restaurant_result(player_id, action_id, outcome, actor.career)

		TeaStallEvent.BUILDING_ID:
			var rng: RandomNumberGenerator = event_rng_fn.call("quannuoc", player_id)
			var outcome := {}
			match action_id:
				TeaStallEvent.ACT_LEAVE:
					outcome = TeaStallEvent.resolve_leave(actor, rng)
				TeaStallEvent.ACT_APPLY:
					outcome = TeaStallEvent.resolve_apply(actor, rng)
			return restaurant_result(player_id, action_id, outcome, actor.career)

		CafeEvent.BUILDING_ID:
			var rng: RandomNumberGenerator = event_rng_fn.call("caphe", player_id)
			var outcome := {}
			match action_id:
				CafeEvent.ACT_LEAVE:
					outcome = CafeEvent.resolve_leave(actor, rng)
				CafeEvent.ACT_APPLY:
					outcome = CafeEvent.resolve_apply(actor, rng)
			return restaurant_result(player_id, action_id, outcome, actor.career)

		HospitalEvent.BUILDING_ID:
			var rng: RandomNumberGenerator = event_rng_fn.call("benhvien", player_id)
			var outcome := {}
			match action_id:
				HospitalEvent.ACT_LEAVE:
					outcome = HospitalEvent.resolve_leave(actor, rng)
				HospitalEvent.ACT_TREAT:
					outcome = HospitalEvent.resolve_admit(actor, rng)
			return hospital_result(player_id, action_id, outcome)

		RentHouseEvent.BUILDING_ID:
			var rng: RandomNumberGenerator = event_rng_fn.call("nhatro", player_id)
			var outcome := {}
			match action_id:
				RentHouseEvent.ACT_LEAVE:
					outcome = RentHouseEvent.resolve_leave(actor, rng)
				RentHouseEvent.ACT_RENT:
					outcome = RentHouseEvent.resolve_rent(actor, choice, rng)
				RentHouseEvent.ACT_STAY:
					outcome = RentHouseEvent.resolve_stay(actor)
			if outcome.get("entered", false) and board != null:
				board.tile_at(actor.coord).remove_occupant(player_id)
			return rent_result(player_id, action_id, outcome)

	return {}


# --- Đóng gói kết quả (Result formatters) -----------------------------------

static func rent_result(player_id: String, action_id: String, outcome: Dictionary) -> Dictionary:
	return {
		"player": player_id,
		"kind": "rent",
		"ok": true,
		"action": action_id,
		"success": outcome.get("ok", true),
		"entered": outcome.get("entered", false),
		"title": outcome.get("title", ""),
		"text": outcome.get("text", ""),
		"turns": outcome.get("turns", 0),
		"paid": outcome.get("paid", 0),
	}


static func hospital_result(player_id: String, action_id: String, outcome: Dictionary) -> Dictionary:
	return {
		"player": player_id,
		"kind": "hospital",
		"ok": true,
		"action": action_id,
		"success": outcome.get("ok", true),
		"done": outcome.get("done", false),
		"title": outcome.get("title", ""),
		"text": outcome.get("text", ""),
		"fee": outcome.get("fee", 0),
	}


static func restaurant_result(player_id: String, action_id: String, outcome: Dictionary,
		current_career: int) -> Dictionary:
	return {
		"player": player_id,
		"kind": "eatery",
		"ok": true,
		"action": action_id,
		"success": outcome.get("ok", true),
		"title": outcome.get("title", ""),
		"text": outcome.get("text", ""),
		"done": outcome.get("done", false),
		"fired": outcome.get("fired", false),
		"training_done": outcome.get("training_done", false),
		"career": outcome.get("career", current_career),
	}


static func sports_result(player_id: String, action_id: String, outcome: Dictionary) -> Dictionary:
	return {
		"player": player_id,
		"kind": "sports",
		"ok": true,
		"action": action_id,
		"success": outcome.get("ok", true),
		"done": outcome.get("done", false),
		"title": outcome.get("title", ""),
		"text": outcome.get("text", ""),
	}


static func school_result(player_id: String, action_id: String, outcome: Dictionary,
		current_career: int) -> Dictionary:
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
		"career": outcome.get("career", current_career),
		"reputation": outcome.get("reputation", 0),
	}
