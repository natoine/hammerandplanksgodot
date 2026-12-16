extends GutTest


func _rows() -> Array[PackedStringArray]:
	var file := FileAccess.open("res://i18n/texts.csv", FileAccess.READ)
	var rows: Array[PackedStringArray] = []
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row[0] != "":
			rows.append(row)
	return rows


func _placeholders(text: String) -> Array[String]:
	var found: Array[String] = []
	for m in RegEx.create_from_string("\\{\\w+\\}").search_all(text):
		found.append(m.get_string())
	found.sort()
	return found


func test_every_key_is_translated_with_same_placeholders() -> void:
	var rows := _rows()
	assert_eq(Array(rows[0]), ["keys", "en", "fr"])
	for row in rows.slice(1):
		assert_eq(row.size(), 3, row[0])
		assert_ne(row[1], "", row[0])
		assert_ne(row[2], "", row[0])
		assert_eq(_placeholders(row[1]), _placeholders(row[2]), row[0])


func test_translations_are_loaded() -> void:
	for locale: String in ["en", "fr"]:
		var translation := TranslationServer.get_translation_object(locale)
		assert_not_null(translation)
		assert_ne(String(translation.get_message("DIAG_TITLE")), "")
