extends Control

## Màn hình đầu game: nền thành phố, phương tiện bay và bốn nút biểu tượng.
## Việc đặt tên rồi tạo/vào phòng nằm trong panel mở ra từ nút đầu tiên —
## nghề nghiệp không chọn ở đây, ván chơi bốc ngẫu nhiên lúc khởi tạo.

const LOBBY_SCENE := "res://scenes/lobby.tscn"
const SETTINGS_PATH := "user://settings.cfg"
const PANEL_FADE := 0.15

@onready var _name_input: LineEdit = %NameInput
@onready var _code_input: LineEdit = %CodeInput
@onready var _host_button: Button = %HostButton
@onready var _join_button: Button = %JoinButton
@onready var _status: Label = %Status
@onready var _overlay: Control = %Overlay

## Chặn đổi cảnh lần thứ hai khi tín hiệu roster tới trong lúc màn đang tối.
var _leaving := false

## Số hiệu của tên gợi ý, giữ lại để dựng lại tên khi đổi ngôn ngữ.
var _name_number := 0

## Tên gợi ý đang hiện trong ô, để biết người chơi đã tự sửa hay chưa.
var _suggested_name := ""


func _ready() -> void:
	Fade.fade_from_black()
	Music.play_home()

	# Ô tên do _refresh_translated_text() điền, ở đây chỉ bốc số.
	_name_number = randi() % 90 + 10
	_host_button.pressed.connect(_on_host_pressed)
	_join_button.pressed.connect(_on_join_pressed)
	_code_input.text_submitted.connect(func(_text: String) -> void: _on_join_pressed())

	%PlayButton.pressed.connect(_open.bind(%RoomPanel))
	%GuideButton.pressed.connect(_open.bind(%GuidePanel))
	%SettingsButton.pressed.connect(_open.bind(%SettingsPanel))
	%QuitButton.pressed.connect(_on_quit_pressed)
	%RoomBack.pressed.connect(_close)
	%GuideBack.pressed.connect(_close)
	%SettingsBack.pressed.connect(_close)

	_build_language_option()
	_load_settings()
	# Sau _load_settings() để đúng cả khi chưa có tệp cài đặt nào.
	_show_volume(%VolumeSlider.value)
	%FullscreenToggle.toggled.connect(_on_fullscreen_toggled)
	%VolumeSlider.value_changed.connect(_on_volume_changed)
	%LanguageOption.item_selected.connect(_on_language_selected)

	# Chữ trong cảnh được Godot dịch lại giúp, riêng chuỗi ghép trong mã thì
	# phải tự dựng lại mỗi lần đổi ngôn ngữ.
	I18n.language_changed.connect(_on_language_changed)
	_refresh_translated_text()

	# Gắn sau cùng để không sót nút nào của cả bốn bảng.
	Sfx.attach_clicks(self)

	Lobby.roster_changed.connect(_on_roster_changed)
	Lobby.connection_failed.connect(_on_connection_failed)


func _exit_tree() -> void:
	I18n.language_changed.disconnect(_on_language_changed)
	Lobby.roster_changed.disconnect(_on_roster_changed)
	Lobby.connection_failed.disconnect(_on_connection_failed)


