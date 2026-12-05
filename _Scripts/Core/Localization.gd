extends Node
class_name Localization

## Localization System - CSV-based with TranslationServer
## Supports runtime language switching, fallback to English

@export var default_locale: String = "en"
@export var available_locales: Array[String] = ["en", "uk"]  # Add more later

var current_locale: String = "en"
var _csv_data: Dictionary = {}

signal locale_changed(new_locale: String)

func _ready() -> void:
	_load_all_csv()
	set_locale(default_locale)

func _load_all_csv() -> void:
	for locale in available_locales:
		var path = "res://_Data/Localization/%s.csv" % locale
		if FileAccess.file_exists(path):
			var file = FileAccess.open(path, FileAccess.READ)
			var content = file.get_as_text()
			file.close()
			_csv_data[locale] = _parse_csv(content)
			# Also load into TranslationServer for built-in tr() support
			TranslationServer.add_translation(_create_translation(locale, content))
		else:
			push_warning("Localization file not found: %s" % path)

func _parse_csv(content: String) -> Dictionary:
	var result = {}
	var lines = content.split("\n")
	var headers = []

	for i in range(lines.size()):
		var line = lines[i].strip()
		if line.is_empty() or line.begins_with("#"):
			continue

		var fields = _parse_csv_line(line)
		if i == 0 or headers.is_empty():
			headers = fields
		else:
			if fields.size() >= headers.size():
				var key = fields[0]
				var value = fields[1] if fields.size() > 1 else ""
				result[key] = value
	return result

func _parse_csv_line(line: String) -> Array[String]:
	var result = []
	var current = ""
	var in_quotes = false

	for char in line:
		if char == "\"" and not in_quotes:
			in_quotes = true
		elif char == "\"" and in_quotes:
			in_quotes = false
		elif char == "," and not in_quotes:
			result.append(current)
			current = ""
		else:
			current += char
	result.append(current)
	return result

func _create_translation(locale: String, csv_content: String) -> Translation:
	var translation = Translation.new()
	var lines = csv_content.split("\n")
	var headers = []

	for i in range(lines.size()):
		var line = lines[i].strip()
		if line.is_empty() or line.begins_with("#"):
			continue
		var fields = _parse_csv_line(line)
		if headers.is_empty():
			headers = fields
		else:
			if fields.size() >= 2:
				translation.add_message(locale, fields[0], fields[1], "")
	return translation

func set_locale(locale: String) -> bool:
	if locale not in available_locales:
		push_error("Locale not available: %s" % locale)
		return false

	current_locale = locale
	TranslationServer.set_locale(locale)
	locale_changed.emit(locale)
	print("Locale changed to: %s" % locale)
	return true

func get_text(key: String, locale: String = "") -> String:
	var target_locale = locale if locale else current_locale
	if _csv_data.has(target_locale) and _csv_data[target_locale].has(key):
		return _csv_data[target_locale][key]

	# Fallback to English
	if target_locale != "en" and _csv_data.has("en") and _csv_data["en"].has(key):
		return _csv_data["en"][key]

	return key  # Return key if not found

func tr(key: String) -> String:
	# Shorthand for get_text
	return get_text(key)

## Static access
static func get_singleton() -> Localization:
	return get_tree().root.find_child("Localization") as Localization