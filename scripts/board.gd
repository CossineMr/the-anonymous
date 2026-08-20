class_name Board
extends RefCounted

## Bản đồ ô vuông của thành phố. Bản đồ được dựng một lần khi bắt đầu ván:
## công trình đặt ngẫu nhiên nhưng cố định suốt ván, mỗi ô một công trình.
##
## Bản đồ không có biên: mép trái nối thẳng sang mép phải, mép trên nối thẳng
## xuống mép dưới. Bước ra khỏi một cạnh là sang ngay ô đối diện của cùng hàng
## hoặc cùng cột, nên thành phố là một không gian liền mạch, đi mãi không cụt
## đường. Toạ độ vẫn luôn nằm trong 0..size-1 — `wrap()` là chỗ duy nhất cuộn
## chúng lại, và mọi phép đo khoảng cách đều đi vòng qua mép nếu vòng đó ngắn hơn.
##
## Mọi thứ ngẫu nhiên đều lấy từ hạt giống truyền vào, nên cùng hạt giống thì
## mọi máy dựng ra bản đồ giống hệt nhau.

const FreeSkillCourse = preload("res://scripts/modules/free_skill_course.gd")
const UndergroundTrustExchange = preload("res://scripts/modules/underground_trust_exchange.gd")
const SupplyStation = preload("res://scripts/modules/supply_station.gd")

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
var limited_reward_stall_coord: Vector2i = Vector2i(-1, -1)  ## toạ độ ô Chương trình phần thưởng giới hạn
var limited_reward_badge_coords: Array[Vector2i] = []  ## 3 toạ độ ô trống chứa huy hiệu phần thưởng giới hạn
var free_skill_course_coord: Vector2i = Vector2i(-1, -1)  ## toạ độ ô Khóa học kỹ năng miễn phí
var underground_trust_exchange_coord: Vector2i = Vector2i(-1, -1)  ## toạ độ ô Sàn Tín Nhiệm Ngầm
var supply_station_coord: Vector2i = Vector2i(-1, -1)  ## toạ độ ô Trạm Tiếp Tế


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


## Dựng bản đồ trên đối tượng hiện tại.
func generate(board_size: int, board_seed: int = 0, catalog: Catalog = null) -> void:
	_catalog = catalog if catalog != null else Catalog.shared()
	_build(board_size, board_seed)



## Nhãn chữ cái của một cột: A, B, C... Z rồi AA, AB... kiểu đánh cột trong
## bảng tính. Khớp với hàng nhãn chữ vẽ dọc mép trên bàn ô (`BoardView`), nên
## đổi ở đây là đổi luôn mọi chỗ toạ độ hiện ra trước mắt người chơi.
static func column_label(x: int) -> String:
	var label := ""
	var n := x
	while true:
		label = char(65 + n % 26) + label
		n = n / 26 - 1
		if n < 0:
			break
	return label


## Toạ độ ở đúng dạng người chơi nhìn thấy trên bàn ô: cột bằng chữ, hàng
## bằng số. Dùng hàm này ở MỌI nơi toạ độ hiện ra trước mắt người chơi, để
## không có chỗ nào lỡ tay hiện lại số cột kiểu cũ.
static func coord_label(coord: Vector2i) -> String:
	return "(%s, %d)" % [column_label(coord.x), coord.y]


## Toạ độ này có phải một ô thật trên bàn ô không.
##
## Bản đồ nối vòng nên đi hướng nào cũng tới được một ô, nhưng toạ độ thì luôn
## được giữ ở dạng chuẩn 0..size-1: số nằm ngoài khoảng đó là số hỏng, không
## phải một nơi chốn.
func in_bounds(coord: Vector2i) -> bool:
	return coord.x >= 0 and coord.y >= 0 and coord.x < size and coord.y < size


## Cuộn một toạ độ về dạng chuẩn. Bước khỏi mép phải thì quay lại mép trái của
## cùng hàng, bước khỏi mép trên thì xuống mép dưới của cùng cột.
##
## Tên là `wrapped` chứ không phải `wrap`: GDScript đã có sẵn hàm toàn cục
## `wrap()`, mà hàm toàn cục thì luôn thắng khi gọi trống tên trong chính lớp này.
func wrapped(coord: Vector2i) -> Vector2i:
	return Vector2i(posmod(coord.x, size), posmod(coord.y, size))


