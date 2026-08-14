class_name EventWindow
extends Control

## Cửa sổ sự kiện phủ lên bàn đấu: một khung giữa màn hình gồm tiêu đề, lời kể
## và các lựa chọn.
##
## Cửa sổ này không biết gì về luật chơi. Nó chỉ nhận một trang nội dung, vẽ ra,
## rồi báo lại mã lựa chọn mà người chơi bấm. Việc trang nào nối tiếp trang nào
## là chuyện của nơi gọi.
##
## Toàn bộ khung được dựng bằng mã như những nút khác trong dự án, nên không cần
## thêm cảnh con nào.

## Người chơi vừa bấm một lựa chọn. `pick` là mã lựa chọn của trang đang mở.
signal chose(pick: String)

const PANEL_WIDTH := 640.0

## Vùng lời kể cao tối đa chừng này; dài hơn thì cuộn trong khung.
const BODY_MAX_HEIGHT := 320.0

## Tốc độ gõ chữ. Lời kể dài vẫn phải đọc được trong một lượt suy nghĩ nên gõ
## khá nhanh, và bấm một cái là hiện hết ngay.
const CHARS_PER_SECOND := 70.0

const DIM := Color(0.02, 0.02, 0.03, 0.62)
const PANEL_BG := Color("#14161b")
const PANEL_LINE := Color("#3a3d46")
const TITLE_COLOR := Color("#f0c674")

## Màu các bước của một quy trình: chưa tới, đã qua, và hỏng tại đây.
const STEP_WAITING := Color("#6b6f79")
const STEP_DONE := Color("#7fc97f")
const STEP_FAILED := Color("#e0574f")

## Màu chữ của dòng mô tả hiệu ứng bên dưới mỗi lựa chọn.
const CHOICE_DESC := Color("#9a9daa")
const VIDEO_DIM := Color(0.02, 0.02, 0.03, 0.34)
const LINE_BG := Color(0.16, 0.17, 0.20, 0.78)
const LINE_HOVER := Color(0.20, 0.21, 0.24, 0.92)
const SMALL_ELLIPSE_SECONDS := 0.14
const MEDIUM_ELLIPSE_SECONDS := 0.18
const LARGE_ELLIPSE_SECONDS := 0.32
const ELLIPSE_GAP_SECONDS := 0.045
const CONTENT_FADE_SECONDS := 0.24
const VIDEO_MAX_SIZE := Vector2(1080.0, 607.5)
const VIDEO_AREA_SCALE := 0.82
const VIDEO_INSET := 20.0
const AVATAR_SCALE := 0.34
const AVATAR_MIN_SIZE := 120.0
const AVATAR_MAX_SIZE := 210.0

## Vùng game mà video được đặt vào. Ở match scene đây là BoardView bên trái,
## nhờ vậy phim không che bảng thông tin người chơi ở cạnh phải.
@export var presentation_target: NodePath

var _panel: PanelContainer
var _dim: ColorRect
var _video_frame: PanelContainer
var _ellipses: EventEllipseLayer
var _center: CenterContainer
var _avatar: EventAvatar
var _title: Label
var _scroll: ScrollContainer
var _body: RichTextLabel
var _steps_box: VBoxContainer
var _choices: VBoxContainer
var _typing: Tween
var _process: Tween
var _content_fade: Tween
var _ellipse_reveal: Tween
var _video: VideoStreamPlayer
var _video_key := ""
var _video_content_visible := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	_dim = ColorRect.new()
	_dim.color = DIM
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)

	_video_frame = PanelContainer.new()
	_video_frame.visible = false
	_video_frame.clip_contents = true
	_video_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_video_frame.add_theme_stylebox_override("panel", _video_frame_style())
	add_child(_video_frame)

	_ellipses = EventEllipseLayer.new()
	_ellipses.visible = false
	add_child(_ellipses)

	_center = CenterContainer.new()
	_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_center)

	_avatar = EventAvatar.new()
	_avatar.visible = false
	add_child(_avatar)

	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _panel_style())
	_center.add_child(_panel)

	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_%s" % side, 22)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_%s" % side, 18)
	_panel.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)

	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 20)
	_title.add_theme_color_override("font_color", TITLE_COLOR)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	column.add_child(_title)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	column.add_child(_scroll)

	_body = RichTextLabel.new()
	_body.bbcode_enabled = true
	_body.fit_content = true
	_body.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	_body.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(_body)

	_steps_box = VBoxContainer.new()
	_steps_box.add_theme_constant_override("separation", 4)
	_steps_box.visible = false
	column.add_child(_steps_box)

	_choices = VBoxContainer.new()
	_choices.add_theme_constant_override("separation", 6)
	column.add_child(_choices)

	resized.connect(_layout_video_frame)
	call_deferred("_layout_video_frame")


