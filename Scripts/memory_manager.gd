extends Node

# ── Signals ──
signal stack_changed(index: int, value: String)
signal heap_changed(operation: String, detail: String)
signal execution_fault(fault_type: String, message: String)
signal execution_complete()
signal level_won()
signal level_lost(reason: String)
signal control_flow_returned(destination: String, hijacked: bool)

# ── State ──
var stack = []
var sp: int = 0
var frame_base: int = 0
var _ret_addr_slot: int = -1
var _ret_smashed: bool = false
var _ret_smash_value: String = ""

# ── Run-tracking for the win/lose checker ──
# These are accumulated as instructions run, then evaluated by check_win_condition().
var _faults: Array = []                     # [{type, message}]
var _uaf_writes_set: Dictionary = {}        # pointer_name → true (set semantics; prevents dupes)
var _alloc_sizes: Dictionary = {}           # buffer_name → declared size (stack OR heap)
var _stack_buf_at: Dictionary = {}          # stack start_addr → buffer name
var _heap_buf_at: Dictionary = {}           # heap address → buffer name
var _heap_text: Dictionary = {}
var _freed: Dictionary = {}
var _writes_per_buf: Dictionary = {}        # buffer_name → number of single-cell writes during this run

# ── References ──
var conveyor_node: Node2D = null
var heap_node: Node2D = null
var pointer_manifest: Node2D = null
var data_queue_node: Node2D = null

@export var heap_offset: Vector2 = Vector2(100, 130)

@export var current_level_data: LevelData
@export var conveyor_scene: PackedScene
@export var heap_scene: PackedScene

func _ready() -> void:
	data_queue_node = get_parent().get_node_or_null("DataQueue")
	pointer_manifest = get_parent().get_node_or_null("PointerManifest")
	# Self-listen to execution_fault so the win/lose check can report what went wrong.
	execution_fault.connect(_on_self_fault)
	if current_level_data.conveyor_data:
		conveyor_node = conveyor_scene.instantiate()
		conveyor_node.config = current_level_data.conveyor_data
		add_child(conveyor_node)
		stack.resize(current_level_data.conveyor_data.stack_size)
		print("[DEBUG]  Init Conveyor Belt - Stack Size: ", current_level_data.conveyor_data.stack_size)
	if current_level_data.heap_data and heap_scene:
		heap_node = heap_scene.instantiate()
		heap_node.config = current_level_data.heap_data
		heap_node.position = heap_offset
		add_child(heap_node)


# ── Core API ──
func allocate_stack(name_arg: String, size: int) -> int:
	var buf_base = sp
	sp += size
	frame_base = buf_base
	_alloc_sizes[name_arg] = size
	_stack_buf_at[buf_base] = name_arg
	
	# No pointer registration — stack variables are direct, like char buf[4] in C
	# Instead, visually label the allocation range on the conveyor belt
	if conveyor_node:
		conveyor_node.label_allocation(buf_base, size, name_arg)
		
	_ret_addr_slot = sp
	_place_ret_addr(_ret_addr_slot)
	sp += 1
	return buf_base
	
func _place_ret_addr(slot: int):
	if slot < stack.size():
		stack[slot] = "RET_ADDR"
	if conveyor_node:
		conveyor_node.write_slot(slot, "RET_ADDR", Color(0.6,0.6,0.9))
	stack_changed.emit(slot, "RET_ADDR")
		
func write_stack(index: int, value: String):
	if index < stack.size():
		stack[index] = value
	if index == _ret_addr_slot and value != "RET_ADDR":
		_ret_smashed = true
		_ret_smash_value = value
		print("[DEBUG]: _ret_smashed = ", _ret_smashed, " Smash Value: ", _ret_smash_value)
	if conveyor_node:
		conveyor_node.write_slot(index, value, Color(1,0.2,0.2))
	stack_changed.emit(index, value)
	_track_stack_write(index)
	

func read_stack(index: int) -> String:
	if index < stack.size(): # check that read is not OOB
		return stack[index]
	return ""

func perform_return() -> String:
	var dest = ""
	if _ret_addr_slot >= 0 and _ret_addr_slot < stack.size():
		dest = stack[_ret_addr_slot]
	control_flow_returned.emit(dest, _ret_smashed)
	print("[DEGUG] RETURN -> ", dest, " hijacked=", _ret_smashed)
	return dest

func push_critical(label: String):
	frame_base = sp
	write_stack(sp, label)
	sp += 1

