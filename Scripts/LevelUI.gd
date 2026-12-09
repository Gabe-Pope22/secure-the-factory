extends CanvasLayer

signal run_pressed
signal step_pressed
signal reset_pressed

func _ready():
	var panel = $Panel
	if panel.has_node("RunButton"):
		panel.get_node("RunButton").pressed.connect(_on_run_pressed)
	if panel.has_node("StepButton"):
		panel.get_node("StepButton").pressed.connect(_on_step_pressed)
	if panel.has_node("ResetButton"):
		panel.get_node("ResetButton").pressed.connect(_on_reset_pressed)
	%ResultPopup.retry_pressed.connect(_on_reset_pressed)

func _on_run_pressed():
	run_pressed.emit()

func _on_step_pressed():
	step_pressed.emit()

func _on_reset_pressed():
	reset_pressed.emit()
			
func set_tutorial_text(text: String) -> void:
	var panel = get_node_or_null("%TutorialPanel")
	if panel:
		panel.visible = text != ""
		panel.get_node("%TutorialLabel").text = text
		
func set_run_enabled(enabled: bool) -> void:
	var run_button = get_node_or_null("Panel/RunButton")
	if run_button:
		run_button.disabled = not enabled

func show_result(won: bool, title: String, message: String, note: String = "") -> void:
	%ResultPopup.show_result(won, title, message, note)

func hide_overlay():
	%ResultPopup.visible = false
