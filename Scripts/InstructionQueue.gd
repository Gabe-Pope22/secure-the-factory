extends Node2D

class_name InstructionQueue

@export var instructions: Array[InstructionData]
@export var instruction_node_scene: PackedScene
signal instruction_ready(instruction: InstructionData)

# ── Layout settings ──
const CARD_WIDTH := 200
const CARD_HEIGHT := 35
const CARD_GAP := 4
const HEADER_HEIGHT := 30
const PADDING := 8

var card_nodes: Array[Node] = []
var dragging_index: int = -1
var drag_node: ColorRect = null
var drag_offset: Vector2 = Vector2.ZERO
var editable: bool = true

func _ready():
	rebuild_visuals()

func rebuild_visuals():
	# Clear old visual nodes
	for card in card_nodes:
		if is_instance_valid(card):
			card.queue_free()
	card_nodes.clear()
	dragging_index = -1
	
	# Background panel — resizes dynamically
	var total_height = HEADER_HEIGHT + PADDING * 2 + instructions.size() * (CARD_HEIGHT + CARD_GAP)
	var bg = ColorRect.new()
	bg.name = "QueueBG"
	bg.size = Vector2(CARD_WIDTH + PADDING * 2, total_height)
	bg.position = Vector2(-PADDING, -HEADER_HEIGHT - PADDING)
	bg.color = Color(0.12, 0.12, 0.18, 0.9)
	add_child(bg)
	card_nodes.append(bg)
	
	# Header
	var header = Label.new()
	header.name = "Header"
	header.text = "── INSTRUCTION QUEUE ──"
	header.position = Vector2(0, -HEADER_HEIGHT)
	header.size = Vector2(CARD_WIDTH, HEADER_HEIGHT)
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 13)
	add_child(header)
	card_nodes.append(header)
	
	# Create each instruction card using InstructionNode scene
	for i in range(instructions.size()):
		_create_card(i, instructions[i])

func _create_card(index: int, instr: InstructionData):
	if instruction_node_scene:
		# Use the InstructionNode scene
		var card_node = instruction_node_scene.instantiate()
		card_node.position = Vector2(0, index * (CARD_HEIGHT + CARD_GAP))
		card_node.name = "Card_" + str(index)
		card_node.data = instr
		add_child(card_node)
		
		# Connect drag input on the CardBG
		var card_bg = card_node.get_node_or_null("CardBG")
		if card_bg:
			card_bg.gui_input.connect(_on_card_gui_input.bind(index))
		
		card_nodes.append(card_node)
	else:
		# Fallback: create cards programmatically (legacy behavior)
		_create_card_fallback(index, instr)

func _create_card_fallback(index: int, instr: InstructionData):
	"""Legacy card creation without InstructionNode scene."""
	var card = ColorRect.new()
	card.size = Vector2(CARD_WIDTH, CARD_HEIGHT)
	card.position = Vector2(0, index * (CARD_HEIGHT + CARD_GAP))
	card.color = Color(0.5, 0.5, 0.5)
	card.name = "Card_" + str(index)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(card)
	
	var lbl = Label.new()
	lbl.text = instr.label if instr.label != "" else str(InstructionData.OpCode.keys()[instr.op])
	lbl.position = Vector2(8, 3)
	lbl.size = Vector2(CARD_WIDTH - 16, CARD_HEIGHT - 6)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(lbl)
	
	var handle = Label.new()
	handle.text = "≡"
	handle.position = Vector2(CARD_WIDTH - 22, 2)
	handle.add_theme_font_size_override("font_size", 18)
	handle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(handle)
	
	card.gui_input.connect(_on_card_gui_input.bind(index))
	card_nodes.append(card)

