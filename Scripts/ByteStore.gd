extends Node2D
class_name ByteStore

@export var tokens: Array[String] = []
@export var queue_path: NodePath   # → the sibling DataQueue

const CARD_W := 90
const CARD_H := 30
const CARD_GAP := 6
const HEADER_H := 24

var card_nodes: Array[Node] = []
var _drag_index: int = -1
var _drag_ghost: ColorRect = null
var _drag_offset: Vector2 = Vector2.ZERO
var _enabled: bool = true

func _ready():
	rebuild_visuals()

func rebuild_visuals():
	for c in card_nodes:
			if is_instance_valid(c):
					c.queue_free()
	card_nodes.clear()

	var header := Label.new()
	header.text = "── BYTE PALETTE ──"
	header.position = Vector2(0, -HEADER_H)
	add_child(header)
	card_nodes.append(header)

	for i in range(tokens.size()):
			var card := ColorRect.new()
			card.size = Vector2(CARD_W, CARD_H)
			card.position = Vector2(0, i * (CARD_H + CARD_GAP))
			card.color = Color(0.18, 0.14, 0.18, 0.95)
			card.name = "Token_" + str(i)
			add_child(card)

			var lbl := Label.new()
			lbl.text = tokens[i]
			lbl.size = card.size
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE   # let the card receive the click
			card.add_child(lbl)

			card.gui_input.connect(_on_card_gui_input.bind(i))
			card_nodes.append(card)

func set_enabled(enabled: bool) -> void:
	_enabled = enabled   # blocks starting a drag while the robot runs

func _on_card_gui_input(event: InputEvent, index: int) -> void:
	if not _enabled:
			return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
					_drag_index = index
					_drag_offset = event.position
					_make_ghost(index)
			elif _drag_index != -1:
					var dq := get_node_or_null(queue_path) as DataQueue
					var drop := get_global_mouse_position()
					if dq and dq.is_drop_target(drop):
							dq.accept_dropped_byte(tokens[_drag_index], drop)
					_free_ghost()
					var card_idx := _drag_index + 1          # +1: card_nodes[0] is the header
					if card_idx < card_nodes.size() and is_instance_valid(card_nodes[card_idx]):
							card_nodes[card_idx].modulate.a = 1.0
					_drag_index = -1
	elif event is InputEventMouseMotion and _drag_index != -1 and _drag_ghost:
			_drag_ghost.global_position = get_global_mouse_position() - _drag_offset

func _make_ghost(index: int) -> void:
	_free_ghost()
	_drag_ghost = ColorRect.new()
	_drag_ghost.size = Vector2(CARD_W, CARD_H)
	_drag_ghost.color = Color(0.35, 0.28, 0.35, 0.7)
	_drag_ghost.z_index = 100
	_drag_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lbl := Label.new()
	lbl.text = tokens[index]
	lbl.size = _drag_ghost.size
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drag_ghost.add_child(lbl)
	get_tree().root.add_child(_drag_ghost)          # parent to the root so it floats above everything
	_drag_ghost.global_position = get_global_mouse_position() - _drag_offset
	var card_idx := index + 1
	if card_idx < card_nodes.size():
			card_nodes[card_idx].modulate.a = 0.3        # dim the source card while dragging

func _free_ghost() -> void:
	if _drag_ghost and is_instance_valid(_drag_ghost):
			_drag_ghost.queue_free()
			_drag_ghost = null