func execute_instruction(instr: InstructionData):
	print("[DEBUG] Executing instruction (instant): ", instr.op)
	match instr.op:
		InstructionData.OpCode.ALLOC:
			if instr.target == "stack":
				allocate_stack(instr.arg_name, instr.arg_size)
			elif instr.target == "heap":
				allocate_heap(instr.arg_name, instr.arg_size)
		InstructionData.OpCode.WRITE:
			if instr.target == "heap":
				var ptr = pointer_manifest.get_pointer(instr.arg_name) if pointer_manifest else null
				if ptr:
					for i in range(instr.arg_values.size()):
						write_heap(ptr.target_address, instr.arg_values[i])
		InstructionData.OpCode.STRCPY:
			# Unbounded stack copy — pulls every remaining char from DataQueue
			if data_queue_node:
				var count = data_queue_node.request_data.size()
				for i in range(count):
					var char_val = data_queue_node.dequeue()
					if char_val == "":
						break
					write_stack(frame_base + i, char_val)
		InstructionData.OpCode.STRNCPY:
			# Bounded stack copy — pulls at most arg_size chars
			if data_queue_node:
				for i in range(instr.arg_size):
					var char_val = data_queue_node.dequeue()
					if char_val == "":
						break
					write_stack(frame_base + i, char_val)
		InstructionData.OpCode.GETS:
			# Unbounded heap read — dereference pointer, dequeue until empty
			var ptr_g = pointer_manifest.get_pointer(instr.arg_name) if pointer_manifest else null
			if ptr_g and data_queue_node:
				while data_queue_node.request_data.size() > 0:
					var char_val = data_queue_node.dequeue()
					if char_val == "":
						break
					write_heap(ptr_g.target_address, char_val)
		InstructionData.OpCode.FGETS:
			# Bounded heap read — dereference pointer, dequeue at most arg_size chars
			var ptr_f = pointer_manifest.get_pointer(instr.arg_name) if pointer_manifest else null
			if ptr_f and data_queue_node:
				for i in range(instr.arg_size):
					var char_val = data_queue_node.dequeue()
					if char_val == "":
						break
					write_heap(ptr_f.target_address, char_val)
		InstructionData.OpCode.RETURN:
			perform_return()
		InstructionData.OpCode.FREE:
			free_heap(instr.arg_name)


# ── Heap API ──

func allocate_heap(name_arg: String, size: int) -> int:
	"""Allocate 'size' cells on the heap. Returns the heap address, or -1 on OOM."""
	if not heap_node or not heap_node.config:
		execution_fault.emit("NO_HEAP", "Heap not initialized")
		return -1

	var addr = heap_node.config.allocate(size, name_arg)
	if addr == -1:
		execution_fault.emit("HEAP_OOM", "Out of heap memory allocating " + name_arg)
		return -1

	# Visual: create the labeled block in the heap area
	heap_node.allocate_visual(addr, size, name_arg)

	# Register a pointer — malloc() returns a pointer
	register_pointer_for_alloc(name_arg, addr, "heap")

	_alloc_sizes[name_arg] = size
	_heap_buf_at[addr] = name_arg

	print("[DEBUG] Heap allocated ", size, " cells for '", name_arg, "' at addr ", addr)
	heap_changed.emit("malloc", name_arg + "(" + str(size) + ")")
	return addr


func write_heap(addr: int, value: String):
	"""Write a single value into a heap block at the given address."""
	if not heap_node:
		return
	heap_node.write_to_block(addr, value)
	heap_changed.emit("write", "*heap @ " + str(addr) + " = '" + value + "'")
	_track_heap_write(addr)
	var buf_name = _heap_buf_at.get(addr, "")
	if buf_name != "":
		_heap_text[buf_name] = _heap_text.get(buf_name, "") + value
	print("[DEBUG] Heap write at addr ", addr, " = '", value, "'")


func free_heap(name_arg: String):
	"""Free a heap allocation by pointer name. Invalidates the pointer but leaves it dangling."""
	if not heap_node or not heap_node.config:
		return

	var ptr = pointer_manifest.get_pointer(name_arg) if pointer_manifest else null
	if ptr == null:
		execution_fault.emit("INVALID_FREE", "No pointer '" + name_arg + "' to free")
		return

	var addr = ptr.target_address
	heap_node.config.free_memory(addr)
	heap_node.free_visual(addr)

	# Invalidate pointer but do NOT null it — dangling pointer is the vulnerability!
	if pointer_manifest:
		pointer_manifest.invalidate_pointer(name_arg, PointerData.PointerState.FREED)

	_freed[name_arg] = true
	print("[DEBUG] Freed heap allocation '", name_arg, "' at addr ", addr)
	heap_changed.emit("free", name_arg + " freed")


