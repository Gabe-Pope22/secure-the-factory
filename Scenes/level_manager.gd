extends Node2D

var _ui: Node
var _queue: Node
var _bank: Node
var _mc: Node
var _dq: Node
var _robot: Node
var _pm: Node
var _palette: Node
var _has_run: bool = false

func _ready():
	_ui = get_node_or_null("LevelUI")
	_queue = get_node_or_null("InstructionQueue")
	_bank = get_node_or_null("InstructionBank")
	_mc = get_node_or_null("MemoryController")
	_dq = get_node_or_null("DataQueue")
	_robot = get_node_or_null("RobotWorker")
	_pm = get_node_or_null("PointerManifest")
	_palette = get_node_or_null("ByteStore")
	
	# Wire UI
	if _ui:
		_ui.step_pressed.connect(_on_step_pressed)
		_ui.run_pressed.connect(_on_run_pressed)
		_ui.reset_pressed.connect(_on_reset_pressed)

	# Wire MemoryController signals → _ui
	if _ui and _mc:
		_mc.level_won.connect(_on_level_won)
		_mc.level_lost.connect(_on_level_lost)

	# Hook the robot's "all steps done" once so the win check fires for both Step and Run.
	if _robot and not _robot.all_steps_done.is_connected(_on_robot_done):
		_robot.all_steps_done.connect(_on_robot_done)
	
	if _mc:
		GameFlow.set_current_level(_mc.current_level_data)
	
	# Build the level
	_initialize_level(true)
		

func _initialize_level(first_load: bool):
	var ld : LevelData = _mc.current_level_data if _mc else null
	_has_run = false
	if _ui:
		_ui.hide_overlay()
		if ld:
			_ui.set_tutorial_text(ld.tutorial_text)
			_ui.set_run_enabled(not ld.lock_run)
	if _robot:
		_robot.reset_position()
	if _pm:
		_pm.reset()
	if _mc:
		_mc.reset_state()
		
	if _dq and ld:
		_dq.request_data = ld.input_data.duplicate()
		_dq.rebuild_visuals()
		_dq.set_editing_enabled(true)
		if _palette:
			_palette.visible = false
		match ld.payload_editor:
			LevelData.PayloadEditor.PICKER:
				if first_load:
					_dq.configure_picker(ld.payload_candidates, ld.payload_target_slot)
				else:
					_dq.reapply_picker()
			LevelData.PayloadEditor.COMPOSER:
				_dq.enable_composer()
				if _palette:
					_palette.tokens = ld.payload_palette.duplicate()
					_palette.rebuild_visuals()
					_palette.visible = true
					_palette.set_enabled(true)
		
	if _bank and ld:
		_bank.visible = ld.attack_goal == LevelData.AttackGoal.NONE
		_bank.templates.assign(ld.bank_templates.map(func(t): return t.duplicate(true)))
		_bank.rebuild_visuals()
		print("[DEBUG] Loaded: ", _bank.templates.size(), " bank templates")
		
	if _queue and ld:
		_bank.visible = ld.attack_goal == LevelData.AttackGoal.NONE
		_queue.set_editable(ld.attack_goal == LevelData.AttackGoal.NONE)
		_queue.instructions.assign(ld.initial_queue.map(func(t): return t.duplicate(true)))
		_queue.rebuild_visuals()
		print("[DEBUG] Loaded instruction queue: ", _queue.instructions.size(), " instructions")
			

# ── Instruction → Robot micro-steps ──

func _feed_next_instruction_to_robot():
	"""Pop the next instruction from the queue and break it into robot micro-steps."""
	if not _queue or not _robot or not _mc:
		return
	
	if _queue.instructions.size() == 0:
		return
	
	# Pop the instruction and update visuals
	var instr = _queue.instructions.pop_front()
	_queue.rebuild_visuals()
	_has_run = true
	# Build robot micro-steps for this instruction
	_robot.build_actions_for_instruction(instr, _mc, _queue, _dq)

# ── Button handlers ──

func _on_step_pressed():
	if not _has_run and _queue and _queue.instructions.size() == 0:
		return
	if _dq:
		_dq.set_editing_enabled(false)
	if _palette:
		_palette.set_enabled(false)
	if _queue:
		_queue.set_editable(false)
	if not _robot:
		return
	
	# Step always stops auto-run — it's a manual fence
	_robot.stop_auto_run()
	
	if _robot._busy:
		# _robot is mid-tween — ignore press, let it finish
		return
	
	if _robot._action_queue.size() > 0:
		# Queued actions remain — process exactly one
		_robot.process_next_step()
	else:
		# No actions queued — feed the next instruction, then process one step
		_feed_next_instruction_to_robot()
		if _robot._action_queue.size() > 0:
			_robot.process_next_step()

func _on_run_pressed():
	if not _has_run and _queue and _queue.instructions.size() == 0:
		return
	if _dq:
		_dq.set_editing_enabled(false)
	if _palette:
		_palette.set_enabled(false)
	if _queue:
		_queue.set_editable(false)
	if not _robot:
		return

	if not _robot.is_busy():
		_feed_next_instruction_to_robot()

	# Start auto-run — the _process loop in RobotWorker will advance steps
	_robot.start_auto_run()
	# Kick off the first step immediately
	if not _robot._busy and _robot._action_queue.size() > 0:
		_robot.process_next_step()

func _on_robot_done():
	if _queue and _queue.instructions.size() > 0 and _robot and _robot._auto_run:
		# More instructions waiting — chain to the next one.
		_feed_next_instruction_to_robot()
		_robot.process_next_step()
		return

	# No more instructions. Stop auto-run and run the win/lose check.
	if _robot:
		_robot.stop_auto_run()
	if _mc and _queue and _queue.instructions.size() == 0:
		_mc.check_win_condition()

func _on_reset_pressed():
	_initialize_level(false)
		
func _on_level_won():
	var ld: LevelData = _mc.current_level_data
	var attacker := ld.attack_goal != LevelData.AttackGoal.NONE
	var title := "EXPLOIT SUCCEEDED" if attacker else "LEVEL COMPLETE"
	var msg := ld.win_message if ld.win_message != "" else "Factor running clean!"
	_ui.show_result(true, title, msg, ld.takeaway)
	
func _on_level_lost(reason: String):
	var ld : LevelData = _mc.current_level_data
	var attacker := ld.attack_goal != LevelData.AttackGoal.NONE
	var title := "EXPLOIT FAILED" if attacker else "FACTORY FAULT"
	_ui.show_result(false, title, reason, ld.hint)
		
func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_F2:
				Engine.time_scale = 1.0 if Engine.time_scale > 1.0 else 8.0
				print("Speed up")
			KEY_F3:
				if _mc:
					_mc.level_won.emit()
			KEY_F1:
				GameFlow.go_to_menu()
			KEY_F4:
				GameFlow.go_to_level_select()
