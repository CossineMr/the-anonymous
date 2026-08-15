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
			return receipt
	return {}


static func order_share_text(scope: String, order_id: String, viewer: Player) -> String:
	if viewer == null or not Game.is_running():
		return ""
	var order: Dictionary = Game.staff_order_for(viewer, scope, order_id)
	if order.is_empty():
		return ""
	var staff_name := viewer.display_name
	var paid := int(order.get("paid", 0))

	if scope == Readout.SCOPE_FASTFOOD:
		var names: PackedStringArray = []
		for dish_id: String in order.get("items", []):
			names.append(FastfoodEvent.dish_name(dish_id))
		return "Đơn Fast Food %s của tôi: khách trả %d $, các món là %s." % [
			order_id, paid, ", ".join(names)
		]
	if scope == Readout.SCOPE_TEA_STALL:
		var drink_id: String = order.get("drink", "")
		return "Đơn quán nước %s: khách đưa %d $ cho món %s." % [
			order_id, paid, TeaStallEvent.drink_name(drink_id)
		]
	if scope == Readout.SCOPE_CAFE:
		var drink_id: String = order.get("drink", "")
		return "Đơn quán cà phê %s: khách thanh toán %d $ cho món %s." % [
			order_id, paid, CafeEvent.drink_name(drink_id)
		]

	var dish_id: String = order.get("dish", "")
	return "Đơn quán ăn %s của nhân viên %s: khách trả %d $ cho món %s." % [
		order_id, staff_name, paid, RestaurantEvent.dish_name(dish_id)
	]
