class_name SocialDraftController
extends RefCounted

## Điều phối soạn thảo bản nháp bài đăng BUBBLE, chia sẻ đơn sai, chia sẻ đơn ca làm
## và chia sẻ nhiệm vụ lên mạng xã hội. Tách biệt khỏi match_ui.gd.


static func post_choices(may_hide_place: bool) -> Array:
	var choices: Array = [
		{
			"id": "as_named",
			"label": "Đăng dưới tên thật",
			"desc": "Tên bạn hiện rõ bên bài đăng. Tán thành và phản đối đều tính vào uy tín của bạn.",
		},
		{
			"id": "as_anonymous",
			"label": "Đăng ẩn danh",
			"desc": "Không ai biết người đăng là ai. Bài vẫn lên bảng tin, nhưng uy tín của bạn đứng yên.",
		},
	]
	if may_hide_place:
		choices.append({
			"id": "as_hidden_named",
			"label": "Giấu địa điểm, đăng tên thật",
			"desc": "Mọi người thấy bạn kể chuyện nhưng không biết chuyện xảy ra ở ô nào.",
		})
		choices.append({
			"id": "as_hidden_anonymous",
			"label": "Giấu địa điểm, đăng ẩn danh",
			"desc": "Không tên, không địa điểm. Chỉ có câu chuyện được đưa lên mạng.",
		})
	choices.append({
		"id": SchoolEvent.PICK_CLOSE,
		"label": "Không đăng nữa",
		"desc": "Đóng cửa sổ này lại.",
	})
	return choices


static func receipt_for_share(receipt_id: String, viewer: Player) -> Dictionary:
	if viewer == null:
		return {}
	for receipt: Dictionary in viewer.receipts:
		if receipt.get("order_id", "") == receipt_id:
			var ordered_id: String = receipt.get("ordered", "")
			var sent_id: String = receipt.get("sent", "")
			var wrong := not ordered_id.is_empty() and sent_id != ordered_id
			if wrong and not receipt.get("shared", false):
				return receipt
	return {}


static func order_share_text(scope: String, order_id: String, viewer: Player) -> String:
	if viewer == null:
		return ""
	var order: Dictionary = Game.staff_order_for(viewer, scope, order_id)
	if order.is_empty() or not Cos.order_has_error(order) or order.get("bubble_shared", false):
		return ""
	var paid := int(order.get("paid", 0))

	if scope == Readout.SCOPE_FASTFOOD:
		var names: PackedStringArray = []
		for dish_id: String in order.get("items", []):
			names.append(Readout.name_of(scope, dish_id, FastfoodEvent.dish_name(dish_id)))
		var total := Readout.amount(scope, order_id, Readout.FIELD_TOTAL, int(order.get("total", 0)))
		if total <= 0:
			for dish_id: String in order.get("items", []):
				total += FastfoodEvent.dish_price(dish_id)
		var shown_paid := Readout.amount(scope, order_id, Readout.FIELD_PAID, paid)
		return "Đơn Fast Food: khách trả %d $ cho đơn hàng có giá niêm yết %d $, các món là %s." % [
			shown_paid, total, ", ".join(names)
		]
	if scope == Readout.SCOPE_TEA_STALL:
		var drink_id: String = order.get("drink", "")
		var qty := int(order.get("qty", 1))
		var official := Readout.amount(scope, order_id, Readout.FIELD_PRICE, int(order.get("price", 0))) * qty
		if official <= 0:
			official = TeaStallEvent.drink_price(drink_id) * qty
		var shown_paid := Readout.amount(scope, order_id, Readout.FIELD_PAID, int(order.get("paid", official)))
		var drink_name := Readout.name_of(scope, drink_id, TeaStallEvent.drink_name(drink_id))
		var item_str := ("%s ×%d" % [drink_name, qty]) if qty > 1 else drink_name
		return "Đơn quán nước: khách trả %d $ cho món %s có giá niêm yết %d $." % [
			shown_paid, item_str, official
		]
	if scope == Readout.SCOPE_CAFE:
		var drink_id: String = order.get("drink", "")
		var qty := int(order.get("qty", 1))
		var official := Readout.amount(scope, order_id, Readout.FIELD_PRICE, int(order.get("price", 0))) * qty
		if official <= 0:
			official = CafeEvent.drink_price(drink_id) * qty
		var shown_paid := Readout.amount(scope, order_id, Readout.FIELD_PAID, int(order.get("paid", official)))
		var drink_name := Readout.name_of(scope, drink_id, CafeEvent.drink_name(drink_id))
		var item_str := ("%s ×%d" % [drink_name, qty]) if qty > 1 else drink_name
		return "Đơn quán cà phê: khách trả %d $ cho món %s có giá niêm yết %d $." % [
			shown_paid, item_str, official
		]

	var dish_id: String = order.get("dish", "")
	var qty := int(order.get("qty", 1))
	var official := Readout.amount(scope, order_id, Readout.FIELD_PRICE, int(order.get("official", 0))) * qty
	if official <= 0:
		official = RestaurantEvent.dish_price(dish_id) * qty
	var shown_paid := Readout.amount(scope, order_id, Readout.FIELD_PAID, paid)
	var dish_name := Readout.name_of(scope, dish_id, RestaurantEvent.dish_name(dish_id))
	var item_str := ("%s ×%d" % [dish_name, qty]) if qty > 1 else dish_name
	return "Đơn quán ăn: khách trả %d $ cho món %s có giá niêm yết %d $." % [
		shown_paid, item_str, official
	]