func _on_card_gui_input(event: InputEvent, index: int):
	if not editable:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				# Start drag
				dragging_index = index
				drag_offset = event.position
				# Create visual drag ghost
				_create_drag_ghost(index)
			else:
				# Drop — figure out which slot we're over
				if dragging_index != -1:
					var drop_index = _get_drop_index()
					if not _is_over_panel(get_global_mouse_position()):
						instructions.remove_at(dragging_index)
						rebuild_visuals()
					elif drop_index != -1 and drop_index != dragging_index:
						var moved = instructions[dragging_index]
						instructions.remove_at(dragging_index)
						instructions.insert(drop_index, moved)
						rebuild_visuals()
						swap(dragging_index, drop_index)
					else:
						rebuild_visuals()
					_remove_drag_ghost()
					dragging_index = -1
	
	elif event is InputEventMouseMotion and dragging_index != -1:
		if drag_node:
			drag_node.global_position = get_global_mouse_position() - drag_offset

func _is_over_panel(global_pos: Vector2) -> bool:
	if card_nodes.size() > 0 and is_instance_valid(card_nodes[0]) and card_nodes[0] is ColorRect:
		var bg: ColorRect = card_nodes[0]
		return Rect2(bg.global_position, bg.size).has_point(global_pos)
	return true
	

func _create_drag_ghost(index: int):
	_remove_drag_ghost()
	var instr = instructions[index]
	
	# Get color and text from InstructionNode if available
	var display_text = instr.label if instr.label != "" else str(InstructionData.OpCode.keys()[instr.op])
	var card_color = Color(0.5, 0.5, 0.5)
	
	# Try to get color from the existing card's InstructionNode
	var card_idx = index + 2  # +2 for BG and Header
	if card_idx < card_nodes.size() and card_nodes[card_idx].has_method("get_card_color"):
		card_color = card_nodes[card_idx].get_card_color()
	
	drag_node = ColorRect.new()
	drag_node.size = Vector2(CARD_WIDTH, CARD_HEIGHT)
	drag_node.color = card_color
	drag_node.color.a = 0.7
	drag_node.z_index = 100
	drag_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	var lbl = Label.new()
	lbl.text = display_text
	lbl.position = Vector2(8, 3)
	lbl.size = Vector2(CARD_WIDTH - 16, CARD_HEIGHT - 6)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drag_node.add_child(lbl)
	
	get_tree().root.add_child(drag_node)
	drag_node.global_position = get_global_mouse_position() - drag_offset
	
	# Dim the original card
	if card_idx < card_nodes.size():
		card_nodes[card_idx].modulate.a = 0.3

func _remove_drag_ghost():
	if drag_node and is_instance_valid(drag_node):
		drag_node.queue_free()
		drag_node = null

func _get_drop_index() -> int:
	var local_mouse = get_local_mouse_position()
	for i in range(instructions.size()):
		var card_y = i * (CARD_HEIGHT + CARD_GAP)
		if local_mouse.y >= card_y and local_mouse.y < card_y + CARD_HEIGHT:
			return i
	return -1

func advance():
	if instructions.size() > 0:
		var next_instr = instructions.pop_front()
		rebuild_visuals()
		instruction_ready.emit(next_instr)

func swap(i: int, j: int):
	if i >= 0 and i < instructions.size() and j >= 0 and j < instructions.size():
		var temp = instructions[i]
		instructions[i] = instructions[j]
		instructions[j] = temp
		rebuild_visuals()

func get_instructions() -> Array[InstructionData]:
	return instructions

# ── External drop API (used by InstructionBank) ──

func accept_dropped_instruction(instr: InstructionData, drop_global_pos: Vector2):
	"""Insert a duplicated InstructionData at the slot closest to drop_global_pos.
	Drops above all cards prepend; drops below all cards append."""
	if not editable:
		return
	var insert_index = _index_for_global_y(drop_global_pos.y)
	instructions.insert(insert_index, instr)
	rebuild_visuals()

func _index_for_global_y(global_y: float) -> int:
	"""Return the queue index whose midpoint is closest to global_y; returns
	instructions.size() when the drop is below all existing cards."""
	if instructions.size() == 0:
		return 0
	var local_y = global_y - global_position.y
	for i in range(instructions.size()):
		var card_mid = i * (CARD_HEIGHT + CARD_GAP) + CARD_HEIGHT * 0.5
		if local_y < card_mid:
			return i
	return instructions.size()
	

func set_editable(enable: bool) -> void:
	editable = enable	
