class_name GameLoader
extends RefCounted

## Bộ nạp tài nguyên và khởi tạo thành phần trò chơi trước khi trận đấu bắt đầu.
## Nạp từng phần và nhả khung hình (process_frame) để giao diện cập nhật mượt mà.

signal progress_changed(progress: float, message: String)
signal load_completed()

var progress: float = 0.0
var message: String = ""

const UTILITY_TEXTURES: Array[String] = [
	"res://art/UTILITIES/FLAG1.png",
	"res://art/UTILITIES/FLAG2.png",
	"res://art/UTILITIES/FLAG3.png",
	"res://art/UTILITIES/TASK_BOARD.png",
	"res://art/UTILITIES/BAG.png",
	"res://art/UTILITIES/BAG_TOUCH.png",
	"res://art/UTILITIES/SMART_PHONE.png",
	"res://art/UTILITIES/SMART_PHONE_TOUCH.png",
	"res://art/UTILITIES/SEARCH.png",
	"res://art/UTILITIES/HISTORY.png",
	"res://art/UTILITIES/HISTORY_TOUCH.png",
	"res://art/UTILITIES/bubble.png",
	"res://art/UTILITIES/ellipsis_bubble.png",
	"res://art/UTILITIES/exclamation.png",
	"res://art/UTILITIES/exclamation_bubble.png",
	"res://art/UTILITIES/symbolCONSTRUCTION.png",
	"res://art/UTILITIES/symbolHAZARD_EVENT.png",
	"res://art/UTILITIES/symbolNEUTRAL_EVENT.png",
]


func load_all_async(tree: SceneTree, roster: Array, seed_value: int) -> void:
	# Bước 1: Nạp cấu hình và dữ liệu JSON
	_set_progress(0.10, "Đang nạp cấu hình dữ liệu...")
	if tree != null:
		await tree.process_frame
	Catalog.shared().load_all()
	RoadEventEngine.load_default()

	# Bước 2: Nạp trước danh mục ảnh công trình
	_set_progress(0.25, "Đang nạp hình ảnh công trình...")
	await _preload_buildings(tree)

	# Bước 3: Nạp trước danh mục ảnh phong cảnh và địa hình
	_set_progress(0.50, "Đang nạp hình ảnh phong cảnh...")
	await _preload_scenery(tree)

	# Bước 4: Nạp trước hình ảnh tiện ích và giao diện
	_set_progress(0.75, "Đang nạp biểu tượng tiện ích...")
	if tree != null:
		await tree.process_frame
	_preload_utilities()

	# Bước 5: Khởi tạo dữ liệu bản đồ và thế giới từ hạt giống
	_set_progress(0.90, "Đang khởi tạo bản đồ thế giới...")
	if tree != null:
		await tree.process_frame
	Game.start_game(roster, seed_value)

	# Bước 6: Hoàn tất
	_set_progress(1.0, "Đã tải xong toàn bộ thành phần!")
	if tree != null:
		await tree.process_frame
	load_completed.emit()


func _set_progress(val: float, msg: String) -> void:
	progress = val
	message = msg
	progress_changed.emit(progress, message)


func _preload_buildings(tree: SceneTree) -> void:
	var cat := Catalog.shared()
	var total := cat.building_order.size()
	for i in total:
		var id: String = cat.building_order[i]
		var icon_path: String = cat.building(id).get("icon", "")
		if not icon_path.is_empty():
			cat.texture_at(icon_path)
		var img_path: String = cat.building(id).get("image", "")
		if not img_path.is_empty():
			cat.texture_at(img_path)
		if tree != null and i % 2 == 0:
			_set_progress(0.25 + (float(i) / maxf(float(total), 1.0)) * 0.20, "Đang nạp công trình: %s..." % cat.building_name(id))
			await tree.process_frame


func _preload_scenery(tree: SceneTree) -> void:
	var cat := Catalog.shared()
	var total := cat.scenery_order.size()
	for i in total:
		var id: String = cat.scenery_order[i]
		var icon_path: String = cat.scenery.get(id, {}).get("icon", "")
		if not icon_path.is_empty():
			cat.texture_at(icon_path)
		var variants: Array = cat.scenery.get(id, {}).get("variants", [])
		for v: Dictionary in variants:
			var img_path: String = v.get("image", "")
			if not img_path.is_empty():
				cat.texture_at(img_path)
		if tree != null and i % 2 == 0:
			_set_progress(0.50 + (float(i) / maxf(float(total), 1.0)) * 0.20, "Đang nạp cảnh quan: %s..." % cat.scenery_name(id))
			await tree.process_frame


func _preload_utilities() -> void:
	var cat := Catalog.shared()
	for path: String in UTILITY_TEXTURES:
		cat.texture_at(path)