## Đường ngắn nhất từ `a` tới `b` theo từng trục, có tính cả lối đi vòng qua mép.
## Ví dụ trên bản đồ 15 ô, từ cột 14 sang cột 0 là +1 chứ không phải -14.
func delta(a: Vector2i, b: Vector2i) -> Vector2i:
	return Vector2i(_axis_delta(a.x, b.x), _axis_delta(a.y, b.y))


func _axis_delta(from: int, to: int) -> int:
	var straight := to - from
	# Đi vòng qua mép bao giờ cũng là quãng còn lại của một vòng tròn size ô.
	var around := straight - signi(straight) * size
	return straight if absi(straight) <= absi(around) else around


## Khoảng cách giữa hai ô, đo bằng số ô của trục xa nhất.
func span(a: Vector2i, b: Vector2i) -> int:
	var gap := delta(a, b).abs()
	return maxi(gap.x, gap.y)


func tile_at(coord: Vector2i) -> Tile:
	if not in_bounds(coord):
		return null
	return _tiles[coord.y * size + coord.x]


func coord_of_building(building_id: String) -> Vector2i:
	return _building_coords.get(building_id, Vector2i(-1, -1))


func building_ids() -> Array:
	return _building_coords.keys()


## Hai ô có kề nhau theo bốn hướng không. Ô ngoài cùng bên phải kề ngay ô ngoài
## cùng bên trái của chính hàng đó, và cặp trên - dưới cũng vậy.
func is_adjacent(a: Vector2i, b: Vector2i) -> bool:
	var gap := delta(a, b).abs()
	return gap.x + gap.y == 1


## Ô liền kề theo một hướng. Bản đồ nối vòng nên hướng nào cũng có ô để tới.
func step_from(coord: Vector2i, direction: String) -> Vector2i:
	return wrapped(coord + DIRECTIONS.get(direction, Vector2i.ZERO))


## Các hướng đi được từ một ô, dạng { hướng: { name, coord } }. Không cạnh nào
## chặn đường nên từ ô nào cũng đủ cả bốn hướng.
func exits_from(coord: Vector2i) -> Dictionary:
	var result := {}
	for key: String in DIRECTIONS:
		result[key] = {"name": DIRECTION_NAMES[key], "coord": step_from(coord, key)}
	return result