func setup_avatar(player: Player) -> void:
	_avatar.setup(player)
	_layout_video_frame()


## Co khung video vào giữa vùng bàn chơi và giữ đúng tỉ lệ 16:9. Giới hạn 1080 px
## giúp kích thước gần với khung minh hoạ ngay cả trên màn hình rất rộng.
func _layout_video_frame() -> void:
	if _video_frame == null or _center == null:
		return
	var available := Rect2(Vector2.ZERO, size)
	var target := get_node_or_null(presentation_target) as Control
	if target != null:
		var target_rect := target.get_global_rect()
		available = Rect2(target_rect.position - get_global_rect().position, target_rect.size)

	var wanted_width := minf(available.size.x * VIDEO_AREA_SCALE, VIDEO_MAX_SIZE.x)
	var wanted_height := wanted_width * 9.0 / 16.0
	var max_height := minf(available.size.y * VIDEO_AREA_SCALE, VIDEO_MAX_SIZE.y)
	if wanted_height > max_height:
		wanted_height = max_height
		wanted_width = wanted_height * 16.0 / 9.0
	var frame_size := Vector2(wanted_width, wanted_height).floor()
	var frame_position := (available.position + (available.size - frame_size) * 0.5).floor()

	_video_frame.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_video_frame.position = frame_position
	_video_frame.size = frame_size
	var content_position := frame_position + Vector2(VIDEO_INSET, VIDEO_INSET)
	var content_size := frame_size - Vector2(VIDEO_INSET, VIDEO_INSET) * 2.0
	if _avatar.has_player():
		var avatar_size := clampf(frame_size.y * AVATAR_SCALE,
			AVATAR_MIN_SIZE, AVATAR_MAX_SIZE)
		_avatar.set_avatar_diameter(avatar_size)
		var avatar_control_size := Vector2(avatar_size, avatar_size)
		# Kích thước, vị trí và tâm của Control luôn giống nhau ở cả hai trạng thái.
		# Chỉ hình dấu chấm than thay đổi khi video kết thúc.
		_avatar.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_avatar.position = frame_position + Vector2(
			frame_size.x - avatar_control_size.x - VIDEO_INSET,
			frame_size.y - avatar_control_size.y - VIDEO_INSET)
		_avatar.size = avatar_control_size

		var avatar_center := _avatar.position + avatar_control_size * 0.5
		_ellipses.layout_for(Rect2(frame_position, frame_size), avatar_center,
			avatar_size * 0.43)
		if _video_content_visible:
			var ellipse_content := _ellipses.content_rect()
			content_position = ellipse_content.position
			content_size = ellipse_content.size
			_set_content_width(minf(PANEL_WIDTH, maxf(360.0, content_size.x - 44.0)))
	_center.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_center.position = content_position
	_center.size = content_size


func _use_standard_layout() -> void:
	_set_content_width(PANEL_WIDTH)
	_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Phát video trong vùng bàn chơi. Nội dung được dựng sẵn nhưng ẩn hoàn toàn cho tới khi
