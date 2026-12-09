extends Control

func _ready() -> void:
	%BackButton.pressed.connect(GameFlow.go_to_menu)
	var chapters := GameFlow.SEQUENCE.chapters
	var index := 0
	for chapter_number in chapters.size():
		var chapter := chapters[chapter_number]
		_add_chapter_header(chapter.title)
		var row = HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 12)
		row.add_theme_constant_override("v_separation", 12)
		%ChapterList.add_child(row)
		for level_number in chapter.levels.size():
			var level: LevelData = chapter.levels[level_number]
			var label := "%d-%d %s" % [chapter_number, level_number + 1, _level_title(level)]
			row.add_child(_make_level_button(label, index))
			index += 1
	_focus_first_button()

func _add_chapter_header(text: String) -> void:
	var header := Label.new()
	header.text = text
	header.add_theme_font_size_override("font_size", 28)
	%ChapterList.add_child(header)
	
func _make_level_button(label: String, index: int) -> Button:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size = Vector2(200, 48)
	button.disabled = not GameFlow.is_unlocked(index)
	button.pressed.connect(GameFlow.start_level.bind(index))
	return button
	
func _level_title(level: LevelData) -> String:
	if level.title != "":
		return level.title
	return level.resource_path.get_file().get_basename()

func _focus_first_button() -> void:
	for row in %ChapterList.get_children():
		for child in row.get_children():
			if child is Button and not child.disabled:
				child.grab_focus()
				return
			