## Chọn điểm xuất phát trên ô cảnh quan hoặc ô trống. Các điểm không trùng nhau
## khi bản đồ còn đủ ô hợp lệ; nếu số người vượt quá số ô thì mới dùng lại ô cũ.
func random_coords(count: int, rng: RandomNumberGenerator) -> Array[Vector2i]:
	var pool: Array[Vector2i] = []
	for tile: Tile in _tiles:
		if not tile.is_building():
			pool.append(tile.coord)
	var available := pool.duplicate()
	var picked: Array[Vector2i] = []
	for i in count:
		if pool.is_empty():
			pool = available.duplicate()
		if pool.is_empty():
			push_error("Bản đồ không có ô cảnh quan hoặc ô trống để đặt người chơi.")
			return picked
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
	limited_reward_stall_coord = Vector2i(-1, -1)
	free_skill_course_coord = Vector2i(-1, -1)
	underground_trust_exchange_coord = Vector2i(-1, -1)
	supply_station_coord = Vector2i(-1, -1)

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

	# Đảm bảo mỗi loại sự kiện đặc biệt chỉ có đúng một ô trên bàn.
	var non_building_tiles: Array[Tile] = []
	for t: Tile in _tiles:
		if t != null and not t.is_building() and t.events.is_empty() and t.road_event_configs.is_empty() and t.states.is_empty():
			if t.scenery_id == LotteryStall.SCENERY_ID or t.scenery_id == LimitedReward.SCENERY_ID \
					or t.scenery_id == FreeSkillCourse.SCENERY_ID \
					or t.scenery_id == UndergroundTrustExchange.SCENERY_ID \
					or t.scenery_id == SupplyStation.SCENERY_ID:
				t.scenery_id = "sidewalk"
				t.display_name = _catalog.scenery_name("sidewalk")
			non_building_tiles.append(t)

	if not non_building_tiles.is_empty():
		# 1. Đặt 1 ô Quầy sổ số
		var lottery_idx := rng.randi_range(0, non_building_tiles.size() - 1)
		var lottery_tile := non_building_tiles[lottery_idx]
		var lot_variant := _catalog.pick_scenery_variant(LotteryStall.SCENERY_ID, rng)
		lottery_tile.kind = Tile.Kind.NORMAL
		lottery_tile.scenery_id = LotteryStall.SCENERY_ID
		lottery_tile.display_name = _catalog.scenery_name(LotteryStall.SCENERY_ID)
		lottery_tile.description = lot_variant.get("description", "Quầy sổ số may mắn bên đường.")
		lottery_tile.image_path = lot_variant.get("image", "")
		lottery_tile.events.clear()
		lottery_tile.road_event_configs.clear()
		lottery_tile.states.clear()
		non_building_tiles.remove_at(lottery_idx)

		# 2. Đặt 1 ô Chương trình phần thưởng giới hạn (không chứa bất cứ 1 sự kiện nào)
		if not non_building_tiles.is_empty():
			var reward_idx := rng.randi_range(0, non_building_tiles.size() - 1)
			var reward_tile := non_building_tiles[reward_idx]
			var rew_variant := _catalog.pick_scenery_variant(LimitedReward.SCENERY_ID, rng)
			reward_tile.kind = Tile.Kind.NORMAL
			reward_tile.scenery_id = LimitedReward.SCENERY_ID
			reward_tile.display_name = _catalog.scenery_name(LimitedReward.SCENERY_ID)
			reward_tile.description = rew_variant.get("description", "Chương trình phần thưởng giới hạn dành cho người may mắn nhất.")
			reward_tile.image_path = rew_variant.get("image", "")
			reward_tile.events.clear()
			reward_tile.road_event_configs.clear()
			reward_tile.states.clear()
			limited_reward_stall_coord = reward_tile.coord
			non_building_tiles.remove_at(reward_idx)

		# 3. Đặt 1 ô Khóa học kỹ năng miễn phí (ẩn, hiển thị như ô trống)
		if not non_building_tiles.is_empty():
			var course_idx := rng.randi_range(0, non_building_tiles.size() - 1)
			var course_tile := non_building_tiles[course_idx]
			var course_variant := _catalog.pick_scenery_variant(FreeSkillCourse.SCENERY_ID, rng)
			course_tile.kind = Tile.Kind.NORMAL
			course_tile.scenery_id = FreeSkillCourse.SCENERY_ID
			course_tile.display_name = _catalog.scenery_name(FreeSkillCourse.SCENERY_ID)
			course_tile.description = course_variant.get("description", "Một địa điểm yên tĩnh nơi đang diễn ra chương trình đào tạo kỹ năng miễn phí dành cho cộng đồng.")
			course_tile.image_path = course_variant.get("image", "")
			course_tile.events.clear()
			course_tile.road_event_configs.clear()
			course_tile.states.clear()
			free_skill_course_coord = course_tile.coord
			non_building_tiles.remove_at(course_idx)

		# 4. Đặt 1 ô Sàn Tín Nhiệm Ngầm lâu dài.
		if not non_building_tiles.is_empty():
			var exchange_idx := rng.randi_range(0, non_building_tiles.size() - 1)
			var exchange_tile := non_building_tiles[exchange_idx]
			var exchange_variant := _catalog.pick_scenery_variant(
				UndergroundTrustExchange.SCENERY_ID, rng)
			exchange_tile.kind = Tile.Kind.NORMAL
			exchange_tile.scenery_id = UndergroundTrustExchange.SCENERY_ID
			exchange_tile.display_name = _catalog.scenery_name(
				UndergroundTrustExchange.SCENERY_ID)
			exchange_tile.description = exchange_variant.get("description",
				"Một điểm giao dịch kín đáo giữa Tiền và Uy tín công dân.")
			exchange_tile.image_path = exchange_variant.get("image", "")
			exchange_tile.events.clear()
			exchange_tile.road_event_configs.clear()
			exchange_tile.states.clear()
			underground_trust_exchange_coord = exchange_tile.coord
			non_building_tiles.remove_at(exchange_idx)

		# 5. Đặt 1 ô Trạm Tiếp Tế lâu dài.
		if not non_building_tiles.is_empty():
			var station_idx := rng.randi_range(0, non_building_tiles.size() - 1)
			var station_tile := non_building_tiles[station_idx]
			var station_variant := _catalog.pick_scenery_variant(
				SupplyStation.SCENERY_ID, rng)
			station_tile.kind = Tile.Kind.NORMAL
			station_tile.scenery_id = SupplyStation.SCENERY_ID
			station_tile.display_name = _catalog.scenery_name(SupplyStation.SCENERY_ID)
			station_tile.description = station_variant.get("description",
				"Một điểm tiếp tế cộng đồng cung cấp hai quyền lợi loại trừ lẫn nhau.")
			station_tile.image_path = station_variant.get("image", "")
			station_tile.events.clear()
			station_tile.road_event_configs.clear()
			station_tile.states.clear()
			supply_station_coord = station_tile.coord
			non_building_tiles.remove_at(station_idx)

	# 6. Chọn 3 ô TRỐNG để đặt 3 huy hiệu phần thưởng giới hạn
	# Bắt buộc: ô trống (EMPTY), không có công trình, không chứa bất cứ 1 sự kiện nào
	limited_reward_badge_coords.clear()
	var empty_tiles: Array[Tile] = []
	for t: Tile in _tiles:
		if t != null and t.is_empty_place() and not t.is_building() and t.events.is_empty() and t.road_event_configs.is_empty() and t.states.is_empty() \
				and t.scenery_id != LotteryStall.SCENERY_ID \
				and t.scenery_id != LimitedReward.SCENERY_ID \
				and t.scenery_id != FreeSkillCourse.SCENERY_ID \
				and t.scenery_id != UndergroundTrustExchange.SCENERY_ID \
				and t.scenery_id != SupplyStation.SCENERY_ID:
			empty_tiles.append(t)
	# Nếu không đủ ô trống hoàn toàn thì lấy thêm ô non-building không có sự kiện và không phải quầy
	if empty_tiles.size() < LimitedReward.TOTAL_BADGES:
		for t: Tile in _tiles:
			if t != null and not t.is_building() and not empty_tiles.has(t) and t.events.is_empty() and t.road_event_configs.is_empty() and t.states.is_empty() \
					and t.scenery_id != LotteryStall.SCENERY_ID \
					and t.scenery_id != LimitedReward.SCENERY_ID \
					and t.scenery_id != FreeSkillCourse.SCENERY_ID \
					and t.scenery_id != UndergroundTrustExchange.SCENERY_ID \
					and t.scenery_id != SupplyStation.SCENERY_ID:
				empty_tiles.append(t)

	var pool_empty := empty_tiles.duplicate()
	while limited_reward_badge_coords.size() < LimitedReward.TOTAL_BADGES and not pool_empty.is_empty():
		var idx := rng.randi_range(0, pool_empty.size() - 1)
		var picked_tile: Tile = pool_empty[idx]
		picked_tile.events.clear()
		picked_tile.road_event_configs.clear()
		picked_tile.states.clear()
		limited_reward_badge_coords.append(picked_tile.coord)
		pool_empty.remove_at(idx)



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


## Khoảng cách đo vòng qua mép: bản đồ không có biên nên ô ở cột đầu và ô ở cột
## cuối là hàng xóm của nhau, đặt hai công trình vào đó là chúng dính nhau.
func _is_clear_of_buildings(coord: Vector2i, by_coord: Dictionary, spacing: int) -> bool:
	for other: Vector2i in by_coord:
		if span(other, coord) < spacing:
			return false
	return true
