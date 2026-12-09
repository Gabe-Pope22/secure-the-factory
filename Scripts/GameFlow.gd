extends Node

const SEQUENCE: LevelSequence = preload("res://Resources/Level_Management/LevelSequence.tres")
const LEVEL_SCENE: PackedScene = preload("res://Scenes/Level.tscn")
const MENU_SCENE := "res://Scenes/Menu/MainMenu.tscn"
const FINAL_SCENE := "res://Scenes/Menu/FinalScreen.tscn"
const LEVEL_SELECT_SCENE := "res://Scenes/Menu/LevelSelect.tscn"

var levels: Array[LevelData] = []
var current_index: int = -1

func _ready() -> void:
	for chapter in SEQUENCE.chapters:
		levels.append_array(chapter.levels)
		
func start_game() -> void:
	start_level(0)
	
func start_level(index: int) -> void:
	current_index = index
	Engine.time_scale = 1.0
	var level := LEVEL_SCENE.instantiate()
	level.get_node("MemoryController").current_level_data = levels[index]
	get_tree().change_scene_to_node(level)
	
func has_next() -> bool:
	return current_index + 1 < levels.size()
	
func next_level() -> void:
	if has_next():
		start_level(current_index + 1)
	else:
		Engine.time_scale = 1.0
		get_tree().change_scene_to_file(FINAL_SCENE)
		
func go_to_menu() -> void:
	current_index = -1
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(MENU_SCENE)
	
func go_to_level_select() -> void:
	current_index = -1
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(LEVEL_SELECT_SCENE)
	
func is_unlocked(index: int) -> bool:
	return true
	
func set_current_level(level_data: LevelData) -> void:
	current_index = levels.find(level_data)
	