## signal `finished` tới; nhờ không xoá player, texture của frame cuối còn nguyên phía sau.
func _play_video(path: String, key: String) -> bool:
	if not ResourceLoader.exists(path):
		push_warning("Không tìm thấy video biến cố %s; hiển thị thẻ ngay." % path)
		return false
	var stream := load(path) as VideoStream
	if stream == null:
		push_warning("Không đọc được video biến cố %s; hiển thị thẻ ngay." % path)
		return false

	_stop_content_fade()
	_stop_ellipse_reveal()
	if _video != null:
		_video.stop()
		_video.queue_free()
	_video = VideoStreamPlayer.new()
	_video.stream = stream
	_video.expand = true
	_video.loop = false
	_video.autoplay = false
	_video.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_video_frame.add_child(_video)
	_video.finished.connect(_on_video_finished.bind(_video, key))
	_video_key = key
	_video_content_visible = false
	_avatar.set_incident_marker(true)
	_ellipses.reset_reveal()
	_ellipses.visible = false
	_layout_video_frame()
	_video_frame.visible = true
	_dim.visible = true
	_dim.color = DIM
	_center.visible = false
	_avatar.visible = _avatar.has_player()
	_video.play()
	return true


func _on_video_finished(player: VideoStreamPlayer, key: String) -> void:
	if player != _video or key != _video_key or not visible:
		return
	# Không gọi stop(): stop sẽ tua texture về đầu trên một số backend. Khi stream tự
	# kết thúc, VideoStreamPlayer giữ nguyên hình vừa giải mã gần nhất.
	_show_video_content(true)


