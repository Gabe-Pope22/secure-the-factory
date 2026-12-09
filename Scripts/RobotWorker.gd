extends Node2D
class_name RobotWorker

signal step_complete  # emitted after each micro-step finishes
signal all_steps_done  # emitted when the action queue is empty

@export var return_target_node: Node2D

var home_position: Vector2 = Vector2.ZERO
var _action_queue: Array = []  # queue of micro-step dictionaries
var _busy: bool = false
var _auto_run: bool = false
var _move_tween: Tween = null

# How long each tween move takes (seconds)
const MOVE_DURATION := 0.3
# Pause at destination before doing the action (seconds)
const ACTION_PAUSE := 0.25

func _ready():
	home_position = position

func _process(_delta):
	# Auto-run: after each step completes, start the next one
	if _auto_run and not _busy and _action_queue.size() > 0:
		process_next_step()

# ── Public API ──

func queue_action(action: Dictionary):
	"""Add a micro-step to the queue.
	action = { 'type': String, 'target_pos': Vector2, 'callback': Callable, 'label': String }"""
	_action_queue.append(action)

func process_next_step():
	if _action_queue.size() == 0:
		all_steps_done.emit()
		return
	if _busy:
		return
	_busy = true
	var action = _action_queue.pop_front()
	_execute_action(action)

func start_auto_run():
	_auto_run = true

func stop_auto_run():
	_auto_run = false

func is_busy() -> bool:
	return _busy or _action_queue.size() > 0

func clear_queue():
	if _move_tween and _move_tween.is_valid():
		_move_tween.kill()
	_move_tween = null
	_action_queue.clear()
	_busy = false
	_auto_run = false

func reset_position():
	clear_queue()
	var tween = create_tween()
	tween.tween_property(self, "position", home_position, 0.2)

# ── Internal ──

func _execute_action(action: Dictionary):
	var target_pos = action.get("target_pos", position)
	var callback = action.get("callback", Callable())
	var label = action.get("label", "")
	
	if label != "":
		print("[ROBOT] ", label)
	
	# Tween to target position
	_move_tween = create_tween()
	_move_tween.tween_property(self, "position", target_pos, MOVE_DURATION).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_move_tween.tween_interval(ACTION_PAUSE)
	_move_tween.tween_callback(_on_arrive.bind(callback))

func _on_arrive(callback: Callable):
	if callback.is_valid():
		callback.call()
	_busy = false
	step_complete.emit()
	# If that was the last action, signal that we're done
	if _action_queue.size() == 0:
		all_steps_done.emit()

# ── Helper: build actions for an instruction ──

func build_actions_for_instruction(instr: InstructionData, mc: Node, queue_node: Node2D, dq_node: Node2D):
	"""Break an instruction into micro-steps and queue them all."""
	
	var queue_pos = queue_node.global_position + Vector2(210, 20)
	
	# Step 1: Go to instruction queue to "fetch" the instruction
	queue_action({
		"type": "fetch_instruction",
		"target_pos": queue_pos,
		"callback": Callable(),
		"label": "Fetching instruction: " + instr.label
	})
	
	match instr.op:
		InstructionData.OpCode.ALLOC:
			if instr.target == "stack":
				_build_alloc_actions(instr, mc)
			elif instr.target == "heap":
				_build_heap_alloc_actions(instr, mc)
		InstructionData.OpCode.WRITE:
			if instr.target == "heap":
				_build_heap_write_actions(instr, mc)
		InstructionData.OpCode.STRCPY:
			_build_stack_copy_actions(instr, mc, dq_node, 0)
		InstructionData.OpCode.STRNCPY:
			_build_stack_copy_actions(instr, mc, dq_node, instr.arg_size)
		InstructionData.OpCode.GETS:
			_build_heap_copy_actions(instr, mc, dq_node, 0)
		InstructionData.OpCode.FGETS:
			_build_heap_copy_actions(instr, mc, dq_node, instr.arg_size)
		InstructionData.OpCode.FREE:
			_build_free_actions(instr, mc)
		InstructionData.OpCode.RETURN:
			_build_return_actions(instr, mc)

func _build_return_actions(instr: InstructionData, mc: Node):
	var dest = ""
	if mc._ret_addr_slot >= 0 and mc._ret_addr_slot < mc.stack.size():
		dest = mc.stack[mc._ret_addr_slot]
	var hijacked = mc._ret_smashed
	
	var target_pos = home_position
	if hijacked and return_target_node:
		target_pos = return_target_node.global_position
		
	queue_action({"type": "return_control",
	"target_pos": target_pos,
	"callback": Callable(mc, "perform_return"),
	"label": "RETURN -> " + dest + (" (HIJACKED)" if hijacked else "")})
	

func _build_alloc_actions(instr: InstructionData, mc: Node):
	
	# Step 2a: Label the allocation on the belt
	queue_action({
		"type": "label_stack_alloc",
		"target_pos": mc.conveyor_node.slot_global_pos(mc.sp),
		"callback": Callable(mc, "_alloc_register_stack").bind(instr.arg_name, instr.arg_size),
		"label": "Allocating " + str(instr.arg_size) + " slots for '" + instr.arg_name + "'"
	})
	
	# Step 2b: Go to belt slot 0 to place RET_ADDR
	queue_action({
		"type": "place_critical",
		"target_pos": mc.conveyor_node.slot_global_pos(mc.sp + instr.arg_size),
		"callback": Callable(mc, "_place_ret_addr_step"),
		"label": "Placing RET_ADDR at slot " + str(mc.sp)
	})
	
	

