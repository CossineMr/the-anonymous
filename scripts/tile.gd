class_name Tile
extends RefCounted

## Một ô trên bản đồ. Ô giữ đủ trạng thái của vị trí đó: toạ độ, loại ô, công
## trình, ai đang đứng ở đây và sự kiện nào đang diễn ra.
##
## Công trình cố định trong suốt ván chơi. Danh sách người đứng và danh sách
## sự kiện thì thay đổi theo diễn biến.

## EMPTY là ô chẳng có gì: không công trình, không khung cảnh đáng kể, chỉ có
## một lời dẫn nói rằng người đi qua không buồn để ý.
enum Kind { NORMAL, BUILDING, EMPTY }

var coord: Vector2i

## NORMAL nếu là khung cảnh có tên, BUILDING nếu có công trình, EMPTY nếu trống.
var kind: Kind = Kind.NORMAL

## Công trình trên ô. Theo luật đặt bản đồ, tối đa một công trình mỗi ô.
var buildings: Array[String] = []

## Id những người chơi đang đứng tại ô này.
var occupants: Array[String] = []

## Sự kiện đang diễn ra tại ô. Đầu ván luôn rỗng.
var events: Array[Dictionary] = []

## Trạng thái gameplay mà condition của biến cố có thể tra cứu. Địa điểm không
## nằm trong Event Definition: chính ô này mang trạng thái và cấu hình xác suất.
##
## Danh sách này không đi vào observe()/UI: nhìn lên bản đồ thì ô ngập, ô cháy
## hay ô mất điện trông y hệt mọi ô khác. Người chơi vẽ lộ trình xuyên qua chúng
## mà không hay biết. Khi thực thi, chỉ Ngập tự cắt đường; các biến cố khác tuân
## theo `stop_travel` của tình huống đã bốc — xem `RoadEventEngine.try_trigger()`.
var states: Array[String] = []

## Tối đa một record { event_id, probability } được RoadEventEngine gắn khi dựng bàn.
var road_event_configs: Array[Dictionary] = []

## Các ô không thể đi TỪ ô này tới khi ngập. Danh sách một chiều này không được
## đưa vào observe()/UI, nên người chơi chỉ biết sau khi thử một nước đi.
var blocked_outgoing_neighbors: Array[Vector2i] = []

## Loại khung cảnh, chỉ có nghĩa với ô thường.
var scenery_id: String = ""

## Tên ngắn để hiển thị.
var display_name: String = ""

## Mô tả khung cảnh, chốt lúc dựng bản đồ nên nhất quán giữa các lượt.
var description: String = ""

## Ảnh nền của ô, dùng làm phông cho bàn cờ khi người xem đứng tại đây. Cũng
## chốt lúc dựng bản đồ; rỗng nếu loại ô này chưa có tranh.
var image_path: String = ""


func is_building() -> bool:
	return not buildings.is_empty()


## Ô trống: không có gì để xem, chỉ còn lời dẫn của người đi ngang qua.
func is_empty_place() -> bool:
	return kind == Kind.EMPTY


## Công trình chính của ô, chuỗi rỗng nếu là ô thường.
func building_id() -> String:
	return buildings[0] if not buildings.is_empty() else ""


func add_occupant(player_id: String) -> void:
	if not occupants.has(player_id):
		occupants.append(player_id)


func remove_occupant(player_id: String) -> void:
	occupants.erase(player_id)


static func make_normal(at: Vector2i, scenery: String, name_: String, desc: String,
		image: String = "") -> Tile:
	var tile := Tile.new()
	tile.coord = at
	tile.kind = Kind.NORMAL
	tile.scenery_id = scenery
	tile.display_name = name_
	tile.description = desc
	tile.image_path = image
	return tile


## Ô trống. Không có tranh và cũng không có biểu tượng riêng, chỉ mang một lời
## dẫn bốc sẵn lúc dựng bản đồ nên lần nào đi qua cũng đọc được đúng câu đó.
static func make_empty(at: Vector2i, name_: String, line: String) -> Tile:
	var tile := Tile.new()
	tile.coord = at
	tile.kind = Kind.EMPTY
	tile.scenery_id = Catalog.EMPTY_ID
	tile.display_name = name_
	tile.description = line
	return tile


static func make_building(at: Vector2i, id: String, name_: String, desc: String,
		image: String = "") -> Tile:
	var tile := Tile.new()
	tile.coord = at
	tile.kind = Kind.BUILDING
	tile.buildings = [id]
	tile.display_name = name_
	tile.description = desc
	tile.image_path = image
	return tile
