class_name CommerceSystem
extends RefCounted

## Quản lý toàn bộ menu, đơn hàng, giao hàng và settle đơn của các quán ăn/uống:
## Quán ăn (Restaurant), Thức ăn nhanh (Fastfood), Quán nước (Tea Stall), Quán cà phê (Cafe).
## Module này thuần logic, không phụ thuộc UI, giúp dễ dàng kiểm thử và mở rộng.

var shop_dishes: Array = []
var shop_prices: Dictionary = {}
var _shop_menu_round: int = -1

var deliveries: Array[Dictionary] = []
var _fresh_shop_orders: Array[Dictionary] = []
var _fresh_fast_orders: Array[Dictionary] = []
var _fresh_tea_orders: Array[Dictionary] = []
var _order_serial: int = 0

var restaurant_orders: Array[Dictionary] = []
var tea_stall_orders: Array[Dictionary] = []
var cafe_orders: Array[Dictionary] = []
var fastfood_orders: Array[Dictionary] = []

var cos_last_order_changes: Array[Dictionary] = []


func reset() -> void:
	shop_dishes.clear()
	shop_prices.clear()
	_shop_menu_round = -1
	deliveries.clear()
	_fresh_shop_orders.clear()
	_fresh_fast_orders.clear()
	_fresh_tea_orders.clear()
	_order_serial = 0
	restaurant_orders.clear()
	tea_stall_orders.clear()
	cafe_orders.clear()
	fastfood_orders.clear()
	cos_last_order_changes.clear()


# --- Menu quán ăn -----------------------------------------------------------

func shop_menu() -> Array:
	return shop_dishes


func shop_price(dish_id: String) -> int:
	return int(shop_prices.get(dish_id, RestaurantEvent.dish_price(dish_id)))


func set_shop_menu(board: Array, round_number: int = 0) -> void:
	shop_dishes = board.duplicate()
	shop_prices.clear()
	for id: String in shop_dishes:
		shop_prices[id] = RestaurantEvent.dish_price(id)
	_shop_menu_round = round_number


func rotate_shop_menu(rng: RandomNumberGenerator, round_number: int = 0) -> void:
	set_shop_menu(RestaurantEvent.pick_dishes([], RestaurantEvent.menu_size(), rng), round_number)


# --- Nhân viên các quán ----------------------------------------------------

func restaurant_staff(player_order: Array, players: Dictionary) -> Player:
	for id: String in player_order:
		if RestaurantEvent.is_staff(players[id]):
			return players[id]
	return null


func tea_stall_staff(player_order: Array, players: Dictionary) -> Player:
	for id: String in player_order:
		if TeaStallEvent.is_staff(players[id]):
			return players[id]
	return null


func cafe_staff(player_order: Array, players: Dictionary) -> Player:
	for id: String in player_order:
		if CafeEvent.is_staff(players[id]):
			return players[id]
	return null


func fastfood_staff(player_order: Array, players: Dictionary) -> Player:
	for id: String in player_order:
		if FastfoodEvent.is_staff(players[id]):
			return players[id]
	return null


# --- Hàng đợi đơn hàng -----------------------------------------------------

func tea_stall_order_queue(player: Player) -> Array:
	return tea_stall_orders if TeaStallEvent.is_staff(player) else []


func cafe_order_queue(player: Player) -> Array:
	return cafe_orders if CafeEvent.is_staff(player) else []


func fastfood_order_queue(player: Player) -> Array:
	return fastfood_orders if FastfoodEvent.is_staff(player) else []


func restaurant_order_queue(player: Player) -> Array:
	return restaurant_orders if RestaurantEvent.is_staff(player) else []


func restaurant_menu_task(player: Player) -> Array:
	return shop_dishes if RestaurantEvent.is_staff(player) else []


# --- Đặt hàng & Giao hàng --------------------------------------------------

func shop_order_cap() -> int:
	return int(RestaurantEvent.work().get("orders_max", 3))


func shop_slots_left() -> int:
	return maxi(shop_order_cap() - _fresh_shop_orders.size(), 0)