# ── Atomic helpers (called one step at a time by the execution trace) ──

func _alloc_register_stack(name_arg: String, size: int):
	var alloc_addr = sp
	sp += size
	frame_base = alloc_addr
	# Label the conveyor belt instead of registering a pointer
	if conveyor_node:
		conveyor_node.label_allocation(alloc_addr, size, name_arg)
	_alloc_sizes[name_arg] = size
	_stack_buf_at[alloc_addr] = name_arg
	print("[DEBUG] Allocated ", size, " slots for '", name_arg, "' starting at ", alloc_addr)

func _place_ret_addr_step():
	_ret_addr_slot = sp
	if _ret_addr_slot >= stack.size():
		var buf_name = _stack_buf_at.get(frame_base, "buffer")
		var buf_size = _alloc_sizes.get(buf_name, 0)
		execution_fault.emit("OUT OF STACK", "'%s[%d]' plus RET_ADDR needs %d slots, but the stack only has %d" % [buf_name, buf_size, _ret_addr_slot + 1, stack.size()])
	_place_ret_addr(_ret_addr_slot)
	sp += 1

func _copy_single_item(addr: int):
	if data_queue_node:
		if _stack_buf_at.is_empty():
			execution_fault.emit("NO BUFFER", "data was copied onto the stack before any buffer was allocated")
			return
		var char_val = data_queue_node.dequeue()
		if char_val != "":
			write_stack(addr, char_val)
			print("[DEBUG] Copied '", char_val, "' to slot ", addr)

func _copy_without_buffer():
	execution_fault.emit("NO BUFFER", "data was copied onto the stack before any buffer was allocated")

func _heap_alloc_step(name_arg: String, size: int):
	allocate_heap(name_arg, size)

func _heap_write_step(name_arg: String, value: String):
	"""Write a value to the heap through a pointer — does NOT fault on freed pointers."""
	var ptr = pointer_manifest.get_pointer(name_arg) if pointer_manifest else null
	if ptr == null:
		execution_fault.emit("SEG FAULT" , "'" + name_arg + "' was never allocated — wrote through an invalid pointer")
		return
	# Use-after-free is silent at runtime, but the checker records it for the verdict.
	if ptr.state == PointerData.PointerState.FREED:
		_uaf_writes_set[name_arg] = true
	write_heap(ptr.target_address, value)

func _heap_free_step(name_arg: String):
	free_heap(name_arg)

func _heap_copy_step(name_arg: String):
	"""Dequeue one char from DataQueue and write through a pointer to heap.
	Silent on freed pointers (use-after-free stays silent)."""
	var ptr = pointer_manifest.get_pointer(name_arg) if pointer_manifest else null
	if data_queue_node == null:
		return
	if ptr == null:
		execution_fault.emit("SEG FAULT" , "'" + name_arg + "' was never allocated — wrote through an invalid pointer")
		return
	var char_val = data_queue_node.dequeue()
	if char_val == "":
		return
	# Use-after-free is silent at runtime, but the checker records it for the verdict.
	if ptr.state == PointerData.PointerState.FREED:
		_uaf_writes_set[name_arg] = true
	write_heap(ptr.target_address, char_val)


# ── Pointer integration ──

func register_pointer_for_alloc(name_arg: String, address: int, memory: String):
	if pointer_manifest:
		pointer_manifest.register_pointer(name_arg, address, memory)

func invalidate_pointers_for_address(address: int):
	pass

# ── Run tracking helpers ──

func _on_self_fault(fault_type: String, message: String):
	_faults.append({"type": fault_type, "message": message})

func _track_stack_write(addr: int):
	"""Record how far into its buffer a stack write reached (furthest offset + 1);
	 overflow = reaching past the declared size, including onto RET_ADDR."""
	var buf_start = frame_base
	var name = _stack_buf_at.get(buf_start, "")
	if name == "" or addr < buf_start:
		return
	var reach = addr - buf_start + 1
	_writes_per_buf[name] = max(_writes_per_buf.get(name, 0), reach)

func _track_heap_write(addr: int):
	"""Bump the write counter for the heap buffer that lives at this address."""
	var name = _heap_buf_at.get(addr, "")
	if name == "":
		return
	_writes_per_buf[name] = _writes_per_buf.get(name, 0) + 1

