extends Control

signal retry_pressed

const WIN_COLOR := Color(0.4, 0.9, 0.4)
const LOST_COLOR := Color(1.0, 0.4, 0.4)

func _ready() -> void:
	visible = false
	%RetryButton.pressed.connect(retry_pressed.emit)
	%NextButton.pressed.connect(GameFlow.next_level)
	%ToMenuButton.pressed.connect(GameFlow.go_to_menu)
	
func show_result(won: bool, title: String, message: String, note: String) -> void:
	%TitleLabel.text = title
	%TitleLabel.add_theme_color_override("font_color", WIN_COLOR if won else LOST_COLOR)
	%MessageLabel.text = message
	%NoteLabel.text = ("What you learned: " if won else "Hint: ") + note
	%NoteLabel.visible = note != ""
	%NextButton.visible = won and GameFlow.current_index != -1
	%NextButton.text = "Next" if GameFlow.has_next() else "Finish"
	visible = true
	if %NextButton.visible:
		%NextButton.grab_focus()
	else:
		%RetryButton.grab_focus()
	
