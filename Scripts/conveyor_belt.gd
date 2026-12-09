extends Node2D

@export var conveyor_block: PackedScene

var blocks: Array[Node2D] = []
const BLOCK_Y := 50.0
const INDEX_LABEL_Y := 55.0
const MIN_READABLE_SCALE := 0.4

var slot_scale: float = 1.0
var slot_width = 86.0

var config: ConveyorData:
	set(value):
		config = value
		_update_factory_floor()
		
func _update_factory_floor():
	if config == null:
		return
		
	for child in get_children():
		child.queue_free()
	blocks.clear()
		
	print("[DEBUG] Building Conveyor Belt of length: ", config.stack_size)
	
	# Add header label
	var header = Label.new()
	header.name = "BeltHeader"
	header.text = "── STACK (Conveyor Belt) ──"
	header.position = Vector2(0, 25)
	header.add_theme_font_size_override("font_size", 14)
	add_child(header)
	
	if config.stack_size <= 0:
		return
	
	for i in range(config.stack_size):
		var temp_block = conveyor_block.instantiate()
		add_child(temp_block)
		blocks.append(temp_block)
	
	var full_width: float = blocks[0].get_width() if blocks[0].has_method("get_width") else 64.0
	slot_scale = 1.0
	if config.max_width > 0:
		slot_scale = min(1.0, config.max_width / (full_width * blocks.size()))
	slot_width = full_width * slot_scale
	if slot_scale < MIN_READABLE_SCALE:
		push_warning("Conveyor belt: %d slots in %.0fpx -> scale %.2f (very small)" % [blocks.size(), config.max_width, slot_scale])
	
	for i in range(blocks.size()):
		blocks[i].scale = Vector2(slot_scale, slot_scale)
		blocks[i].position = Vector2(i * slot_width, BLOCK_Y)
		# Add slot index label below each block
		var idx_label = Label.new()
		idx_label.text = "[" + str(i) + "]"
		idx_label.position = Vector2(i * slot_width, BLOCK_Y + INDEX_LABEL_Y * slot_scale)
		idx_label.size = Vector2(slot_width, 0)
		idx_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		idx_label.add_theme_font_size_override("font_size", 11)
		add_child(idx_label)
		
		print("[DEBUG] Creating Belt Block	| [", i,"]", slot_scale)

func write_slot(index: int, value: String, color: Color = Color(1, 1, 1)):
	if index >= 0 and index < blocks.size():
		if blocks[index].has_method("set_data"):
			blocks[index].set_data(value, color)

func read_slot(index: int) -> String:
	if index >= 0 and index < blocks.size():
		if blocks[index].has_method("get_stored_value"):
			return blocks[index].get_stored_value()
	return ""

func highlight_slot(index: int, highlight: bool):
	if index >= 0 and index < blocks.size():
		if blocks[index].has_method("highlight"):
			blocks[index].highlight(highlight)

func clear_slot(index: int):
	if index >= 0 and index < blocks.size():
		if blocks[index].has_method("clear"):
			blocks[index].clear()

# ── Stack variable labels ──
var _alloc_labels: Array[Node] = []

const ALLOC_LABEL_PADDING := 11   # matches MemoryBlock's content-area inset on each side

func label_allocation(start: int, size: int, name_val: String):
	"""Draw a label bar above a range of conveyor slots to show a stack variable.
	The bar spans from the left content edge of the first slot to the right content edge
	of the last slot — i.e., centered over the buffer's visible range."""
	if blocks.size() == 0:
		return

	var pad = ALLOC_LABEL_PADDING * slot_scale
	var x_start = start * slot_width + pad
	var bar_width = size * slot_width - pad * 2

	# Bracket bar — sits just above the block tops
	var bar = ColorRect.new()
	bar.size = Vector2(bar_width, 3)
	bar.position = Vector2(x_start, 47)
	bar.color = Color(0.2, 0.8, 1.0, 0.8)
	bar.name = "AllocBar_" + name_val
	add_child(bar)
	_alloc_labels.append(bar)

	# Name label centered above the bar
	var lbl = Label.new()
	lbl.text = name_val
	lbl.size = Vector2(bar_width, 16)
	lbl.position = Vector2(x_start, 31)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color(0.2, 0.8, 1.0))
	lbl.name = "AllocLabel_" + name_val
	add_child(lbl)
	_alloc_labels.append(lbl)

func clear_labels():
	"""Remove all allocation labels (called on reset)."""
	for node in _alloc_labels:
		if is_instance_valid(node):
			node.queue_free()
	_alloc_labels.clear()
	
func slot_global_pos(i: int) -> Vector2:
	if blocks.is_empty():
		return global_position
		
	var offset = Vector2(0, 10) * slot_scale
	var last = blocks.size() - 1
	if i <= last:
		return to_global(blocks[i].position + offset)
	
	return to_global(blocks[last].position + Vector2((i - last) * slot_width, 0) + offset)
