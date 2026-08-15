extends Node

## Đổi ngôn ngữ lúc chạy, không cần tệp dịch nhập qua trình biên tập.
##
## Chuỗi gốc trong cảnh và mã nguồn là tiếng Việt, bảng dưới đây chỉ chép sang
## tiếng Anh. Nhờ vậy locale "vi" không cần bản dịch nào: TranslationServer
## không tìm thấy gì thì trả lại đúng chuỗi gốc.
##
## Godot tự dịch lại `text`/`tooltip_text` của mọi Control khi locale đổi, nên
## phần lớn cảnh không phải sửa gì. Chỉ chuỗi ghép trong mã mới cần gọi tr(),
## và phải dựng lại khi `language_changed` bắn ra.

signal language_changed(locale: String)

const SETTINGS_PATH := "user://settings.cfg"
const LOCALES_DIR := "res://data/locales/"

var locales: Array[String] = []
var _locale_names: Dictionary = {}

## Ngôn ngữ đang dùng. Giữ riêng chứ không hỏi TranslationServer: nó chuẩn hoá
## mã locale theo cách của nó ("vi" có thể thành "vi_VN") nên so sánh không chắc.
var _locale := ""

## Chuỗi trong dữ liệu và kết quả gameplay thường đã được chèn số/tên trước khi
## tới UI. Giữ các mẫu có placeholder để vẫn dịch được những chuỗi đã format.
var _format_messages: Dictionary = {} # String locale -> Array[Dictionary]


func _ready() -> void:
	var dir = DirAccess.open(LOCALES_DIR)
	if dir:
		dir.list_dir_begin()
		var folder_name = dir.get_next()
		while folder_name != "":
			if dir.current_is_dir() and not folder_name.begins_with("."):
				_load_locale(folder_name)
			folder_name = dir.get_next()
			
	if locales.is_empty():
		locales.append("vi")
		_locale_names["vi"] = "Tiếng Việt"
		
	for loc in _format_messages:
		_format_messages[loc].sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if String(a["prefix"]).length() != String(b["prefix"]).length():
				return String(a["prefix"]).length() > String(b["prefix"]).length()
			return int(a["source_length"]) > int(b["source_length"])
		)

	# Phải ép locale ngay cả khi trùng mặc định: TranslationServer khởi động
	# theo ngôn ngữ của hệ điều hành, máy chạy tiếng Anh sẽ ra tiếng Anh dù cài
	# đặt đang để tiếng Việt.
	_locale = _saved_locale()
	TranslationServer.set_locale(_locale)


func _load_locale(locale: String) -> void:
	locales.append(locale)
	
	var meta_path = LOCALES_DIR + locale + "/meta.json"
	if FileAccess.file_exists(meta_path):
		var meta_content = FileAccess.get_file_as_string(meta_path)
		var parsed = JSON.parse_string(meta_content)
		if typeof(parsed) == TYPE_DICTIONARY and parsed.has("name"):
			_locale_names[locale] = parsed["name"]
	
	var translation = Translation.new()
	translation.locale = locale
	
	var loc_dir = DirAccess.open(LOCALES_DIR + locale)
	if loc_dir:
		loc_dir.list_dir_begin()
		var file_name = loc_dir.get_next()
		while file_name != "":
			if not loc_dir.current_is_dir() and file_name.ends_with(".json") and file_name != "meta.json":
				var json_path = LOCALES_DIR + locale + "/" + file_name
				var raw = FileAccess.get_file_as_string(json_path)
				var parsed = JSON.parse_string(raw)
				if typeof(parsed) == TYPE_DICTIONARY:
					for source: String in parsed:
						translation.add_message(source, parsed[source])
					_build_format_messages(locale, parsed)
			file_name = loc_dir.get_next()
			
	if translation.get_message_count() > 0:
		TranslationServer.add_translation(translation)


