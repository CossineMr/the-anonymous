class_name Board
extends RefCounted

## Bản đồ ô vuông của thành phố. Bản đồ được dựng một lần khi bắt đầu ván:
## công trình đặt ngẫu nhiên nhưng cố định suốt ván, mỗi ô một công trình.
##
## Mọi thứ ngẫu nhiên đều lấy từ hạt giống truyền vào, nên cùng hạt giống thì
## mọi máy dựng ra bản đồ giống hệt nhau.

## Số ô dành cho mỗi người tham gia khi tự suy ra kích thước bản đồ.
const TILES_PER_PLAYER := 56
const MIN_SIZE := 11
const MAX_SIZE := 25

## Bốn hướng đi hợp lệ.
const DIRECTIONS := {
	"bac": Vector2i(0, -1),
	"nam": Vector2i(0, 1),
	"tay": Vector2i(-1, 0),
	"dong": Vector2i(1, 0),
}

const DIRECTION_NAMES := {
	"bac": "Bắc",
	"nam": "Nam",
	"tay": "Tây",
	"dong": "Đông",
}

var size: int = 15
var seed: int = 0

var _catalog: Catalog
var _tiles: Array[Tile] = []
var _building_coords: Dictionary = {}  ## building_id -> Vector2i


## Kích thước bản đồ gợi ý cho số người tham gia. 4 người cho ra bản đồ 15x15.
static func size_for_players(player_count: int) -> int:
	var wanted := int(ceil(sqrt(float(maxi(player_count, 1) * TILES_PER_PLAYER))))
	if wanted % 2 == 0:
		wanted += 1
	return clampi(wanted, MIN_SIZE, MAX_SIZE)


## Dựng bản đồ cho số người tham gia bất kỳ.
static func for_players(player_count: int, board_seed: int = 0, catalog: Catalog = null) -> Board:
	return custom(size_for_players(player_count), board_seed, catalog)


## Dựng bản đồ với kích thước chỉ định.
static func custom(board_size: int, board_seed: int = 0, catalog: Catalog = null) -> Board:
	var board := Board.new()
	board._catalog = catalog if catalog != null else Catalog.shared()
	board._build(board_size, board_seed)
	return board


func in_bounds(coord: Vector2i) -> bool:
	return coord.x >= 0 and coord.y >= 0 and coord.x < size and coord.y < size


func tile_at(coord: Vector2i) -> Tile:
	if not in_bounds(coord):
		return null
	return _tiles[coord.y * size + coord.x]


func coord_of_building(building_id: String) -> Vector2i:
	return _building_coords.get(building_id, Vector2i(-1, -1))


func building_ids() -> Array:
	return _building_coords.keys()


## Hai ô có kề nhau theo bốn hướng không.
func is_adjacent(a: Vector2i, b: Vector2i) -> bool:
	var delta := (a - b).abs()
	return delta.x + delta.y == 1


## Các hướng đi được từ một ô, dạng { hướng: { name, coord } }.
func exits_from(coord: Vector2i) -> Dictionary:
	var result := {}
	for key: String in DIRECTIONS:
		var target: Vector2i = coord + DIRECTIONS[key]
		if in_bounds(target):
			result[key] = {"name": DIRECTION_NAMES[key], "coord": target}
	return result


## Chọn `count` ô khác nhau làm điểm xuất phát. Người chơi có thể sinh ra ở
## bất kỳ ô nào, kể cả ô có công trình.
func random_coords(count: int, rng: RandomNumberGenerator) -> Array[Vector2i]:
	var pool: Array[Vector2i] = []
	for tile: Tile in _tiles:
		pool.append(tile.coord)
	var picked: Array[Vector2i] = []
	for i in count:
		if pool.is_empty():
			picked.append(Vector2i(size / 2, size / 2))
			continue
		picked.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	return picked


## Bản đồ chữ dùng để kiểm tra bố cục khi phát triển. Đây là góc nhìn toàn
## cục, không bao giờ được hiển thị cho người chơi trong ván.
func to_ascii(marks: Dictionary = {}) -> String:
	var lines: PackedStringArray = []
	for y in size:
		var row := ""
		for x in size:
			var coord := Vector2i(x, y)
			if marks.has(coord):
				row += str(marks[coord])
			elif tile_at(coord).is_building():
				row += str(_catalog.building_order.find(tile_at(coord).building_id()) + 1)
			else:
				row += "."
		lines.append(row)
	return "\n".join(lines)


## Chú thích cho `to_ascii`: số thứ tự -> tên công trình.
func ascii_legend() -> Array[String]:
	var legend: Array[String] = []
	for i in _catalog.building_order.size():
		var building_id: String = _catalog.building_order[i]
		if _building_coords.has(building_id):
			legend.append("%d = %s" % [i + 1, _catalog.building_name(building_id)])
	return legend


func _build(board_size: int, board_seed: int) -> void:
	size = maxi(board_size, 3)
	seed = board_seed

	var rng := RandomNumberGenerator.new()
	rng.seed = seed

	var by_coord := _random_placements(rng)
	_building_coords.clear()
	for coord: Vector2i in by_coord:
		_building_coords[by_coord[coord]] = coord

	_tiles.clear()
	_tiles.resize(size * size)
	for y in size:
		for x in size:
			var coord := Vector2i(x, y)
			var tile: Tile
			if by_coord.has(coord):
				var building_id: String = by_coord[coord]
				tile = Tile.make_building(
					coord,
					building_id,
					_catalog.building_name(building_id),
					_catalog.building(building_id).get("description", ""),
					_catalog.building_image(building_id)
				)
			else:
				var scenery_id := _catalog.pick_scenery(rng)
				if _catalog.is_empty_scenery(scenery_id):
					# Ô trống: không tranh, không biểu tượng, chỉ một lời dẫn.
					_tiles[y * size + x] = Tile.make_empty(
						coord,
						_catalog.scenery_name(scenery_id),
						_catalog.pick_empty_line(rng)
					)
					continue
				# Ảnh và lời dẫn bốc chung một lần nên luôn tả đúng tấm tranh.
				var variant := _catalog.pick_scenery_variant(scenery_id, rng)
				tile = Tile.make_normal(
					coord,
					scenery_id,
					_catalog.scenery_name(scenery_id),
					variant.get("description", ""),
					variant.get("image", "")
				)
			_tiles[y * size + x] = tile


## Rải công trình ngẫu nhiên, mỗi ô nhiều nhất một công trình. Cố giữ khoảng
## cách tối thiểu để chúng không dồn vào một góc; nếu chỗ quá chật thì nới dần
## khoảng cách ra cho tới khi đặt được.
func _random_placements(rng: RandomNumberGenerator) -> Dictionary:
	var by_coord := {}
	var spacing := maxi(2, size / 4)

	for building_id: String in _catalog.building_order:
		var placed := false
		while not placed:
			for attempt in 60:
				var coord := Vector2i(rng.randi_range(0, size - 1), rng.randi_range(0, size - 1))
				if by_coord.has(coord) or not _is_clear_of_buildings(coord, by_coord, spacing):
					continue
				by_coord[coord] = building_id
				placed = true
				break
			if not placed:
				if spacing <= 1:
					# Không còn chỗ nào trống: bỏ qua công trình này.
					push_warning("Bản đồ %dx%d quá nhỏ để đặt %s." % [size, size, building_id])
					break
				spacing -= 1
	return by_coord


func _is_clear_of_buildings(coord: Vector2i, by_coord: Dictionary, spacing: int) -> bool:
	for other: Vector2i in by_coord:
		var delta := (other - coord).abs()
		if maxi(delta.x, delta.y) < spacing:
			return false
	return true
