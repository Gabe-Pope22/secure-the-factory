extends Control

func _ready() -> void:
	%StartButton.pressed.connect(GameFlow.start_game)
	%Quit.pressed.connect(get_tree().quit)
	%StartButton.grab_focus()
	%LevelSelect.pressed.connect(GameFlow.go_to_level_select)
