class_name PhoneSettings
extends VBoxContainer

## Ứng dụng cài đặt: toàn màn hình, âm lượng và ngôn ngữ.
##
## Ghi vào đúng tệp cài đặt mà bảng Cài đặt ngoài menu chính đang dùng, nên đổi
## ở đâu cũng như nhau và lần sau mở game vẫn giữ nguyên. Đọc lại tệp trước khi
## ghi vì I18n cũng để dành khoá ngôn ngữ của nó trong đó.

const SETTINGS_PATH := "user://settings.cfg"

const TEXT := Color("#dfe3ea")
const MUTED := Color("#7f838d")
const ACCENT := Color("#f0c674")
const CARD := Color("#181c24")

var _fullscreen: ToggleSwitch
var _volume: HSlider
var _volume_value: Label
var _language: VBoxContainer


func setup(_player: Player) -> void:
	_build()


func refresh() -> void:
	if _language != null:
		_mark_language()


func _build() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	add_theme_constant_override("separation", 10)

	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)

	# --- Toàn màn hình ---
	var screen_card := _card()
	screen_card.add_child(PhoneData.line(tr("Màn hình"), MUTED, 10))
	_fullscreen = ToggleSwitch.new()
	_fullscreen.text = tr("Toàn màn hình")
	_fullscreen.add_theme_color_override("font_color", TEXT)
	_fullscreen.add_theme_font_size_override("font_size", 12)
	_fullscreen.set_pressed_no_signal(config.get_value("display", "fullscreen", false))
	_fullscreen.toggled.connect(_on_fullscreen_toggled)
	screen_card.add_child(_fullscreen)

	# --- Âm lượng ---
	var sound_card := _card()
	var head := HBoxContainer.new()
	var title := PhoneData.line(tr("Âm lượng tổng"), MUTED, 10)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_volume_value = PhoneData.line("", ACCENT, 11)
	head.add_child(_volume_value)
	sound_card.add_child(head)

	_volume = HSlider.new()
	_volume.min_value = 0.0
	_volume.max_value = 1.0
	_volume.step = 0.01
	_volume.set_value_no_signal(config.get_value("audio", "master", 1.0))
	_volume.value_changed.connect(_on_volume_changed)
	sound_card.add_child(_volume)
	_show_volume(_volume.value)

	# --- Ngôn ngữ ---
	_language = _card()
	_language.add_child(PhoneData.line(tr("Ngôn ngữ"), MUTED, 10))
	for locale: String in I18n.LOCALES:
		var button := Button.new()
		button.text = I18n.locale_name(locale)
		button.add_theme_font_size_override("font_size", 12)
		# Dựng lại ở khung hình sau: hàm này đang chạy từ chính tín hiệu của nút
		# sắp bị xoá, đập bỏ ngay giữa chừng là chuyện không nên.
		button.pressed.connect(func() -> void:
			I18n.set_locale(locale)
			call_deferred("_build")
		)
		_language.add_child(button)
	_mark_language()

	var note := PhoneData.line(
		tr("Cài đặt ở đây dùng chung với bảng Cài đặt ngoài menu chính."), MUTED, 10, true)
	add_child(note)


## Ngôn ngữ đang dùng mang một dấu chấm ở đầu và không bấm lại được nữa. Dấu
## chấm nói thay cho màu chữ: nút đã tắt thì màu nào nhìn cũng nhợt.
func _mark_language() -> void:
	var index := 0
	for child in _language.get_children():
		if not child is Button:
			continue
		var button := child as Button
		var locale: String = I18n.LOCALES[index]
		var current := locale == I18n.current_locale()
		button.disabled = current
		button.text = ("· %s" if current else "%s") % I18n.locale_name(locale)
		button.add_theme_color_override("font_color_disabled", ACCENT)
		index += 1


func _card() -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", PhoneData.card_style(CARD))
	add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	return column


func _on_fullscreen_toggled(pressed: bool) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if pressed
		else DisplayServer.WINDOW_MODE_MAXIMIZED)
	_save("display", "fullscreen", pressed)


func _on_volume_changed(value: float) -> void:
	# Kéo hết về 0 thì tắt tiếng hẳn; linear_to_db(0) trả về -inf.
	AudioServer.set_bus_mute(0, value <= 0.001)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(value, 0.001)))
	_show_volume(value)
	_save("audio", "master", value)


func _show_volume(value: float) -> void:
	_volume_value.text = "%d%%" % roundi(value * 100.0)


## Đọc lại rồi mới ghi: tệp này còn giữ khoá ngôn ngữ của I18n, ghi đè thẳng sẽ
## xoá mất nó.
func _save(section: String, key: String, value: Variant) -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value(section, key, value)
	config.save(SETTINGS_PATH)
