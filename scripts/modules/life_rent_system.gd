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
		if actor != null:
			if actor.has_job():
				actor.earn(EconomyRules.wage_of(actor))
			if actor.has_flag(Cos.FLAG_COLLABORATOR):
				actor.earn(120)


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
		match_seed: int, event_rng_fn: Callable = Callable()) -> void:
	if not Cos.seeding_on:
		return

	# Kiểm tra xem ván đã có ai bị nhiễm (Xám hoặc Đen) chưa
	for id: String in players:
		var actor: Player = players[id]
		if Cos.infected(actor) or actor.flags.has(Cos.FLAG_COLLABORATOR):
			return # Đã có người Xám/Đen, ngừng gieo lây nhiễm tự động

	# Bước 1: Chọn một lượt từ 5 đến 15 (sử dụng seed cố định toàn cục của ván theo match_seed)
	var rng_round := RandomNumberGenerator.new()
	var h: int = hash("%d:cos:seed_round" % match_seed)
	h = (h ^ (h >> 30)) * -4658895280553007687
	h = (h ^ (h >> 27)) * -7723592293117605633
	h = h ^ (h >> 31)
	rng_round.seed = h
	rng_round.randi()
	var target_round := rng_round.randi_range(5, 15)

	if round_number < target_round:
		return

	# Bước 2: Tại đúng lượt đã chọn (hoặc lượt kế tiếp nếu lượt đó chưa gieo được), chọn ngẫu nhiên 1 người còn sống để lây
	var clean_ids := []
	for id: String in living_ids:
		var actor: Player = players.get(id, null)
		if actor != null and not Cos.infected(actor) and not actor.flags.has(Cos.FLAG_COLLABORATOR) and not CosRecruitment.is_in_recruitment(actor):
			clean_ids.append(id)

	if clean_ids.is_empty():
		return

	var rng_target: RandomNumberGenerator = event_rng_fn.call("cos:seed_target", "global") \
		if event_rng_fn.is_valid() else RandomNumberGenerator.new()
	var chosen_id: String = clean_ids[rng_target.randi() % clean_ids.size()]
	var chosen_actor: Player = players[chosen_id]
	Cos.infect(chosen_actor, round_number)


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
