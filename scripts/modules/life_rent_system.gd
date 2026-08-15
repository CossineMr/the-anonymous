class_name LifeRentSystem
extends RefCounted

## Quản lý chỉ số sinh tồn (đói/khát, trạng thái mất máu), trả tiền trợ cấp/lương,
## thời hạn hợp đồng thuê phòng trọ, kỷ luật nghề nghiệp và lây nhiễm COS.


static func is_subsidy_round(which_round: int) -> bool:
	return (which_round - 1) % Player.SUBSIDY_EVERY == 0


static func pay_subsidy(living_ids: Array, players: Dictionary) -> void:
	for id: String in living_ids:
		var actor: Player = players.get(id, null)
		if actor != null and not actor.has_job():
			actor.earn(Player.SUBSIDY)


static func pay_wages(living_ids: Array, players: Dictionary) -> void:
	for id: String in living_ids:
		var actor: Player = players.get(id, null)
		if actor != null and actor.has_job():
			actor.earn(EconomyRules.wage_of(actor))


static func settle_life(player_order: Array, players: Dictionary,
		reached_hospital_fn: Callable, eliminate_fn: Callable,
		life_notices: Dictionary) -> void:
	for id: String in player_order:
		var actor: Player = players.get(id, null)
		if actor == null:
			continue
		if actor.is_dead():
			if eliminate_fn.is_valid():
				eliminate_fn.call(id)
			continue
		var told: PackedStringArray = []
		var lost := 0

		var in_hospital: bool = reached_hospital_fn.call(actor) if reached_hospital_fn.is_valid() else false
		if not in_hospital:
			for hit: Dictionary in actor.tick_statuses():
				lost += actor.lose_life(int(hit["damage"]))
				told.append("%s không được chữa kịp, bạn mất %d♥."
					% [Statuses.name_of(hit["id"]), int(hit["hearts"])])

			var vital_hit := 0
			for status: String in actor.statuses:
				vital_hit += Statuses.tick_of(status)
			if vital_hit > 0:
				actor.spend_vitals(vital_hit)

		if actor.is_exhausted():
			lost += actor.lose_life(Player.STARVATION_DAMAGE)
			actor.recover_from_exhaustion()
			told.append("Đói và khát cùng chạm đỉnh, bạn mất trọn 1♥. Hai thanh về lại 0.")

		if lost <= 0:
			continue
		if actor.is_dead():
			if eliminate_fn.is_valid():
				eliminate_fn.call(id)
		else:
			told.append("Còn %d♥. Điểm mạng đã mất thì không hồi lại được." % actor.hearts_left())
			life_notices[id] = " ".join(told)


static func spread_cos(living_ids: Array, players: Dictionary, round_number: int,
		event_rng_fn: Callable) -> void:
	if not Cos.seeding_on:
		return
	for id: String in living_ids:
		var actor: Player = players.get(id, null)
		if actor == null or Cos.infected(actor):
			continue
		var rng: RandomNumberGenerator = event_rng_fn.call("cos:gieo", id) \
			if event_rng_fn.is_valid() else RandomNumberGenerator.new()
		if rng.randf() < Cos.SEED_CHANCE:
			Cos.infect(actor, round_number)


static func settle_rent(living_ids: Array, players: Dictionary, board: Board,
		round_notices: Dictionary) -> void:
	for id: String in living_ids:
		var actor: Player = players.get(id, null)
		if actor == null or not RentHouseEvent.has_contract(actor):
			continue
		var was_inside := RentHouseEvent.is_sheltered(actor)
		if RentHouseEvent.tick(actor) > 0:
			continue
		var forgotten := RentHouseEvent.expire(actor)
		if was_inside and board != null:
			board.tile_at(actor.coord).add_occupant(id)
		var told: String = RentHouseEvent.say("expired")
		if forgotten > 0:
			told = "%s%s" % [told, String(RentHouseEvent.say("expired_dark")) % forgotten]
		round_notices[id] = {
			"title": RentHouseEvent.say("expired_title"),
			"text": told,
			"label": "Ra khỏi phòng",
		}


static func settle_careers(player_order: Array, players: Dictionary,
		round_notices: Dictionary) -> void:
	for id: String in player_order:
		var actor: Player = players.get(id, null)
		if actor == null:
			continue
		if SchoolEvent.should_fire(actor):
			round_notices[id] = {
				"title": "Thông báo từ nơi làm việc",
				"text": SchoolEvent.fire(actor),
				"label": "Đóng",
			}
		elif SchoolEvent.should_retire(actor):
			round_notices[id] = {
				"title": "Ngày cuối ở trường",
				"text": SchoolEvent.retire(actor),
				"label": "Rời đi",
			}
