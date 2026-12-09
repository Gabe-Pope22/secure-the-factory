extends Node2D

class_name InstructionBank

@export var templates: Array[InstructionData]
@export var instruction_node_scene: PackedScene
@export var queue_path: NodePath  # path to the sibling InstructionQueue

# ── Layout settings (mirror InstructionQueue) ──
const CARD_WIDTH := 200
const CARD_HEIGHT := 35
const CARD_GAP := 4
const HEADER_HEIGHT := 30
const PADDING := 8

var card_nodes: Array[Node] = []
var dragging_index: int = -1
var drag_node: ColorRect = null
var drag_offset: Vector2 = Vector2.ZERO

func _ready():
	rebuild_visuals()

func rebuild_visuals():
	for card in card_nodes:
		if is_instance_valid(card):
			card.queue_free()
	card_nodes.clear()
	dragging_index = -1

	var total_height = HEADER_HEIGHT + PADDING * 2 + templates.size() * (CARD_HEIGHT + CARD_GAP)
	var bg = ColorRect.new()
	bg.name = "BankBG"
	bg.size = Vector2(CARD_WIDTH + PADDING * 2, total_height)
	bg.position = Vector2(-PADDING, -HEADER_HEIGHT - PADDING)
	bg.color = Color(0.18, 0.14, 0.18, 0.9)  # slightly different tint than queue
	add_child(bg)
	card_nodes.append(bg)

	var header = Label.new()
	header.name = "Header"
	header.text = "── INSTRUCTION BANK ──"
	header.position = Vector2(0, -HEADER_HEIGHT)
	header.size = Vector2(CARD_WIDTH, HEADER_HEIGHT)
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 13)
	add_child(header)
	card_nodes.append(header)

	for i in range(templates.size()):
		_create_card(i, templates[i])

func _create_card(index: int, instr: InstructionData):
	if not instruction_node_scene:
		return
	var card_node = instruction_node_scene.instantiate()
	card_node.position = Vector2(0, index * (CARD_HEIGHT + CARD_GAP))
	card_node.name = "BankCard_" + str(index)
	card_node.data = instr
	add_child(card_node)

	var card_bg = card_node.get_node_or_null("CardBG")
	if card_bg:
		card_bg.gui_input.connect(_on_card_gui_input.bind(index))

	card_nodes.append(card_node)

func _on_card_gui_input(event: InputEvent, index: int):
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				dragging_index = index
				drag_offset = event.position
				_create_drag_ghost(index)
			else:
				if dragging_index != -1:
					var queue := get_node_or_null(queue_path) as InstructionQueue
					if queue:
						var drop_global = get_global_mouse_position()
						if _is_over_queue(queue, drop_global):
							var copy := templates[index].duplicate(true) as InstructionData
							queue.accept_dropped_instruction(copy, drop_global)
					_remove_drag_ghost()
					var card_idx = index + 2  # +2 for BG and Header
					if card_idx < card_nodes.size() and is_instance_valid(card_nodes[card_idx]):
						card_nodes[card_idx].modulate.a = 1.0
					dragging_index = -1
	elif event is InputEventMouseMotion and dragging_index != -1:
		if drag_node:
			drag_node.global_position = get_global_mouse_position() - drag_offset

func _is_over_queue(queue: InstructionQueue, global_pos: Vector2) -> bool:
	"""Hit-test the drop position against the queue's background panel."""
	var bg = queue.get_node_or_null("QueueBG")
	if bg and bg is ColorRect:
		var rect = Rect2(bg.global_position, bg.size)
		return rect.has_point(global_pos)
	# Fallback: assume the queue's drop zone is a rectangle around its position
	var fallback_rect = Rect2(queue.global_position - Vector2(PADDING, HEADER_HEIGHT + PADDING), Vector2(CARD_WIDTH + PADDING * 2, 400))
	return fallback_rect.has_point(global_pos)

func _create_drag_ghost(index: int):
	_remove_drag_ghost()
	var instr = templates[index]
	var display_text = instr.label if instr.label != "" else str(InstructionData.OpCode.keys()[instr.op])
	var card_color = Color(0.5, 0.5, 0.5)

	var card_idx = index + 2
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

	# Dim the source card visually while dragging
	if card_idx < card_nodes.size():
		card_nodes[card_idx].modulate.a = 0.3

func _remove_drag_ghost():
	if drag_node and is_instance_valid(drag_node):
		drag_node.queue_free()
		drag_node = null