func _build_heap_alloc_actions(instr: InstructionData, mc: Node):
	"""Robot goes to the heap area to allocate a block."""
	var heap_pos = mc.heap_node.global_position + Vector2(100, 50) if mc.heap_node else mc.global_position
	
	queue_action({
		"type": "heap_alloc",
		"target_pos": heap_pos,
		"callback": Callable(mc, "_heap_alloc_step").bind(instr.arg_name, instr.arg_size),
		"label": "malloc(" + str(instr.arg_size) + ") → " + instr.arg_name
	})

func _build_heap_write_actions(instr: InstructionData, mc: Node):
	"""Robot visits the pointer manifest to look up the address, then goes to the heap to write."""
	if not mc.pointer_manifest or not mc.heap_node:
		return
	
	# Step: Visit manifest to look up pointer (flash it)
	var manifest_pos = mc.pointer_manifest.global_position + Vector2(110, 20)
	queue_action({
		"type": "check_pointer",
		"target_pos": manifest_pos,
		"callback": Callable(mc.pointer_manifest, "flash_pointer").bind(instr.arg_name),
		"label": "Dereferencing *" + instr.arg_name
	})
	
	# Step for each value: go to the heap and write
	for i in range(instr.arg_values.size()):
		var heap_pos = mc.heap_node.global_position + Vector2(100, 50)
		queue_action({
			"type": "heap_write",
			"target_pos": heap_pos,
			"callback": Callable(mc, "_heap_write_step").bind(instr.arg_name, instr.arg_values[i]),
			"label": "*" + instr.arg_name + " = '" + instr.arg_values[i] + "'"
		})

func _build_free_actions(instr: InstructionData, mc: Node):
	"""Robot goes to the heap area to free an allocation."""
	var heap_pos = mc.heap_node.global_position + Vector2(100, 50) if mc.heap_node else mc.global_position
	
	queue_action({
		"type": "heap_free",
		"target_pos": heap_pos,
		"callback": Callable(mc, "_heap_free_step").bind(instr.arg_name),
		"label": "free(" + instr.arg_name + ")"
	})

func _build_stack_copy_actions(instr: InstructionData, mc: Node, dq_node: Node2D, bounded_count: int):
	"""Robot trips DataQueue → conveyor, once per char.
	bounded_count == 0 means unbounded (drain all remaining DataQueue items)."""
	if not dq_node:
		return
	if mc._stack_buf_at.is_empty():
		queue_action({
			"type" : "copy_fault",
			"target_pos" : mc.conveyor_node.slot_global_pos(0),
			"callback" : Callable(mc, "_copy_without_buffer"),
			"label" : "No buffer to copy into"
		})
		return

	var count = bounded_count
	if count == 0:
		count = dq_node.request_data.size()  # unbounded — strcpy


	for i in range(count):
		# Step: Go to data queue to "fetch" a data item
		queue_action({
			"type": "fetch_data",
			"target_pos": dq_node.item_global_pos(i),
			"callback": Callable(),
			"label": "Fetching data item " + str(i)
		})

		var addr = (mc.frame_base + i)

		# Step: Go to belt slot to "place" the data
		queue_action({
			"type": "place_data",
			"target_pos":mc.conveyor_node.slot_global_pos(addr),
			"callback": Callable(mc, "_copy_single_item").bind(addr),
			"label": "Placing data at slot " + str(addr)
		})

func _build_heap_copy_actions(instr: InstructionData, mc: Node, dq_node: Node2D, bounded_count: int):
	"""Robot trips DataQueue → heap block, once per char, through a pointer dereference.
	bounded_count == 0 means unbounded (drain all remaining DataQueue items — gets style)."""
	if not dq_node or not mc.pointer_manifest or not mc.heap_node:
		return

	var count = bounded_count
	if count == 0:
		count = dq_node.request_data.size()  # unbounded — gets

	# Step: Visit manifest to look up pointer (flash it)
	var manifest_pos = mc.pointer_manifest.global_position + Vector2(110, 20)
	queue_action({
		"type": "check_pointer",
		"target_pos": manifest_pos,
		"callback": Callable(mc.pointer_manifest, "flash_pointer").bind(instr.arg_name),
		"label": "Dereferencing *" + instr.arg_name
	})

	var heap_pos = mc.heap_node.global_position + Vector2(100, 50)

	for i in range(count):
		# Step: Go to data queue to "fetch" a data item
		queue_action({
			"type": "fetch_data",
			"target_pos": dq_node.item_global_pos(i),
			"callback": Callable(),
			"label": "Fetching data item " + str(i)
		})

		# Step: Go to heap block and write the just-dequeued item
		queue_action({
			"type": "heap_copy_write",
			"target_pos": heap_pos,
			"callback": Callable(mc, "_heap_copy_step").bind(instr.arg_name),
			"label": "*" + instr.arg_name + " ← data item " + str(i)
		})