func _show_video_content(animated: bool) -> void:
	if _video == null:
		return
	_video_content_visible = true
	_avatar.set_incident_marker(false)
	_layout_video_frame()
	_video_frame.visible = true
	_video.visible = true
	_dim.visible = true
	_center.visible = true
	_ellipses.visible = true
	_avatar.visible = _avatar.has_player()
	_apply_content_style(true)
	_stop_content_fade()
	if not animated:
		_ellipses.finish_reveal()
		_dim.color = VIDEO_DIM
		_center.modulate.a = 1.0
		return
	_dim.color = Color(VIDEO_DIM.r, VIDEO_DIM.g, VIDEO_DIM.b, 0.0)
	_center.modulate.a = 0.0
	_ellipses.reset_reveal()
	_stop_ellipse_reveal()
	_ellipse_reveal = create_tween()
	_ellipse_reveal.tween_property(_ellipses, "small_progress", 1.0,
		SMALL_ELLIPSE_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_ellipse_reveal.tween_interval(ELLIPSE_GAP_SECONDS)
	_ellipse_reveal.tween_property(_ellipses, "medium_progress", 1.0,
		MEDIUM_ELLIPSE_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_ellipse_reveal.tween_interval(ELLIPSE_GAP_SECONDS)
	_ellipse_reveal.tween_property(_ellipses, "large_progress", 1.0,
		LARGE_ELLIPSE_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_ellipse_reveal.tween_callback(_fade_in_ellipse_content)


func _fade_in_ellipse_content() -> void:
	_stop_content_fade()
	_content_fade = create_tween().set_parallel(true)
	_content_fade.tween_property(_dim, "color", VIDEO_DIM, CONTENT_FADE_SECONDS)
	_content_fade.tween_property(_center, "modulate:a", 1.0, CONTENT_FADE_SECONDS)


func _stop_content_fade() -> void:
	if _content_fade != null and _content_fade.is_valid():
		_content_fade.kill()
	_content_fade = null


func _stop_ellipse_reveal() -> void:
	if _ellipse_reveal != null and _ellipse_reveal.is_valid():
		_ellipse_reveal.kill()
	_ellipse_reveal = null


func is_open() -> bool:
	return visible


## Mở một trang nội dung. `page` gồm: title, body, typing (bật hiệu ứng gõ chữ)
## và choices — mảng { id, label, desc }. `desc` không bắt buộc: dòng chú thích
## nhỏ hiện ngay dưới nút, thường để báo trước hiệu ứng/thay đổi thông số nếu
## chọn nút đó.
func show_page(page: Dictionary) -> void:
	_clear_process()
	_stop_content_fade()
	_stop_ellipse_reveal()
	_title.text = I18n.text(page.get("title", ""))
	_set_body(I18n.text(page.get("body", "")), page.get("typing", false))
	_build_choices(page.get("choices", []))

	var requested_video: String = page.get("video", "")
	var requested_key: String = page.get("video_key", "")
	if not requested_video.is_empty():
		_apply_content_style(true)
		visible = true
		# Cùng một pending event chỉ phát một lần. VideoStreamPlayer giữ texture của
		# khung cuối, vì vậy mở lại thẻ sẽ dùng ngay frame đã giữ làm nền.
		if requested_key == _video_key and _video != null:
			_show_video_content(false)
			return
		if _play_video(requested_video, requested_key):
			return

	# Trang thường (kể cả trang xác nhận sau một road event) không dùng nền video.
	_apply_content_style(false)
	_video_frame.visible = false
	_ellipses.visible = false
	_avatar.visible = false
	if _video != null:
		if _video.is_playing():
			_video.stop()
			_video_key = ""
		_video.visible = false
	_use_standard_layout()
	_dim.visible = true
	_dim.color = DIM
	_center.visible = true
	_center.modulate.a = 1.0
	visible = true


## Chạy hoạt ảnh một quy trình nhiều bước ngay trong cửa sổ đang mở.
##
## Từng bước sáng dần từ xám sang xanh lục theo nhịp `step_seconds`. Hỏng ở bước
## nào thì bước đó chuyển đỏ và lý do hiện ngay bên dưới; các bước sau không
## chạy nữa. Xong xuôi mới hiện lựa chọn đóng cửa sổ.
func show_process(title: String, steps: Array, reached: int, reason: String,
		step_seconds: float, closing: String, close_pick: String) -> void:
	_clear_process()
	_stop_content_fade()
	_stop_ellipse_reveal()
	_video_frame.visible = false
	_ellipses.visible = false
	_avatar.visible = false
	if _video != null:
		_video.visible = false
	_use_standard_layout()
	_dim.visible = true
	_dim.color = DIM
	_center.visible = true
	_center.modulate.a = 1.0
	_apply_content_style(false)
	_title.text = I18n.text(title)
	_set_body("", false)
	_build_choices([])
	_steps_box.visible = true
	visible = true

	var rows: Array[Label] = []
	for i in steps.size():
		var row := Label.new()
		row.text = "%d. %s" % [i + 1, I18n.text(steps[i])]
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
		row.add_theme_color_override("font_color", STEP_WAITING)
		_steps_box.add_child(row)
		rows.append(row)

	var note := Label.new()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	note.visible = false
	_steps_box.add_child(note)

	var failed_at := reached if reached < steps.size() else -1
	_process = create_tween()
	for i in steps.size():
		if failed_at >= 0 and i > failed_at:
			break
		var row: Label = rows[i]
		var color := STEP_FAILED if i == failed_at else STEP_DONE
		_process.tween_interval(step_seconds)
		_process.tween_callback(func() -> void:
			row.add_theme_color_override("font_color", color)
		)
	_process.tween_callback(func() -> void:
		note.text = I18n.text(reason if failed_at >= 0 else closing)
		note.add_theme_color_override("font_color",
			STEP_FAILED if failed_at >= 0 else STEP_DONE)
		note.visible = true
		_build_choices([{"id": close_pick, "label": "Đóng"}])
	)


func close() -> void:
	_stop_typing()
	_clear_process()
	_stop_content_fade()
	_stop_ellipse_reveal()
	# Nếu cửa sổ bị đóng từ bên ngoài khi phim chưa hết, lần mở kế tiếp phải phát
	# lại từ đầu thay vì coi một frame giữa phim là frame kết thúc.
	if _video != null and _video.is_playing():
		_video.stop()
		_video_key = ""
	visible = false


## Bấm vào phần lời kể thì bỏ qua hiệu ứng gõ chữ, hiện hết ngay.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_stop_typing()


func _set_body(text: String, typing: bool) -> void:
	_stop_typing()
	_body.text = text
	_body.visible_ratio = 1.0
	# Khung lời kể co theo nội dung, chỉ cuộn khi đoạn văn quá dài. Phải chờ
	# một khung hình thì RichTextLabel mới đo xong chiều cao thật.
	call_deferred("_fit_body")
	if not typing or text.is_empty():
		return
	_body.visible_ratio = 0.0
	_typing = create_tween()
	_typing.tween_property(_body, "visible_ratio", 1.0,
		float(text.length()) / CHARS_PER_SECOND)


func _fit_body() -> void:
	_scroll.custom_minimum_size = Vector2(
		_body.custom_minimum_size.x, minf(_body.get_content_height(), BODY_MAX_HEIGHT))


func _stop_typing() -> void:
	if _typing != null and _typing.is_valid():
		_typing.kill()
	_typing = null
	_body.visible_ratio = 1.0


func _clear_process() -> void:
	if _process != null and _process.is_valid():
		_process.kill()
	_process = null
	for child in _steps_box.get_children():
		_steps_box.remove_child(child)
		child.queue_free()
	_steps_box.visible = false


## Dựng lại hàng lựa chọn. Gỡ hẳn khỏi cây chứ không chỉ queue_free(), nếu
## không hàng cũ còn nằm đó tới hết khung hình và chồng lên hàng mới.
func _build_choices(choices: Array) -> void:
	for child in _choices.get_children():
		_choices.remove_child(child)
		child.queue_free()
	for choice: Dictionary in choices:
		var button := Button.new()
		button.text = I18n.text(choice.get("label", ""))
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
		var pick: String = choice.get("id", "")
		button.pressed.connect(func() -> void: chose.emit(pick))
		_choices.add_child(button)

		var desc: String = choice.get("desc", "")
		if not desc.is_empty():
			var note := Label.new()
			note.text = I18n.text(desc)
			note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			note.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
			note.add_theme_font_size_override("font_size", 12)
			note.add_theme_color_override("font_color", CHOICE_DESC)
			_choices.add_child(note)


func _set_content_width(value: float) -> void:
	if _title == null:
		return
	var width := floorf(value)
	_title.custom_minimum_size.x = width
	_scroll.custom_minimum_size.x = width
	_body.custom_minimum_size.x = width
	for child in _choices.get_children():
		if child is Control:
			(child as Control).custom_minimum_size.x = width


## Trên frame cuối, chữ nằm trực tiếp trong elip lớn. Nút vẫn có một lớp sáng nhẹ
## để người chơi nhận ra vùng có thể bấm.
func _apply_content_style(over_video: bool) -> void:
	_panel.add_theme_stylebox_override("panel",
		_video_panel_style() if over_video else _panel_style())
	_title.remove_theme_stylebox_override("normal")
	_body.remove_theme_stylebox_override("normal")

	for child in _choices.get_children():
		if child is Button:
			var button := child as Button
			if over_video:
				button.add_theme_stylebox_override("normal", _line_style(LINE_BG, 10.0, 7.0))
				button.add_theme_stylebox_override("hover", _line_style(LINE_HOVER, 10.0, 7.0))
				button.add_theme_stylebox_override("pressed",
					_line_style(Color(0.27, 0.28, 0.31, 0.96), 10.0, 7.0))
			else:
				button.remove_theme_stylebox_override("normal")
				button.remove_theme_stylebox_override("hover")
				button.remove_theme_stylebox_override("pressed")
		elif child is Label:
			(child as Label).remove_theme_stylebox_override("normal")


func _line_style(color: Color, horizontal: float, vertical: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(6)
	style.content_margin_left = horizontal
	style.content_margin_right = horizontal
	style.content_margin_top = vertical
	style.content_margin_bottom = vertical
	return style


func _video_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color.TRANSPARENT
	return style


func _video_frame_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color.BLACK
	style.border_color = Color(0.58, 0.60, 0.65, 0.72)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	return style


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_BG
	style.border_color = PANEL_LINE
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	return style
