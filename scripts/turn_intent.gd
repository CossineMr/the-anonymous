class_name TurnIntent
extends RefCounted

## Quyết định của một người chơi trong lượt suy nghĩ. Mỗi lượt mỗi người chỉ
## chốt đúng một quyết định, và quyết định đó chưa làm thay đổi thế giới —
## nó chỉ được thực thi ở Giai đoạn Thực thi cuối lượt.

enum Kind {
	WAIT,    ## Kết thúc lượt mà không làm gì
	MOVE,    ## Đi theo đường đã chọn trên bản đồ
	ACTION,  ## Tương tác với công trình đang đứng
}

var kind: Kind = Kind.WAIT

## Đường đi đã chọn, tính từ ô kế tiếp chứ không gồm ô đang đứng. Mỗi ô phải
## liền kề ô trước nó.
var path: Array[Vector2i] = []

var action_id: String = ""


static func wait_turn() -> TurnIntent:
	return TurnIntent.new()


static func move_along(path_: Array) -> TurnIntent:
	var intent := TurnIntent.new()
	intent.kind = Kind.MOVE
	for step: Vector2i in path_:
		intent.path.append(step)
	return intent


static func interact(action_id_: String) -> TurnIntent:
	var intent := TurnIntent.new()
	intent.kind = Kind.ACTION
	intent.action_id = action_id_
	return intent


## Dạng thuần dữ liệu để gửi qua mạng.
func to_dict() -> Dictionary:
	var plain: Array = []
	for step: Vector2i in path:
		plain.append(step)
	return {"kind": int(kind), "path": plain, "action_id": action_id}


static func from_dict(data: Dictionary) -> TurnIntent:
	var intent := TurnIntent.new()
	intent.kind = data.get("kind", Kind.WAIT) as Kind
	intent.action_id = data.get("action_id", "")
	for step: Vector2i in data.get("path", []):
		intent.path.append(step)
	return intent


## Mô tả ngắn để hiển thị lại cho chính người chơi sau khi đã chốt.
func summary(catalog: Catalog) -> String:
	match kind:
		Kind.MOVE:
			return "Đi %d ô" % path.size()
		Kind.ACTION:
			return catalog.action_label(action_id)
		_:
			return "Đứng yên hết lượt"