func queue_delivery(player_id: String, goods: Dictionary, count: int,
		goods_id: String, unit_paid: int, round_number: int) -> void:
	var dish_id := PhoneData.dish_of(goods_id)
	var fast_id := PhoneData.fast_dish_of(goods_id)
	var tea_id := PhoneData.tea_drink_of(goods_id)
	var delivery := {
		"player": player_id,
		"goods": goods.duplicate(),
		"count": count,
		"arrive": round_number + 2,
		"ordered": dish_id,
		"sent": "" if dish_id.is_empty() else dish_id,
		"through_shop": not dish_id.is_empty(),
		"order_id": "",
		"paid": unit_paid * count,
	}
	if delivery["through_shop"]:
		delivery["sent"] = ""
		_order_serial += 1
		delivery["order_id"] = "od%d" % _order_serial
		_fresh_shop_orders.append({
			"id": delivery["order_id"],
			"dish": dish_id,
			"qty": count,
			"buyer": player_id,
			"paid": unit_paid * count,
		})
	elif not fast_id.is_empty():
		for i in count:
			_order_serial += 1
			var line := delivery.duplicate(true)
			line["count"] = 1
			line["paid"] = unit_paid
			line["ordered"] = fast_id
			line["sent"] = ""
			line["order_id"] = "fl%d" % _order_serial
			deliveries.append(line)
			_fresh_fast_orders.append({
				"line": line["order_id"],
				"dish": fast_id,
				"buyer": player_id,
				"paid": unit_paid,
			})
		return
	elif not tea_id.is_empty():
		_order_serial += 1
		var order_id := "%s%d" % [PhoneData.TEA_ORDER_PREFIX, _order_serial]
		delivery["order_id"] = order_id
		delivery["ordered"] = tea_id
		delivery["sent"] = ""
		delivery["through_shop"] = true
		_fresh_tea_orders.append({
			"id": order_id,
			"drink": tea_id,
			"qty": count,
			"buyer": player_id,
			"paid": unit_paid * count,
		})
		deliveries.append(delivery)
		return
	deliveries.append(delivery)


func deliveries_for(player_id: String, round_number: int) -> Array:
	var out: Array = []
	for delivery: Dictionary in deliveries:
		if delivery.get("player", "") != player_id:
			continue
		var copy := delivery.duplicate()
		copy["turns_left"] = maxi(int(delivery.get("arrive", 0)) - round_number, 0)
		out.append(copy)
	return out


# --- Dựng hàng đơn mỗi lượt -----------------------------------------------

func build_restaurant_orders(staff: Player, rng: RandomNumberGenerator) -> void:
	restaurant_orders.clear()
	for entry: Dictionary in _fresh_shop_orders:
		restaurant_orders.append(RestaurantEvent.dress_order(staff, entry, rng))
	_fresh_shop_orders.clear()

	if restaurant_orders.is_empty():
		for entry: Dictionary in RestaurantEvent.npc_orders(staff, rng):
			_order_serial += 1
			entry["id"] = "od%d" % _order_serial
			restaurant_orders.append(RestaurantEvent.dress_order(staff, entry, rng))


func build_tea_stall_orders(staff: Player, rng: RandomNumberGenerator) -> void:
	tea_stall_orders.clear()
	for entry: Dictionary in _fresh_tea_orders:
		tea_stall_orders.append(TeaStallEvent.dress_order(staff, entry, rng))
	_fresh_tea_orders.clear()

	if tea_stall_orders.is_empty() and staff != null:
		for entry: Dictionary in TeaStallEvent.npc_orders(staff, rng):
			_order_serial += 1
			entry["id"] = "tea%d" % _order_serial
			tea_stall_orders.append(entry)

	for i in tea_stall_orders.size():
		tea_stall_orders[i]["color"] = TeaStallEvent.index_color(i)


func build_cafe_orders(staff: Player, rng: RandomNumberGenerator) -> void:
	cafe_orders.clear()
	if staff == null:
		return
	cafe_orders.assign(CafeEvent.npc_orders(staff, rng))