func _unhandled_input(event: InputEvent) -> void:
	if _overlay.visible and event.is_action_pressed("ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()


# --- Trình bày -------------------------------------------------------------

func _open(panel: Control) -> void:
	# Mỗi bảng là một PanelContainer phủ kín khung game; Dim là ColorRect nên
	# vòng lặp này không đụng tới nó.
	for child in _overlay.get_children():
		if child is PanelContainer:
			child.visible = child == panel
	_overlay.modulate.a = 0.0
	_overlay.show()
	create_tween().tween_property(_overlay, "modulate:a", 1.0, PANEL_FADE)
	if panel == %RoomPanel:
		_name_input.grab_focus()


func _close() -> void:
	_overlay.hide()


# --- Ngôn ngữ --------------------------------------------------------------

## Tên ngôn ngữ viết bằng chính ngôn ngữ đó nên dựng từ danh sách của I18n chứ
## không đặt sẵn trong cảnh — chúng không được dịch.
func _build_language_option() -> void:
	var option: OptionButton = %LanguageOption
	option.clear()
	for locale: String in I18n.locales:
		option.add_item(I18n.locale_name(locale))
	option.select(I18n.locales.find(I18n.current_locale()))


func _on_language_selected(index: int) -> void:
	I18n.set_locale(I18n.locales[index])


func _on_language_changed(locale: String) -> void:
	# Ô chọn thường đã đúng sẵn vì chính nó gây ra thay đổi, trừ khi ngôn ngữ
	# được đổi từ nơi khác.
	%LanguageOption.select(I18n.locales.find(locale))
	_refresh_translated_text()


## Những chuỗi ghép trong mã: Godot chỉ dịch lại `text` đặt sẵn trong cảnh.
func _refresh_translated_text() -> void:
	%GuideText.text = _guide_text()

	# Ô tên là dữ liệu của người chơi, chỉ dịch lại khi họ chưa tự sửa gì.
	var next := tr("Người chơi %d") % _name_number
	if _name_input.text == _suggested_name:
		_name_input.text = next
	_suggested_name = next


func _guide_text() -> String:
	return "\n".join([
		"[b]%s[/b]" % tr("Mục tiêu"),
		tr("# TODO: viết lời văn luật chơi thật."),
		"",
		"[b]%s[/b]" % tr("Pha lập kế hoạch"),
		tr("Mỗi vòng bạn có %d giây để chọn hành động. Hết giờ mà chưa chốt thì lượt được tính là bỏ qua.")
			% int(Lobby.PLANNING_SECONDS),
		"",
		"[b]%s[/b]" % tr("Pha thực thi"),
		tr("Hành động của mọi người diễn ra cùng lúc, nên thứ tự không quan trọng bằng việc đoán xem người khác định làm gì."),
		"",
		"[b]%s[/b]" % tr("Nghề nghiệp"),
		tr("Ai cũng vào ván khi chưa có việc làm. Tự đi xin việc trong thành phố mới có lương mỗi lượt và mở khoá những hành động của riêng nghề đó."),
	])


# --- Cài đặt ---------------------------------------------------------------

func _load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return
	var fullscreen: bool = config.get_value("display", "fullscreen", false)
	var volume: float = config.get_value("audio", "master", 1.0)
	%FullscreenToggle.set_pressed_no_signal(fullscreen)
	%VolumeSlider.set_value_no_signal(volume)
	_apply_fullscreen(fullscreen)
	_apply_volume(volume)


## Đọc lại tệp trước khi ghi: I18n giữ khoá ngôn ngữ trong cùng tệp này, ghi
## đè thẳng sẽ xoá mất nó.
func _save_settings() -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value("display", "fullscreen", %FullscreenToggle.button_pressed)
	config.set_value("audio", "master", %VolumeSlider.value)
	config.save(SETTINGS_PATH)


func _on_fullscreen_toggled(pressed: bool) -> void:
	_apply_fullscreen(pressed)
	_save_settings()


func _on_volume_changed(value: float) -> void:
	_apply_volume(value)
	_show_volume(value)
	_save_settings()


## Số phần trăm cạnh nhãn, để biết đang ở mức nào mà không phải đoán theo vị
## trí con trượt.
func _show_volume(value: float) -> void:
	%VolumeValue.text = "%d%%" % roundi(value * 100.0)


func _apply_fullscreen(pressed: bool) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if pressed
		else DisplayServer.WINDOW_MODE_MAXIMIZED)


func _apply_volume(value: float) -> void:
	# Kéo hết về 0 thì tắt tiếng hẳn; linear_to_db(0) trả về -inf.
	AudioServer.set_bus_mute(0, value <= 0.001)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(value, 0.001)))


# --- Phòng chơi ------------------------------------------------------------

func _player_name() -> String:
	var value := _name_input.text.strip_edges()
	return value if not value.is_empty() else tr("Ẩn danh")


func _on_quit_pressed() -> void:
	# Thoát ngay thì cửa sổ đóng trước khi tiếng bấm kịp ra loa, hoá ra Thoát
	# là nút duy nhất không kêu.
	await Sfx.let_click_finish()
	get_tree().quit()


func _on_host_pressed() -> void:
	_status.text = ""
	var error := Lobby.host_room(_player_name())
	if not error.is_empty():
		_status.text = I18n.text_block(error)
		return
	_leaving = true
	await Fade.change_scene(LOBBY_SCENE)


func _on_join_pressed() -> void:
	_status.text = ""
	var code := _code_input.text.strip_edges()
	if code.is_empty():
		_status.text = tr("Hãy nhập mã phòng.")
		return
	var error := Lobby.join_room(code, _player_name())
	if not error.is_empty():
		_status.text = I18n.text_block(error)
		return
	_set_busy(true)
	_status.text = tr("Đang kết nối...")


## Vào được phòng: danh sách người chơi đầu tiên từ chủ phòng là tín hiệu
## kết nối thành công.
func _on_roster_changed(_roster: Array) -> void:
	if _leaving:
		return
	if not Lobby.is_host and Lobby.is_connected_to_room():
		_leaving = true
		await Fade.change_scene(LOBBY_SCENE)


func _on_connection_failed(reason: String) -> void:
	_set_busy(false)
	_status.text = I18n.text_block(reason)


func _set_busy(busy: bool) -> void:
	_host_button.disabled = busy
	_join_button.disabled = busy
	_code_input.editable = not busy
