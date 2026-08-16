class_name TurnIntent
extends RefCounted

## Quyết định của một người chơi trong lượt suy nghĩ. Mỗi lượt mỗi người chỉ
## chốt đúng một quyết định, và quyết định đó chưa làm thay đổi thế giới —
## nó chỉ được thực thi ở Giai đoạn Thực thi cuối lượt.

enum Kind {
	WAIT,    ## Kết thúc lượt mà không làm gì
	MOVE,    ## Đi bộ theo đường đã chọn trên bản đồ
	ACTION,  ## Tương tác với công trình đang đứng
	RIDE,    ## Gọi xe đi theo đường đã chọn, trả tiền thay cho sức
}

var kind: Kind = Kind.WAIT

## Đường đi đã chọn, tính từ ô kế tiếp chứ không gồm ô đang đứng. Mỗi ô phải
## liền kề ô trước nó.
var path: Array[Vector2i] = []

## Những việc làm trong điện thoại đã đặt trong lượt này: đặt hàng, đăng bài lên
## BUBBLE, trả lời thư trong hộp thư. Mỗi việc: { "kind": "buy"/"post"/"mail",
## "id": String, ... }.
##
## Chúng đi kèm quyết định của lượt chứ không chiếm chỗ của nó — vừa đi đường
## vừa bấm điện thoại đặt đồ ăn là chuyện thường. Nhưng chúng vẫn chỉ thành sự
## thật ở Giai đoạn Thực thi như mọi thứ khác, nên máy nào cũng ghi nhận giống
## nhau.
##
## Lấy đồ trong túi ra dùng thì không đi lối này: nó ăn thua ngay lúc bấm, xem
## `GameState.consume_item()`.
var orders: Array[Dictionary] = []

var action_id: String = ""

## Lựa chọn thứ mấy bên trong hành động, -1 khi hành động không có nhánh nào.
## Ví dụ: chọn cách cư xử nào cho tình huống đang gặp trên lớp.
var choice: int = -1

## Chuỗi lựa chọn của một hành động gồm nhiều bước nối nhau, xếp đúng thứ tự các
## bước — dành cho những việc mà một cú bấm không đủ để tả hết.
##
## Bước nào người chơi chưa tới thì không có mặt trong mảng, nên mảng ngắn hơn số
## bước là chuyện bình thường: bước còn lại coi như bỏ trống.
##
## Ca làm ở quán ăn KHÔNG đi lối này. Ca ở quán tràn qua cả Giai đoạn Thực thi nên
## nó không nằm gọn trong một quyết định của lượt được; nó có đường riêng, xem
## `Lobby.send_shift()`.
var picks: Array[int] = []


static func wait_turn() -> TurnIntent:
	return TurnIntent.new()


static func move_along(path_: Array) -> TurnIntent:
	var intent := TurnIntent.new()
	intent.kind = Kind.MOVE
	for step: Vector2i in path_:
		intent.path.append(step)
	return intent


## Chuyến xe của dịch vụ tài xế online: cũng là đi theo đường đã chọn, nhưng
## trả bằng tiền chứ không bằng sức.
static func ride_along(path_: Array) -> TurnIntent:
	var intent := move_along(path_)
	intent.kind = Kind.RIDE
	return intent


## Nước đi này có phải là dời chỗ trên bản đồ không, đi bộ hay đi xe cũng vậy.
func is_travel() -> bool:
	return kind == Kind.MOVE or kind == Kind.RIDE


static func interact(action_id_: String, choice_: int = -1) -> TurnIntent:
	var intent := TurnIntent.new()
	intent.kind = Kind.ACTION
	intent.action_id = action_id_
	intent.choice = choice_
	return intent


## Một hành động nhiều bước, mang theo cả chuỗi lựa chọn của nó.
static func interact_steps(action_id_: String, picks_: Array) -> TurnIntent:
	var intent := interact(action_id_)
	for value: int in picks_:
		intent.picks.append(value)
	return intent


## Đặt thêm một việc trong điện thoại vào lượt này.
func order(kind_: String, id: String) -> void:
	orders.append({"kind": kind_, "id": id})


## Dạng thuần dữ liệu để gửi qua mạng.
func to_dict() -> Dictionary:
	var plain: Array = []
	for step: Vector2i in path:
		plain.append(step)
	var chosen: Array = []
	for value: int in picks:
		chosen.append(value)
	return {
		"kind": int(kind), "path": plain, "action_id": action_id, "choice": choice,
		"picks": chosen, "orders": orders.duplicate(true),
	}


static func from_dict(data: Dictionary) -> TurnIntent:
	var intent := TurnIntent.new()
	intent.kind = data.get("kind", Kind.WAIT) as Kind
	intent.action_id = data.get("action_id", "")
	intent.choice = int(data.get("choice", -1))
	for value: int in data.get("picks", []):
		intent.picks.append(value)
	for step: Vector2i in data.get("path", []):
		intent.path.append(step)
	for entry: Dictionary in data.get("orders", []):
		intent.orders.append(entry)
	return intent


## Mô tả ngắn để hiển thị lại cho chính người chơi sau khi đã chốt.
func summary(catalog: Catalog, actor: Player = null) -> String:
	match kind:
		Kind.MOVE:
			return I18n.text("Đi %d ô" % path.size())
		Kind.RIDE:
			var fare := EconomyRules.ride_fare(path.size(), actor)
			if fare <= 0:
				return I18n.text("Gọi xe đi %d ô (Miễn phí)" % path.size())
			return I18n.text("Gọi xe đi %d ô (%d $)" % [path.size(), fare])
		Kind.ACTION:
			return I18n.text(catalog.action_label(action_id))
		_:
			return I18n.text("Đứng yên hết lượt")