func build_fastfood_orders(staff: Player, rng: RandomNumberGenerator) -> void:
	fastfood_orders.clear()
	var by_buyer: Dictionary = {}
	var order_of_buyer: Array[String] = []
	for entry: Dictionary in _fresh_fast_orders:
		var buyer: String = entry.get("buyer", "")
		if not by_buyer.has(buyer):
			by_buyer[buyer] = []
			order_of_buyer.append(buyer)
		(by_buyer[buyer] as Array).append(entry)

	for buyer: String in order_of_buyer:
		var lines: Array = by_buyer[buyer]
		while not lines.is_empty():
			var slice: Array = lines.slice(0, FastfoodEvent.items_max())
			lines = lines.slice(FastfoodEvent.items_max())
			var items: Array = []
			var line_ids: Array = []
			var handed := 0
			for entry: Dictionary in slice:
				items.append(entry.get("dish", ""))
				line_ids.append(entry.get("line", ""))
				handed += int(entry.get("paid",
					FastfoodEvent.dish_price(entry.get("dish", ""))))
			_order_serial += 1
			var order := FastfoodEvent.dress_order(staff, {
				"id": "fd%d" % _order_serial,
				"items": items,
				"buyer": buyer,
				"paid": handed,
			}, rng)
			order["lines"] = line_ids
			fastfood_orders.append(order)
	_fresh_fast_orders.clear()

	if fastfood_orders.is_empty():
		for raw: Dictionary in FastfoodEvent.npc_orders(rng):
			_order_serial += 1
			raw["id"] = "fd%d" % _order_serial
			fastfood_orders.append(FastfoodEvent.dress_order(staff, raw, rng))

	for i in fastfood_orders.size():
		fastfood_orders[i]["color"] = FastfoodEvent.index_color(i)


# --- COS Order Changes ----------------------------------------------------

func collect_cos_order_changes(player_order: Array, players: Dictionary, catalog: Catalog) -> void:
	cos_last_order_changes.clear()
	_collect_cos_queue(restaurant_orders, RestaurantEvent.BUILDING_ID,
		restaurant_staff(player_order, players), "dish", players, catalog)
	_collect_cos_queue(fastfood_orders, FastfoodEvent.BUILDING_ID,
		fastfood_staff(player_order, players), "items", players, catalog)
	_collect_cos_queue(tea_stall_orders, TeaStallEvent.BUILDING_ID,
		tea_stall_staff(player_order, players), "drink", players, catalog)
	_collect_cos_queue(cafe_orders, CafeEvent.BUILDING_ID,
		cafe_staff(player_order, players), "drink", players, catalog)


func _collect_cos_queue(queue: Array, building_id: String, staff: Player,
		item_key: String, players: Dictionary, catalog: Catalog) -> void:
	if staff == null:
		return
	for order: Dictionary in queue:
		var sender := String(order.get("customer", "Khách"))
		var buyer_id: String = order.get("buyer", "")
		if not buyer_id.is_empty() and players.has(buyer_id):
			sender = (players[buyer_id] as Player).display_name
		var common := {
			"order_id": String(order.get("id", "")),
			"from": sender,
			"to": staff.display_name,
			"building": catalog.building_name(building_id),
		}

		if item_key == "items":
			var before_items: Array = order.get("_cos_original_items", [])
			var after_items: Array = order.get("items", [])
			if before_items != after_items:
				var change := common.duplicate()
				change["field"] = "item"
				change["before"] = _fastfood_item_names(before_items)
				change["after"] = _fastfood_item_names(after_items)
				cos_last_order_changes.append(change)
		else:
			var before_item: String = order.get("_cos_original_item", "")
			var after_item: String = order.get(item_key, "")
			if before_item != after_item:
				var change := common.duplicate()
				change["field"] = "item"
				change["before"] = _order_item_name(building_id, before_item)
				change["after"] = _order_item_name(building_id, after_item)
				cos_last_order_changes.append(change)

		var before_paid := int(order.get("_cos_original_paid", order.get("paid", 0)))
		var after_paid := int(order.get("paid", before_paid))
		if before_paid != after_paid:
			var change := common.duplicate()
			change["field"] = "price"
			change["before"] = before_paid
			change["after"] = after_paid
			cos_last_order_changes.append(change)


func _order_item_name(building_id: String, item_id: String) -> String:
	if building_id == RestaurantEvent.BUILDING_ID:
		return RestaurantEvent.dish_name(item_id)
	if building_id == TeaStallEvent.BUILDING_ID:
		return TeaStallEvent.drink_name(item_id)
	return CafeEvent.drink_name(item_id)