func _collect_overflows() -> Array:
	"""Return [{name, declared, written}] for every buffer whose write count exceeds its declared size."""
	var result: Array = []
	for name in _writes_per_buf.keys():
		var declared = _alloc_sizes.get(name, -1)
		var written = _writes_per_buf[name]
		if declared >= 0 and written > declared:
			result.append({"name": name, "declared": declared, "written": written})
	return result

func reset_tracking():
	"""Clear all run-tracking state. Called from level_manager._on_reset_pressed."""
	_faults.clear()
	_uaf_writes_set.clear()
	_alloc_sizes.clear()
	_stack_buf_at.clear()
	_heap_buf_at.clear()
	_heap_text.clear()
	_freed.clear()
	_writes_per_buf.clear()
	_ret_smashed = false
	_ret_smash_value = ""
	

func reset_state():
	sp = 0
	_ret_addr_slot = -1
	frame_base = 0
	stack.clear()
	if current_level_data.conveyor_data:
		stack.resize(current_level_data.conveyor_data.stack_size)
	if conveyor_node:
		for i in range(conveyor_node.blocks.size()):
			conveyor_node.clear_slot(i)
		conveyor_node.clear_labels()
	if heap_node:
		heap_node.reset()
		if heap_node.config:
			heap_node.config.reset()
	reset_tracking()

# ── Win/Lose ──
func check_win_condition():
	"""Evaluate end-of-run state and emit level_won or level_lost(reason).
	Priority: faults > overflows > UAF > clean win."""
	if _faults.size() > 0:
		var f = _faults[0]
		level_lost.emit("Fault: " + f.type + " — " + f.message)
		return
	match current_level_data.attack_goal:
		LevelData.AttackGoal.NONE:
			pass  # not an attacker level — fall through to the defender rules below
		LevelData.AttackGoal.RET_HIJACK:
			_verdict_ret_hijack()
			return
		LevelData.AttackGoal.UAF_WRITE:
			_verdict_uaf()
			return
		LevelData.AttackGoal.HEAP_OVERFLOW:
			level_lost.emit("Heap-overflow attacker levels are not implemented yet")
			return
	var overflows = _collect_overflows()
	if overflows.size() > 0:
		var o = overflows[0]
		level_lost.emit("Buffer overflow in '" + o.name + "': wrote " + str(o.written) + " into " + str(o.declared) + "-byte buffer")
		return
	if _uaf_writes_set.size() > 0:
		var first_name = _uaf_writes_set.keys()[0]
		level_lost.emit("Use-after-free: '" + first_name + "' was written after free")
		return
	var target_heap = current_level_data.target_heap
	print(current_level_data.target_heap)
	for buf_name in target_heap.keys():
		var got = _heap_text.get(buf_name, "")
		if got != target_heap[buf_name]:
			level_lost.emit("heap mismatch in '" + buf_name + "': expected '" + target_heap[buf_name] + "', got '" + got + "'")
			return
	for buf_name in current_level_data.target_freed:
		if not _freed.has(buf_name):
			level_lost.emit("'" + buf_name + "' was never freed (memory leak)")
			return
			
	var target_stack = current_level_data.target_stack
	if target_stack.size() == 0:
		level_won.emit()
		return
	for i in range(target_stack.size()):
		if i >= stack.size() or stack[i] != target_stack[i]:
			level_lost.emit("stack mismatch at slot " + str(i) + " expected: " + target_stack[i] + ", got " + str(stack[i]))
			return
	level_won.emit()
	
func _verdict_ret_hijack():
	if current_level_data.hijack_goal == LevelData.HijackGoal.ANY:
		if _ret_smashed:
			level_won.emit()
		else:
			level_lost.emit("Attack failed: the return address was never overwritten")
		return
	
	if _ret_smashed and _ret_smash_value == current_level_data.hijack_target:
		level_won.emit()
	elif not _ret_smashed:
		level_lost.emit("Attack failed: the return address was never overwritten")
	else:
		level_lost.emit("Attack failed: hijacked to '" + _ret_smash_value + "' but target was '" + current_level_data.hijack_target + "'")

func _verdict_uaf():
	if _uaf_writes_set.size() == 0:
		level_lost.emit("Attack Failed: Nothing written through freed pointer")
		return
	var target_heap = current_level_data.target_heap
	for buf_name in target_heap.keys():
		var got = _heap_text.get(buf_name, "")
		if got != target_heap[buf_name]:
			level_lost.emit("Attack Failed: '" + buf_name + "' holds '" + got + "', not '" + target_heap[buf_name] + "'")
			return
	level_won.emit()
	
func check_overflow() -> bool:
	return _collect_overflows().size() > 0