## Dịch một chuỗi được dựng bằng code hoặc lấy từ JSON. Với chuỗi đã chèn tham
## số (ví dụ "Vòng 3"), thử khớp lại mẫu "Vòng %d" rồi giữ nguyên tham số.
func text(source: String) -> String:
	if _locale == "vi" or source.is_empty():
		return source
		
	var exact := TranslationServer.translate(source)
	if exact != source:
		return exact
		
	if _format_messages.has(_locale):
		for message: Dictionary in _format_messages[_locale]:
			var prefix: String = message["prefix"]
			if not prefix.is_empty() and not source.begins_with(prefix):
				continue
			var matched: RegExMatch = (message["regex"] as RegEx).search(source)
			if matched == null:
				continue
			var translated: String = message["translation"]
			for index in range(1, matched.get_group_count() + 1):
				var replacement := matched.get_string(index)
				# Giá trị điền vào %s thường cũng là nội dung game lấy từ dữ liệu, như
				# tên món, tên nhiệm vụ hoặc trạng thái. Dịch tiếp phần lồng này để câu
				# ngoài không giữ lại một mẩu tiếng Việt khi đang dùng tiếng Anh.
				if replacement != source:
					replacement = text(replacement)
				translated = _replace_first_placeholder(translated, replacement)
			return translated.replace("%%", "%")
			
	return source


## Dành cho vùng thông báo có thể ghép nhiều câu độc lập bằng xuống dòng. Trước
## hết vẫn thử cả khối để không làm vỡ các đoạn văn vốn có xuống dòng sẵn.
func text_block(source: String) -> String:
	var whole := text(source)
	if whole != source or not source.contains("\n"):
		return whole
	var translated := PackedStringArray()
	for line in source.split("\n"):
		translated.append(text(line))
	return "\n".join(translated)


func _build_format_messages(locale: String, messages: Dictionary) -> void:
	if not _format_messages.has(locale):
		_format_messages[locale] = []
		
	var placeholder := RegEx.new()
	placeholder.compile("%(?:\\+?\\d*(?:\\.\\d+)?[dfs])")
	for source: String in messages:
		var hits := placeholder.search_all(source)
		if hits.is_empty():
			continue
		var pattern := "^"
		var cursor := 0
		var prefix := ""
		for hit: RegExMatch in hits:
			var literal := source.substr(cursor, hit.get_start() - cursor)
			if cursor == 0:
				prefix = literal
			# Trong mẫu format, %% sinh ra một dấu % thật ở chuỗi đã hoàn chỉnh.
			pattern += _regex_escape(literal.replace("%%", "%"))
			pattern += "(.*?)" if hit.get_string().ends_with("s") else "([+-]?[0-9]+(?:\\.[0-9]+)?)"
			cursor = hit.get_end()
		pattern += _regex_escape(source.substr(cursor).replace("%%", "%")) + "$"
		var regex := RegEx.new()
		if regex.compile(pattern) == OK:
			_format_messages[locale].append({
				"prefix": prefix,
				"regex": regex,
				"translation": String(messages[source]),
				"source_length": source.length(),
			})


func _regex_escape(value: String) -> String:
	var escaped := value
	for character in ["\\", ".", "+", "*", "?", "^", "$", "(", ")", "[", "]", "{", "}", "|"]:
		escaped = escaped.replace(character, "\\" + character)
	return escaped


func _replace_first_placeholder(template: String, value: String) -> String:
	var placeholder := RegEx.new()
	placeholder.compile("%(?:\\+?\\d*(?:\\.\\d+)?[dfs])")
	var hit := placeholder.search(template)
	if hit == null:
		return template
	return template.substr(0, hit.get_start()) + value + template.substr(hit.get_end())


## Tên ngôn ngữ để hiện trong ô chọn.
func locale_name(locale: String) -> String:
	if _locale_names.has(locale):
		return _locale_names[locale]
	return locale


func current_locale() -> String:
	return _locale


func set_locale(locale: String) -> void:
	if not locale in locales:
		locale = locales[0] if locales.size() > 0 else "vi"
	if locale == _locale:
		return
	_locale = locale
	# Godot tự gửi NOTIFICATION_TRANSLATION_CHANGED cho cả cây cảnh ở đây; tín
	# hiệu bên dưới chỉ dành cho những chỗ tự ghép chuỗi trong mã.
	TranslationServer.set_locale(locale)
	_save_locale(locale)
	language_changed.emit(locale)


func _saved_locale() -> String:
	var default_loc = locales[0] if locales.size() > 0 else "vi"
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return default_loc
	var locale: String = config.get_value("general", "locale", default_loc)
	return locale if locale in locales else default_loc


## Đọc lại tệp trước khi ghi: cài đặt hiển thị và âm thanh dùng chung tệp này,
## ghi đè thẳng sẽ xoá mất phần của nhau.
func _save_locale(locale: String) -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value("general", "locale", locale)
	config.save(SETTINGS_PATH)