func _fastfood_item_names(ids: Array) -> String:
	var names: PackedStringArray = []
	for id: String in ids:
		names.append(FastfoodEvent.dish_name(id))
	return ", ".join(names)


# --- Khép sổ đơn hàng -----------------------------------------------------

func settle_fastfood_orders(staff: Player, players: Dictionary, round_number: int,
		round_notices: Dictionary) -> void:
	for order: Dictionary in fastfood_orders:
		if order.get("cancelled", false):
			_cancel_fast_order(order, players, round_number, round_notices)
			continue
		var sent: Array = order.get("served", [])
		if sent.is_empty():
			sent = order.get("items", [])
		var line_ids: Array = order.get("lines", [])
		for i in line_ids.size():
			for delivery: Dictionary in deliveries:
				if delivery.get("order_id", "") != line_ids[i]:
					continue
				delivery["sent"] = String(sent[i]) if i < sent.size() \
					else String(delivery.get("ordered", ""))
				delivery["sender"] = staff.id if staff != null else ""
	fastfood_orders.clear()


func _cancel_fast_order(order: Dictionary, players: Dictionary, round_number: int,
		round_notices: Dictionary) -> void:
	var order_id: String = order.get("id", "")
	var line_ids: Array = order.get("lines", [])
	var refund := 0
	var kept: Array[Dictionary] = []
	for delivery: Dictionary in deliveries:
		if line_ids.has(delivery.get("order_id", "")):
			refund += int(delivery.get("paid", 0))
		else:
			kept.append(delivery)
	deliveries = kept

	var buyer_id: String = order.get("buyer", "")
	if buyer_id.is_empty() or not players.has(buyer_id):
		return
	var buyer: Player = players[buyer_id]
	buyer.earn(refund)
	var names: PackedStringArray = []
	for dish_id: String in order.get("items", []):
		names.append(FastfoodEvent.dish_name(dish_id))
	buyer.receipts.push_front({
		"order_id": order_id,
		"ordered": "",
		"sent": "",
		"cancelled": true,
		"name": ", ".join(names),
		"count": 1,
		"paid": refund,
		"sender": "",
		"round": round_number,
		"reported": true,
	})
	round_notices[buyer_id] = {
		"title": "Ngon Go: đơn Fast Food của bạn bị huỷ",
		"text": "Cửa hàng thức ăn nhanh vừa huỷ đơn [b]%s[/b] của bạn vì số tiền ghi nhận "
			% ", ".join(names)
			+ "không khớp với giá gói hàng.\n\nĐơn không được đóng gói, và %d $ đã hoàn về ví của bạn."
			% refund,
		"label": "Đóng",
	}


func settle_restaurant_orders(staff: Player, players: Dictionary, round_number: int,
		round_notices: Dictionary) -> void:
	for order: Dictionary in restaurant_orders:
		if order.get("cancelled", false):
			_cancel_order(order, players, round_number, round_notices)
			continue
		var sent: String = order.get("served", "")
		if sent.is_empty():
			sent = order.get("dish", "")
			order["auto"] = true
		for delivery: Dictionary in deliveries:
			if delivery.get("order_id", "") == order.get("id", ""):
				delivery["sent"] = sent
				delivery["sender"] = staff.id if staff != null else ""
	restaurant_orders.clear()


func _cancel_order(order: Dictionary, players: Dictionary, round_number: int,
		round_notices: Dictionary) -> void:
	var order_id: String = order.get("id", "")
	var kept: Array[Dictionary] = []
	for delivery: Dictionary in deliveries:
		if delivery.get("order_id", "") != order_id:
			kept.append(delivery)
	deliveries = kept

	var buyer_id: String = order.get("buyer", "")
	if buyer_id.is_empty() or not players.has(buyer_id):
		return
	var buyer: Player = players[buyer_id]
	var refund := int(order.get("paid", 0))
	buyer.earn(refund)
	buyer.receipts.push_front({
		"order_id": order_id,
		"ordered": order.get("dish", ""),
		"sent": "",
		"cancelled": true,
		"name": RestaurantEvent.dish_name(order.get("dish", "")),
		"count": int(order.get("qty", 1)),
		"paid": refund,
		"sender": "",
		"round": round_number,
		"reported": true,
	})
	round_notices[buyer_id] = {
		"title": RestaurantEvent.say("cancel_title"),
		"text": RestaurantEvent.say("cancel_text") % [
			RestaurantEvent.dish_name(order.get("dish", "")),
			int(order.get("official", 0)) * int(order.get("qty", 1)),
			refund, refund],
		"label": "Đóng",
	}


