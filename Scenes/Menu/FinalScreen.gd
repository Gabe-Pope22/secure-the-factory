extends Control

func _ready() -> void:
	%MainMenuButton.pressed.connect(GameFlow.go_to_menu)
	%MainMenuButton.grab_focus()