func settle_tea_stall_orders(staff: Player, players: Dictionary, round_number: int,
		round_notices: Dictionary) -> void:
	for order: Dictionary in tea_stall_orders:
		if order.get("cancelled", false):
			_cancel_tea_order(order, players, round_number, round_notices)
			continue
		var sent: String = order.get("served", "")
		if sent.is_empty():
			sent = order.get("drink", "")
			order["auto"] = true
		for delivery: Dictionary in deliveries:
			if delivery.get("order_id", "") == order.get("id", ""):
				delivery["sent"] = sent
				delivery["sender"] = staff.id if staff != null else ""
	tea_stall_orders.clear()


func _cancel_tea_order(order: Dictionary, players: Dictionary, round_number: int,
		round_notices: Dictionary) -> void:
	var order_id: String = order.get("id", "")
	var kept: Array[Dictionary] = []
	for delivery: Dictionary in deliveries:
		if delivery.get("order_id", "") != order_id:
			kept.append(delivery)
	deliveries = kept

	var buyer_id: String = order.get("buyer", "")
	if buyer_id.is_empty() or not players.has(buyer_id):
		return
	var buyer: Player = players[buyer_id]
	var refund := int(order.get("paid", 0))
	buyer.earn(refund)
	buyer.receipts.push_front({
		"order_id": order_id,
		"ordered": order.get("drink", ""),
		"sent": "",
		"cancelled": true,
		"name": TeaStallEvent.drink_name(order.get("drink", "")),
		"count": int(order.get("qty", 1)),
		"paid": refund,
		"sender": "",
		"round": round_number,
		"reported": true,
	})
	round_notices[buyer_id] = {
		"title": "Ngon Go: đơn quán nước của bạn bị huỷ",
		"text": "Quán nước vừa huỷ đơn [b]%s[/b] của bạn.\n\nĐơn không được phục vụ, và %d $ đã hoàn về ví của bạn."
			% [TeaStallEvent.drink_name(order.get("drink", "")), refund],
		"label": "Đóng",
	}


func arrive_deliveries(players: Dictionary, round_number: int) -> void:
	var still: Array[Dictionary] = []
	for delivery: Dictionary in deliveries:
		if int(delivery.get("arrive", 0)) > round_number:
			still.append(delivery)
			continue
		var actor: Player = players.get(delivery.get("player", ""), null)
		if actor == null:
			continue
		var goods: Dictionary = delivery["goods"]
		var sent: String = delivery.get("sent", "")
		if not sent.is_empty() and sent != delivery.get("ordered", ""):
			var order_id: String = delivery.get("order_id", "")
			if order_id.begins_with(PhoneData.TEA_ORDER_PREFIX):
				goods = PhoneData.goods(PhoneData.TEA_PREFIX + sent)
			elif order_id.begins_with(PhoneData.FAST_LINE_PREFIX):
				goods = PhoneData.goods(PhoneData.fast_goods_id(sent))
			elif order_id.begins_with(PhoneData.CAFE_ORDER_PREFIX):
				goods = PhoneData.goods(PhoneData.CAFE_PREFIX + sent)
			else:
				var swapped := RestaurantEvent.dish(sent)
				goods = {
					"id": PhoneData.shop_goods_id(sent),
					"name": swapped.get("name", sent),
					"shop": PhoneData.shop_name(),
					"hunger": int(swapped.get("hunger", 0)),
					"thirst": int(swapped.get("thirst", 0)),
				}
		actor.store_goods(goods, int(delivery.get("count", 1)))
		actor.receipts.push_front({
			"order_id": delivery.get("order_id", ""),
			"ordered": delivery.get("ordered", ""),
			"sent": sent,
			"cancelled": false,
			"name": goods.get("name", ""),
			"count": int(delivery.get("count", 1)),
			"paid": int(delivery.get("paid", 0)),
			"sender": delivery.get("sender", ""),
			"round": round_number,
			"reported": false,
		})
	deliveries = still
